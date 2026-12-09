import 'package:flutter/cupertino.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

/// Interactive parity harness for testing:
///   1. [GlassEditMenu] (`UIEditMenuInteraction`) — `GlassEditMenu.builder`,
///      `GlassEditMenu.adaptiveBuilder` (side-by-side with native iOS 27
///      `SystemContextMenu`), `SelectableRegion`, `menu` vs `paginate`,
///      horizontal finger-scrub, Light/Dark, and LTR/RTL.
///   2. Back-button long-press navigation history menu (`UINavigationBar`) —
///      4-deep [GlassNavigationStack] with live [GlassNavigationPath] readout,
///      instant tap pop, `600 ms` hold + tap, and continuous hold-glide-pop.
///
/// Run on iOS 27 Simulator or physical iPhone:
/// ```bash
/// cd example
/// flutter run -t lib/harnesses/edit_and_back_parity_harness.dart
/// ```
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await LiquidGlassWidgets.initialize();
  runApp(
    LiquidGlassWidgets.wrap(
      adaptiveQuality: false,
      child: const EditAndBackParityHarnessApp(),
    ),
  );
}

/// Root widget for the interactive edit-menu and back-history parity harness.
class EditAndBackParityHarnessApp extends StatefulWidget {
  /// Creates the harness root.
  const EditAndBackParityHarnessApp({super.key});

  @override
  State<EditAndBackParityHarnessApp> createState() =>
      _EditAndBackParityHarnessAppState();
}

