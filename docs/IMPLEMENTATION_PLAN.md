# Implementierungsplan: Android-Game-Template

Stand: 18.12.2026 · Status: abgestimmt (Entscheidungen siehe Abschnitt 8)

## 1. Ziel

Ein GitHub-Template-Repository, aus dem beliebige Android-Spiele entstehen. Jedes Spiel erbt:

- einen Ladebildschirm beim Start und ein Startmenü (inkl. Einstellungen),
- eine saubere, erweiterbare Architektur ohne Festlegung auf Genre, 2D/3D, Gameplay oder Art Style,
- Qualitäts-Tooling (Linting, Formatierung, Tests, CI, signierte Release-Builds),
- eine Arbeitsumgebung, in der LLM-Agenten (Claude Code) effizient und mit wenig Fehlern arbeiten.

## 2. Technologie-Entscheidung

### 2.1 Bewertete Optionen

| Kriterium | **Godot 4.8 (GDScript)** | Unity 6 | Defold | libGDX + KTX | Kotlin nativ (Compose + eigener Loop) | KorGE |
|---|---|---|---|---|---|---|
| Design-Freiheit (2D, 3D, Shader, Partikel, UI) | sehr hoch | sehr hoch | mittel (2D-stark, 3D begrenzt) | mittel (Code-only, UI veraltet) | niedrig (Engine selbst bauen) | mittel |
| Lizenz / Kosten | MIT, keine Royalties | proprietär, Laufzeit-/Seat-Modelle | frei (Defold License) | Apache 2.0 | frei | Apache 2.0 |
| LLM-Tauglichkeit | hoch: alles Text (`.gd`, `.tscn`, `.tres`), Headless-CLI | mittel: Editor-zentriert, YAML-Szenen, Lizenzaktivierung in CI | mittel: Lua, kleiner Trainingskorpus | hoch: reiner Code, stabile API | sehr hoch für Kotlin, aber viel Eigenbau | niedrig: kleine Community, API-Wechsel |
| Headless Tests/Export in CI | ja (`--headless`, gdUnit4) | ja, aber aufwendig | ja (bob.jar) | ja (Gradle) | ja (Gradle) | ja |
| Build-Größe leeres Projekt (Android arm64) | ~25 MB | ~32 MB | ~2,5 MB | klein | sehr klein | klein |
| Aktivität 2026 | sehr hoch (4.6 Jan, 4.7 Jun, 4.8 Dez 2026) | hoch | mittel | niedrig (letztes Release 1.14.0, Okt 2025) | n/a | mittel |
| Android-Spezifika | Gradle-Build, Plugin-System v2, offizielles Play-Billing-Plugin, Android SDK Manager (4.8) | sehr gut | gut | gut | nativ | ok |

### 2.2 Entscheidung: **Godot 4.8.x mit statisch typisiertem GDScript**

Warum:

1. **Maximale Gestaltungsfreiheit bei minimaler Vorgabe.** 2D und 3D, Shader, Partikel, Animation, Physik und ein ausgereiftes UI-System (Control-Nodes, Themes) sind eingebaut. Spätere Spiele müssen nichts davon nachrüsten und werden durch das Template nicht auf ein Genre festgelegt.
2. **Ausgezeichnet für LLM-Workflows.** Szenen, Ressourcen, Projekt- und Export-Einstellungen sind Textdateien, also diff-bar, reviewbar und für Agenten editierbar. Godot läuft headless (Skriptprüfung, Tests, Export) und lässt sich deshalb in Hooks und CI einbinden. Statische Typisierung plus „Warnings as Errors“ fängt halluzinierte APIs beim Parsen ab und nicht erst zur Laufzeit.
3. **Offen und zukunftssicher.** MIT-Lizenz, keine Laufzeitgebühren, aktive Mobile-Entwicklung (2026 u. a. Android-Instrumentationstests, stabiles GABE, Android SDK Manager, AAR-Export).
4. **Play-Store-Konformität.** Godot liefert Gradle-Builds/AAB, Release-Signierung über Umgebungsvariablen, 64-Bit- und 16-KB-Page-Size-fähige Bibliotheken (vor dem ersten Release mit `zipalign -P 16` / APK Analyzer prüfen).

