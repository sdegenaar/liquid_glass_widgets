/// Interactive visual parity harness for indicator drag jelly, menu opening edge refraction,
/// lazy inset-grouped sliver lists, and morphed modal sheet swipe-away.
/// Matches `tools/parity/ios_reference/LensAndMenuParityApp.swift` side-by-side on iOS 27.
///
/// Run:
///   `cd example && flutter run -t lib/harnesses/lens_and_menu_parity_harness.dart -d udid`
///
/// Command file `/tmp/lgw_lens_menu_flutter_cmd.txt` accepts:
///   bg dark | bg light | bg vivid
///   tabs 2 | tabs 5
///   tab 0 | tab 1 | tab 4
///   `thin 0.0..0.5`
///   openMenu | closeMenu | reopenMenu | openTall | closeTall
///   openSheet | closeSheet | sideways on | sideways off
///   sliver glass | sliver solid | mode builder | mode fixed
///   layer on | layer off | opacity on | opacity off
///   `scroll offset` | slow on | slow off
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/scheduler.dart' show timeDilation;
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await LiquidGlassWidgets.initialize();
  runApp(
    LiquidGlassWidgets.wrap(
      adaptiveQuality: false,
      child: const LensAndMenuParityApp(),
    ),
  );
}

enum _BackdropMode { dark, light, vivid }

class LensAndMenuParityApp extends StatefulWidget {
  const LensAndMenuParityApp({super.key});

  @override
  State<LensAndMenuParityApp> createState() => _LensAndMenuParityAppState();
}

class _LensAndMenuParityAppState extends State<LensAndMenuParityApp> {
  _BackdropMode _bgMode = _BackdropMode.dark;
  bool _fiveTabs = true;
  int _selectedTab = 0;
  double _dragVelocityThinning = 0.0;
  bool _slowMo = false;
  bool _followsSideways = true;
  bool _sliverSolid = false;
  bool _sliverFixedExtent = false;
  bool _sliverInsideLayer = false;
  bool _sliverTranslucent = false;
  String _lastAction = 'Ready';

  final GlassMenuController _roundMenuController = GlassMenuController();
  final GlassMenuController _tallMenuController = GlassMenuController();
  final ScrollController _sliverScroll = ScrollController();
  GlassMorphAnchor? _sheetAnchor;
  Timer? _cmdTimer;
  bool _sheetOpen = false;

  bool get _isLight => _bgMode == _BackdropMode.light;

  @override
  void initState() {
    super.initState();
    _cmdTimer = Timer.periodic(
      const Duration(milliseconds: 120),
      (_) => _pollCommand(),
    );
  }

  @override
  void dispose() {
    _cmdTimer?.cancel();
    _sliverScroll.dispose();
    timeDilation = 1.0;
    super.dispose();
  }

