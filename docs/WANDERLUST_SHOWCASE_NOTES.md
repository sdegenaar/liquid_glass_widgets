# Flagship showcase + README refresh — status notes

Branch: `feat/flagship-showcase-and-readme` (synced with `main` `396d45e0`).

## Completed

| Area | State |
|---|---|
| **Wanderlust flagship app** | Unified into [`example/lib/wanderlust/`](../example/lib/wanderlust) (`assets/wanderlust/`, featured #1 in `example/lib/main.dart`, standalone `flutter run -t lib/wanderlust/wanderlust_demo.dart`, retired duplicate `example/showcase/`). Polished with Apple SF Pro Display Light (`w300`) hero headlines, Semibold tabular prices, concentric `36 pt` booking/reserve bars, looping parallax hero pager with stationary compact `30 pt` `GlassPageControl`, coordinated photo+scrim & title Hero flights, dark-glass photo cards in Light Mode, `GlassAppBar(scrollController:)` without scroll-remount snap or top grey smear, adaptive Light/Dark Concierge, `28 pt` sheet headers with `38 pt` elevated glass close buttons, and 14 widget tests in [`example/test/wanderlust_demo_test.dart`](../example/test/wanderlust_demo_test.dart). |
| **Alabaster Dunes, Liquid Timetable & Apple Apps hooks** | Added standalone `main()` + `AD_*` capture flags (`17.5 s` slow-motion keynote tour) to [`alabaster_dunes_demo.dart`](../example/lib/demos/alabaster_dunes_demo.dart), `TT_*` flags (`16.5 s` ultra-slow Sunset Coral merge) to [`timetable_liquid_merge_demo.dart`](../example/lib/demos/timetable_liquid_merge_demo.dart), `POD_DARK=true` to [`apple_podcasts_demo.dart`](../example/lib/apple_podcasts/apple_podcasts_demo.dart), `MAIL_INBOX=true` to [`apple_mail_demo.dart`](../example/lib/apple_mail/apple_mail_demo.dart), and `WL_TAB_REEL=true` slow-motion macro tab-bar refraction to [`wanderlust_demo.dart`](../example/lib/wanderlust/wanderlust_demo.dart). |
| **README visuals & motion reels** | Regenerated all 9 high-res WebP boards (`hero_showcase.webp`, `section_glass_buttons.webp`, `section_cutout_merge.webp`, `section_controls.webp`, `section_tab_bar.webp`, `section_navigation.webp`, `section_menus_pickers.webp`, `section_overlays_tips.webp`, `section_apple_apps.webp`, `screenshots/ios27_hero.webp`, `screenshots/ios27_interactions_dark.webp`) and 4 compact animated WebP reels (`alabaster_dunes_reel.webp`, `motion_reel.webp`, `timetable_merge_reel.webp`, and the macro `tab_bar_refraction_reel.webp`) live on iOS 27.0 Simulator via [`tool/readme_assets/capture_portfolio.py`](../tool/readme_assets/capture_portfolio.py) & [`compose_v2.swift`](../tool/readme_assets/compose_v2.swift). |
| **`README.md` & `pubspec.yaml`** | Rewritten around the full flagship portfolio (Wanderlust, Alabaster Dunes, Liquid Timetable `AdaptiveGlass.cutout`, and the 1:1 Apple Reference Apps gallery) with verified public API snippets and updated pub.dev screenshot metadata. |
| **Library (`lib/`, `shaders/`)** | Untouched by this branch. |

## Reproducing README captures

Boot an iOS 27 iPhone Simulator (e.g., iPhone 18 Pro) and run:

```bash
python3 tool/readme_assets/capture_portfolio.py all
swift tool/readme_assets/compose_v2.swift all
```

Intermediate raw PNGs/MP4s write to `build/readme_assets/` (git-ignored) and can be overridden with `README_ASSETS_WORK_DIR` or `SIM_UDID`.