Warum **GDScript statt C#**: C#-Export für Android ist weiterhin teils als experimentell markiert, braucht ab 4.8 .NET 10, erzeugt größere Builds und hat Einschränkungen bei NativeAOT. GDScript ist die erstklassige Sprache und hat die kürzesten Iterationszyklen. Für Hot Paths bleibt **GDExtension** (C++ oder Rust via godot-rust) als Option offen, ohne dass das Template sie erzwingt.

Bewusst akzeptierte Nachteile und wie wir sie abfangen:

| Nachteil | Gegenmaßnahme im Template |
|---|---|
| ~25 MB Grundgröße | Export-Preset mit Feature-Stripping, nur `arm64-v8a`, ETC2/ASTC-Kompression; optional Custom-Export-Template (Engine-Module abschalten) als dokumentierter Schritt |
| Schwarzer Bildschirm beim Kaltstart auf langsamen Geräten (Community-Berichte) | Android-12+-Splash-Theme in derselben Farbe wie der Godot-Boot-Splash, minimale Boot-Szene, alles Schwere erst im Ladebildschirm per Thread-Loading |
| LLMs mischen Godot-3-APIs ein | `CLAUDE.md` mit Godot-4-Regeln und Fehlerliste, strikte Typisierung, Warnings as Errors, automatische Headless-Prüfung nach jeder Änderung (Hook) |
| Frame-Pacing auf Android-GPU-Vielfalt | Mobile-Renderer (Vulkan) mit OpenGL-Fallback, VSync, Performance-Checkliste; auf echten Low-End-Geräten testen |

### 2.3 Warum keine eigene Engine auf Kotlin/Compose-Basis?

Geprüft als „solideste Basis durch mehr Anfangsaufwand“. Das Ergebnis: Der Mehraufwand fällt nicht einmal an, sondern dauerhaft, und er schränkt genau die gewünschte Freiheit ein.

| Was Kotlin nativ gut kann | Was man selbst bauen und pflegen müsste |
|---|---|
| Sehr kleine APKs, schneller Kaltstart | Rendering-Pipeline (Compose Canvas reicht für einfache 2D-Spiele; für Reicheres OpenGL ES/Vulkan, für 3D z. B. Filament) |
| Compose ist exzellent für Menüs, Einstellungen, UI-lastige Spiele | Game Loop, Frame-Pacing, Szenengraph, Kamera, Kollision/Physik (Box2D-Bindings o. Ä.) |
| Native Play-Dienste (Billing, Games) ohne Plugin-Schicht | Partikel, Sprite-/Skelett-Animation, Tilemaps, Shader-Pipeline |
| LLMs schreiben Kotlin/Compose sehr zuverlässig | Audio mit niedriger Latenz (Oboe/SoundPool), Asset-Pipeline, Texturkompression |
| JVM-Unit-Tests sind schnell und komfortabel | Werkzeuge ohne Editor: Levels, Animationen und Effekte nur per Code; Workarounds für tausende GPU-Treiber |

Der Kernkonflikt: Eine eigene Engine ist entweder **schmal**, dann begrenzt sie spätere Spiele (kein 3D, keine Physik, keine Partikel), oder sie ist **breit**, dann ist sie ein Großprojekt, das jedes Spiel als Komplexität mitschleppt. Beides widerspricht den Anforderungen „wenig vorgeben“ und „nicht unnötig kompliziert“. Godot liefert diese Breite fertig, getestet und gepflegt; ein Spiel nutzt nur, was es braucht, und der Rest kostet keinen Code.

Kotlin nativ wäre die bessere Wahl für **ein einzelnes**, rein UI-basiertes Spiel (Quiz, Wort-, Karten- oder einfache Puzzle-Spiele). Für ein Template, das beliebige Spiele tragen soll, ist es das falsche Fundament.

Auch geprüft und verworfen: **Hybrid** (Compose-Hülle für Ladebildschirm und Menüs, Godot als eingebettete Bibliothek; laut Release-Berichten ab 4.8 als AAR exportierbar). Das ergäbe zwei Sprachen, zwei UI-Systeme, zwei Build-Welten und eine Brücke dazwischen. Das wäre mehr Komplexität für jedes Spiel bei geringem Gewinn, denn Godots UI-System reicht für Menüs völlig aus.

