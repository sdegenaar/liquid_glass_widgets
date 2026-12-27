import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../models/takt_models.dart';
import '../theme/takt_theme.dart';
import '../widgets/braun_glyphs.dart';

/// Tab 2 (`Routines`): Signature Braun pastel bento grid scrolling cleanly
/// underneath the floating frosted `GlassTabBar.bottom` (leading with the
/// blush-pink `1.00 hrs` Strength dumbbell card & butter-cream Mobility card
/// from the reference clip).
class TaktRoutinesPage extends StatelessWidget {
  const TaktRoutinesPage({
    super.key,
    this.scrollController,
    required this.palette,
    required this.routines,
    required this.activeRoutineId,
    required this.isTimerRunning,
    required this.onPlayRoutine,
    required this.onOpenRoutine,
    required this.onDuplicateRoutine,
    required this.onDeleteRoutine,
  });

  final ScrollController? scrollController;
  final TaktPalette palette;
  final List<TaktRoutine> routines;
  final String? activeRoutineId;
  final bool isTimerRunning;
  final ValueChanged<TaktRoutine> onPlayRoutine;
  final ValueChanged<TaktRoutine> onOpenRoutine;
  final ValueChanged<TaktRoutine> onDuplicateRoutine;
  final ValueChanged<TaktRoutine> onDeleteRoutine;

  String _totalPlannedHours() {
    final totalMin = routines.fold<int>(0, (sum, r) => sum + r.durationMinutes);
    return (totalMin / 60.0).toStringAsFixed(2);
  }

  /// Presents the fitted [GlassModalSheet] routine builder morphed from [anchor].
  static Future<void> showCreateSheet(
    BuildContext context, {
    required GlassMorphAnchor anchor,
    required TaktPalette palette,
    required ValueChanged<TaktRoutine> onAddRoutine,
  }) {
    return GlassModalSheet.show<void>(
      context: context,
      morphFrom: anchor,
      detents: const {GlassSheetDetent.fitted},
      surfaceStyle: GlassSurfaceStyle.solid,
      builder: (sheetCtx) => _CreateRoutineSheet(
        palette: palette,
        onSubmit: (routine) {
          onAddRoutine(routine);
          Navigator.of(sheetCtx).pop();
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;

    return CustomScrollView(
      controller: scrollController,
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      slivers: [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(20, topInset + 56, 20, 14),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Expanded(
                      child: Text(
                        'Routines',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 34,
                          fontWeight: FontWeight.w700,
                          color: palette.ink,
                          letterSpacing: -0.9,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${_totalPlannedHours()} HRS',
                      style: palette.eyebrow(color: palette.accent),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // ── Editorial schedule strip above the pastel bento grid ──
                _EditorialOverviewCard(
                  palette: palette,
                  routines: routines,
                  onQuickStart: routines.isNotEmpty
                      ? () => onPlayRoutine(routines.first)
                      : null,
                ),
              ],
            ),
          ),
        ),

        // ── Pastel Bento Grid (scrolls right under the floating GlassTabBar)
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 140),
          sliver: SliverGrid(
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 14,
              crossAxisSpacing: 14,
              childAspectRatio: 0.84,
            ),
            delegate: SliverChildBuilderDelegate(
              (context, index) {
                final routine = routines[index];
                final isActive =
                    activeRoutineId == routine.id && isTimerRunning;
                return _PastelRoutineCard(
                  palette: palette,
                  routine: routine,
                  isActive: isActive,
                  onTap: () => onOpenRoutine(routine),
                  onPlayTap: () => onPlayRoutine(routine),
                  onDuplicate: () => onDuplicateRoutine(routine),
                  onDelete: routines.length > 1
                      ? () => onDeleteRoutine(routine)
                      : null,
                );
              },
              childCount: routines.length,
            ),
          ),
        ),
      ],
    );
  }
}

class _EditorialOverviewCard extends StatelessWidget {
  const _EditorialOverviewCard({
    required this.palette,
    required this.routines,
    this.onQuickStart,
  });

  final TaktPalette palette;
  final List<TaktRoutine> routines;
  final VoidCallback? onQuickStart;