class _EditAndBackParityHarnessAppState
    extends State<EditAndBackParityHarnessApp> {
  int _tabIndex = 0;
  bool _isDark = false;
  bool _isRtl = false;
  GlassEditMenuOverflowMode _overflowMode = GlassEditMenuOverflowMode.menu;

  @override
  Widget build(BuildContext context) {
    final brightness = _isDark ? Brightness.dark : Brightness.light;
    return GlassTheme(
      data: GlassThemeData.ios27(),
      child: CupertinoApp(
        debugShowCheckedModeBanner: false,
        theme: CupertinoThemeData(brightness: brightness),
        home: Directionality(
          textDirection: _isRtl ? TextDirection.rtl : TextDirection.ltr,
          child: Stack(
            children: [
              Positioned.fill(
                child: IndexedStack(
                  index: _tabIndex,
                  children: [
                    _EditMenuTab(
                      isDark: _isDark,
                      isRtl: _isRtl,
                      overflowMode: _overflowMode,
                      onToggleDark: () => setState(() => _isDark = !_isDark),
                      onToggleRtl: () => setState(() => _isRtl = !_isRtl),
                      onOverflowModeChanged: (mode) =>
                          setState(() => _overflowMode = mode),
                    ),
                    _BackHistoryTab(
                      isDark: _isDark,
                      isRtl: _isRtl,
                      onToggleDark: () => setState(() => _isDark = !_isDark),
                      onToggleRtl: () => setState(() => _isRtl = !_isRtl),
                    ),
                  ],
                ),
              ),
              Positioned(
                left: 16,
                right: 16,
                bottom: 0,
                child: SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: GlassTabBar.bottom(
                      selectedIndex: _tabIndex,
                      onTabSelected: (index) =>
                          setState(() => _tabIndex = index),
                      tabs: const [
                        GlassTab(
                          icon: Icon(CupertinoIcons.text_cursor),
                          label: 'Edit Menu',
                        ),
                        GlassTab(
                          icon: Icon(CupertinoIcons.back),
                          label: 'Back History',
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Widget _wallpaperBackground(bool isDark) {
  return DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: isDark
            ? const [
                Color(0xFF142457),
                Color(0xFF3D1A5C),
                Color(0xFF0F3847),
              ]
            : const [
                Color(0xFFB8DBFF),
                Color(0xFFF5CCEB),
                Color(0xFFC7F0D6),
              ],
      ),
    ),
  );
}

// =============================================================================
// Tab 1: GlassEditMenu Interactive Playground
// =============================================================================

class _EditMenuTab extends StatefulWidget {
  const _EditMenuTab({
    required this.isDark,
    required this.isRtl,
    required this.overflowMode,
    required this.onToggleDark,
    required this.onToggleRtl,
    required this.onOverflowModeChanged,
  });

  final bool isDark;
  final bool isRtl;
  final GlassEditMenuOverflowMode overflowMode;
  final VoidCallback onToggleDark;
  final VoidCallback onToggleRtl;
  final ValueChanged<GlassEditMenuOverflowMode> onOverflowModeChanged;

  @override
  State<_EditMenuTab> createState() => _EditMenuTabState();
}

class _EditMenuTabState extends State<_EditMenuTab> {
  final _glassFieldController = TextEditingController(
    text: 'Select any word here to test GlassEditMenu',
  );
  final _nativeFieldController = TextEditingController(
    text: 'Select here for native iOS SystemContextMenu',
  );
  final _focusNode = FocusNode();
  bool _showStandalone = false;
  String _lastAction = 'None yet';

  @override
  void dispose() {
    _glassFieldController.dispose();
    _nativeFieldController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _record(String action) {
    setState(() => _lastAction = action);
  }

  @override
  Widget build(BuildContext context) {
    final fg = widget.isDark ? CupertinoColors.white : CupertinoColors.black;
    final subFg = widget.isDark
        ? CupertinoColors.white.withValues(alpha: 0.7)
        : CupertinoColors.black.withValues(alpha: 0.6);

    return Stack(
      children: [
        GlassScaffold(
          background: _wallpaperBackground(widget.isDark),
          appBar: GlassAppBar(
            title: const Text('GlassEditMenu'),
            actions: [
              GlassButton(
                icon: Icon(
                  widget.isDark ? CupertinoIcons.sun_max : CupertinoIcons.moon,
                ),
                width: 40,
                height: 40,
                label: 'Toggle theme',
                onTap: widget.onToggleDark,
              ),
              const SizedBox(width: 8),
              GlassButton.custom(
                width: 44,
                height: 40,
                onTap: widget.onToggleRtl,
                child: Center(
                  child: Text(
                    widget.isRtl ? 'RTL' : 'LTR',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: fg,
                    ),
                  ),
                ),
              ),
            ],
          ),
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 60, 16, 110),
              children: [
                GlassSegmentedControl(
                  segments: const [
                    GlassSegment(label: 'Menu Overflow'),
                    GlassSegment(label: 'Paginate'),
                  ],
                  selectedIndex:
                      widget.overflowMode == GlassEditMenuOverflowMode.menu
                          ? 0
                          : 1,
                  onSegmentSelected: (idx) => widget.onOverflowModeChanged(
                    idx == 0
                        ? GlassEditMenuOverflowMode.menu
                        : GlassEditMenuOverflowMode.paginate,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  '1. Flutter GlassEditMenu (forced on iOS via .editableText)',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: subFg,
                  ),
                ),
                const SizedBox(height: 8),
                GlassTextField(
                  controller: _glassFieldController,
                  contextMenuBuilder: (context, state) =>
                      GlassEditMenu.editableText(
                    editableTextState: state,
                    overflowMode: widget.overflowMode,
                    extraItems: [
                      GlassEditMenuItem(
                        label: 'Look Up',
                        onPressed: () {
                          _record('Look Up');
                          state.hideToolbar();
                        },
                      ),
                      GlassEditMenuItem(
                        label: 'Translate',
                        onPressed: () {
                          _record('Translate');
                          state.hideToolbar();
                        },
                      ),
                      GlassEditMenuItem(
                        label: 'Share…',
                        onPressed: () {
                          _record('Share…');
                          state.hideToolbar();
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  '2. Default adaptiveBuilder (native iOS 27 SystemContextMenu)',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: subFg,
                  ),
                ),
                const SizedBox(height: 8),
                GlassTextField(
                  controller: _nativeFieldController,
                ),
                const SizedBox(height: 20),
                Text(
                  '3. Read-only SelectableRegion (selectableRegionBuilder)',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: subFg,
                  ),
                ),
                const SizedBox(height: 8),
                GlassContainer(
                  padding: const EdgeInsets.all(14),
                  child: SelectableRegion(
                    focusNode: _focusNode,
                    selectionControls: cupertinoTextSelectionHandleControls,
                    contextMenuBuilder: GlassEditMenu.selectableRegionBuilder,
                    child: Text(
                      'Long-press any word in this paragraph to inspect GlassEditMenu on non-editable text.',
                      style: TextStyle(fontSize: 15, color: fg),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  '4. Standalone 7-action pill (scrub, tap >, test Esc)',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: subFg,
                  ),
                ),
                const SizedBox(height: 8),
                GlassButton.custom(
                  height: 48,
                  shape: const LiquidRoundedSuperellipse(borderRadius: 16),
                  onTap: () =>
                      setState(() => _showStandalone = !_showStandalone),
                  child: Center(
                    child: Text(
                      _showStandalone
                          ? 'Hide Standalone GlassEditMenu'
                          : 'Show Standalone GlassEditMenu',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: fg,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Center(
                  child: Text(
                    'Last action: $_lastAction',
                    style: TextStyle(fontSize: 14, color: subFg),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (_showStandalone)
          Positioned.fill(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final centerX = constraints.maxWidth / 2.0;
                final anchorY = constraints.maxHeight * 0.56;
                return GlassEditMenu(
                  overflowMode: widget.overflowMode,
                  anchors: TextSelectionToolbarAnchors(
                    primaryAnchor: Offset(centerX, anchorY),
                    secondaryAnchor: Offset(centerX, anchorY + 40),
                  ),
                  onDismiss: () => setState(() => _showStandalone = false),
                  items: [
                    GlassEditMenuItem(
                      label: 'Cut',
                      onPressed: () {
                        _record('Cut');
                        setState(() => _showStandalone = false);
                      },
                    ),
                    GlassEditMenuItem(
                      label: 'Copy',
                      onPressed: () {
                        _record('Copy');
                        setState(() => _showStandalone = false);
                      },
                    ),
                    GlassEditMenuItem(
                      label: 'Paste',
                      onPressed: () {
                        _record('Paste');
                        setState(() => _showStandalone = false);
                      },
                    ),
                    GlassEditMenuItem(
                      label: 'Select All',
                      onPressed: () {
                        _record('Select All');
                        setState(() => _showStandalone = false);
                      },
                    ),
                    GlassEditMenuItem(
                      label: 'Look Up',
                      onPressed: () {
                        _record('Look Up');
                        setState(() => _showStandalone = false);
                      },
                    ),
                    GlassEditMenuItem(
                      label: 'Translate',
                      onPressed: () {
                        _record('Translate');
                        setState(() => _showStandalone = false);
                      },
                    ),
                    GlassEditMenuItem(
                      label: 'Share…',
                      onPressed: () {
                        _record('Share…');
                        setState(() => _showStandalone = false);
                      },
                    ),
                  ],
                );
              },
            ),
          ),
      ],
    );
  }
}

// =============================================================================
// Tab 2: Back-Button Long-Press Navigation History Menu Playground
// =============================================================================

class _BackHistoryTab extends StatefulWidget {
  const _BackHistoryTab({
    required this.isDark,
    required this.isRtl,
    required this.onToggleDark,
    required this.onToggleRtl,
  });

  final bool isDark;
  final bool isRtl;
  final VoidCallback onToggleDark;
  final VoidCallback onToggleRtl;

  @override
  State<_BackHistoryTab> createState() => _BackHistoryTabState();
}

class _BackHistoryTabState extends State<_BackHistoryTab> {
  final GlassNavigationPath _path =
      GlassNavigationPath(['Settings', 'General', 'About']);

  @override
  void dispose() {
    _path.dispose();
    super.dispose();
  }

  void _pushAll() {
    _path.popToRoot();
    _path.append('Settings');
    _path.append('General');
    _path.append('About');
  }

  Widget _buildScreen(BuildContext context, String title, int depth) {
    final fg = widget.isDark ? CupertinoColors.white : CupertinoColors.black;
    final subFg = widget.isDark
        ? CupertinoColors.white.withValues(alpha: 0.72)
        : CupertinoColors.black.withValues(alpha: 0.62);
    const nextTitles = <int, String>{
      0: 'Settings',
      1: 'General',
      2: 'About',
      3: 'Legal',
    };
    final next = nextTitles[depth];

    return GlassScaffold(
      background: _wallpaperBackground(widget.isDark),
      appBar: GlassAppBar.pinned(
        title: Text(title),
        actions: [
          GlassBarItem.icon(
            id: 'theme',
            icon: Icon(
              widget.isDark ? CupertinoIcons.sun_max : CupertinoIcons.moon,
            ),
            label: 'Toggle theme',
            onTap: widget.onToggleDark,
          ),
          GlassBarItem.text(
            id: 'dir',
            title: widget.isRtl ? 'RTL' : 'LTR',
            onTap: widget.onToggleRtl,
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 110),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                  color: fg,
                ),
              ),
              const SizedBox(height: 8),
              ListenableBuilder(
                listenable: _path,
                builder: (context, _) => Text(
                  'Depth $depth • Path: [${[
                    'Home',
                    ..._path.elements
                  ].join(' → ')}]',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 14, color: subFg),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                depth == 0
                    ? 'You are at the root screen.\nPush deeper to test back-button long-press history.'
                    : '• Tap < to pop 1 level immediately\n'
                        '• Hold < for 600 ms & lift to pick an ancestor\n'
                        '• Hold < for 600 ms & glide down onto a row to jump in one gesture',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 15, height: 1.45, color: fg),
              ),
              const SizedBox(height: 28),
              if (next != null)
                GlassButton.custom(
                  height: 48,
                  shape: const LiquidRoundedSuperellipse(borderRadius: 16),
                  onTap: () => _path.append(next),
                  child: Center(
                    child: Text(
                      'Push "$next"',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: fg,
                      ),
                    ),
                  ),
                ),
              if (depth < 3) ...[
                const SizedBox(height: 12),
                GlassButton.custom(
                  height: 48,
                  shape: const LiquidRoundedSuperellipse(borderRadius: 16),
                  onTap: _pushAll,
                  child: Center(
                    child: Text(
                      'Jump to Depth 3 (Home → Settings → General → About)',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: fg,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return GlassNavigationStack(
      path: _path,
      root: Builder(builder: (context) => _buildScreen(context, 'Home', 0)),
      destinations: {
        String: (context, value) {
          final title = value as String;
          final depth = switch (title) {
            'Settings' => 1,
            'General' => 2,
            'About' => 3,
            _ => 4,
          };
          return _buildScreen(context, title, depth);
        },
      },
    );
  }
}