## 3. Architektur

### 3.1 Leitprinzipien

- **Das Template besitzt den Rahmen, das Spiel besitzt den Inhalt.** Das Template stellt Boot, Laden, Menüs, Einstellungen, Speichern, Audio, Plattform-Anbindung und Qualitäts-Tooling. Alles Spielspezifische lebt in `game/` hinter einem schmalen Vertrag (`GameRoot`).
- **Wenige, klar abgegrenzte Autoloads.** Nur Querschnittsdienste werden Singletons. Gameplay-Code soll nicht von globalem Zustand abhängen.
- **Signale nach oben, Methodenaufrufe nach unten** („call down, signal up“). Ein `EventBus` nur für echte Querschnittsereignisse.
- **Daten als `Resource`.** Konfigurierbare Daten (Einstellungs-Defaults, Szenen-Registry, später Level/Items) als typisierte `.tres`-Ressourcen.
- **Komposition vor Vererbung**, aber pragmatisch: keine erzwungene ECS- oder Komponenten-Bibliothek. Spiele wählen selbst.
- **Feature-basierte Ordner** statt Typ-basierter (`ui/screens/main_menu/` enthält `.tscn`, `.gd` und Assets zusammen).
- **Keine Drittanbieter-Abhängigkeit im Laufzeitkern.** Addons nur für Entwicklung (Tests). Store-, Ads- und Analytics-SDKs sind dokumentierte Erweiterungspunkte hinter Interfaces.

### 3.2 Start-Ablauf (niedrige wahrgenommene Latenz)

```
Android-Launcher
  └─ Android-12+-SplashScreen (Export-Optionen splash_screen/icon + background_color)
     bleibt sichtbar, bis die Engine läuft (Export-Option disable_godot_boot_splash = true;
     Godot hält den Splash dann per setKeepOnScreenCondition, kein schwarzer Zwischenbildschirm)
      └─ Boot.tscn (Main Scene; erbt vom LoadingScreen, gleiche Farbe + Logo wie der Splash)
          │  Autoloads sind bereits initialisiert (Log, EventBus, Settings, SaveGame, Audio,
          │  Platform, SceneRouter)
          └─ SceneRouter.go_to(&"main_menu", {}, true): der Boot-Screen bleibt als Ladebildschirm
             stehen (kein Ausblenden), Fortschrittsbalken folgt dem Thread-Loading
              └─ MainMenu.tscn (Fade-in)
                  └─ SceneRouter → LoadingScreen → game/GameRoot.tscn
```

- Szenenwechsel laufen immer über `SceneRouter.go_to(scene_id, params, with_loading_screen)`: Fade-Übergang, Thread-Loading mit Fortschritt, Eingabesperre während des Übergangs, Back-History (`go_back()`), Fehlerbehandlung (`load_failed`), keine blockierenden Loads im Hauptthread.
- Ein bereits angezeigter Ladebildschirm wird wiederverwendet; der Ladebildschirm bleibt mindestens 0,6 s sichtbar (kein Flackern).
- `use_sub_threads` ist standardmäßig aus: in Godot 4.8 hinterlässt Sub-Thread-Loading beim Beenden ein geleaktes Objekt.
- Android-Splash (Phase 6): Godots eigener Boot-Splash ist aus (`splash_screen/disable_godot_boot_splash`), der System-Splash zeigt `assets/branding/android/splash_icon.svg` (288-dp-Fläche, Logo 132 dp innerhalb des 192-dp-Kreises) auf `#0f1115`. Das Boot-Logo hat dieselbe Größe (≈ 347 px bei 1080 px Breite), so dass der Übergang zum Godot-Boot-Screen nicht springt.

### 3.3 Autoloads (Reihenfolge = Initialisierungsreihenfolge)

Klassenname = Autoload-Name + `Service` (ein `class_name` gleich dem Autoload-Namen wäre ein Konflikt). Dienste bekommen Abhängigkeiten injiziert und greifen ersatzweise auf `/root/<Name>` zurück, denn in Testläufen lädt Godot keine Autoloads.

