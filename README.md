# bassalt

> **AI-assisted project.** This codebase was created with [Claude](https://claude.com/claude-code)
> (Anthropic), directed and reviewed by a human author. As of v0.1.2 it's had its **preset
> menu checked in Arena 7.29 on macOS**, which sets values and reads them back rather than
> looking at the lamp; nothing has watched it run in Resolume. v0.1.2 on Windows:
> this release's build passed the same gate (Arena 7.27.1, software rendering): all 39 controls as declared, 25 shown moving the picture, the five audio controls skipped, Pour Threshold and Wax Amount left to their own checks (they act only on Pour and Reset), and all 6 presets listed and recalled exactly. Everything else is measured by an offline harness
> that drives the real plugin class in a headless GL context: the GPU's flow
> solve against an exact CPU solve, the flow against the Hele-Shaw speed of a
> blob extrapolated over three resolutions (0.1-0.5% out), a level lamp at rest
> staying at rest, the temperature a blob stops at, and the wax being conserved.
> Every check is also re-run against a model that's wrong on purpose and has to fail,
> the shipped shaders get a one-character mutation that has to be noticed, and a
> control sweep fails if any parameter turns out to do nothing (see [Status](#status)).

A lava lamp for Resolume Arena/Avenue, as an FFGL effect. Put a clip through
it and it becomes the world behind the lamp, bent by the wax, or the wax
itself, carried up and down.

The name is the lamp's two real controls. **Bass** drives the bulb. **Salt** is
what a lamp maker dissolves in the water to set its density against the wax.

The [project page](https://stoatworks-labs.com/software/bassalt/) has the downloads and the video.

![A lava lamp seen through a glass cylinder: red wax lenses over a striped card, each showing a small inverted image of the ring behind](docs/hero-behind.png)

<sub>Clip = Behind, Glass = Cylinder, eight minutes of lamp. The cylinder
magnifies the world across its middle and squeezes it at the sides, and each
blob is a lens with a small upside-down ring in it. The picture is the harness's
own card. Rendered by the plugin's offline harness (`bstest`) rather than
captured from Resolume.</sub>

<!-- downloads:start -->

## Download

**[v0.1.2](https://github.com/stoatworks-labs/bassalt/releases/tag/v0.1.2)** — prebuilt for macOS and Windows. Pick your platform:

<details>
<summary><b>macOS</b> — Universal (Apple Silicon + Intel)</summary>

| Build | Download | Size |
| --- | --- | --- |
| Universal (Apple Silicon + Intel) · .dmg disk image | [`bassalt-0.1.2-macos-universal.dmg`](https://github.com/stoatworks-labs/bassalt/releases/download/v0.1.2/bassalt-0.1.2-macos-universal.dmg) | 312 KB |
| Universal (Apple Silicon + Intel) · .zip archive | [`bassalt-macos-universal.zip`](https://github.com/stoatworks-labs/bassalt/releases/latest/download/bassalt-macos-universal.zip) | 259 KB |

</details>

<details>
<summary><b>Windows</b> — x64</summary>

| Build | Download | Size |
| --- | --- | --- |
| x64 · .exe installer | [`bassalt-0.1.2-windows-x86_64-setup.exe`](https://github.com/stoatworks-labs/bassalt/releases/download/v0.1.2/bassalt-0.1.2-windows-x86_64-setup.exe) | 283 KB |
| x64 · .zip archive | [`bassalt-windows-x86_64.zip`](https://github.com/stoatworks-labs/bassalt/releases/latest/download/bassalt-windows-x86_64.zip) | 157 KB |

</details>

All builds, checksums and release notes: [github.com/stoatworks-labs/bassalt/releases](https://github.com/stoatworks-labs/bassalt/releases).

macOS builds are signed and notarised and open normally. The Windows builds are unsigned, so SmartScreen warns once.

<!-- downloads:end -->

## The one idea

**The frame is a lava lamp, and the lamp is a heat engine.** A bulb in the base
heats wax that's a little denser than the water above it when cold. Wax
expands with heat about three times faster than water, so above a crossover
temperature T* it's the lighter of the two, and it rises; at the cap it cools,
gets denser again, and sinks.

Nothing is animated. The wax, the heat and the flow are four fields on a grid
sized in metres, with their constants in the open:

- the wax is a **Cahn-Hilliard** phase field, whose interface carries surface
  tension;
- the heat is **advected and conducted**, fed by the bulb through the base and
  lost through the glass and harder through the metal cap;
- the flow is **Darcy's law in a Hele-Shaw cell**, the thin flat lamp the frame
  literally is, driven by the density and the surface tension and solved every
  step by multigrid.

What falls out of that, rather than being arranged:

- **Pillars that neck and pinch off.** A hot layer of wax under cold water is
  Rayleigh-Taylor unstable. In a Hele-Shaw cell, waves longer than
  2 pi sqrt( sigma / drho g ) grow and shorter ones die, so the wax leaves the
  base as fingers of one size.
- **The warm-up.** A cold lamp is a slab of solid wax; it has to melt from the
  coil up, and at 1x that takes an hour, as a real one does. Speed runs to
  300x, and Warm jumps straight to the hot lamp, for when doors are in five
  minutes.
- **The stalls.** Too much bulb and every drop of wax is above T*, so it all
  pools at the cap. Too little and it never leaves the base. Salt moves T*
  11.3 K per per cent.
- **The lenses.** Wax (n = 1.44) in water (1.34) is a lens. A round blob bends
  the world behind it into a small upside-down picture, tinted by the wax.

![The same lamp with Clip = Dyed: blobs painted with the card's stripes and dots, stretched and pinched by the flow](docs/hero-dyed.png)

<sub>Clip = Dyed: the clip is the wax, carried by the flow, so the picture is
stretched, pinched and carried up and down. Rendered by `bstest`.</sub>

A ten-second reel, `docs/demo.mp4`: the warm lamp, then Pour, and the card's
bright ring turns into wax, rises, necks and breaks up.

### The one invented step

The lamp is a 2-D slice, so its blobs have no thickness to be a lens with.
Each blob gets inflated into one: its thickness is 4 sqrt( h ), with
-lap h = 1 inside the wax and h = 0 at its edge, which makes a round blob
exactly a sphere's chord, 2 sqrt( R^2 - r^2 ). `bstest --lens` checks that.
Everything else is the physics.

[![Bassalt — a lava lamp as an effect, for Resolume](docs/video-thumb.png)](https://www.youtube.com/watch?v=TUJutkxg1KY)

*[Watch it](https://www.youtube.com/watch?v=TUJutkxg1KY) (51 seconds): a hot
layer of wax leaving the base as pillars that neck and pinch off, every blob a
lens over the world behind it, Dyed turning the clip into the wax, Pour turning
a bright ball into wax that rises and breaks up, Salt floating all of it to the
cap, and the velocity field underneath. It's all the plugin's own output. An
FFGL plugin doesn't have a window to film, so the footage comes from this repo's
offline harness (`bstest --pipe`, driven by a cue sheet) rather than a screen,
and the clips are Resolume's bundled demo media. The whole take is one run of
one lamp, never reset.*

## Controls

- **Lamp:** Lamp Height (the frame's height, 0.1 to 1 m) and Gap (the lamp's
  depth, 1 to 20 mm: the flow goes as its square). Detail (64 to 256 cells up
  the lamp). Speed (1x to 300x). Ambient (10 to 40 C). **Warm** jumps to the hot
  lamp; **Reset** is the cold slab.
- **Bulb:** Bulb (0 to 60 W), Bulb Lag (its thermal time constant, 0.5 to 120 s
  of lamp), Coil (the conductivity the coil adds at the base).
- **Fluids:** Salt (0 to 4%), Wax Amount (5 to 40% of the lamp, read on Reset),
  Surface Tension (0 to 10 mN/m), Wax Viscosity (the melt's, 1 mPa s to 1 Pa s),
  Melting Point (35 to 70 C; below it wax stiffens e-fold every 2.5 K).
- **Audio:** Audio (Resolume's FFT buffer). Bass adds up to 60 W to the bulb at
  full level, through the bulb's own lag, so a heavy bass section warms the
  lamp and a breakdown lets it settle. Bass Band is how many of the lowest bins
  count as bass. Kick puts up to 300 J into the base on each onset.
- **Clip:** Clip (*Behind* or *Dyed*). **Pour** turns the clip's bright parts,
  above Pour Threshold, into wax. Clip Heat lets the clip's brightness heat the
  lamp (up to 60 W at all white): bright regions melt.
- **Look:** Wax Colour (what 3 cm of wax lets through), Liquid Tint (what the
  lamp's middle lets through), Glow (the bulb's light, the wax scattering it,
  and the glass's highlight), Glass (*Flat* panel or *Cylinder*), Refraction
  (how far behind the lamp the world is, 0 to 1 m).
- **Output:** View shows *Lamp*, the effect. *Temperature*, *Wax*, *Velocity*
  and *Density* show one field of the model on its own. Mix.

**Any aspect.** The lamp fills the frame, and its heat and defaults are a 16:9
lamp's. A portrait, square or wider frame is a slice of that same lamp, as
wide as the frame: the bulb, Bass, Kick and Clip Heat are scaled by its width
(aspect / 16:9), and the world behind is moved in by the same factor. So a
9:16 canvas runs the 16:9 lamp's 54 C, convecting the full height of the
frame. v0.1.0 put the whole bulb into the narrower lamp instead, which went
about as well as you'd expect: at 9:16 it boiled at 124 C, every drop of wax
floated to the cap, and a Cylinder sent 42% of its columns past the clip's edge
as horizontal streaks. Lamp Height still trades against Bulb at any aspect: on
the default 30 W a 0.16 m lamp (Lamp Height 0.2) boils and a 1 m one (1.0)
never melts.

**The wax lasts.** In v0.1.0 the wax slowly dissolved into the water: over
the first hour of lamp the water clouded to about 10% wax, and at 16:9 by
about 70 lamp-minutes (45 at 9:16) there were no blobs left at all, just an
evenly cloudy lamp that never separated again. An hour of lamp is two minutes
of wall time at 30x and twenty at the default 3x. The cause was numerical: moving the wax a
cell at a time smeared its edge into the water, a little each step, faster than
the model of the interface could take it back. v0.1.1 pushes the smeared edge
back onto the interface as the wax moves, and does nothing to a lamp at rest.
Two hours of lamp at 30x now keep 94% of the wax's area as blobs (89% at 9:16),
with the water under 1% wax, and six hours look the same. The difference shows
from the first moving frame, at every aspect, 16:9 included.

## Presets in Resolume's preset menu

Bassalt has no Preset control, but from v0.1.2 **Resolume's own preset menu** (the dropdown
at the top of the effect's panel) has six lamps in it:

- **Classic**: orange wax in purple liquid, in a Cylinder.
- **Dyed**: the clip becomes the wax, behind Flat glass.
- **Bass Lamp**: the bass drives the bulb, which idles at 15 W. Pick an Audio source for it,
  which a preset can't do for you: without one the lamp idles, slow but alive (about 38 C);
  with a beat it sends up a rising column.
- **Rush**: amber wax in red liquid, fast (30x).
- **Big Blobs**: larger green blobs in a pale-blue Cylinder.
- **Clip Melt**: the clip's bright parts heat the wax, so it rises over them.

Every one also puts the lamp back to the standard one: 0.30 m tall, a 4 mm gap, 22 C ambient,
the coil at half and wax melting at 50 C. A preset that changes the Bulb or the Salt takes a
while of lamp time to settle into its new look; press **Warm** to jump straight there.

There's nothing to install: the first time Arena or Avenue loads Bassalt, it writes them into
`Documents/Resolume Arena/Presets/Video Effects/SW Bassalt/` (Avenue's own folder in Avenue)
before Resolume reads that folder. Loaded anywhere but Resolume, it writes nothing. They leave
Detail, Wax Amount, Pour Threshold, Audio, Mix, View and Arena's own Opacity alone, and press
none of the buttons (Warm, Reset, Pour). Bassalt only replaces a preset it wrote and you haven't
changed: edit one and yours stays, delete one and it stays gone. Delete the folder to get all six
back, or set `STOATWORKS_ARENA_PRESETS=off` to stop it writing anything.

## Status

**v0.1.2, and still early days.** v0.1.1 (2026-10-06) carried two fixes to
v0.1.0 (2026-09-23): frames that aren't 16:9 (*Any aspect*, above), and wax
that dissolved into the water after about an hour of lamp (*The wax lasts*,
above). v0.1.2 adds the [preset menu](#presets-in-resolumes-preset-menu) and fixes
what Resolume's way of drawing did to it:

- **The preview and the output show the same lamp.** Resolume draws each instant more than
  once (the output, the preview, the thumbnails). The wax already stepped by host time, so it
  stood still on a repeat, but the lens solve, the audio follower and the clock vote ran once
  per draw. Now a draw at the same host time, to within half a millisecond, skips the clock
  vote, the time step and the audio, and re-solves the lens only if the lamp changed. More
  than eight in a row is taken as a stopped clock.
- **Kick and Bass follow the music.** Counted once per draw, Kick fired about three times too
  often, always at full strength, and a bass-driven bulb never cooled in a breakdown.
- **The clock locks within a few frames** of a lamp being added, not about half a second.
- **Mix works with keyed clips.** The output's alpha was always 1, so at Mix 0 a clip with
  transparency turned solid. It's now the clip's alpha, going to opaque only as Mix goes to 1.
- **Resolume's textures and shader are handed back** after each frame, rather than everything
  being unbound, and the log folder is made without a shell, so an apostrophe in the path no
  longer stops it.

On macOS, **Resolume has only checked the preset menu**. In Arena 7.29 all six presets are
listed, and adding the effect with each one gives exactly the values `presets/arena.json` asks
for (`arena_presets.py check`, through Arena's REST API). That check sets values and reads them
back; the presets were drawn there as stills, not watched moving, and the fixes above are
checked in the harness, not in Resolume. v0.1.2 on Windows: this release's build passed the same gate (Arena 7.27.1, software rendering): all 39 controls as declared, 25 shown moving the picture, the five audio controls skipped, Pour Threshold and Wax Amount left to their own checks (they act only on Pour and Reset), and all 6 presets listed and recalled exactly. Everything else
comes from the offline harness, which drives the real plugin class headlessly.
`oxbow probe` on the *downloaded, notarised* release bundle reads it the way a
host does and finds `SW Bassalt` / `BS01` / effect, 38 parameters (the lamp's
34, then the About block's text and three buttons); nothing else has run it.
It's only been measured on macOS (Apple Silicon). The Windows x64 DLL is built
by MSVC in CI (it compiled first time, which I've decided not to question); for
v0.1.2 on Windows, see above. There's no OpenFX port and no Preset control (the
six presets are in Resolume's own menu), and the browser demo (below) is the
plugin's shaders rather than the plugin.
The macOS downloads are signed and notarised (`spctl`: Notarized Developer
ID); the Windows ones are unsigned.

What's measured, on this Mac:

| | |
| --- | --- |
| a lamp at rest | a cold level slab: the flow is **exactly 0** for 3 lamp-minutes, every row identical to the bit |
| spurious currents | a round blob of neutral density: **1.5e-5 m/s** at most (the capillary scale is 8.3e-4), falling **105x** over 20 minutes |
| wax conserved | 6.8 lamp-minutes of convection: drift **5e-7** of the wax (bound 1.1e-5) |
| no new extrema | every cell, every step, inside its stencil's old range: **0** of 287,000 |
| the wax lasts | two hours of lamp at 30x: blobs throughout, **94%** of the wax's area kept (**89%** at 9:16), the water's median under **0.006** wax (0.011); v0.1.0's lost half its blobs by 15 minutes and all of them by ~70 |
| the crossover | a blob stops at T* to **4e-6 K** at three salts; T* moves **-11.293 K** per 1% salt, as the laws say |
| the flow solve | GPU against an exact CPU solve of the same system: **1e-9** relative, inside the residual's own bound |
| the Hele-Shaw speed | a blob at four viscosity ratios, extrapolated to a sharp interface: **0.08-0.45%** from U = K_in K_out drho g / ( K_in + K_out ) |
| multigrid | **0.13** a cycle (textbook two-grid 0.074), **0.13** across a 10^5 jump, **0.20** in a running lamp; one cycle a step leaves **8e-4** of the flow |
| diffusion | a hot spot's variance against the scheme's own law: **1e-8 m^2** in 2.3e-4 |
| Rayleigh-Taylor | four modes grow or decay as they should, the rates within **1.4-5.7%** of the law once the diffuse interface's own response is divided out; cutoff **1.4%** from sqrt( drho g / sigma ) |
| heat | the lamp's mean follows the lumped law to **0.6** of Euler's bound; every step's joules add up, to **4e-3** of its 2-ulp bound |
| the bulb | **63.2121%** at its time constant; a primed onset detector fires on frame 1 |
| the glass | Flat is the identity to **3e-8**; Cylinder is Snell's law to **1e-5** at two 16:9 rasters and **4e-5** at 9:16 |
| any aspect | Warm puts a 9:16, 4:5, 1:1 or 21:9 lamp at the 16:9 lamp's temperature to **0.04 ulp**; from cold, a 9:16 lamp warms on the 16:9 curve to **3e-4** of the rounding bound |
| the lens | a round blob is a sphere's chord to **2.6-3.7%** at the centre (the interface's width) |
| GL state | everything a host could care about, pack buffer included, as it went in; from v0.1.2 the program, the draw and read framebuffers apart, textures on units 0-7, the active unit and the pack and unpack alignment too (v0.1.1's code: 28 wrong) |
| repeats | every frame drawn three times, as Resolume does: **0** of 230,400 output values differ from one draw, the same 10 kicks and 18 onsets, all 480 repeats caught (v0.1.1's code: 105,031 values differ, 28 kicks against 10); a 4.2 M-byte difference in verify's repeat film is gone |
| clock | a milliseconds host with every frame drawn three times: the unit settles at frame **4** (v0.1.1's code: 31 or 38 of 40) and no repeat steps the lamp |
| alpha | a keyed clip's alpha at Mix 0 and 0.37 is what `clip.a + (1 - clip.a) * Mix` says, exactly (v0.1.1's code: off by 1.0 and 0.63) |
| diag | the log folder is made, a level at a time, under a path with an apostrophe in it |
| presets | the preset kit's `build . --check` holds the compiled-in XML to `presets/arena.json` |
| negative controls | **20** deliberately wrong models, **all 20** detected (repeat, clock and alpha new); one character of shipped GLSL changed, **caught** |
| dead controls | **30** parameters, all live: every one but the Audio buffer, the buttons and the About text |

Render cost (`bstest --bench`, the warm lamp at the default 3x, best of five
batches, on a machine shared with other jobs): **1.8-2.7 ms/frame at 720p,
2.0-2.7 at 1080p, 2.2-3.0 at 4K**. Detail sets the grid rather than the raster,
so 4K costs little more than 720p; Detail 64 is 1.0-1.5 ms. The cost is in the
steps: at 30x it's 8-11 ms, and Detail 256 is 10-14 ms at 3x. The fix for the
dissolving wax costs nothing measurable at 3x (1.75 ms at 720p before and
after, back to back on an idle machine) and about 2% at 30x.

What **isn't** verified yet:

- **A flat lamp, not a round one.** The flow is Darcy's law in a thin gap. A
  real round lamp's flow is neither that nor creeping flow, and nothing here is
  compared with one.
- **Short waves are slow.** The wax's interface is four cells wide, and at the
  default Detail it passes only 56-85% of a sharp interface's growth for
  wavelengths of 4 to 18 cm. `--rt` measures how much.
- **Surface tension stops at 10 mN/m.** A lamp's wax, with its surfactants, is
  a few; clean paraffin on clean water is 50, and at that the explicit flow step
  would need a hundred substeps a frame.
- **Speed 300x is really about 70x** (67x since the fix) once the lamp
  convects: the step is limited by the capillary time and there are at most 32
  a frame.
- **No latent heat.** The wax stiffens below its melting point; it doesn't sit
  at it.
- **The lens rims streak** a little, where a lens's slope is steepest, and the
  Cylinder's outermost few per cent band where the rays graze.
- **The wax's edge is held by a numerical device.** The fix for the dissolving
  wax is a correction to the transport, tuned on this lamp, and it isn't physics.
  It leaves faint specks of wax in the water that only View = Wax shows.
- **Resolume's FFT bins** are assumed, as everywhere in the fleet; Bass and Kick
  haven't met real music.

## Browser demo

**[bassalt-demo.stoatworks-labs.com](https://bassalt-demo.stoatworks-labs.com/)**
runs all fourteen of the plugin's passes in WebGL2, on generated clips, with
its own controls. It's **not the plugin**, and it says so: the shaders are
this repository's text, unedited (`demo/tools/check_shaders.py`, run by
`tools/verify.sh`, fails on a drift), but the orchestration around them (the
pass order, the multigrid's V-cycle, the substep limits, the events, the
controls' conversions) is a hand port to JavaScript that only a reader checks.
Three differences matter. **There's no audio**, so the Audio group is absent
and the bulb runs on the Bulb control alone (which is what the plugin does on
silence too). **`precise` is dropped** (GLSL ES 3.00 has none), so a browser may
reassociate the sums that keep a level lamp still and the wax conserved to the
bit. And the fastest-face read-back can't wait on its fence, so the step
sequence depends on the GPU's timing. The page lists every difference.

A push to `main` redeploys it (`.github/workflows/deploy.yml`); by hand, deploy
from the repo root with `cf-run npx wrangler deploy` (`wrangler.toml`, a
static-assets Worker; no build step). `demo/vendor/` is the shared kit from
`stoatworks-backend/resolume-demo`, copied in and never edited here.

## Build

It's C++17 + GLSL 4.10, CMake and FFGL 2.1 (the SDK is vendored as a submodule). macOS
builds are universal (arm64 + x86_64); Windows needs GLEW via vcpkg.

    git clone --recursive https://github.com/stoatworks-labs/bassalt
    cmake -B build -DCMAKE_BUILD_TYPE=Release
    cmake --build build
    cmake --install build          # into Resolume's Extra Effects

## Building and testing

The offline harness renders the real plugin class headlessly:

    ./build/bstest --out /tmp/frame.png --frames 600     a frame of the warm lamp
    ./build/bstest --still                a lamp at rest stays at rest
    ./build/bstest --volume               wax conserved, no new extrema in the heat
    ./build/bstest --crossover            a blob rises iff it is hotter than T*
    ./build/bstest --darcy                the Hele-Shaw speed, and the GPU's solve
    ./build/bstest --multigrid            the solver's rate, and what a step needs
    ./build/bstest --diffusion            sigma^2 = sigma0^2 + 2 kappa t
    ./build/bstest --rt                   Rayleigh-Taylor growth and its cutoff
    ./build/bstest --heat                 the lumped law and every joule
    ./build/bstest --bulb                 the bulb's lag and the first onset
    ./build/bstest --glass                Snell's law, at three rasters, one portrait
    ./build/bstest --aspect               any aspect runs the 16:9 lamp
    ./build/bstest --lens                 a round blob is a sphere's lens
    ./build/bstest --state                the host's GL state comes back as it went in
    ./build/bstest --repeat               three draws an instant give one draw's lamp
    ./build/bstest --clock                the unit settles from a Resolume-like host
    ./build/bstest --alpha --diag         Mix with a keyed clip; the log folder
    ./build/bstest --repeat 3 ...         any render or film, every instant drawn 3 times
    ./build/bstest --negative             every check above, against a wrong model
    ./build/bstest --mutate               one character of the shaders, changed
    ./build/bstest --bench                720p through 4K
    python3 tools/sweep.py                no control is silently dead
    tools/verify.sh                       all of it, in about three minutes

Filming uses the fleet's frame format and cue sheets:

    ./build/bstest --film 600 --size 960x540 --script docs/demo.cues \
      | ffmpeg -f rawvideo -pix_fmt rgba -s 960x540 -r 60 -i - demo.mp4

<!-- attributions:start -->
This project is built on other people's work — see [ATTRIBUTIONS.md](ATTRIBUTIONS.md).
<!-- attributions:end -->

## Licence

MIT.

The physics is textbook: Darcy flow in a Hele-Shaw cell, the Cahn-Hilliard
equation and its Korteweg force, Rayleigh-Taylor instability with surface
tension, linear thermal expansion, Snell's law and Beer-Lambert. The multigrid
is from the literature (red-black Gauss-Seidel; operator-dependent
interpolation after Alcouffe, Brandt, Dendy and Painter). Nothing is copied
from anyone's source.
