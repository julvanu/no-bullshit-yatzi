# ADR 0001: Godot 4.8 with statically typed GDScript as the engine

- Status: accepted
- Date: 2026-12-18

## Context

The repository is a template for multiple future Android games. Each game has a loading screen
and a main menu; genre, 2D/3D, gameplay and art are decided per game. The base must:

- restrict later games as little as possible (design richness and freedom),
- be high quality and keep latency low,
- be efficient to develop with LLM coding agents,
- not make every game needlessly complex.

## Options considered

Godot 4.8, Unity 6, Defold, libGDX + KTX, a custom engine in Kotlin/Jetpack Compose, KorGE, and
a hybrid of a Compose shell with embedded Godot. Detailed comparison: `docs/IMPLEMENTATION_PLAN.md`,
sections 2.1 to 2.3.

## Decision

**Godot 4.8.x**, scripted in **statically typed GDScript**, with strict GDScript warnings
configured as errors. GDExtension (C++ or Rust) stays available for individual hot paths.

## Rationale

- Built-in 2D, 3D, shaders, particles, physics, animation and a mature UI system. Games use what
  they need and nothing is imposed.
- All project files are text (`.gd`, `.tscn`, `.tres`, `project.godot`): diffable, reviewable and
  editable by agents. Headless CLI for import, parse checks, tests and export.
- MIT license, no royalties, very active mobile development in 2026.
- GDScript over C#: first-class on Android, smaller builds, no .NET toolchain. C# on Android is
  still partly marked experimental.
- A custom Kotlin engine would either be narrow (limiting games) or large (complexity for every
  game), and would be a permanent maintenance burden.

## Consequences

- Base APK size of about 25 MB. Mitigated with export stripping and arm64-only builds.
- Possible blank screen during cold start on slow devices. Mitigated with an Android 12+ splash
  theme matched to the boot splash and a minimal boot scene.
- LLMs sometimes produce Godot 3 code. Mitigated by `CLAUDE.md` rules, strict typing and
  automated headless checks.
- Upgrading Godot is a deliberate step: bump `.godot-version`, re-import, run all checks.
