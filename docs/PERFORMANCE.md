# Performance guidelines

Targets: a steady 60 FPS on mid-range phones (16.6 ms per frame), fast start, no stutter, and
low battery drain. Measure on a real device: desktop numbers say little about phones.

## What the template already does

- **Mobile renderer** (Vulkan) with automatic OpenGL 3 fallback for old devices.
- **ETC2/ASTC texture compression** for imported textures (`import_etc2_astc`).
- **Frame-rate cap** of 60 FPS by default (setting "Frame rate": 30, 60, 120, unlimited). A cap
  saves battery and heat; offer 120 only where the game benefits.
- **Threaded scene loading** with a loading screen (`SceneRouter`), so the main thread never
  blocks on big scenes.
- **Fast start:** the boot screen looks like the Android splash and loads the menu in the
  background.
- **Agile input flushing** for low touch latency.
- **Debug overlay** (F3 or setting "Show performance overlay", debug builds only): FPS, frame
  time, draw calls, video memory, static memory, node count.

## Rules for game code

- **No allocations in hot paths.** In `_process`/`_physics_process`, don't create arrays,
  dictionaries, strings or nodes every frame. Cache node references in `@onready` variables.
- **Pool frequently spawned objects** (bullets, particles, popups) instead of
  `instantiate()`/`queue_free()` each time. Put a pool in `core/util/` if several games need one.
- **Process only what changes.** Turn off `_process` with `set_process(false)` when a node is
  idle; prefer signals and timers to polling.
- **Physics:** keep the default 60 ticks per second unless the game needs more; use simple
  collision shapes (circles, rectangles, capsules) and collision layers/masks to limit pairs.
- **Draw calls:** in 2D, reuse textures (atlases) and materials so Godot can batch. Avoid many
  unique `ShaderMaterial` instances; share one material and vary uniforms per instance.
- **Overdraw and fill rate** are the usual limits on phones: avoid large transparent layers on top
  of each other and full-screen post effects. Keep particle counts modest.
- **3D:** few real-time lights (the Mobile renderer handles a limited number per object), baked
  lighting (LightmapGI) where possible, LODs (automatic mesh LOD on import), occlusion culling for
  dense scenes, and no SDFGI/volumetric fog (not supported on the Mobile renderer).
- **Shader compilation stutter:** first-time use of a material can hitch. Godot 4.4+ compiles
  "ubershaders" as fallback, which removes most of it. For the rest, show effects once behind
  the loading screen, or enable `shader_baker/enabled` in the export preset (bakes shaders at
  export time; needs an export machine with a GPU driver).
- **Audio:** use compressed formats (Ogg Vorbis) for music and short WAV for sound effects;
  `Audio.play_sfx` uses a fixed pool of players.
- **Memory and size:** compress textures, keep them at the size they're shown at, and use
  Play Asset Delivery if the game grows beyond the Play size limits.

## Measuring

1. **Debug overlay** on the device for a first impression.
2. **Godot profiler:** run the game on the phone from the editor (one-click deploy with remote
   debug), then use Debugger → Profiler and Visual Profiler, and Monitors for memory and objects.
3. **Android tools:** `adb shell dumpsys gfxinfo <package>` for frame statistics; Android GPU
   Inspector or Perfetto for GPU and system traces; Battery Historian for energy.
4. **Release builds** behave differently from debug builds (no debug checks, optimized
   scripts); confirm final numbers with a release export.

## Checklist before a release

- 60 FPS (or the chosen cap) in the heaviest scene on the weakest target device.
- No frame-time spikes over 33 ms when new effects or scenes appear.
- Start to main menu under 2 seconds on a mid-range phone.
- The phone stays cool after 15 minutes of play.