| Autoload | Verantwortung |
|---|---|
| `Log` | Leveled Logging (debug/info/warn/error), Debug in Release-Builds aus; Signal für Debug-Overlay |
| `EventBus` | Wenige globale Signale: `app_paused`, `app_resumed`, `back_requested`; Spiele ergänzen eigene |
| `Settings` | Nutzer-Einstellungen in `user://settings.cfg` (`ConfigFile`): Lautstärken, Sprache, Vibration, FPS-Limit, FPS-Anzeige; Spiele registrieren eigene Keys; verzögertes atomares Speichern, sofort bei App-Pause |
| `SaveGame` | Spielstände als JSON pro Slot; Godot-Typen bleiben erhalten (`JSON.from_native`), keine Objekte; Schema-Version und Migrationskette; atomares Schreiben (temp + rename) mit Backup-Fallback |
| `Audio` | Busse `Master/Music/SFX/UI` (Lautstärke folgt `Settings`), Musik-Crossfade, SFX-Player-Pool |
| `SceneRouter` | (Phase 3) Szenen-Registry, Übergänge, Thread-Loading, Lade-Fortschritt |
| `Platform` | Android-Lifecycle → `EventBus`, Back-Taste, Haptik (respektiert Einstellung), Safe Area in Viewport-Koordinaten, `open_url`. Eine Klasse mit Feature-Checks statt getrennter Desktop/Android-Implementierungen. Store/Billing/Games-Services/Ads/Analytics kommen erst pro Spiel bei Bedarf (siehe Abschnitt 6) |

### 3.4 Der Spiel-Vertrag (`game/`)

```gdscript
class_name GameRoot
extends Node
## Einziger Einstiegspunkt für spielspezifischen Code.

signal exit_requested               # zurück ins Hauptmenü
signal finished(result: Dictionary) # Spielende (Score etc. – spieldefiniert)

func start(params: Dictionary) -> void: pass   # vom SceneRouter aufgerufen
func pause() -> void: pass
func resume() -> void: pass
func get_save_data() -> Dictionary: return {}  # für Auto-Save
func load_save_data(data: Dictionary) -> void: pass
```

`GameHost` (`ui/screens/game_host/`, Szenen-ID `game`) erzeugt das Spiel aus `game/game_root.tscn`, lädt den Spielstand (Slot `game`) vor `start()`, besitzt Pause-Knopf, Pause-Overlay und Zurück-Taste und speichert automatisch bei Pause, App im Hintergrund, Verlassen und Spielende. `finished(result)` führt ins Hauptmenü mit `{"result": result}` als Parameter.

Das Template enthält ein **Beispiel-Spiel** (Tipp-Zähler, der gespeichert wird), damit Boot → Menü → Spiel → Pause → Menü automatisch getestet werden kann. Ein neues Spiel ersetzt nur den Inhalt von `game/`.

### 3.5 UI und Design-Freiheit

