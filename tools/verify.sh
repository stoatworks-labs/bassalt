#!/usr/bin/env bash
#
# Everything, in the order that fails fastest.
#
# The build is universal on purpose. An arm64-only bundle builds and tests
# perfectly well here and then fails to load in an Intel Resolume, and the
# build log calls it a success either way -- so the architecture is checked
# with lipo, never with the log.
#
#     tools/verify.sh [BUILD_DIR]
#
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BUILD="${1:-$REPO/build-verify}"

cd "$REPO"

# oxbow, the FFGL test host. It sits beside this repo's checkout -- and from
# a git worktree `..` is the worktrees folder, not Projects/resolume, so the
# main checkout is found through git's common dir as well. OXBOW names the
# binary outright.
OXBOW_REPO=""
for candidate in "$REPO/../oxbow" \
                 "$(dirname "$(git -C "$REPO" rev-parse --path-format=absolute --git-common-dir 2>/dev/null)")/../oxbow"; do
	if [ -d "$candidate/build" ]; then
		OXBOW_REPO="$candidate"
		break
	fi
done
OXBOW_REPO="${OXBOW_REPO:-$REPO/../oxbow}"

step() { printf '\n\033[1m== %s\033[0m\n' "$1"; }
fail() { printf '\033[31mFAIL\033[0m %s\n' "$1"; exit 1; }

#---------------------------------------------------------------------------
# The GLSL reserved words, as identifiers.
#
# glslc catches these, but glslc is optional and a machine without it skips the
# whole shader step -- so the one trap most likely to be walked into gets its
# own grep that always runs. `sample` in particular is a natural name in a
# plugin that samples a surface, and `filter`, `patch` and `layout` are just as
# easy to reach for.
#
# It looks for a declaration, not a mention, so the words may still appear in
# prose above the code.
#---------------------------------------------------------------------------
reserved_words() {
	local words="patch sample input output filter common active half layout flat smooth noperspective"
	local bad=0 word

	for word in $words; do
		if grep -nE "(float|int|uint|bool|vec[234]|ivec[234]|uvec[234]|mat[234])[[:space:]]+$word[[:space:]]*[;=,)]" \
		            source/Shaders.cpp >/dev/null 2>&1; then
			printf '   "%s" is declared as an identifier and is a GLSL reserved word\n' "$word"
			grep -nE "(float|int|uint|bool|vec[234])[[:space:]]+$word[[:space:]]*[;=,)]" source/Shaders.cpp \
				| sed 's/^/      /'
			bad=$(( bad + 1 ))
		fi
	done

	[ "$bad" -eq 0 ] && printf '   none of the reserved words is used as an identifier\n'
	return "$bad"
}

