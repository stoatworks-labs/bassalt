# bassalt

A lava lamp for Resolume Arena/Avenue, as an FFGL effect: a heat engine (bulb,
wax, salted water) with Cahn-Hilliard wax, advected heat and Hele-Shaw flow,
and the clip pushed through it. C++/GLSL, CMake MODULE -> universal `.bundle`
(macOS) + Windows `.dll`. MIT. ID `BS01`, display name `SW Bassalt`.

Read `AGENTS.md` before touching the circulation, the multigrid, the update or
anything marked `precise`.

## Commands (CMake)
- Configure: `cmake -B build -DCMAKE_BUILD_TYPE=Release`
- Fast dev build: add `-DCMAKE_OSX_ARCHITECTURES=arm64`
- Build: `cmake --build build`
- Install to Resolume: `cmake --install build` (NOT from a shared checkout)
- Render offline: `./build/bstest --out /tmp/frame.png --frames 600 --set "Speed=0.6"`
- Press buttons: `--warm N`, `--reset N`, `--pour N` press on frame N
- The card on its own: `./build/bstest --card /tmp/card.png`
- List parameters: `./build/bstest --list`
- Set anything by name: `./build/bstest --set "Clip=1" --set "Glass=1"`
- Watch the state: `./build/bstest --probe 60 --frames 600` (prints the water's
  median phi -- the haze -- and the wax's area too)
- The wax one rising blob leaves behind per cm: `./build/bstest --shed`
- Film: `./build/bstest --film 600 --size 960x540 --script docs/demo.cues | ffmpeg -f rawvideo -pix_fmt rgba -s 960x540 -r 60 -i - out.mp4`
- Film a clip through it: `ffmpeg -i in.mov -f rawvideo -pix_fmt rgba - | ./build/bstest --pipe --size WxH [--script cues] | ffmpeg ...`
- Dump what a check sets up: `--dump DIR` with a check (development aid)

## Verify
- Everything: `tools/verify.sh` (~7 min on an idle machine, two of them
  `--persist`; 33 min under a load of 47, so time it again on a quiet one: fresh
  universal build, every check, the negative controls, the mutation, the
  sweep, the repeat film, lipo, plist, names, ad-hoc signature, `oxbow probe`,
  the bench, the Arena presets). Do not edit it while it runs. The Host view
  step skips in a worktree (it looks for `../oxbow`).
- **Rest**: `--still` (a level slab's psi exactly 0; a neutral blob's currents
  bounded and falling). **Conservation**: `--volume` (wax to six random walks
  of rounding; the local maximum principle for heat, every cell every step).
- **The wax lasts**: `--persist` (two hours of lamp at 30x, 16:9 and 9:16: an
  interface, clear water and at least half the wax's area, every 5 minutes).
  v0.1.0's wax dissolved into the water in about an hour; AGENTS.md, "The wax
  dissolved".
- **The laws**: `--crossover` (T* and its salt slope), `--darcy` (the
  depolarisation speed, and the GPU solve against an exact CPU solve of its own
  system), `--rt` (Rayleigh-Taylor growth and cutoff), `--diffusion`, `--heat`
  (the lumped law and the joule budget), `--bulb` (63% at tau; primed onset).
- **The solve**: `--multigrid`. **The optics**: `--glass` (three rasters, one
  portrait), `--lens` (a round blob is a sphere's lens). **The host**: `--state`
  (program, draw and read framebuffers, units 0-7, active unit, pack/unpack
  alignment), `--repeat` (three draws an instant are one draw's lamp: values,
  kicks, onsets, every repeat caught), `--clock` (a milliseconds host drawing
  each frame three times settles by frame 4; real time, so under load it only
  bounds the switch frame), `--alpha` (output alpha is
  `clip.a + (1 - clip.a) * Mix`), `--diag` (the log folder under an apostrophe).
- `--repeat N` draws every frame N times at the same host time in any mode; a
  bare `--repeat` runs the check. verify's "Repeat draws" step films 240 frames
  with a beat, Kick and Bass once and three times and compares the bytes.
- **Any aspect**: `--aspect` (Warm at five aspects is the 16:9 lamp's
  temperature; a 9:16 lamp warms on the 16:9 curve). The watts and Refraction
  are a 16:9 lamp's; other frames get `physics::AspectShare` of them, exactly
  1 at 16:9 -- keep it that way, or 16:9 output stops being bit-identical.
- **The checks can fail**: `--negative` (20 wrong models; repeat, clock and
  alpha new in 0.1.2), `--mutate` (one character of the shipped GLSL).
- Resolume's preset menu: verify's "Arena presets" step runs the kit's
  `build . --check` (see *Arena presets*).
- No dead controls: `python3 tools/sweep.py` (30 live; five need the context
  table: audio, a raised bass, a pour).
- Render cost: `./build/bstest --bench`.

## Notes
- **psi, not pressure**: the velocity is divergence-free by construction, the
  pressure's circulation is identically zero, and the walls are Dirichlet.
- **`precise` is load-bearing.** This GPU compiler reassociates float
  arithmetic; the circulation and every flux are `precise`, or a level slab
  moves and wax is not conserved to the bit.
- **Operator-dependent prolongation**, not bilinear: bilinear diverged on the
  cold slab's 10^5 jump.
- **The coarsest grid is at most 8 x 8 nodes**, solved whole in every fragment.
  Bigger costs a millisecond a call (private memory).
- **The step**: heat limit, capillary limit (kCapillary = 5, measured), Courant
  1/4 on last frame's fastest face x 1.5 (read back a frame late, no stall);
  if the flow outruns it, ALL of psi is scaled -- never one face.
- **Cahn-Hilliard is subcycled** in its own pass; its mobility is a numerical
  device sized so a resting blob's currents die.
- Van Leer on phi and T. Superbee made spurious currents permanent.
- **The interface's sharpening** (update pass, phi only): a conservative flux
  that vanishes on Cahn-Hilliard's profile, at kSharpening (0.5) x the fastest
  face, so nothing at rest. Without it the advection's numerical diffusion
  dissolved the wax in an hour. Reach (2) is how flat a profile may be and still
  be pulled back; bigger gathers the leftover haze into specks.
- All host parameters are 0..1 and mapped in `Controls.cpp`; option parameters
  hold the element value; events act on the rising edge.
- Names at most 16 characters (the FFGL field is not null-terminated);
  `verify.sh` checks.
- GLSL reserved words must not be identifiers; `verify.sh` greps for them.
- Override `SetTextParameter` to return `FF_SUCCESS` for the About block.
- `bassalt_core` is an OBJECT library: the plugin registers itself from a
  file-scope constructor nothing references.
- The macOS build must be universal. Check with `lipo`, never the build log.
- **Anything per draw must key on host time.** Resolume draws each instant 2+
  times. The wax steps by elapsed host time x Speed, so it was already still on
  a repeat; the clock vote, the time step and the audio update now skip a draw
  within `kRepeatSeconds` (0.5 ms) of the last, and the lens solve re-runs only
  when the lamp or its grid changed. More than `kMaxRepeats` (8) in a row is a
  stopped clock. `--repeat N` reproduces it.
- **The audio follower: no time, no change** (dt == 0 moves nothing).
- **GL state is saved and put back** (`GLState.h`), not unbound at the end of
  the frame.
- **The output's alpha is `clip.a + (1 - clip.a) * Mix`**, 1 only at Mix 1;
  shaders and `demo/plugin.js` stay identical.
- **The log folder is made with mkdir(2)**, a level at a time, never a shell.
- **macOS make keeps one-second timestamps**: delete the `.o` files to force a
  rebuild after a quick edit; don't touch them.
- Fleet repo: `stoatworks-labs/bassalt`, `~/Projects/resolume/bassalt`,
  released v0.1.0 2026-09-23 and v0.1.1 2026-10-06, registered in projects.json,
  sync-about TARGETS and names.json. Version lives in CMakeLists `project(VERSION)` and
  `StoatworksAbout.h` (generated; `sync-about.py --only bassalt --apply`).

## Arena presets
- Resolume's own preset menu gets six lamps (`presets/arena.json`, `SW Bassalt`,
  folder `Video Effects/SW Bassalt/`): Classic, Dyed, Bass Lamp, Rush, Big Blobs,
  Clip Melt. Bassalt has no Preset control and no table, so **`presets/arena.json`
  is edited by hand**. `keep` (Detail, Pour Threshold, Wax Amount, Audio, Mix,
  View, Opacity) is never written; buttons are never in a preset. Every preset
  also sets the standard lamp (Lamp Height 0.477, Gap 0.463, Ambient 0.4, Coil
  0.5, Melting Point 0.43). Bass Lamp needs the operator to pick an Audio source.
- Then `python3 ~/Projects/infrastructure/stoatworks-backend/resolume-presets/arena_presets.py build .`
  writes `presets/arena/**.xml`, compiled in and written on first load in Arena
  or Avenue. Commit the XML with the JSON; verify's "Arena presets" step fails if
  it's stale, and says "skipped … UNCHECKED" without the kit.
- Against a running Arena: `arena_presets.py check .` (`--port 18080` for win-lab).
  Arena reads its presets folder once, at startup.
- A shipped preset's name is permanent: dropped or renamed later, it stays on disk.

## Not done yet
- On macOS, Resolume has only checked the preset menu: in Arena 7.29 all six
  presets are listed and recall exactly (`arena_presets.py check`), drawn as
  stills, never watched moving. No OFX port, Preset control or rocket mask. The
  Windows DLL is built by CI; v0.1.2 on Windows: this release's build passed the same gate (Arena 7.27.1, software rendering): all 39 controls as declared, 25 shown moving the picture, the five audio controls skipped, Pour Threshold and Wax Amount left to their own checks (they act only on Pour and Reset), and all 6 presets listed and recalled exactly.
- `ATTRIBUTIONS.md` is still a hand copy: bassalt is in names.json but not in
  sync-attributions' component lists.

## Browser demo
- `demo/` is the page at bassalt-demo.stoatworks-labs.com: the fourteen shaders
  copied UNEDITED into `demo/plugin.js`, the orchestration of `Bassalt.cpp`,
  `Physics.cpp` and `Controls.cpp` ported to JS by hand. Change a shader, copy it
  across (`demo/tools/check_shaders.py`, in verify.sh, fails on any drift; the
  one escape is \` for the backticks in an update-pass comment). Change a
  constant, a conversion or the pass order, change `plugin.js` too -- nothing
  checks that but a reader.
- Local: `python3 -m http.server 8793` in `demo/`. Deploy: a push to `main` runs
  `.github/workflows/deploy.yml`; by hand, `cf-run npx wrangler deploy` from the
  repo root. Verify by content (the `<title>`), not status.
- `demo/vendor/` is the shared kit (stoatworks-backend/resolume-demo); never edit.
- AGENTS.md "Browser demo" has the decisions and the gaps.

## Diagnostics

`source/Diag.{h,cpp}` is a log file only, with no crash handler (this runs
inside Resolume): which shader failed to compile, the GL vendor/renderer, the
host clock's unit once voted on.

    ~/Library/Logs/bassalt/bassalt.YYYY-MM-DD.log