- **Design-Tokens im Theme:** `ui/theme/design_tokens.tres` (Farben, Schrift, Schriftgrößen, Radien, Abstände, Touch-Zielgröße) ist die einzige Stelle für das Aussehen. `ThemeBuilder` erzeugt daraus `ui/theme/theme.tres` (`tools/build_theme.sh`), ein Test prüft, dass beide zusammenpassen. Type-Variations: `TitleLabel`, `HeadingLabel`, `MutedLabel`, `PrimaryButton`, `SecondaryButton`, `CardPanel`. Icons (Schalter, Slider-Knopf, Pfeil) sind SVG-Strings als `DPITexture` und folgen den Token-Farben.
- **Wiederverwendbare Komponenten** (`ui/components/`): `AppButton` (Klick-Sound, Haptik, Druck-Animation; nicht `MenuButton`, das ist eine Godot-Klasse), `SettingSlider`/`SettingToggle`/`SettingOption` (an einen Settings-Key gebunden), `SettingsPanel`, `ScreenBase` (Back-Handling, Einblendanimation), `SafeAreaContainer`, `MaxWidthContainer`, `PauseOverlay`. `Dialog`/`ToastLayer` kommen erst, wenn ein Spiel sie braucht.
- **Responsiv:** Stretch-Mode `canvas_items`, Aspect `expand`, nur Container und Anchors (keine absoluten Positionen), Safe-Area-Container für Notches. **Default: Hochformat** (Basisauflösung 1080×1920). Layouts sind trotzdem querformattauglich, damit ein Spiel die Orientierung an **einer** Stelle umstellen kann.
- **Schriften:** Inter (OFL, variable Schrift) als Default; Gewichte über `FontVariation`. Dynamisches Rendering mit Oversampling (scharf bei jeder Skalierung); MSDF bleibt eine Import-Option für stark animierte Texte.
- **Lokalisierung von Anfang an:** alle Texte über `tr("KEY")`, CSV-Übersetzungen `de` und `en`, Sprachwahl in den Einstellungen.
- **Eingabe:** Input-Map-Aktionen statt fester Tasten; Touch, Gamepad und Tastatur (Desktop-Debugging). Android-Zurück-Taste → `NOTIFICATION_WM_GO_BACK_REQUEST` → `ScreenBase.on_back()`.

### 3.6 Performance und Latenz (Projekt-Defaults)

- Renderer: **Mobile** (Vulkan) mit aktiviertem OpenGL-3-Fallback für Geräte ohne Vulkan. Das Umschalten auf **Compatibility** für reine 2D- oder Low-End-Spiele ist als Ein-Zeilen-Änderung dokumentiert.
- `input_devices/buffering/agile_event_flushing = true` (geringere Touch-Latenz auf Android).
- VSync an, `max_fps` aus Einstellungen (30/60/120/Unbegrenzt), Physik-Tick konfigurierbar.
- Texturkompression ETC2/ASTC, Audio-Import (Musik: Ogg-Streaming, SFX: WAV).
- `ObjectPool`-Utility; Regeln in der Doku: keine Allokationen im `_process`-Hot-Path, Node-Referenzen cachen, `@onready`.
- Debug-Overlay (nur Debug-Builds): FPS, Frame-Time, Draw Calls, Speicher.
- Performance-Checkliste (`docs/PERFORMANCE.md`) inkl. Profiling auf Gerät (Godot-Remote-Profiler, Android GPU Inspector, Perfetto).

### 3.7 Ordnerstruktur

```
android-game/
├─ project.godot
├─ export_presets.cfg          # ohne Secrets (Signing nur über Env-Variablen)
├─ .godot-version              # gepinnte Engine-Version, von CI und Skripten gelesen
├─ core/                       # Autoloads, Services, Utilities (Template-Eigentum)
│  ├─ autoload/                # log.gd, event_bus.gd, settings.gd, save_service.gd, audio_manager.gd, scene_router.gd, platform.gd
│  ├─ platform/                # android_platform.gd, desktop_platform.gd, interfaces
│  └─ util/                    # object_pool.gd, …
├─ ui/
│  ├─ theme/                   # theme.tres, fonts/
│  ├─ components/
│  └─ screens/                 # boot/, loading/, main_menu/, settings/, credits/, pause/
├─ game/                       # ← SPIELSPEZIFISCH (Platzhalter-Beispiel)
│  └─ game_root.tscn / .gd
├─ assets/                     # globale Assets (audio/, textures/, shaders/)
├─ localization/               # strings.csv
├─ addons/                     # gdUnit4 (nur Dev)
├─ tests/
│  ├─ unit/
│  └─ integration/             # Boot→Menü→Spiel→Menü, Save-Migration, Settings
├─ android/                    # Gradle-Build-Template (per Godot generiert, angepasste Teile versioniert)
├─ tools/                      # check.sh, test.sh, export_android.sh, new_game.py, …
├─ docs/                       # IMPLEMENTATION_PLAN.md, NEW_GAME.md, PERFORMANCE.md, RELEASE.md, adr/
├─ .github/workflows/          # ci.yml, release.yml
├─ .claude/                    # settings.json (Hooks), skills/
└─ CLAUDE.md
```

## 4. Qualität und Tooling