#---------------------------------------------------------------------------
# Every shader, through a real GLSL compiler, before a host has to find out.
#
# A shader that will not compile presents to an operator as "the effect does
# nothing", with the real message buried in the diagnostics log -- so without
# this it is caught at run time, in a host, or not at all.
#
# --target-env=opengl4.5 with -fauto-map-locations: glslc targets SPIR-V, which
# demands an explicit layout( location ) on every uniform and varying. Those are
# Vulkan rules and not GLSL ones, and without the flag every shader "fails" for
# reasons that have nothing to do with the code.
#
# glslc is optional -- `brew install shaderc` -- so a machine without it skips
# rather than fails.
#---------------------------------------------------------------------------
shaders_compile() {
	local dir bad=0 n=0 shader

	if ! command -v glslc >/dev/null 2>&1; then
		printf '   skipped: glslc not installed (brew install shaderc)\n'
		return 0
	fi

	dir="$( mktemp -d )"

	python3 - "$dir" <<'SHADERS_PY'
import re, sys, pathlib
out = pathlib.Path( sys.argv[ 1 ] )

# Where this repo keeps its GLSL.
FILES = [
	"source/Shaders.cpp",
]

# Shaders the plugin assembles at run time. Bassalt has none.
ASSEMBLED = {}

named, unnamed = {}, []
for f in FILES:
	text = pathlib.Path( f ).read_text()
	# A shader is one raw string or several adjacent ones -- MSVC C2026 caps a
	# literal at about 16 KB, so the update pass is two, and they are joined
	# here exactly as the compiler joins them.
	for m in re.finditer( r'(\w+)\s*=\s*((?:R"\(.*?\)"\s*)+);', text, re.S ):
		named[ m.group( 1 ) ] = "".join( re.findall( r'R"\((.*?)\)"', m.group( 2 ), re.S ) )

def emit( name, body ):
	# The vertex shader is the one that writes gl_Position; everything else is a
	# fragment shader. glslc takes the stage from the extension.
	ext = ".vert" if re.search( r"\bgl_Position\s*=", body ) else ".frag"
	( out / ( name + ext ) ).write_text( body )

def piece( p ):
	# An int indexes the raw strings that are not assigned to a name, in source
	# order. A literal starts with #version. Anything else names a constant
	# above -- and a name that has moved is a KeyError here, not a silent skip.
	if isinstance( p, int ):       return unnamed[ p ]
	if p.startswith( "#version" ): return p
	return named[ p ]

for name, body in named.items():
	if body.lstrip().startswith( "#version" ) and "void main" in body:
		emit( name, body )

for name, parts in ASSEMBLED.items():
	emit( name, "".join( piece( p ) for p in parts ) )
SHADERS_PY

	for shader in "$dir"/*.vert "$dir"/*.frag; do
		[ -e "$shader" ] || continue
		n=$(( n + 1 ))
		if ! glslc --target-env=opengl4.5 -fauto-map-locations \
			   "$shader" -o /dev/null 2>"$dir/err"; then
			printf '   %s does not compile\n' "$( basename "$shader" )"
			sed "s|$dir/||; s|^|      |" "$dir/err"
			bad=$(( bad + 1 ))
		fi
	done

	if [ "$n" -eq 0 ]; then
		# No shaders at all is a FAILURE, not a pass. It means the extraction
		# above has lost track of where this repo keeps its GLSL, and a check
		# that silently looks at nothing is worse than no check.
		printf '   no shaders were extracted -- the extraction has gone stale\n'
		rm -rf "$dir"
		return 1
	fi

	if [ "$bad" -eq 0 ]; then
		printf '   %d shaders, all compile\n' "$n"
	fi
	rm -rf "$dir"
	return "$bad"
}

#---------------------------------------------------------------------------
step "GLSL reserved words"
#---------------------------------------------------------------------------
reserved_words || fail "a GLSL reserved word is used as an identifier"

#---------------------------------------------------------------------------
step "Shaders"
#---------------------------------------------------------------------------
shaders_compile || fail "a shader does not compile"

#---------------------------------------------------------------------------
step "Demo shaders"
#---------------------------------------------------------------------------
# demo/plugin.js carries a second copy of every shader for the browser demo.
# Two copies drift invisibly from both sides, so the copy is compared with the
# C++ character for character, and a drift fails here.
if out=$( python3 demo/tools/check_shaders.py 2>&1 ); then
	echo "ok   $( printf '%s\n' "$out" | tail -1 )"
else
	printf '%s\n' "$out" | sed 's/^/   /'
	fail "demo/plugin.js has drifted from source/Shaders.cpp"
fi

#---------------------------------------------------------------------------
step "Submodule"
#---------------------------------------------------------------------------
if [[ ! -f external/ffgl/CMakeLists.txt ]]; then
	fail "FFGL SDK missing -- run: git submodule update --init --recursive"
fi
echo "ok   FFGL SDK present at $(git -C external/ffgl rev-parse --short HEAD)"

#---------------------------------------------------------------------------
step "Build (universal)"
#---------------------------------------------------------------------------
cmake -B "$BUILD" -DCMAKE_BUILD_TYPE=Release >/dev/null
cmake --build "$BUILD" -j"$(sysctl -n hw.ncpu)" >/dev/null
echo "ok   built"

#---------------------------------------------------------------------------
step "Bundle"
#---------------------------------------------------------------------------
bundle="$BUILD/Bassalt.bundle"
binary="$bundle/Contents/MacOS/Bassalt"

[[ -f "$binary" ]] || fail "no binary at $binary"

# Universal. The failure this catches ships a plugin that simply does not
# appear in half the Resolume installs it is given to.
arches="$(lipo -archs "$binary")"
[[ "$arches" == *arm64* ]]  || fail "no arm64 slice (got: $arches)"
[[ "$arches" == *x86_64* ]] || fail "no x86_64 slice (got: $arches)"

# The entry point. A bundle whose registration got dropped by the linker still
# loads and still exports this -- the OBJECT-library note in CMakeLists.txt is
# what actually guards the registration; this catches a build that produced no
# module at all.
# Captured, then matched from a herestring -- never `nm ... | grep -q`.
# Under `set -o pipefail` a `grep -q` that finds its match exits immediately,
# the writer upstream takes SIGPIPE, and the PIPELINE reports failure even
# though the symbol is there. It is output-size dependent, so it fires on the
# bigger binary first and looks intermittent. A herestring is not a pipeline,
# so nothing can SIGPIPE.
symbols=$( nm -gU "$binary" 2>/dev/null || true )
grep -q '_plugMain' <<<"$symbols" || fail "plugMain not exported"

echo "ok   Bassalt: $arches, plugMain exported"

#---------------------------------------------------------------------------
step "Bundle metadata"
#---------------------------------------------------------------------------
plist="$bundle/Contents/Info.plist"
[[ -f "$plist" ]] || fail "no Info.plist in the bundle"

read_plist() { /usr/libexec/PlistBuddy -c "Print :$1" "$plist" 2>/dev/null || true; }

identifier="$( read_plist CFBundleIdentifier )"
executable="$( read_plist CFBundleExecutable )"
package="$( read_plist CFBundlePackageType )"
version="$( read_plist CFBundleVersion )"
declared="$( sed -n 's/^[[:space:]]*VERSION \([0-9.]*\)$/\1/p' CMakeLists.txt | head -1 )"

[[ "$identifier" == "com.stoatworks.ffgl.bassalt" ]] || fail "bundle id is '$identifier'"
[[ "$executable" == "Bassalt" ]] || fail "CFBundleExecutable is '$executable'"
[[ "$package" == "BNDL" ]] || fail "CFBundlePackageType is '$package', not BNDL"
# The version drifts across the manifest, the plist and the About header more
# often than anything else in the fleet, so all three are compared rather than
# any one of them trusted.
[[ "$version" == "$declared" ]] || fail "plist version '$version' != CMakeLists '$declared'"
grep -q "versionFallback = \"v$declared\"" source/StoatworksAbout.h \
	|| fail "StoatworksAbout.h's versionFallback is not v$declared"

echo "ok   $identifier, $package, v$version -- plist, CMakeLists and About agree"

#---------------------------------------------------------------------------
step "Parameter names"
#---------------------------------------------------------------------------
# The FFGL name field is char[ 16 ] and not null-terminated: a longer name is
# cut short by the host without a word, and Resolume finds parameters by name.
# "Liquid Tint_Green" went out as "Liquid Tint_Gree" before this check.
long_names="$( "$BUILD/bstest" --list | awk 'NR > 1 { name = ""; for( i = 2; i < NF - 1; ++i ) name = name ( i > 2 ? " " : "" ) $i; if( length( name ) > 16 ) print "   " name " (" length( name ) ")" }' )"
[[ -z "$long_names" ]] || { printf '%s\n' "$long_names"; fail "a parameter name is longer than 16 characters"; }
dupes="$( "$BUILD/bstest" --list | awk 'NR > 1 { name = ""; for( i = 2; i < NF - 1; ++i ) name = name ( i > 2 ? " " : "" ) $i; print name }' | sort | uniq -d )"
[[ -z "$dupes" ]] || fail "duplicate parameter names: $dupes"
echo "ok   every name 16 characters or fewer, and unique"

#---------------------------------------------------------------------------
step "Code signature"
#---------------------------------------------------------------------------
# Ad hoc, which is what a local build gets. The release workflow signs and
# notarises properly; this only proves the bundle is well enough formed to be
# signed at all, which a malformed one is not.
codesign --force --sign - --timestamp=none "$bundle" >/dev/null 2>&1 \
	|| fail "the bundle could not be ad-hoc signed"
codesign --verify --deep --strict "$bundle" >/dev/null 2>&1 \
	|| fail "the ad-hoc signature does not verify"
echo "ok   ad-hoc signed and verified"

#---------------------------------------------------------------------------
step "Host view"
#---------------------------------------------------------------------------
# What a host actually reads out of the bundle: the id, the name and the type.
# The FFGL name field is char[ 16 ] and is NOT null-terminated, so a long name
# is truncated silently and nothing in this repo would ever notice -- only
# something that reads the bundle the way a host does.
#
# oxbow lives in the fleet, not here, so this is a skip rather than a failure
# when it is not to hand.
OXBOW="${OXBOW:-$OXBOW_REPO/build/oxbow}"
if [[ -x "$OXBOW" ]]; then
	probe="$( "$OXBOW" probe "$bundle" 2>&1 || true )"
	printf '%s\n' "$probe" | sed 's/^/   /'
	grep -q 'BS01' <<<"$probe" || fail "oxbow did not read the id BS01"
	grep -q 'SW Bassalt' <<<"$probe" || fail "oxbow did not read the name 'SW Bassalt'"
	grep -qi 'effect' <<<"$probe" || fail "oxbow did not read the type as an effect"
	echo "ok   a host reads BS01 / SW Bassalt / effect"
else
	echo "   skipped: no oxbow at $OXBOW (set OXBOW=...)"
fi

#---------------------------------------------------------------------------
step "Checks"
#---------------------------------------------------------------------------
# Every claim the README makes, in the order the README makes them.
for check in still volume persist crossover darcy multigrid diffusion rt heat bulb glass aspect lens state \
             repeat clock alpha diag; do
	"$BUILD/bstest" --$check || fail "bstest --$check"
done

#---------------------------------------------------------------------------
step "Repeat draws"
#---------------------------------------------------------------------------
# Resolume draws each instant two or more times (the preview, the output,
# thumbnails) with SetTime repeating the same time. Four seconds of the lamp
# with a beat, Kick and Bass, every frame drawn once and then three times:
# the films must match byte for byte. v0.1.1 took another lens V-cycle and
# another audio update on every repeat, and 4.2 million of the 55 million
# bytes differed.
repeat_dir="$( mktemp -d )"
"$BUILD/bstest" --film 240 --size 320x180 --beat --set "Kick=0.5" --set "Bass=0.5" >"$repeat_dir/once.raw" \
	|| fail "the film drawn once"
"$BUILD/bstest" --film 240 --size 320x180 --beat --set "Kick=0.5" --set "Bass=0.5" --repeat 3 >"$repeat_dir/thrice.raw" \
	|| fail "the film drawn three times a frame"
if cmp -s "$repeat_dir/once.raw" "$repeat_dir/thrice.raw"; then
	echo "ok   240 frames drawn once and three times a frame: byte-identical ($(wc -c <"$repeat_dir/once.raw" | tr -d ' ') bytes)"
	rm -rf "$repeat_dir"
else
	# cmp exits 1 on a difference, which pipefail would turn into an exit here.
	differ="$( { cmp -l "$repeat_dir/once.raw" "$repeat_dir/thrice.raw" || true; } | wc -l | tr -d ' ' )"
	rm -rf "$repeat_dir"
	fail "drawn three times a frame, $differ bytes of the film differ from drawing it once"
fi

#---------------------------------------------------------------------------
step "Negative controls"
#---------------------------------------------------------------------------
# The checks above, run against a model that is deliberately wrong, and
# required to fail. A check that cannot fail is not a check.
"$BUILD/bstest" --negative || fail "a negative control passed"

#---------------------------------------------------------------------------
step "Mutation"
#---------------------------------------------------------------------------
# One character of the shipped GLSL changed: the harness must notice, which is
# the proof that it drives the shipped shaders and not a copy of them.
"$BUILD/bstest" --mutate || fail "the mutated shader went unnoticed"

#---------------------------------------------------------------------------
step "Dead controls"
#---------------------------------------------------------------------------
# The only thing that catches a uniform whose name does not match the C++.
python3 tools/sweep.py --build "$(basename "$BUILD")"

#---------------------------------------------------------------------------
step "Cost"
#---------------------------------------------------------------------------
"$BUILD/bstest" --bench

#---------------------------------------------------------------------------
step "Arena presets"
#---------------------------------------------------------------------------
# Resolume's own preset menu. The XML CMake compiles in is built from
# presets/arena.json by the fleet kit in stoatworks-backend/resolume-presets.
# The kit lives outside this repo, so a machine without the backend checkout
# skips the check.
KIT="${ARENA_PRESETS_KIT:-$HOME/Projects/infrastructure/stoatworks-backend/resolume-presets/arena_presets.py}"
if [[ ! -f "$KIT" ]]; then
	printf '   skipped: no kit at %s -- presets/arena/**.xml is UNCHECKED\n' "$KIT"
elif python3 "$KIT" build . --check >/dev/null 2>&1; then
	echo "   presets/arena/**.xml agrees with presets/arena.json"
else
	fail "presets/arena/**.xml is stale: run $KIT build ."
fi

printf '\n\033[32mall green\033[0m\n'