  Future<void> _pollCommand() async {
    const path = '/tmp/lgw_lens_menu_flutter_cmd.txt';
    final file = File(path);
    if (!file.existsSync()) return;
    final raw = file.readAsStringSync().trim();
    try {
      file.deleteSync();
    } catch (_) {}
    if (!mounted || raw.isEmpty) return;

    if (raw == 'bg dark') {
      setState(() => _bgMode = _BackdropMode.dark);
    } else if (raw == 'bg light') {
      setState(() => _bgMode = _BackdropMode.light);
    } else if (raw == 'bg vivid') {
      setState(() => _bgMode = _BackdropMode.vivid);
    } else if (raw == 'tabs 2') {
      setState(() {
        _fiveTabs = false;
        if (_selectedTab > 1) _selectedTab = 0;
      });
    } else if (raw == 'tabs 5') {
      setState(() => _fiveTabs = true);
    } else if (raw.startsWith('tab ')) {
      final idx = int.tryParse(raw.substring(4));
      if (idx != null) {
        setState(() => _selectedTab = idx.clamp(0, _fiveTabs ? 4 : 1));
      }
    } else if (raw.startsWith('thin ')) {
      final v = double.tryParse(raw.substring(5));
      if (v != null) {
        setState(() => _dragVelocityThinning = v.clamp(0.0, 0.5));
      }
    } else if (raw == 'openMenu') {
      _roundMenuController.open();
    } else if (raw == 'closeMenu') {
      _roundMenuController.close();
    } else if (raw == 'reopenMenu') {
      _triggerRapidReopen();
    } else if (raw == 'openTall') {
      _tallMenuController.open();
    } else if (raw == 'closeTall') {
      _tallMenuController.close();
    } else if (raw == 'sideways on') {
      setState(() => _followsSideways = true);
    } else if (raw == 'sideways off') {
      setState(() => _followsSideways = false);
    } else if (raw == 'sliver glass') {
      setState(() => _sliverSolid = false);
    } else if (raw == 'sliver solid') {
      setState(() => _sliverSolid = true);
    } else if (raw == 'mode builder') {
      setState(() => _sliverFixedExtent = false);
    } else if (raw == 'mode fixed') {
      setState(() => _sliverFixedExtent = true);
    } else if (raw == 'layer on') {
      setState(() => _sliverInsideLayer = true);
    } else if (raw == 'layer off') {
      setState(() => _sliverInsideLayer = false);
    } else if (raw == 'opacity on') {
      setState(() => _sliverTranslucent = true);
    } else if (raw == 'opacity off') {
      setState(() => _sliverTranslucent = false);
    } else if (raw.startsWith('scroll ')) {
      final off = double.tryParse(raw.substring(7));
      if (off != null && _sliverScroll.hasClients) {
        _sliverScroll
            .jumpTo(off.clamp(0.0, _sliverScroll.position.maxScrollExtent));
      }
    } else if (raw == 'slow on') {
      setState(() {
        _slowMo = true;
        timeDilation = 4.0;
      });
    } else if (raw == 'slow off') {
      setState(() {
        _slowMo = false;
        timeDilation = 1.0;
      });
    } else if (raw == 'openSheet' && _sheetAnchor != null && !_sheetOpen) {
      _openMorphedSheet(_sheetContext!, _sheetAnchor!);
    } else if (raw == 'closeSheet' && _sheetOpen && _sheetContext != null) {
      Navigator.of(_sheetContext!).maybePop();
    }
  }

  BuildContext? _sheetContext;

  Future<void> _triggerRapidReopen() async {
    _roundMenuController.open();
    await Future<void>.delayed(Duration(milliseconds: _slowMo ? 560 : 140));
    if (!mounted) return;
    _roundMenuController.close();
    await Future<void>.delayed(Duration(milliseconds: _slowMo ? 360 : 90));
    if (!mounted) return;
    _roundMenuController.open();
  }