| Bereich | Werkzeug / Regel |
|---|---|
| Typisierung | Projekt-Einstellungen: **jede aktive GDScript-Warnung ist ein Error** (Headless-Läufe melden nur Errors), `unsafe_cast` bewusst aus; `addons/` ausgenommen; ein Test sichert das ab |
| Lint & Format | `gdtoolkit` 4.x (`gdlint`, `gdformat`), Konfiguration in `gdlintrc`; Version gepinnt |
| Tests | **gdUnit4** (headless, JUnit-XML-Report für CI); Unit-Tests für Services, Integrations-Szenentest für den Navigationsfluss |
| Skriptprüfung | `godot --headless --import` und Parse-Check aller Skripte (Fehler und Warnungen brechen ab) |
| Ein Befehl für alles | `tools/check.sh` = Format-Check, Lint, Import/Parse, Tests; lokal, im Hook und in CI identisch |
| Pre-Commit | `pre-commit` mit gdtoolkit-Hooks, Prüfung auf Secrets und Dateien > 5 MB |
| CI (`ci.yml`) | bei PR/Push: Godot-Version aus `.godot-version`, Export-Templates cachen, `tools/check.sh`, Debug-APK exportieren und als Artefakt hochladen |
| Auf eigenes Gerät | `tools/run_on_device.sh`: Debug-APK exportieren und per `adb` installieren und starten; alternativ APK-Artefakt aus CI herunterladen |
| Sideload-Releases (`publish_apk.yml`) | jeder Merge nach `main` veröffentlicht ein signiertes APK plus `latest.json` im öffentlichen Repo `<repo>-releases`; das Spiel aktualisiert sich über Einstellungen → Updates (prüft SHA-256, Android-Installer). Schlafend ohne Secrets (ADR 0005) |
| Release (`release.yml`) | **schlafend**: läuft nur manuell (`workflow_dispatch`) und nur, wenn Signing-Secrets gesetzt sind, sonst sauberer Skip. Erzeugt ein signiertes AAB (Keystore als Base64-Secret, Signing über `GODOT_ANDROID_KEYSTORE_RELEASE_*`). Kein automatischer Play-Upload. Ein Spiel aktiviert das erst, wenn es in den Store soll (Anleitung in `docs/RELEASE.md`) |
| Play-Konformität | targetSdk **36** (Pflicht für neue Apps und Updates seit 31.08.2026), minSdk = Godot-Default; 16-KB-Prüfung im Release-Job; nur `arm64-v8a` (optional `armeabi-v7a`) |
| Git | Feature-Branches, Merge nach `main` nur per Pull Request mit grüner CI (ADR 0002, `docs/DEV_WORKFLOW.md`, Pre-Commit/Pre-Push-Hooks, CI-Check); Conventional Commits, `.gitignore`/`.gitattributes` für Godot (LFS für Binär-Assets optional), `.uid`-Dateien werden versioniert |
| Doku | ADRs für jede Grundsatzentscheidung (`docs/adr/0001-engine-godot.md` …) |
| Spieler-Anleitung | Jedes Spiel hat eine kurze, jederzeit überspringbare In-Game-Anleitung, die Gameplay und Spezialfeatures beim ersten Kontakt erklärt (Intro-Overlay, erstes Spiel oder kontextuell bei Freischaltung; ADR 0003) |

## 5. LLM-Effizienz (Claude Code)

- **`CLAUDE.md`** (kurz, präzise): Architekturregeln, wo was hingehört, „nur `game/` ist spielspezifisch“, Befehle (`tools/check.sh`), Godot-4.8-Stilregeln und eine **Godot-3→4-Fehlerliste** (z. B. `yield`→`await`, `connect("sig", obj, "m")`→`sig.connect(callable)`, `export var`→`@export`, `onready`→`@onready`, `instance()`→`instantiate()`, `KinematicBody2D`→`CharacterBody2D`, `rand_range`→`randf_range`, `PoolStringArray`→`PackedStringArray`).
- **Hooks (`.claude/settings.json`):** nach jedem Edit an `*.gd`/`*.tscn` laufen automatisch `gdformat` und ein schneller Lint/Parse-Check. Fehler gehen sofort an den Agenten zurück.
- **Projekt-Skills (`.claude/skills/<name>/SKILL.md`):**
  - `new-game`: Template in ein konkretes Spiel überführen (Name, Package-ID, Icon, Farben, Orientierung, `game/` aufsetzen).
  - `new-screen`: neuen UI-Screen nach `ScreenBase`-Muster plus Test anlegen.
  - `add-service`: neuen Service/Autoload mit Interface und Test anlegen.
  - `release`: Release-Checkliste und Tag-Erstellung.
