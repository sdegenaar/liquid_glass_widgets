# Liquid Glass Widgets — Example & Showcase Apps

This directory contains the standalone pub.dev example ([`example.dart`](example.dart)), the full iOS 27 / iOS 26 Widget Catalog (`lib/main.dart`), six full Apple reference app recreations, and 15+ focused component demos.

## Prerequisites

- **Flutter SDK**: `>= 3.41.0` (Dart `>= 3.5.0`)
- **All platforms supported**:
  - **iOS, Android, macOS (Impeller)**: Full multi-pass shader pipeline (`GlassQuality.premium`) with paraxial refraction, chromatic dispersion, and two-layer lifted lenses.
  - **Web (CanvasKit/Wasm), Windows, Linux, Android Skia**: Automatic single-pass lightweight shader (`GlassQuality.standard`) with optional `LiquidGlassScope` wallpaper refraction.

## Running the Showcase

```bash
cd example
flutter pub get
flutter run
```

Toggle between **iOS 27** and **iOS 26** styles and **Light / Dark** appearance live from the Explore screen.

## Standalone Showcase Apps

| App | Command (from `example/`) |
|---|---|
| **pub.dev Minimal Example** | `flutter run -t example.dart` |
| **Takt** (Braun Timer, Routines & Animated 120 Hz Tab Icons) | `flutter run -t lib/takt/takt_demo.dart` |
| **Wanderlust** (Flagship Luxury Travel Showcase) | `flutter run -t lib/wanderlust/wanderlust_demo.dart` |
| **Alabaster Dunes** (WWDC Keynote Optics & Metaball Fusion) | `flutter run -t lib/demos/alabaster_dunes_demo.dart` |
| **Liquid Timetable** (`AdaptiveGlass.cutout` GPU Scroll-Merge) | `flutter run -t lib/demos/timetable_liquid_merge_demo.dart` |
| **Apple Mail** (Pinned chrome, gel morphs & droplet compose sheet) | `flutter run -t lib/apple_mail/apple_mail_demo.dart` |
| **Apple Music** (Searchable & minimizable tab bar + inline mini-player) | `flutter run -t lib/apple_music/apple_music_demo.dart` |
| **Apple Podcasts** | `flutter run -t lib/apple_podcasts/apple_podcasts_demo.dart` |
| **Apple Messages** (Teardrop `GlassMenu` spring physics) | `flutter run -t lib/apple_messages/apple_messages_demo.dart` |
| **Apple News** | `flutter run -t lib/apple_news/apple_news_demo.dart` |
| **Apple Lock Screen** | `flutter run -t lib/apple_lockscreen/keypad_lock_screen_demo.dart` |

## Focused Component Demos (`lib/demos/`)

Run any focused demo with `flutter run -t lib/demos/<name>.dart`, including:

- `indicator_parity_demo.dart` — all four lifted lens controls (`GlassSegmentedControl`, `GlassSwitch`, `GlassSlider`, `GlassTabBar`) side-by-side
- `glass_modal_sheet_demo.dart` — peek / half / full / fitted detents + `GlassMorphTrigger`
- `glass_menu_demo.dart` — all 9 teardrop menu anchor alignments
- `minimizable_bar_demo.dart` — scroll-to-minimize tab bar + `bottomAccessory`
- `nav_bar_patterns_demo.dart` — `GlassAppBar.pinned`, `GlassNavigationShell`, and nested morphs
- `content_aware_brightness_demo.dart` — WCAG light/dark bar adaptation
- `color_fidelity_demo.dart` — `LiquidGlassSettings.clear(context)` vs regular glass
- `quality_comparison_demo.dart` — `GlassQuality.premium` vs `standard` vs `minimal`
- `lists_pickers_and_nav_demo.dart` — swipe actions, reorderable lists, pickers, and `GlassNavigationStack`

## Learn More

- [Package README](../README.md)
- [Architecture & Engineering Design](../docs/ARCHITECTURE.md)
- [Platform Support Matrix](../docs/PLATFORM_SUPPORT.md)
- [AI Coding Agent Skill](../skills/liquid-glass-widgets-usage/SKILL.md)
