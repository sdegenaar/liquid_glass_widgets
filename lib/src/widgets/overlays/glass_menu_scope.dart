// ignore_for_file: public_member_api_docs

import 'dart:async' show scheduleMicrotask;

import 'package:flutter/widgets.dart';

/// Implemented by interactive multi-cell menu rows (such as
/// `GlassPalettePicker`) that participate in a hosting menu's continuous
/// press-and-slide glide gesture (`GlassMenu` and `GlassContextMenu`).
abstract interface class GlassMenuGlideTarget {
  /// Updates the hovered cell for [globalPosition].
  ///
  /// Returns `true` when [globalPosition] falls inside this target's interactive
  /// area so the hosting menu suppresses its full-row selection pill.
  bool handleGlidePosition(Offset globalPosition);

  /// Commits the currently hovered cell, if any.
  ///
  /// Returns `true` when an option was activated.
  bool commitGlideSelection();

  /// Clears any transient hover/scrub highlight without committing.
  void clearGlideSelection();
}

/// Lightweight per-menu registry connecting a hosting menu's pointer/glide
/// handlers with embedded [GlassMenuGlideTarget] rows.
///
/// Allocates zero per-frame objects: targets register on mount/dependency
/// change and unregister on dispose.
class GlassMenuGlideRegistry {
  final List<GlassMenuGlideTarget> _targets = <GlassMenuGlideTarget>[];
  GlassMenuGlideTarget? _activeTarget;
  bool _pointerUpHandled = false;
  bool _tapHandled = false;

  /// Whether the hosting menu already handled the current pointer-up dispatch
  /// via [commitGlide], preventing a duplicate [GestureDetector.onTap] on the
  /// same event.
  bool get pointerUpHandled => _pointerUpHandled;

  /// Whether a child cell already handled the current pointer-up dispatch via
  /// its own [GestureDetector.onTap] ([markTapHandled]).
  bool get tapHandled => _tapHandled;

  /// Marks that a child cell already handled the current tap via its own
  /// [GestureDetector.onTap], preventing a trailing global pointer-up route
  /// (e.g. `GlassContextMenu`) from committing the same selection a second time.
  void markTapHandled() {
    _tapHandled = true;
    scheduleMicrotask(() => _tapHandled = false);
  }

  /// Whether any [GlassMenuGlideTarget] is currently registered.
  bool get hasTargets => _targets.isNotEmpty;

  /// Registers [target] to receive glide updates from the hosting menu.
  void register(GlassMenuGlideTarget target) {
    if (!_targets.contains(target)) {
      _targets.add(target);
    }
  }

  /// Unregisters [target] when it unmounts or leaves the menu scope.
  void unregister(GlassMenuGlideTarget target) {
    _targets.remove(target);
    if (identical(_activeTarget, target)) {
      _activeTarget = null;
    }
  }

  /// Routes [globalPosition] to registered targets.
  ///
  /// Returns `true` if a target claimed the pointer position (indicating the
  /// menu should suppress its standard full-row hover highlight).
  bool updateGlide(Offset globalPosition) {
    if (_targets.isEmpty) return false;
    GlassMenuGlideTarget? matched;
    for (var i = 0; i < _targets.length; i++) {
      final target = _targets[i];
      if (target.handleGlidePosition(globalPosition)) {
        matched = target;
      }
    }
    _activeTarget = matched;
    return matched != null;
  }

  /// Commits selection on the active glide target, if any.
  bool commitGlide() {
    if (_tapHandled) {
      clearGlide();
      return false;
    }
    final target = _activeTarget;
    _activeTarget = null;
    if (target == null) {
      clearGlide();
      return false;
    }
    final committed = target.commitGlideSelection();
    if (committed) {
      _pointerUpHandled = true;
      scheduleMicrotask(() => _pointerUpHandled = false);
    }
    clearGlide();
    return committed;
  }

  /// Clears hover state across all registered targets.
  void clearGlide() {
    _activeTarget = null;
    for (var i = 0; i < _targets.length; i++) {
      _targets[i].clearGlideSelection();
    }
  }
}

/// Distance from a row's leading edge to its checkmark, in place of the 16 pt
/// inset of rows without one (iOS 27 `UIMenu`: 21 pt from the platter edge).
const double kGlassMenuCheckmarkInset = 9.0;

/// Width reserved for the checkmark (iOS 27 `UIMenu`: titles start 43 pt from
/// the platter edge instead of 28 pt).
const double kGlassMenuCheckmarkColumnWidth = 22.0;

/// How much further in a row's content starts when its list has a checkmark.
const double kGlassMenuCheckmarkIndent =
    kGlassMenuCheckmarkInset + kGlassMenuCheckmarkColumnWidth - 16.0;

/// Internal scope published by `GlassMenu` and `GlassContextMenu` so embedded
/// controls (such as `GlassPalettePicker`) can detect menu context, dismiss the
/// menu on selection, and participate in continuous finger-scrubbing gestures.
class GlassMenuScope extends InheritedWidget {
  const GlassMenuScope({
    super.key,
    required this.closeMenu,
    required this.isInteractive,
    required this.glideRegistry,
    this.hasCheckmarks = false,
    required super.child,
  });

  /// Dismisses the enclosing menu.
  final VoidCallback closeMenu;

  /// Whether this subtree is the live interactive menu (false during offstage
  /// measurement passes).
  final bool isInteractive;

  /// Glide registry owned by the enclosing menu, or `null` during offstage
  /// measurement passes.
  final GlassMenuGlideRegistry? glideRegistry;

  /// Whether any row of this list is checked, so every row reserves the
  /// checkmark column.
  final bool hasCheckmarks;

  /// Returns the nearest enclosing [GlassMenuScope], or `null` when outside a
  /// menu.
  static GlassMenuScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<GlassMenuScope>();

  @override
  bool updateShouldNotify(covariant GlassMenuScope oldWidget) =>
      isInteractive != oldWidget.isInteractive ||
      hasCheckmarks != oldWidget.hasCheckmarks ||
      !identical(glideRegistry, oldWidget.glideRegistry);
}