- **Konventionen, die Agenten helfen:** kleine Dateien (< ~300 Zeilen), ein `class_name` pro Datei, Docstrings (`##`) an öffentlichen APIs, keine „magischen“ NodePaths (`%UniqueName` oder `@export`-Referenzen), Szenen schlank halten, Logik in Skripten. Neue `.tscn`-Dateien ohne erfundene `uid://`-Werte anlegen und von Godot (`--import`) ergänzen lassen.
- **Optional:** ein Godot-MCP-Server (Community, z. B. LSP-Bridge) für Diagnosen. Nicht im Template verpflichtend, nur in der Doku erwähnt.

## 6. Erweiterungspunkte (bewusst nicht vorinstalliert)

Interfaces in `core/platform/` mit No-op-Default und dokumentierter Integration:

- Google Play Billing (offizielles `godot-google-play-billing`-Plugin),
- Play Games Services (Login, Achievements, Leaderboards, Cloud Save),
- Ads, Analytics und Crash-Reporting (z. B. Firebase),
- Play Asset Delivery für große Spiele (OBB wird seit 4.7 nicht mehr unterstützt),
- In-App-Review und In-App-Updates.

So bleibt das Template schlank und lizenzfrei, und jedes Spiel aktiviert nur, was es braucht.

## 7. Umsetzungsphasen

Jede Phase endet mit grünem `tools/check.sh` und einem eigenen Commit/PR.

| # | Phase | Inhalt | Abnahmekriterium |
|---|---|---|---|
| 0 | **Fundament** | Godot 4.8.x pinnen, `project.godot` (Renderer, Stretch, Input-Map, Warnings-as-Errors, Agile Flushing), `.gitignore`/`.gitattributes`, Ordnerstruktur, `CLAUDE.md`, ADR 0001 | Projekt öffnet headless ohne Fehler und Warnungen |
| 1 | **Tooling** | gdtoolkit, gdUnit4, `tools/check.sh`, pre-commit, Claude-Hooks, `ci.yml` | CI grün mit Beispieltest |
| 2 | **Core-Services** | `Log`, `EventBus`, `Settings`, `SaveGame` (inkl. Migration), `Audio`, `Platform` | Unit-Tests ≥ 80 % Abdeckung der Service-Logik |
| 3 | **Boot & Laden** | Android-Splash-Theme, Boot-Splash, `Boot.tscn`, `SceneRouter` mit Thread-Loading und Übergängen, `LoadingScreen` | Integrations-Test: Boot → Loading → Menü ohne blockierende Loads |
| 4 | **UI-System & Menüs** | Theme/Design-Tokens, Komponenten, `ScreenBase`, Hauptmenü, Einstellungen (Audio, Sprache, Vibration, Grafik, FPS), Credits, Pause-Overlay, Lokalisierung de/en, Safe Area, Back-Taste | Menüs in Hoch- und Querformat korrekt; Einstellungen bleiben nach Neustart erhalten |
| 5 | **Spiel-Vertrag** | `GameRoot`-Basisklasse, Beispiel-Spiel, Pause/Resume, Auto-Save bei App-Pause | Test: Menü → Spiel → Pause → Menü; Lifecycle-Test |
| 6 | **Android-Export** | Export-Presets `Android APK` (Debug, ohne Gradle) und `Android Play` (Gradle, signiertes AAB, targetSdk 36), arm64, adaptive und monochrome Icons, Android-12-Splash, `tools/install_export_templates.sh`, `tools/export_android.sh`, 16-KB-Check (`tools/verify_android_package.py`), Debug-Overlay (F3), `tools/run_on_device.sh`, CI-Job für die Debug-APK, schlafende `release.yml`, `docs/RELEASE.md` | Debug-APK aus CI und lokal installierbar und läuft auf dem eigenen Gerät; Release-Workflow skippt ohne Secrets |
| 7 | **Doku & Template-Tooling** | `docs/NEW_GAME.md`, `docs/PERFORMANCE.md`, `docs/RELEASE.md`, `tools/new_game.py` (Name, Package-ID, Orientierung, Akzentfarbe, README), Boot-Hook `game/game_setup.gd`, Claude-Skills (`new-game`, `new-screen`, `add-service`, `release`), GitHub-Template-Flag (manuell, siehe `NEW_GAME.md`) | Aus dem Template entsteht in < 10 min ein umbenanntes, lauffähiges Spielgerüst |