  void _openMorphedSheet(BuildContext context, GlassMorphAnchor anchor) {
    _sheetOpen = true;
    GlassModalSheet.show<void>(
      context: context,
      morphFrom: anchor,
      morphFollowsFingerSideways: _followsSideways,
      quality: GlassQuality.premium,
      detents: const {GlassSheetDetent.medium, GlassSheetDetent.large},
      builder: (ctx) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Morphed Sheet',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: _isLight
                          ? CupertinoColors.black
                          : CupertinoColors.white,
                    ),
                  ),
                  CupertinoButton(
                    padding: EdgeInsets.zero,
                    onPressed: () => Navigator.of(ctx).pop(),
                    child: const Text('Done'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                'morphFollowsFingerSideways: $_followsSideways\n\n'
                'Swipe diagonally down-left or down-right to verify '
                '${_followsSideways ? 'native sideways tracking' : 'strictly vertical swipe-away'}.',
                style: TextStyle(
                  fontSize: 15,
                  color: _isLight
                      ? CupertinoColors.black.withValues(alpha: 0.7)
                      : CupertinoColors.white.withValues(alpha: 0.78),
                ),
              ),
            ],
          ),
        ),
      ),
    ).whenComplete(() {
      _sheetOpen = false;
    });
  }

  List<Widget> _mediumMenuItems() => [
        GlassMenuItem(
          title: 'Copy',
          icon: const Icon(CupertinoIcons.doc_on_doc),
          onTap: () => setState(() => _lastAction = 'Copy'),
        ),
        GlassMenuItem(
          title: 'Duplicate',
          icon: const Icon(CupertinoIcons.plus_square_on_square),
          onTap: () => setState(() => _lastAction = 'Duplicate'),
        ),
        GlassMenuItem(
          title: 'Share',
          icon: const Icon(CupertinoIcons.share),
          onTap: () => setState(() => _lastAction = 'Share'),
        ),
        const GlassMenuDivider(),
        GlassMenuItem(
          title: 'More Options',
          icon: const Icon(CupertinoIcons.ellipsis_circle),
          onTap: () {},
          submenu: [
            GlassMenuItem(
              title: 'Export PDF',
              icon: const Icon(CupertinoIcons.doc_fill),
              onTap: () => setState(() => _lastAction = 'Export PDF'),
            ),
            GlassMenuItem(
              title: 'Print',
              icon: const Icon(CupertinoIcons.printer),
              onTap: () => setState(() => _lastAction = 'Print'),
            ),
            GlassMenuItem(
              title: 'Inspect',
              icon: const Icon(CupertinoIcons.info_circle),
              onTap: () => setState(() => _lastAction = 'Inspect'),
            ),
          ],
        ),
        const GlassMenuDivider(),
        GlassMenuItem(
          title: 'Delete',
          icon: const Icon(CupertinoIcons.trash),
          isDestructive: true,
          onTap: () => setState(() => _lastAction = 'Delete'),
        ),
      ];

  List<Widget> _tallMenuItems() => [
        GlassMenuItem(
          title: 'Reply',
          icon: const Icon(CupertinoIcons.reply),
          onTap: () => setState(() => _lastAction = 'Reply'),
        ),
        GlassMenuItem(
          title: 'Forward',
          icon: const Icon(CupertinoIcons.arrowshape_turn_up_right),
          onTap: () => setState(() => _lastAction = 'Forward'),
        ),
        GlassMenuItem(
          title: 'Copy Link',
          icon: const Icon(CupertinoIcons.link),
          onTap: () => setState(() => _lastAction = 'Copy Link'),
        ),
        GlassMenuItem(
          title: 'Bookmark',
          icon: const Icon(CupertinoIcons.bookmark),
          onTap: () => setState(() => _lastAction = 'Bookmark'),
        ),
        GlassMenuItem(
          title: 'Pin to Top',
          icon: const Icon(CupertinoIcons.pin),
          onTap: () => setState(() => _lastAction = 'Pin to Top'),
        ),
        GlassMenuItem(
          title: 'Translate',
          icon: const Icon(CupertinoIcons.globe),
          onTap: () => setState(() => _lastAction = 'Translate'),
        ),
        GlassMenuItem(
          title: 'Share…',
          icon: const Icon(CupertinoIcons.share),
          onTap: () => setState(() => _lastAction = 'Share…'),
        ),
        const GlassMenuDivider(),
        GlassMenuItem(
          title: 'Delete',
          icon: const Icon(CupertinoIcons.trash),
          isDestructive: true,
          onTap: () => setState(() => _lastAction = 'Delete'),
        ),
      ];

  @override
  Widget build(BuildContext context) {
    final brightness = _isLight ? Brightness.light : Brightness.dark;
    final tabs = _fiveTabs
        ? const [
            GlassTab(
              label: 'Home',
              icon: Icon(CupertinoIcons.house_fill),
            ),
            GlassTab(
              label: 'List',
              icon: Icon(CupertinoIcons.list_bullet),
            ),
            GlassTab(
              label: 'Library',
              icon: Icon(CupertinoIcons.book_fill),
            ),
            GlassTab(
              label: 'Inbox',
              icon: Icon(CupertinoIcons.tray_fill),
            ),
            GlassTab(
              label: 'Settings',
              icon: Icon(CupertinoIcons.gear_solid),
            ),
          ]
        : const [
            GlassTab(
              label: 'Home',
              icon: Icon(CupertinoIcons.house_fill),
            ),
            GlassTab(
              label: 'List',
              icon: Icon(CupertinoIcons.list_bullet),
            ),
          ];

    return CupertinoApp(
      title: 'Lens & Menu Parity',
      debugShowCheckedModeBanner: false,
      theme: CupertinoThemeData(brightness: brightness),
      home: Builder(
        builder: (homeContext) {
          _sheetContext = homeContext;
          return GlassScaffold(
            extendBody: true,
            backgroundColor:
                _isLight ? const Color(0xFFF2F2F7) : const Color(0xFF000000),
            body: _buildBody(homeContext),
            bottomBar: GlassTabBar.bottom(
              key: ValueKey('tabbar-${_fiveTabs ? 5 : 2}'),
              quality: GlassQuality.premium,
              selectedIndex: _selectedTab,
              onTabSelected: (i) => setState(() => _selectedTab = i),
              indicatorJelly: IndicatorJellyPhysics.native.copyWith(
                dragVelocityThinning: _dragVelocityThinning,
              ),
              tabs: tabs,
            ),
          );
        },
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    return switch (_selectedTab) {
      0 => _buildPreviewTab(context),
      1 => _buildSliverTab(),
      2 => _buildFillerTab(
          'Library', CupertinoIcons.book_fill, CupertinoColors.systemPurple),
      3 => _buildFillerTab(
          'Inbox', CupertinoIcons.tray_fill, CupertinoColors.systemOrange),
      _ => _buildFillerTab(
          'Settings', CupertinoIcons.gear_solid, CupertinoColors.systemTeal),
    };
  }

  Widget _buildPreviewTab(BuildContext context) {
    final fg = _isLight ? CupertinoColors.black : CupertinoColors.white;
    final subFg = fg.withValues(alpha: 0.65);
    final cardBg = _isLight
        ? CupertinoColors.white.withValues(alpha: 0.78)
        : CupertinoColors.black.withValues(alpha: 0.45);

    return Stack(
      children: [
        Positioned.fill(child: _ParityBackdrop(mode: _bgMode)),
        SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 102),
            child: Column(
              children: [
                // Top bar
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: cardBg,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          'FLUTTER',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            fontFamily: 'Menlo',
                            color: fg,
                          ),
                        ),
                      ),
                      const Spacer(),
                      SizedBox(
                        width: 170,
                        child: CupertinoSlidingSegmentedControl<_BackdropMode>(
                          groupValue: _bgMode,
                          children: const {
                            _BackdropMode.dark:
                                Text('Dark', style: TextStyle(fontSize: 12)),
                            _BackdropMode.light:
                                Text('Light', style: TextStyle(fontSize: 12)),
                            _BackdropMode.vivid:
                                Text('Vivid', style: TextStyle(fontSize: 12)),
                          },
                          onValueChanged: (v) {
                            if (v != null) setState(() => _bgMode = v);
                          },
                        ),
                      ),
                      const SizedBox(width: 6),
                      CupertinoButton(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        minimumSize: Size.zero,
                        color: _slowMo ? CupertinoColors.activeOrange : cardBg,
                        borderRadius: BorderRadius.circular(16),
                        onPressed: () {
                          setState(() {
                            _slowMo = !_slowMo;
                            timeDilation = _slowMo ? 4.0 : 1.0;
                          });
                        },
                        child: Text(
                          _slowMo ? '0.25×' : '1×',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            fontFamily: 'Menlo',
                            color: _slowMo ? CupertinoColors.white : fg,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // Menu opening warp triggers + morphed sheet trigger
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Row(
                    children: [
                      GlassMenu(
                        controller: _roundMenuController,
                        quality: GlassQuality.premium,
                        menuAlignment: GlassMenuAlignment.topLeft,
                        autoAdjustToScreen: true,
                        menuPadding: const EdgeInsets.all(12),
                        items: _mediumMenuItems(),
                        triggerBuilder: (ctx, toggle) => GlassButton.custom(
                          width: 44,
                          height: 44,
                          useOwnLayer: true,
                          quality: GlassQuality.premium,
                          shape:
                              const LiquidRoundedSuperellipse(borderRadius: 22),
                          onTap: toggle,
                          child: Icon(
                            CupertinoIcons.ellipsis,
                            size: 20,
                            color: fg,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      GlassMenu(
                        controller: _tallMenuController,
                        quality: GlassQuality.premium,
                        menuAlignment: GlassMenuAlignment.topLeft,
                        autoAdjustToScreen: true,
                        menuPadding: const EdgeInsets.all(12),
                        items: _tallMenuItems(),
                        triggerBuilder: (ctx, toggle) => GlassButton.custom(
                          width: 106,
                          height: 44,
                          useOwnLayer: true,
                          quality: GlassQuality.premium,
                          shape:
                              const LiquidRoundedSuperellipse(borderRadius: 22),
                          onTap: toggle,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(CupertinoIcons.line_horizontal_3,
                                  size: 16, color: fg),
                              const SizedBox(width: 6),
                              Text(
                                'Tall (8)',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: fg,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      CupertinoButton(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 6),
                        minimumSize: Size.zero,
                        color: cardBg,
                        borderRadius: BorderRadius.circular(14),
                        onPressed: _triggerRapidReopen,
                        child: Text(
                          'Reopen',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: fg,
                          ),
                        ),
                      ),
                      const Spacer(),
                      GlassMorphTrigger(
                        builder: (ctx, anchor) {
                          _sheetAnchor = anchor;
                          return GlassButton.custom(
                            width: 86,
                            height: 44,
                            useOwnLayer: true,
                            quality: GlassQuality.premium,
                            shape: const LiquidRoundedSuperellipse(
                                borderRadius: 22),
                            onTap: () => _openMorphedSheet(context, anchor),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                    CupertinoIcons
                                        .arrow_up_left_arrow_down_right,
                                    size: 14,
                                    color: fg),
                                const SizedBox(width: 4),
                                Text(
                                  'Sheet',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: fg,
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // High-contrast refraction stripes right under the menus
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: _RefractionStripeCard(
                    isLight: _isLight,
                    subtitle: 'Last: $_lastAction',
                  ),
                ),

                const Spacer(),

                // Sheet sideways toggle + tab bar dragVelocityThinning controls
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Text(
                              'dragVelocityThinning: ${_dragVelocityThinning.toStringAsFixed(2)}',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                fontFamily: 'Menlo',
                                color: fg,
                              ),
                            ),
                            const Spacer(),
                            SizedBox(
                              width: 124,
                              child: CupertinoSlidingSegmentedControl<bool>(
                                groupValue: _fiveTabs,
                                children: const {
                                  false: Text('2 Tabs',
                                      style: TextStyle(fontSize: 11)),
                                  true: Text('5 Tabs',
                                      style: TextStyle(fontSize: 11)),
                                },
                                onValueChanged: (v) {
                                  if (v != null) {
                                    setState(() {
                                      _fiveTabs = v;
                                      if (!v && _selectedTab > 1) {
                                        _selectedTab = 0;
                                      }
                                    });
                                  }
                                },
                              ),
                            ),
                          ],
                        ),
                        CupertinoSlider(
                          value: _dragVelocityThinning,
                          min: 0.0,
                          max: 0.5,
                          onChanged: (v) =>
                              setState(() => _dragVelocityThinning = v),
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            for (final preset in const [
                              (0.0, '0.00 Native'),
                              (0.14, '0.14'),
                              (0.25, '0.25'),
                              (0.40, '0.40'),
                            ])
                              CupertinoButton(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 4),
                                minimumSize: Size.zero,
                                color:
                                    (_dragVelocityThinning - preset.$1).abs() <
                                            0.01
                                        ? CupertinoColors.activeBlue
                                        : fg.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(10),
                                onPressed: () => setState(
                                    () => _dragVelocityThinning = preset.$1),
                                child: Text(
                                  preset.$2,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: (_dragVelocityThinning - preset.$1)
                                                .abs() <
                                            0.01
                                        ? CupertinoColors.white
                                        : fg,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'morphFollowsFingerSideways',
                                style: TextStyle(fontSize: 12, color: subFg),
                              ),
                            ),
                            CupertinoSwitch(
                              value: _followsSideways,
                              onChanged: (v) =>
                                  setState(() => _followsSideways = v),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSliverTab() {
    final fg = _isLight ? CupertinoColors.black : CupertinoColors.white;
    final subFg = fg.withValues(alpha: 0.6);
    final surfaceStyle =
        _sliverSolid ? GlassSurfaceStyle.solid : GlassSurfaceStyle.glass;

    const icons = [
      CupertinoIcons.person_fill,
      CupertinoIcons.star_fill,
      CupertinoIcons.bell_fill,
      CupertinoIcons.bookmark_fill,
      CupertinoIcons.folder_fill,
      CupertinoIcons.paperplane_fill,
      CupertinoIcons.gear_solid,
      CupertinoIcons.heart_fill,
    ];

    Widget rowBuilder(BuildContext context, int i) => GlassListTile(
          leading: Icon(icons[i % icons.length], size: 20),
          title: Text('Employee ${i + 1}'),
          subtitle: _sliverFixedExtent
              ? null
              : Text('Department ${(i % 5) + 1} · Row #$i'),
          trailing: GlassListTile.chevron,
          onTap: () => setState(() => _lastAction = 'Row ${i + 1}'),
        );

    Widget primarySliver = _sliverFixedExtent
        ? SliverGlassGroupedSection.fixedExtent(
            itemExtent: 50,
            itemCount: 100,
            surfaceStyle: surfaceStyle,
            quality: GlassQuality.premium,
            dividerIndent: 52,
            header: const Text('EMPLOYEES · 100 ROWS (FIXED)'),
            footer: const Text(
                '100 rows built lazily via SliverGlassGroupedSection.fixedExtent'),
            itemBuilder: rowBuilder,
          )
        : SliverGlassGroupedSection.builder(
            itemCount: 100,
            surfaceStyle: surfaceStyle,
            quality: GlassQuality.premium,
            dividerIndent: 52,
            header: const Text('EMPLOYEES · 100 ROWS'),
            footer: const Text(
                '100 rows built lazily via SliverGlassGroupedSection.builder'),
            itemBuilder: rowBuilder,
          );

    if (_sliverTranslucent) {
      primarySliver = SliverOpacity(opacity: 0.6, sliver: primarySliver);
    }

    Widget scrollView = CustomScrollView(
      controller: _sliverScroll,
      slivers: [
        SliverToBoxAdapter(
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
              child: Column(
                children: [
                  Text(
                    'SliverGlassGroupedSection',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: fg,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    alignment: WrapAlignment.center,
                    children: [
                      _chip('Glass', !_sliverSolid,
                          () => setState(() => _sliverSolid = false)),
                      _chip('Solid', _sliverSolid,
                          () => setState(() => _sliverSolid = true)),
                      _chip('Builder', !_sliverFixedExtent,
                          () => setState(() => _sliverFixedExtent = false)),
                      _chip('Fixed', _sliverFixedExtent,
                          () => setState(() => _sliverFixedExtent = true)),
                      _chip(
                        'Layer',
                        _sliverInsideLayer,
                        () => setState(
                            () => _sliverInsideLayer = !_sliverInsideLayer),
                      ),
                      _chip(
                        'α=0.6',
                        _sliverTranslucent,
                        () => setState(
                            () => _sliverTranslucent = !_sliverTranslucent),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'style=${surfaceStyle.name} · mode=${_sliverFixedExtent ? 'fixed' : 'builder'} · parentLayer=$_sliverInsideLayer',
                    style: TextStyle(
                        fontSize: 10, fontFamily: 'Menlo', color: subFg),
                  ),
                ],
              ),
            ),
          ),
        ),
        primarySliver,
        SliverGlassGroupedSection.builder(
          itemCount: 3,
          surfaceStyle: surfaceStyle,
          quality: GlassQuality.premium,
          header: const Text('SUMMARY'),
          itemBuilder: (ctx, i) => GlassListTile(
            title: Text(const [
              'Total rows: 100',
              'Style: Inset Grouped',
              'Flutter Parity Harness',
            ][i]),
          ),
        ),
        const SliverToBoxAdapter(child: SizedBox(height: 120)),
      ],
    );

    if (_sliverInsideLayer) {
      scrollView = AdaptiveLiquidGlassLayer(
        quality: GlassQuality.premium,
        child: scrollView,
      );
    }

    return Stack(
      children: [
        if (!_sliverSolid)
          Positioned.fill(child: _ParityBackdrop(mode: _bgMode)),
        scrollView,
      ],
    );
  }

  Widget _chip(String label, bool active, VoidCallback onTap) {
    final fg = _isLight ? CupertinoColors.black : CupertinoColors.white;
    return CupertinoButton(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      minimumSize: Size.zero,
      color: active ? CupertinoColors.activeBlue : fg.withValues(alpha: 0.14),
      borderRadius: BorderRadius.circular(12),
      onPressed: onTap,
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: active ? CupertinoColors.white : fg,
        ),
      ),
    );
  }

  Widget _buildFillerTab(String title, IconData icon, Color accent) {
    final fg = _isLight ? CupertinoColors.black : CupertinoColors.white;
    return Stack(
      children: [
        Positioned.fill(child: _ParityBackdrop(mode: _bgMode)),
        Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 48, color: accent),
              const SizedBox(height: 12),
              Text(
                title,
                style: TextStyle(
                    fontSize: 28, fontWeight: FontWeight.w700, color: fg),
              ),
              const SizedBox(height: 6),
              Text(
                'Scrub the tab bar pill below to inspect drag jelly',
                style:
                    TextStyle(fontSize: 14, color: fg.withValues(alpha: 0.7)),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ParityBackdrop extends StatelessWidget {
  const _ParityBackdrop({required this.mode});

  final _BackdropMode mode;

  @override
  Widget build(BuildContext context) {
    final gradient = switch (mode) {
      _BackdropMode.dark => const LinearGradient(
          colors: [Color(0xFF080D1F), Color(0xFF142140)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      _BackdropMode.light => const LinearGradient(
          colors: [Color(0xFFF0F2FA), Color(0xFFD9E3F5)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      _BackdropMode.vivid => const LinearGradient(
          colors: [Color(0xFF1447AD), Color(0xFFB82E85), Color(0xFFF28C2E)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
    };
    final bandAlpha = mode == _BackdropMode.light ? 0.45 : 0.35;
    return Stack(
      children: [
        DecoratedBox(
          decoration: BoxDecoration(gradient: gradient),
          child: const SizedBox.expand(),
        ),
        Align(
          alignment: Alignment.bottomCenter,
          child: SizedBox(
            height: 110,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                    child: ColoredBox(
                        color: CupertinoColors.systemCyan
                            .withValues(alpha: bandAlpha))),
                Expanded(
                    child: ColoredBox(
                        color: CupertinoColors.systemIndigo
                            .withValues(alpha: bandAlpha))),
                Expanded(
                    child: ColoredBox(
                        color: CupertinoColors.systemPink
                            .withValues(alpha: bandAlpha))),
                Expanded(
                    child: ColoredBox(
                        color: CupertinoColors.systemOrange
                            .withValues(alpha: bandAlpha))),
                Expanded(
                    child: ColoredBox(
                        color: CupertinoColors.systemMint
                            .withValues(alpha: bandAlpha))),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _RefractionStripeCard extends StatelessWidget {
  const _RefractionStripeCard({required this.isLight, required this.subtitle});

  final bool isLight;
  final String subtitle;

  static const _colors = [
    CupertinoColors.systemRed,
    CupertinoColors.systemOrange,
    CupertinoColors.systemYellow,
    CupertinoColors.systemGreen,
    CupertinoColors.systemMint,
    CupertinoColors.systemCyan,
    CupertinoColors.systemBlue,
    CupertinoColors.systemPurple,
  ];

  @override
  Widget build(BuildContext context) {
    final fg = isLight ? CupertinoColors.black : CupertinoColors.white;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isLight
            ? CupertinoColors.white.withValues(alpha: 0.78)
            : CupertinoColors.black.withValues(alpha: 0.42),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'OPENING WARP & REFRACTION BACKDROP',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              fontFamily: 'Menlo',
              color: fg.withValues(alpha: 0.75),
            ),
          ),
          const SizedBox(height: 6),
          for (var i = 0; i < 8; i++) ...[
            Row(
              children: [
                Container(
                  width: 44,
                  height: 18,
                  decoration: BoxDecoration(
                    color: _colors[i % _colors.length],
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Line ${i + 1} — High-contrast edge grid ABCDEF 012345',
                    maxLines: 1,
                    overflow: TextOverflow.clip,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      fontFamily: 'Menlo',
                      color: fg,
                    ),
                  ),
                ),
              ],
            ),
            if (i < 7) const SizedBox(height: 6),
          ],
          const SizedBox(height: 6),
          Text(
            subtitle,
            style: TextStyle(
              fontSize: 11,
              fontFamily: 'Menlo',
              color: fg.withValues(alpha: 0.6),
            ),
          ),
        ],
      ),
    );
  }
}