  @override
  Widget build(BuildContext context) {
    final hiitCount =
        routines.where((r) => r.mode == TaktTimerMode.hiit).length;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: palette.hairline),
      ),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: palette.accent,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Strength & Aerobic Base',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: palette.ink,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${routines.length - hiitCount} steady · $hiitCount interval · 100m each',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: palette.secondaryInk,
                  ),
                ),
              ],
            ),
          ),
          if (onQuickStart != null) ...[
            const SizedBox(width: 10),
            GestureDetector(
              onTap: onQuickStart,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                decoration: BoxDecoration(
                  color: palette.recessed,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  'START',
                  style: palette.eyebrow(color: palette.ink),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _PastelRoutineCard extends StatelessWidget {
  const _PastelRoutineCard({
    required this.palette,
    required this.routine,
    required this.isActive,
    required this.onTap,
    required this.onPlayTap,
    required this.onDuplicate,
    this.onDelete,
  });

  final TaktPalette palette;
  final TaktRoutine routine;
  final bool isActive;
  final VoidCallback onTap;
  final VoidCallback onPlayTap;
  final VoidCallback onDuplicate;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final fill = routine.tone.fill(palette.isDark);
    final glyphColor = routine.tone.glyph(palette.isDark);
    final duration = routine.formattedDuration;

    final card = GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        padding: const EdgeInsets.fromLTRB(18, 18, 16, 18),
        decoration: BoxDecoration(
          color: fill,
          borderRadius: BorderRadius.circular(30),
          border: Border.all(
            color: isActive
                ? palette.accent.withValues(alpha: 0.75)
                : glyphColor.withValues(alpha: palette.isDark ? 0.18 : 0.08),
            width: isActive ? 1.8 : 1.0,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top row: signature Braun glyph (left) + circular white Play button (right).
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: BraunRoutineGlyph(
                    kind: routine.glyph,
                    color: glyphColor,
                    size: 34,
                  ),
                ),
                const Spacer(),
                Semantics(
                  button: true,
                  label: isActive
                      ? 'Pause ${routine.title}'
                      : 'Play ${routine.title}',
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      HapticFeedback.lightImpact();
                      onPlayTap();
                    },
                    child: Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: isActive
                            ? palette.accent
                            : (palette.isDark
                                ? const Color(0xFF141417)
                                : CupertinoColors.white),
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: CupertinoColors.black.withValues(
                              alpha: palette.isDark ? 0.30 : 0.07,
                            ),
                            blurRadius: 12,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Icon(
                        isActive
                            ? CupertinoIcons.pause_fill
                            : CupertinoIcons.play_fill,
                        size: 16,
                        color: isActive ? CupertinoColors.white : palette.ink,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Routine title & crisp subtitle.
            Text(
              routine.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: palette.ink,
                letterSpacing: -0.35,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              routine.subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                color: palette.secondaryInk,
              ),
            ),

            const Spacer(),

            // Giant Dieter Rams tabular duration (`1.00 hrs`) peeking through
            // the floating frosted GlassTabBar as you scroll!
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      duration.value,
                      style: palette.tabular(
                        fontSize: 38,
                        fontWeight: FontWeight.w400,
                        letterSpacing: -1.7,
                        height: 1.0,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                Text(
                  duration.unit,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: palette.secondaryInk,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );

    return GlassContextMenu(
      actions: [
        GlassContextMenuAction(
          icon: Icon(
            isActive ? CupertinoIcons.pause_fill : CupertinoIcons.play_fill,
          ),
          onPressed: onPlayTap,
          child: Text(isActive ? 'Pause Routine' : 'Start Routine'),
        ),
        GlassContextMenuAction(
          icon: const Icon(CupertinoIcons.doc_on_doc),
          onPressed: onDuplicate,
          child: const Text('Duplicate'),
        ),
        if (onDelete != null)
          GlassContextMenuAction(
            icon: const Icon(CupertinoIcons.trash),
            isDestructive: true,
            onPressed: onDelete,
            child: const Text('Delete'),
          ),
      ],
      child: card,
    );
  }
}

/// Fitted modal sheet for creating a new pastel routine block.
/// Uses `surfaceStyle: GlassSurfaceStyle.solid` on the parent sheet so all
/// nested inputs, steppers, and buttons inherit clean shader-free wells.
class _CreateRoutineSheet extends StatefulWidget {
  const _CreateRoutineSheet({
    required this.palette,
    required this.onSubmit,
  });

  final TaktPalette palette;
  final ValueChanged<TaktRoutine> onSubmit;

  @override
  State<_CreateRoutineSheet> createState() => _CreateRoutineSheetState();
}

class _CreateRoutineSheetState extends State<_CreateRoutineSheet> {
  final TextEditingController _nameController = TextEditingController();
  int _durationMinutes = 30;
  TaktCardTone _tone = TaktCardTone.blush;
  TaktGlyphKind _glyph = TaktGlyphKind.dumbbell;
  TaktTimerMode _mode = TaktTimerMode.countdown;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _save() {
    final trimmed = _nameController.text.trim();
    final title = trimmed.isEmpty ? '${_glyph.label} Block' : trimmed;
    widget.onSubmit(
      TaktRoutine(
        id: 'custom_${DateTime.now().microsecondsSinceEpoch}',
        title: title,
        subtitle: _mode == TaktTimerMode.hiit
            ? '40s Work · 20s Rest'
            : 'Custom Session',
        durationMinutes: _durationMinutes,
        glyph: _glyph,
        tone: _tone,
        mode: _mode,
        workSeconds: 40,
        restSeconds: 20,
        rounds: (_durationMinutes).clamp(4, 20),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 8, 20, 20 + bottomInset),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(
                'New Routine',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: p.ink,
                  letterSpacing: -0.5,
                ),
              ),
              const Spacer(),
              GlassIconButton(
                icon: const Icon(CupertinoIcons.xmark),
                semanticLabel: 'Close',
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
          const SizedBox(height: 16),

          GlassTextField(
            controller: _nameController,
            placeholder: 'Routine name (e.g. Kettlebell Flow)',
            textCapitalization: TextCapitalization.words,
          ),
          const SizedBox(height: 16),

          // Duration stepper row.
          Row(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('DURATION', style: p.eyebrow()),
                  const SizedBox(height: 2),
                  Text(
                    '$_durationMinutes min',
                    style: p.tabular(fontSize: 22, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
              const Spacer(),
              GlassStepper(
                value: _durationMinutes.toDouble(),
                min: 5,
                max: 120,
                step: 5,
                onChanged: (v) => setState(() => _durationMinutes = v.round()),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Mode toggle.
          GlassSegmentedControl(
            selectedIndex: _mode == TaktTimerMode.hiit ? 1 : 0,
            onSegmentSelected: (i) => setState(
              () =>
                  _mode = i == 1 ? TaktTimerMode.hiit : TaktTimerMode.countdown,
            ),
            segments: const [
              GlassSegment(label: 'Countdown'),
              GlassSegment(label: 'Intervals'),
            ],
          ),
          const SizedBox(height: 16),

          // Pastel card finish picker.
          Text('CARD FINISH', style: p.eyebrow()),
          const SizedBox(height: 6),
          GlassPalettePicker<TaktCardTone>(
            style: GlassPaletteStyle.palette,
            value: _tone,
            onChanged: (t) => setState(() => _tone = t),
            options: [
              for (final t in TaktCardTone.all)
                GlassPaletteOption.color(
                  value: t,
                  color: t.glyph(false),
                  semanticLabel: t.name,
                ),
            ],
          ),
          const SizedBox(height: 12),

          // Glyph selector.
          Text('INSTRUMENT GLYPH', style: p.eyebrow()),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final kind in TaktGlyphKind.values)
                GestureDetector(
                  onTap: () => setState(() => _glyph = kind),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: _glyph == kind ? _tone.fill(p.isDark) : p.recessed,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: _glyph == kind
                            ? _tone.glyph(p.isDark)
                            : const Color(0x00000000),
                        width: 1.5,
                      ),
                    ),
                    child: Center(
                      child: BraunRoutineGlyph(
                        kind: kind,
                        color: _glyph == kind
                            ? _tone.glyph(p.isDark)
                            : p.secondaryInk,
                        size: 24,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 22),

          GlassButton.custom(
            size: GlassButtonSize.large,
            style: GlassButtonStyle.prominent,
            tintColor: p.accent,
            onTap: _save,
            child: const Text(
              'Add Routine',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