## 8. Entscheidungen

| # | Thema | Entscheidung |
|---|---|---|
| 1 | Orientierung | Hochformat als Default |
| 2 | Package-Namespace | Platzhalter `com.example.gametemplate`; `tools/new_game.py` setzt die echte ID pro Spiel |
| 3 | Sprachen | nur Deutsch und Englisch |
| 4 | Renderer | Mobile (Vulkan) mit OpenGL-3-Fallback |
| 5 | Release | Template wird nie veröffentlicht. Spiele zunächst nur privat (Debug-APK aufs eigene Gerät). Play-Store-Konformität (targetSdk 36, 16 KB, AAB-fähig) ist von Anfang an eingebaut; Signierung und Release-Workflow werden erst pro Spiel bei Bedarf aktiviert. Kein automatischer Play-Upload |
| – | Engine | Godot bestätigt nach Prüfung der Kotlin-Alternative (Abschnitt 2.3) |

## 9. Quellen (Auswahl)

- Godot 4.8 Stable (10.12.2026): https://www.linuxcompatible.org/story/godot-48-stable-release-putting-all-the-pieces-together-lands-december-10-2026 · https://godotengine.org/download/archive/
- Godot 4.7 Android-Neuerungen: https://godotawesome.com/godot-4-7-features/ · https://ziva.sh/blogs/godot-4-7
- Godot Mobile Update April 2026: https://godotengine.org/article/godot-mobile-update-apr-2026/
- Godot-Renderer-Übersicht: https://docs.godotengine.org/en/stable/tutorials/rendering/renderers.html
- Background Loading: https://docs.godotengine.org/en/4.8/tutorials/io/background_loading.html
- GDScript Warning System / Static Typing: https://docs.godotengine.org/en/4.8/tutorials/scripting/gdscript/warning_system.html
- Export für Android: https://docs.godotengine.org/en/4.8/tutorials/export/exporting_for_android.html · https://developer.android.com/games/engines/godot/godot-export
- C# auf Android: https://godotengine.org/article/platform-state-in-csharp-for-godot-4-2/
- Play Billing Plugin: https://github.com/godot-sdk-integrations/godot-google-play-billing
- gdUnit4 Action: https://github.com/MikeSchulze/gdUnit4-action
- gdtoolkit: https://github.com/Scony/godot-gdscript-toolkit
- Target-API-Anforderungen: https://support.google.com/googleplay/android-developer/answer/11926878
- 16-KB-Page-Sizes: https://developer.android.com/guide/practices/page-sizes
- Build-Größen-Vergleich (Defold, Herstellerangabe): https://defold.com/why/
- libGDX 1.14.0: https://libgdx.com/news/2025/10/gdx-1-14-0
- KTX: https://github.com/libktx/ktx
- KorGE: https://github.com/korlibs/korge
- Engine-Überblick Mobile 2026: https://sunstrikestudios.com/en/blog/the_best_mobile_game_engines_in_2025/ · https://gameschart.com/guides/ai-assisted-game-coding-setups/
- Godot-Kaltstart-Berichte: https://godotforums.org/d/42159-android-10-15s-blank-screen-before-boot-splash-need-native-loading-screen
- Godot-MCP-Server (Community): https://raw.githubusercontent.com/Erodenn/godot-mcp-runtime/main/README.md
