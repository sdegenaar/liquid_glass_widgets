part of '../glass_modal_sheet.dart';

class _SheetLayout extends StatelessWidget {
  final double interactionScale;
  final bool enableInteractionGlow;
  final Color? glowColor;
  final double glowRadius;
  final double stretch;
  final double interactionStretch;
  final double resistance;
  final double left;
  final double right;
  final double effectiveBottom;
  final double effectiveHeight;
  final double topRadius;
  final double bottomRadius;
  final double colorOpacity;
  final double glassOpacity;
  final bool timedFill;
  final Color effectiveExpandedColor;
  final LiquidGlassSettings effectiveSettings;
  final LiquidGlassSettings fadedSettings;
  final GlassQuality effectiveQuality;
  final bool platformViewBackdrop;
  final Animation<double> saturationAnimation;
  final double expandProgress;
  final PointerDownEventListener onPointerDown;
  final PointerMoveEventListener onPointerMove;
  final PointerUpEventListener onPointerUp;
  final PointerCancelEventListener onPointerCancel;
  final ScrollController scrollController;
  final ValueNotifier<GlassSheetState> currentStateNotifier;
  final double expandProgressValue;

  /// Progress toward the topmost detent; gates inner content scrolling.
  /// Distinct from [expandProgressValue] (the half→full visual crossfade) so
  /// a half-only sheet — whose crossfade stays 0 to keep the glass look —
  /// still scrolls its content once it reaches its max (half) detent.
  final double contentScrollProgress;
  final Widget child;
  final bool showDragIndicator;
  final Color? dragIndicatorColor;
  final String? dragIndicatorSemanticLabel;
  final String? dragIndicatorSemanticHint;
  final double? dragIndicatorWidth;
  final double? dragIndicatorHeight;
  final double? dragIndicatorTopPadding;
  final EdgeInsetsGeometry? padding;
  final bool maintainContentGlass;
  final LiquidGlassSettings? fullStateContentSettings;
  final bool enableTopFade;
  final double topFadeHeight;
  final bool enableSaturationGlow;
  final bool suppressInteractionOnChildren;
  final VoidCallback? onDismiss;
  final GlobalKey contentZoneKey;

  /// Whether the sheet is [GlassSurfaceStyle.solid]: the glass surface goes
  /// dormant under the opaque fill, the touch glow and pulse stay off, and
  /// the content is told it sits on a solid surface.
  final bool solidSurface;

  /// How the content fits a [GlassSheetDetent.fitted] sheet, or null to
  /// fill the sheet.
  final _SheetContentFit? contentFit;

  const _SheetLayout({
    required this.interactionScale,
    required this.enableInteractionGlow,
    this.glowColor,
    required this.glowRadius,
    required this.stretch,
    required this.interactionStretch,
    required this.resistance,
    required this.left,
    required this.right,
    required this.effectiveBottom,
    required this.effectiveHeight,
    required this.topRadius,
    required this.bottomRadius,
    required this.colorOpacity,
    required this.glassOpacity,
    required this.timedFill,
    required this.effectiveExpandedColor,
    required this.effectiveSettings,
    required this.fadedSettings,
    required this.effectiveQuality,
    required this.platformViewBackdrop,
    required this.saturationAnimation,
    required this.expandProgress,
    required this.onPointerDown,
    required this.onPointerMove,
    required this.onPointerUp,
    required this.onPointerCancel,
    required this.scrollController,
    required this.currentStateNotifier,
    required this.expandProgressValue,
    required this.contentScrollProgress,
    required this.child,
    required this.showDragIndicator,
    this.dragIndicatorColor,
    this.dragIndicatorSemanticLabel,
    this.dragIndicatorSemanticHint,
    this.dragIndicatorWidth,
    this.dragIndicatorHeight,
    this.dragIndicatorTopPadding,
    this.padding,
    required this.maintainContentGlass,
    this.fullStateContentSettings,
    required this.enableTopFade,
    required this.topFadeHeight,
    required this.enableSaturationGlow,
    required this.suppressInteractionOnChildren,
    required this.contentZoneKey,
    this.solidSurface = false,
    this.onDismiss,
    this.contentFit,
  });

  @override
  Widget build(BuildContext context) {
    final morphScope = _SheetMorphScope.maybeOf(context);
    final inMorph = morphScope?.inMorph ?? false;
    final morphContentOpacity = morphScope?.contentOpacity ?? 1.0;

    final handleZone = _SheetHandleZone(
      indicatorWidth: dragIndicatorWidth,
      indicatorHeight: dragIndicatorHeight,
      topPadding: dragIndicatorTopPadding,
      color: dragIndicatorColor,
      semanticLabel: dragIndicatorSemanticLabel,
      semanticHint: dragIndicatorSemanticHint,
      onDismiss: onDismiss,
    );

    final contentZone = CupertinoUserInterfaceLevel(
      data: CupertinoUserInterfaceLevelData.elevated,
      child: _SheetContent(
        scrollController: scrollController,
        isFullScreen: contentScrollProgress > _kTopDetentThreshold,
        padding: padding,
        fit: contentFit,
        child: child,
      ),
    );

    return Positioned(
      left: left,
      right: right,
      bottom: effectiveBottom,
      height: effectiveHeight,
      child: Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: onPointerDown,
        onPointerMove: onPointerMove,
        onPointerUp: onPointerUp,
        onPointerCancel: onPointerCancel,
        child: AnimatedBuilder(
          animation: saturationAnimation,
          child: _applyTopFade(contentZone),
          builder: (context, child) {
            final pulseT = saturationAnimation.value;
            final style = GlassThemeHelpers.resolveStyle(context);
            final pulsedSettings = style == GlassStyle.classic
                ? fadedSettings.copyWith(
                    lightIntensity: lerpDouble(
                      fadedSettings.lightIntensity,
                      0.8 * glassOpacity,
                      pulseT,
                    )!,
                    saturation: lerpDouble(
                      fadedSettings.saturation,
                      2.2 * glassOpacity + (1.0 - glassOpacity),
                      pulseT,
                    )!,
                  )
                : fadedSettings;

            final currentTopRadius = topRadius;
            final currentBottomRadius = bottomRadius;

            // A quick swipe can reach full before the fill has faded in.
            // Keep the surface on its fade curve while the content switches
            // independently to its full-state settings below.
            final fillPending = timedFill && colorOpacity < 1.0;
            final contentSettings = (!fillPending &&
                    maintainContentGlass &&
                    expandProgressValue > 0.9)
                ? (fullStateContentSettings ??
                    (style == GlassStyle.classic
                        ? pulsedSettings.copyWith(
                            lightIntensity:
                                pulsedSettings.lightIntensity.clamp(0.4, 1.0),
                            saturation:
                                pulsedSettings.saturation.clamp(1.5, 3.0),
                            blur: pulsedSettings.blur.clamp(15.0, 40.0),
                          )
                        : pulsedSettings))
                : pulsedSettings;

            // Compute dynamic glass visibility for current expansion state.
            final bool isFullyExpanded = expandProgressValue > 0.98;
            // Below full, hold the glass at full strength — including on the way
            // down to dismiss. This previously ramped glassVisibility to 0 over
            // the last stretch of the collapse (glassOpacity × 5), fading the
            // sheet's own surface out as it closed; Apple instead keeps the
            // surface opaque and just slides it off the bottom (only the
            // background dim fades). See discussions #130 / #156.
            final double glassVisibility =
                isFullyExpanded && !maintainContentGlass && !fillPending
                    ? 0.0
                    : 1.0;

            // Fade glass uniformly via settings rather than an Opacity widget.
            final currentSettings = contentSettings.copyWith(
              glassColor: contentSettings.glassColor.withValues(
                alpha: contentSettings.glassColor.a * glassVisibility,
              ),
              blur: contentSettings.blur * glassVisibility,
              frost: contentSettings.frost * glassVisibility,
              thickness: contentSettings.thickness * glassVisibility,
              rimLight: contentSettings.rimLight * glassVisibility,
              rimShade: contentSettings.rimShade * glassVisibility,
              bodyShade: contentSettings.bodyShade * glassVisibility,
            );
            // A solid sheet's opaque fill covers its whole shape, so its glass
            // goes dormant as it does in the morph. Dormant settings keep the
            // same widget tree, so the content stays mounted. The glass fades
            // its child with `visibility`, fill included, so an opaque sheet
            // keeps it at 1 whatever the settings say. Outside the morph it
            // also keeps its drop shadow, as the opaque large detent does and
            // as the morph droplet that lands on it does.
            final LiquidGlassSettings surfaceSettings;
            if (solidSurface) {
              final opaque = currentSettings.copyWith(visibility: 1.0);
              final dormant = SheetMorphGeometry.dormantSurface(opaque);
              surfaceSettings = inMorph
                  ? dormant
                  : dormant.copyWith(shadow: opaque.effectiveShadow);
            } else {
              surfaceSettings = inMorph
                  ? SheetMorphGeometry.dormantSurface(currentSettings)
                  : currentSettings;
            }
            final childSettings =
                (maintainContentGlass && expandProgressValue > 0.9)
                    ? (fullStateContentSettings ?? effectiveSettings)
                    : effectiveSettings;

            final shape = LiquidVerticalRoundedSuperellipse(
              topRadius: currentTopRadius,
              bottomRadius: currentBottomRadius,
            );
            final borderRadius = shape.toBorderRadius();
            final solidFillColor =
                effectiveExpandedColor.withValues(alpha: colorOpacity);
            final bool useSolidFastPath = solidSurface &&
                !inMorph &&
                morphContentOpacity >= 0.999 &&
                solidFillColor.a >= 0.999;

            if (useSolidFastPath) {
              // Fast path for resting solid sheets (#662): bypass AdaptiveGlass
              // (_FrostedFallback / LightweightLiquidGlass / LiquidGlassLayer),
              // _InverseShapeClipper ClipPath, GlassGlow, and
              // GlassControlledOpacity completely. Renders an opaque fill,
              // optional light-mode drop shadow behind the fill (zero
              // saveLayer / ClipPath), and a single contour clip directly
              // around the content. contentZoneKey (GlobalKey) preserves
              // element & scroll state seamlessly across glass <-> solid and
              // morph -> settled handoffs.
              final isDark =
                  GlassTheme.brightnessOf(context) == Brightness.dark;
              final solidShadows = (isDark || borderRadius == BorderRadius.zero)
                  ? const <BoxShadow>[]
                  : surfaceSettings.effectiveShadow;

              final Widget solidInner = Stack(
                children: [
                  Positioned.fill(
                    child: DecoratedBox(
                      key: const Key('glass_modal_sheet_fill'),
                      decoration: BoxDecoration(
                        color: effectiveExpandedColor.withValues(
                          alpha: colorOpacity,
                        ),
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: InheritedLiquidGlass(
                      settings: childSettings,
                      quality: effectiveQuality,
                      hasExplicitSettings: maintainContentGlass &&
                          expandProgressValue > 0.9 &&
                          fullStateContentSettings != null,
                      child: GlassIsolationScope(
                        isolated: true,
                        defaultQuality: effectiveQuality,
                        child: SizedBox.expand(
                          child: child!,
                        ),
                      ),
                    ),
                  ),
                  if (showDragIndicator)
                    Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      height: _kHandleZoneHeight,
                      child: handleZone,
                    ),
                ],
              );

              final Widget clippedSolid;
              if (borderRadius == BorderRadius.zero) {
                clippedSolid = ClipRect(child: solidInner);
              } else if (platformViewBackdrop) {
                clippedSolid = ClipRRect(
                  borderRadius: borderRadius,
                  clipBehavior: Clip.antiAlias,
                  child: solidInner,
                );
              } else {
                clippedSolid = ClipRSuperellipse(
                  borderRadius: borderRadius,
                  clipBehavior: Clip.antiAlias,
                  child: solidInner,
                );
              }

              final Widget solidSurfaceWidget = solidShadows.isEmpty
                  ? clippedSolid
                  : DecoratedBox(
                      key: const Key('glass_modal_sheet_solid_shadow'),
                      decoration: BoxDecoration(
                        borderRadius: borderRadius,
                        boxShadow: solidShadows,
                      ),
                      child: clippedSolid,
                    );

              return GlassModalSheetStateProvider(
                info: SheetStateInfo(
                  state: currentStateNotifier.value,
                  progress: expandProgressValue,
                  isExpanded: expandProgressValue > 0.9,
                  submergedBottom: contentFit != null || effectiveBottom >= 0
                      ? 0.0
                      : -effectiveBottom,
                ),
                child: LiquidStretch(
                  interactionScale: interactionScale,
                  stretch: interactionStretch,
                  resistance: resistance,
                  hitTestBehavior: HitTestBehavior.translucent,
                  suppressInteractionOnChildren: suppressInteractionOnChildren,
                  axis: Axis.vertical,
                  allowPositive: false,
                  allowNegative: true,
                  anchorStretch: false,
                  child: solidSurfaceWidget,
                ),
              );
            }

            final Widget sheetSurfaceContent = Stack(
              children: [
                // 3. Solid fill — inside AdaptiveGlass so it shares
                //    the same SDF mask and clip path. Always rendered
                //    (transparent when colorOpacity≈0) to keep the
                //    Stack structure stable — inserting/removing this
                //    child would shift GlassGlow's slot index, causing
                //    Flutter to tear down its subtree and fire
                //    initState on all child State objects.
                Positioned.fill(
                  child: DecoratedBox(
                    key: const Key('glass_modal_sheet_fill'),
                    decoration: BoxDecoration(
                      color: effectiveExpandedColor.withValues(
                        alpha: inMorph ? 0.0 : colorOpacity,
                      ),
                    ),
                  ),
                ),
                // 4. Glow overlay + content.
                Positioned.fill(
                  child: Builder(builder: (innerContext) {
                    final isDark = GlassTheme.brightnessOf(innerContext) ==
                        Brightness.dark;
                    final outerMaterialize = GlassMaterializeScope.maybeOf(
                      innerContext,
                    );
                    return GlassGlow(
                      glowColor: (!inMorph &&
                              enableInteractionGlow &&
                              glassOpacity > 0.05 &&
                              expandProgress < 0.9)
                          ? (glowColor ??
                              (isDark
                                  ? CupertinoColors.white.withValues(
                                      alpha: GlassDefaults.specularLightAlpha)
                                  : CupertinoColors.black.withValues(
                                      alpha: GlassDefaults.specularDarkAlpha)))
                          : const Color(0x00000000),
                      glowRadius: glowRadius,
                      hitTestBehavior: HitTestBehavior.translucent,
                      pulse: (!inMorph &&
                              !solidSurface &&
                              enableSaturationGlow &&
                              expandProgress < 0.9)
                          ? saturationAnimation.value
                          : 0,
                      child: GlassControlledOpacity(
                        opacity: morphContentOpacity,
                        child: GlassMaterializeScope(
                          glassProgress: morphContentOpacity *
                              (outerMaterialize?.glassProgress ?? 1.0),
                          contentOpacity:
                              outerMaterialize?.contentOpacity ?? 1.0,
                          contentSigma: outerMaterialize?.contentSigma ?? 0.0,
                          child: Stack(
                            children: [
                              Positioned.fill(
                                // Replaces Material(color: transparent) — SizedBox.expand
                                // provides identical visual output for a glass sheet child.
                                // Isolate child glass controls so they don't union into
                                // the sheet container's own blend group.
                                // Provide [currentSettings] via [InheritedLiquidGlass] so
                                // nested glass controls inherit the sheet's active settings
                                // rather than [surfaceSettings] (which is dormant while
                                // [inMorph] is true).
                                child: InheritedLiquidGlass(
                                  settings: childSettings,
                                  quality: effectiveQuality,
                                  hasExplicitSettings: maintainContentGlass &&
                                      expandProgressValue > 0.9 &&
                                      fullStateContentSettings != null,
                                  child: GlassIsolationScope(
                                    isolated: true,
                                    defaultQuality: effectiveQuality,
                                    child: SizedBox.expand(
                                      child: child!,
                                    ),
                                  ),
                                ),
                              ),
                              if (showDragIndicator)
                                Positioned(
                                  top: 0,
                                  left: 0,
                                  right: 0,
                                  height: _kHandleZoneHeight,
                                  child: handleZone,
                                ),
                            ],
                          ),
                        ),
                      ),
                    ); // GlassGlow
                  }), // Builder
                ),
              ],
            );

            return GlassModalSheetStateProvider(
              info: SheetStateInfo(
                state: currentStateNotifier.value,
                progress: expandProgressValue,
                isExpanded: expandProgressValue > 0.9,
                // A fitted sheet measures its content. Content that pads by
                // this distance while the sheet slides away would change its
                // own measured height.
                submergedBottom: contentFit != null || effectiveBottom >= 0
                    ? 0.0
                    : -effectiveBottom,
              ),
              child: LiquidStretch(
                interactionScale: interactionScale,
                stretch: interactionStretch,
                resistance: resistance,
                hitTestBehavior: HitTestBehavior.translucent,
                suppressInteractionOnChildren: suppressInteractionOnChildren,
                axis: Axis.vertical,
                allowPositive: false,
                allowNegative: true,
                anchorStretch:
                    false, // Modal sheets use jelly-follow, not anchored
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    // 1. Empty slot placeholder — kept so the glass surface below
                    //    keeps its element identity (this Stack is sensitive to slot
                    //    shifts re-initing the glass). It used to hold a BoxShadow
                    //    for faux depth, but behind the transparent fill + the
                    //    translucent frost it never read as a drop shadow: it bled
                    //    THROUGH the glass as interior darkening (an inner-shadow /
                    //    vignette), was invisible behind the opaque full state, and
                    //    broke light mode. Apple's glass sheets don't darken their
                    //    interior — removed.
                    Positioned.fill(
                      child: const SizedBox.shrink(
                        key: Key('glass_modal_sheet_shadow_slot'),
                      ),
                    ),
                    // 2. Single unified glass surface — owns the SDF clip,
                    //    solid fill, glow, and content. Consolidating into one
                    //    AdaptiveGlass prevents the dual-stencil fragmentation
                    //    that caused ghosting in Impeller Premium mode.
                    Positioned.fill(
                      child: AdaptiveGlass(
                        shape: shape,
                        settings: surfaceSettings,
                        quality: effectiveQuality,
                        platformViewBackdrop: platformViewBackdrop,
                        useOwnLayer: true,
                        clipBehavior: Clip.antiAlias,
                        // Explicitly clip the sheet's fill, glow, and content
                        // (including nested GlassAppBar / BackdropFilter layers)
                        // to the exact superellipse contour so blur and glow
                        // never bleed past rounded corners (#543). Over a
                        // PlatformView, use ClipRRect so Flutter PR #177551
                        // forwards the clip to the iOS mutator stack.
                        child: platformViewBackdrop
                            ? ClipRRect(
                                borderRadius: shape.toBorderRadius(),
                                clipBehavior: Clip.antiAlias,
                                child: sheetSurfaceContent,
                              )
                            : ClipRSuperellipse(
                                borderRadius: shape.toBorderRadius(),
                                clipBehavior: Clip.antiAlias,
                                child: sheetSurfaceContent,
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _applyTopFade(Widget content) {
    Widget keyed = KeyedSubtree(key: contentZoneKey, child: content);
    // Only a solid sheet wraps its content in InheritedGlassSurfaceStyle. A
    // glass sheet adds no wrapper, because a `glass` value there would
    // override widgets such as GlassReorderableList, which use the inherited
    // style in preference to their own `surfaceStyle`.
    //
    // The wrapper comes and goes when `surfaceStyle` changes at runtime.
    // contentZoneKey is a GlobalKey, so Flutter moves the mounted content
    // under its new parent and the content keeps its State.
    if (solidSurface) {
      keyed = InheritedGlassSurfaceStyle(
        surfaceStyle: GlassSurfaceStyle.solid,
        solidColor:
            effectiveExpandedColor.a > 0 ? effectiveExpandedColor : null,
        child: keyed,
      );
    }
    if (!enableTopFade) return keyed;

    final fadeT = ((expandProgressValue - 0.8) / 0.2).clamp(0.0, 1.0);
    // Omit ShaderMask completely when fadeT == 0 (all peek/half/medium sheets
    // and 80% of drags) to avoid a full-sheet offscreen saveLayer every frame.
    // KeyedSubtree(contentZoneKey) preserves the content Element & scroll state
    // seamlessly when ShaderMask mounts/unmounts across the 0.8 threshold.
    if (fadeT <= 0.001) return keyed;

    return ShaderMask(
      shaderCallback: (Rect bounds) {
        final stop = lerpDouble(0.0, topFadeHeight, fadeT)!;
        final stopFraction =
            bounds.height <= 0.0 ? 0.0 : (stop / bounds.height).clamp(0.0, 1.0);
        return LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: const [
            Color(0x00000000),
            Color(0xFF000000),
          ],
          stops: [0.0, stopFraction],
        ).createShader(bounds);
      },
      blendMode: BlendMode.dstIn,
      child: keyed,
    );
  }
}

// ===========================================================================
// Internal UI Support
// ===========================================================================

class _SheetHandleZone extends StatelessWidget {
  const _SheetHandleZone({
    this.indicatorWidth,
    this.indicatorHeight,
    this.topPadding,
    this.color,
    this.semanticLabel,
    this.semanticHint,
    this.onDismiss,
  });

  final double? indicatorWidth;
  final double? indicatorHeight;
  final double? topPadding;
  final Color? color;
  final String? semanticLabel;
  final String? semanticHint;
  final VoidCallback? onDismiss;

  @override
  Widget build(BuildContext context) {
    final state = GlassModalSheetStateProvider.of(context);
    final isGlass = state != null ? state.progress < 0.9 : true;
    // _UIGrabber measured on iOS 27.0 and 27.3: 60x4pt, 6pt below the top edge.
    final isIos27 = GlassThemeHelpers.resolveStyle(context) == GlassStyle.ios27;

    return RepaintBoundary(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(height: topPadding ?? (isIos27 ? 6.0 : 5.0)),
          _GlassDragIndicator(
            isGlass: isGlass,
            width: indicatorWidth ?? (isIos27 ? 60.0 : 36.0),
            height: indicatorHeight ?? (isIos27 ? 4.0 : 5.0),
            color: color,
            semanticLabel: semanticLabel,
            semanticHint: semanticHint,
            onDismiss: onDismiss,
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

class _GlassDragIndicator extends StatelessWidget {
  const _GlassDragIndicator({
    required this.isGlass,
    required this.width,
    required this.height,
    this.color,
    this.semanticLabel,
    this.semanticHint,
    this.onDismiss,
  });

  final bool isGlass;
  final double width;
  final double height;
  final Color? color;
  final String? semanticLabel;
  final String? semanticHint;
  final VoidCallback? onDismiss;

  @override
  Widget build(BuildContext context) {
    final isDark = GlassTheme.brightnessOf(context) == Brightness.dark;
    // iOS 26: white at 35% in dark mode, black at 20% in light mode
    final defaultColor =
        isDark ? const Color(0x59FFFFFF) : const Color(0x33000000);

    return Semantics(
      label: semanticLabel ?? 'Drag handle',
      hint: semanticHint ?? 'Swipe down to dismiss',
      onTap: onDismiss ?? () => Navigator.maybePop(context),
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: color ?? defaultColor,
          borderRadius: BorderRadius.circular(height / 2),
        ),
      ),
    );
  }
}

class _SheetContent extends StatelessWidget {
  final Widget child;
  final ScrollController scrollController;
  final bool isFullScreen;
  final EdgeInsetsGeometry? padding;
  final _SheetContentFit? fit;

  const _SheetContent({
    required this.child,
    required this.scrollController,
    required this.isFullScreen,
    this.padding,
    this.fit,
  });

  @override
  Widget build(BuildContext context) {
    final ScrollPhysics physics = isFullScreen
        ? const _ClampingTopScrollPhysics()
        : const _ExpandFirstScrollPhysics();

    return ScrollControllerProvider(
      controller: scrollController,
      physics: physics,
      // Publishing the physics is not enough on its own: content that never
      // reads the provider would keep the platform default and lose both the
      // expand-first gate and the handover, silently.
      child: ScrollConfiguration(
        behavior: _SheetScrollBehavior(
          parent: ScrollConfiguration.of(context),
          physics: physics,
        ),
        child: _FittedSheetContent(
          fit: fit,
          child: Padding(padding: padding ?? EdgeInsets.zero, child: child),
        ),
      ),
    );
  }
}

/// How a [GlassSheetDetent.fitted] sheet lays out and measures its content.
class _SheetContentFit {
  const _SheetContentFit({
    required this.maxHeight,
    required this.onMeasured,
    this.fitWidth = false,
    this.minWidth,
    this.maxWidth,
  });

  /// Maximum visible content height of the fitted detent.
  final double maxHeight;

  /// Whether horizontal layout should also shrink-wrap to intrinsic width
  /// (used by [GlassSheetSizing.fitted] on regular viewports).
  final bool fitWidth;

  /// Optional minimum width when [fitWidth] is true.
  final double? minWidth;

  /// Maximum width when [fitWidth] is true.
  final double? maxWidth;

  /// Receives the content's natural size after each layout.
  final ValueChanged<Size> onMeasured;
}

/// Measures content at its natural height up to the fitted detent's cap.
///
/// Measures by laying the content out, never through intrinsic dimensions,
/// which [LayoutBuilder] and viewports cannot report. The content's
/// constraints do not depend on the sheet's own height, so the content is not
/// laid out again while the sheet moves, and a sheet that grows can learn it
/// needs to.
///
/// The header follows the top edge throughout resizing and over-drag.
class _FittedSheetContent extends SingleChildRenderObjectWidget {
  const _FittedSheetContent({required this.fit, required super.child});

  final _SheetContentFit? fit;

  @override
  _RenderFittedSheetContent createRenderObject(BuildContext context) =>
      _RenderFittedSheetContent(fit);

  @override
  void updateRenderObject(
      BuildContext context, _RenderFittedSheetContent renderObject) {
    renderObject.fit = fit;
  }
}

class _RenderFittedSheetContent extends RenderProxyBox {
  _RenderFittedSheetContent(this._fit);

  _SheetContentFit? _fit;
  set fit(_SheetContentFit? value) {
    final previous = _fit;
    _fit = value;
    if (previous?.maxHeight != value?.maxHeight ||
        previous?.fitWidth != value?.fitWidth ||
        previous?.minWidth != value?.minWidth ||
        previous?.maxWidth != value?.maxWidth) {
      markNeedsLayout();
    }
  }

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) =>
      constraints.biggest;

  @override
  void performLayout() {
    size = constraints.biggest;
    final child = this.child;
    if (child == null) return;
    final fit = _fit;
    if (fit == null) {
      child.layout(constraints);
      return;
    }
    if (fit.fitWidth && fit.maxWidth != null) {
      final maxW = math.max(0.0, fit.maxWidth!);
      final minW = math.min(math.max(0.0, fit.minWidth ?? 0.0), maxW);
      child.layout(
        BoxConstraints(
          minWidth: minW,
          maxWidth: maxW,
          maxHeight: math.max(0.0, fit.maxHeight),
        ),
        parentUsesSize: true,
      );
    } else {
      child.layout(
        BoxConstraints(
          minWidth: size.width,
          maxWidth: size.width,
          maxHeight: math.max(0.0, fit.maxHeight),
        ),
        parentUsesSize: true,
      );
    }
    fit.onMeasured(child.size);
  }
}

// ===========================================================================
// Custom Scroll Physics
// ===========================================================================

/// Physics for a sheet below its topmost detent: the drag is accepted and only
/// its forward movement is refused.
///
/// [NeverScrollableScrollPhysics] refuses the gesture itself, and a [Scrollable]
/// that never started a drag has nothing to continue with when the sheet tops
/// out mid-swipe — the finger has to lift and swipe again. Staying in the drag
/// and zeroing the forward offset keeps the [Scrollable] live, so reaching the
/// top detent hands the same gesture over instead of ending it.
class _ExpandFirstScrollPhysics extends ClampingScrollPhysics {
  const _ExpandFirstScrollPhysics({super.parent});

  @override
  _ExpandFirstScrollPhysics applyTo(ScrollPhysics? ancestor) {
    return _ExpandFirstScrollPhysics(parent: buildParent(ancestor));
  }

  @override
  double applyPhysicsToUserOffset(ScrollMetrics position, double offset) {
    // A negative offset drives `pixels` forward — the finger travelling up,
    // which below the top detent belongs to the sheet. Backward offsets pass
    // through untouched so content left scrolled by an earlier expansion can be
    // pulled back to its top before the drag becomes the collapse.
    if (offset < 0.0) return 0.0;
    return super.applyPhysicsToUserOffset(position, offset);
  }

  @override
  Simulation? createBallisticSimulation(
      ScrollMetrics position, double velocity) {
    // The release velocity reaches the list as well as the sheet. Without this
    // a flick the sheet answered by expanding also flings the list the moment
    // the finger lifts.
    if (velocity > 0.0 &&
        !position.outOfRange &&
        position.pixels <= position.minScrollExtent) {
      return null;
    }
    return super.createBallisticSimulation(position, velocity);
  }
}

/// Applies the sheet's physics to the vertical scrollables inside it, and
/// delegates every other concern to the ambient behavior.
///
/// Only vertical drags are ambiguous between scrolling the content and moving
/// the sheet, so a horizontal scrollable keeps the ambient physics and a
/// carousel inside a sheet still feels native.
class _SheetScrollBehavior extends ScrollBehavior {
  const _SheetScrollBehavior({required this.parent, required this.physics});

  /// The ambient behavior; everything except vertical physics defers to it.
  final ScrollBehavior parent;

  /// The physics applied to vertical scrollables at the sheet's current detent.
  final ScrollPhysics physics;

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) {
    // Physics are resolved from the Scrollable's own element, so the widget at
    // this context is the Scrollable being configured.
    final Widget scrollable = context.widget;
    if (scrollable is Scrollable &&
        axisDirectionToAxis(scrollable.axisDirection) != Axis.vertical) {
      return parent.getScrollPhysics(context);
    }
    return physics.applyTo(parent.getScrollPhysics(context));
  }

  @override
  TargetPlatform getPlatform(BuildContext context) =>
      parent.getPlatform(context);

  @override
  Set<PointerDeviceKind> get dragDevices => parent.dragDevices;

  @override
  MultitouchDragStrategy getMultitouchDragStrategy(BuildContext context) =>
      parent.getMultitouchDragStrategy(context);

  @override
  Set<LogicalKeyboardKey> get pointerAxisModifiers =>
      parent.pointerAxisModifiers;

  @override
  Widget buildScrollbar(
          BuildContext context, Widget child, ScrollableDetails details) =>
      parent.buildScrollbar(context, child, details);

  @override
  Widget buildOverscrollIndicator(
          BuildContext context, Widget child, ScrollableDetails details) =>
      parent.buildOverscrollIndicator(context, child, details);

  @override
  GestureVelocityTrackerBuilder velocityTrackerBuilder(BuildContext context) =>
      parent.velocityTrackerBuilder(context);

  @override
  bool shouldNotify(covariant _SheetScrollBehavior oldDelegate) =>
      oldDelegate.parent != parent || oldDelegate.physics != physics;
}

class _ClampingTopScrollPhysics extends BouncingScrollPhysics {
  const _ClampingTopScrollPhysics({super.parent});

  @override
  _ClampingTopScrollPhysics applyTo(ScrollPhysics? ancestor) {
    return _ClampingTopScrollPhysics(parent: buildParent(ancestor));
  }

  @override
  double applyBoundaryConditions(ScrollMetrics position, double value) {
    if (value < position.pixels &&
        position.pixels <= position.minScrollExtent) {
      return value - position.pixels; // Under-scroll (top)
    }
    if (value < position.minScrollExtent &&
        position.minScrollExtent < position.pixels) {
      return value - position.minScrollExtent; // Hit top
    }
    return super.applyBoundaryConditions(position, value);
  }
}

// ===========================================================================
// State Providers
// ===========================================================================

/// [InheritedWidget] that propagates a [ScrollController] and [ScrollPhysics]
/// to descendant widgets inside a [GlassModalSheet].
///
/// The sheet installs [physics] on its vertical scrollables itself, so content
/// need not read this provider to behave correctly; it remains the way to reach
/// the shared [controller], and to opt a scrollable in explicitly. Below the
/// topmost detent the published physics hold the content still so drags grow
/// the sheet instead of scrolling the list inside it.
class ScrollControllerProvider extends InheritedWidget {
  /// The [ScrollController] shared with descendant scrollable widgets.
  final ScrollController controller;

  /// The [ScrollPhysics] that the sheet applies at the current expansion level.
  final ScrollPhysics physics;

  /// Creates a [ScrollControllerProvider] that exposes [controller] and
  /// [physics] to its subtree.
  const ScrollControllerProvider({
    super.key,
    required this.controller,
    required this.physics,
    required super.child,
  });

  /// Returns the nearest [ScrollControllerProvider] in [context], or null.
  static ScrollControllerProvider? of(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<ScrollControllerProvider>();
  }

  @override
  bool updateShouldNotify(ScrollControllerProvider old) =>
      controller != old.controller || physics != old.physics;
}

/// Information about the current state of a [GlassModalSheet].
class SheetStateInfo {
  /// The current snap state.
  final GlassSheetState state;

  /// Expansion progress from 0.0 (hidden/peek) to 1.0 (full).
  final double progress;

  /// Whether the sheet is currently in its expanded (full) state.
  final bool isExpanded;

  /// The distance in logical pixels that the sheet's bottom edge is submerged
  /// past the bottom of the device screen (e.g. to hide bottom rounded corners
  /// in [GlassSheetState.full]), or 0.0 if resting at or above the screen edge.
  ///
  /// Always 0.0 for a [GlassSheetDetent.fitted] sheet, which measures its
  /// content: content that padded by this distance while the sheet slides
  /// away would change its own measured height.
  final double submergedBottom;

  /// Creates a [SheetStateInfo] snapshot.
  const SheetStateInfo({
    required this.state,
    required this.progress,
    required this.isExpanded,
    this.submergedBottom = 0.0,
  });
}

/// Inherited widget that provides [SheetStateInfo] to its descendants.
class GlassModalSheetStateProvider extends InheritedWidget {
  /// The current sheet state information.
  final SheetStateInfo info;

  /// Creates a provider that exposes [info] to the widget subtree.
  const GlassModalSheetStateProvider({
    super.key,
    required this.info,
    required super.child,
  });

  /// Returns the nearest [SheetStateInfo] in [context], or null.
  static SheetStateInfo? of(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<GlassModalSheetStateProvider>()
        ?.info;
  }

  @override

  /// Returns true when any field of [info] has changed.
  bool updateShouldNotify(GlassModalSheetStateProvider oldWidget) {
    return info.state != oldWidget.info.state ||
        info.progress != oldWidget.info.progress ||
        info.isExpanded != oldWidget.info.isExpanded ||
        info.submergedBottom != oldWidget.info.submergedBottom;
  }
}

// ===========================================================================
// Scaffold implementation
// ===========================================================================

/// A convenience scaffold that layers a [GlassModalSheet] over a [body] widget.
///
/// Composes the sheet and its underlying content (e.g. a map, a photo grid)
/// into a single widget. Use [GlassModalSheetScaffold] when you want a
/// self-contained sheet + content stack without managing the [Stack] yourself.
///
/// If you need finer control \u2014 e.g. the sheet sits inside an existing
/// [Stack] or its overlay is managed externally \u2014 use [GlassModalSheet]
/// directly.
class GlassModalSheetScaffold extends StatelessWidget {
  /// Body widget (e.g., a map or a list) that stays under the sheet.
  final Widget body;

  /// Sheet widget displayed inside the glass sheet.
  final Widget sheet;

  /// Height in the 'half' state (0.0 - 1.0 fraction or absolute pixels). Default: 0.525.
  /// Has no effect on a [GlassSheetDetent.fitted] sheet.
  final double halfSize;

  /// Maximum sheet height in 'full' state. If null, defaults to screen height minus 90px.
  /// A [GlassSheetDetent.fitted] sheet is never taller than this.
  final double? fullSize;

  /// Initial state when the scaffold is first displayed. A
  /// [GlassSheetDetent.fitted] sheet opens at its fitted height for any value
  /// except [GlassSheetState.hidden].
  final GlassSheetState initialState;

  /// Minimum visible height in the 'peek' state.
  ///
  /// - If 0.0 < value <= 1.0: Treated as a fraction of screen height.
  /// - If value > 1.0: Treated as absolute pixels.
  ///
  /// Default: 90.0 (absolute pixels).
  final double peekSize;

  /// Corner radius of the top edges in its floating state.
  final double? topBorderRadius;

  /// Corner radius of the bottom edges in its floating state.
  final double? bottomBorderRadius;

  /// Corner radius of the top edges when fully expanded.
  final double? fullTopBorderRadius;

  /// Corner radius of the bottom edges when fully expanded.
  final double? fullBottomBorderRadius;

  /// Horizontal padding between the sheet and the screen edges.
  final double horizontalMargin;

  /// Bottom padding from the screen edge.
  final double bottomMargin;

  /// Threshold (0.0 - 1.0) at which the sheet starts turning into a solid color.
  final double fillThreshold;

  /// Glass morphism effect settings (blur, thickness, lighting).
  final LiquidGlassSettings? settings;

  /// Background color used when the sheet is fully expanded and opaque, and
  /// at every detent when [surfaceStyle] is [GlassSurfaceStyle.solid].
  final Color? expandedColor;

  /// [expandedColor] while the glass brightness is dark.
  final Color? expandedDarkColor;

  /// Whether the sheet's surface is glass or opaque. Forwarded to the sheet;
  /// see [GlassModalSheet.surfaceStyle].
  final GlassSurfaceStyle surfaceStyle;

  /// Rendering quality (BackdropFilter vs Shader). Defaults to standard.
  final GlassQuality? quality;

  /// Forces the BackdropFilter fallback so premium glass renders cleanly over
  /// an iOS PlatformView. Forwarded to the sheet's [AdaptiveGlass].
  final bool platformViewBackdrop;

  /// How the background changes at [fillThreshold]. Defaults to a 200 ms fade.
  final GlassFillTransition fillTransition;

  /// Scale factor applied during interaction for tactile feedback. Default: 1.01.
  final double interactionScale;

  /// Whether to show glow/glare on touch for tactile feedback. Default: true.
  final bool enableInteractionGlow;

  /// Whether to pulse saturation/lighting of the whole sheet on touch. Default: true.
  final bool enableSaturationGlow;

  /// Optional state-specific settings that override the base [settings].
  final LiquidGlassSettings? peekSettings;

  /// The settings applied when the sheet is at its half-height detent.
  final LiquidGlassSettings? halfSettings;

  /// The settings applied when the sheet is fully expanded.
  final LiquidGlassSettings? fullSettings;

  /// Liquid stretch multiplier for over-scroll/drag effects. Default: 0.5.
  final double stretch;

  /// Resistance factor when dragging beyond bounds. Default: 0.08.
  final double resistance;

  /// Resistance factor when dragging **below the smallest detent**.
  ///
  /// Defaults to `null`, which uses [resistance]: the sheet rubber-bands below
  /// its lowest stop exactly as before.
  ///
  /// Set it to `0` to stop the drag at the smallest detent. This is meant for
  /// a [GlassSheetMode.persistent] sheet that is always-visible chrome (for
  /// example bottom navigation): with a rubber band the whole sheet can be
  /// pulled under the screen edge.
  ///
  /// Has no effect on a dismissible sheet being swiped away, where the lowest
  /// stop is the hidden state.
  final double? minDetentResistance;

  /// Snap progress threshold (0.0 - 1.0). Default: 0.4.
  final double snapThreshold;

  /// Velocity threshold for flick gestures (pixels/sec). Default: 700.0.
  final double velocityThreshold;

  /// Custom color for the touch interaction glow.
  final Color? glowColor;

  /// Radius of the touch interaction glow. Default: 1.5.
  final double glowRadius;

  /// Whether to prevent sheet scaling when interacting with children. Default: false.
  final bool suppressInteractionOnChildren;

  /// Internal padding for the sheet content.
  final EdgeInsetsGeometry? padding;

  /// Controller for programmatic sheet control.
  final GlassModalSheetController? controller;

  /// Callback triggered when the sheet snaps to a new state.
  final ValueChanged<GlassSheetState>? onStateChanged;

  /// Interaction mode (dismissible vs persistent). Default: [GlassSheetMode.dismissible].
  final GlassSheetMode mode;

  /// Whether to show the iOS-style drag handle at the top. Default: true.
  final bool showDragIndicator;

  /// Custom color for the drag handle.
  final Color? dragIndicatorColor;

  /// See [GlassModalSheet.dragIndicatorSemanticLabel].
  final String? dragIndicatorSemanticLabel;

  /// See [GlassModalSheet.dragIndicatorSemanticHint].
  final String? dragIndicatorSemanticHint;

  /// See [GlassModalSheet.dragIndicatorWidth].
  final double? dragIndicatorWidth;

  /// See [GlassModalSheet.dragIndicatorHeight].
  final double? dragIndicatorHeight;

  /// See [GlassModalSheet.dragIndicatorTopPadding].
  final double? dragIndicatorTopPadding;

  /// Whether to enable a gradient fade effect at the top.
  final bool enableTopFade;

  /// Height of the top fade effect.
  final double topFadeHeight;

  /// Whether to maintain high glass vibrancy for content even when the sheet is solid (full state).
  final bool maintainContentGlass;

  /// Custom glass settings for content specifically for the 'full' state.
  final LiquidGlassSettings? fullStateContentSettings;

  final Set<GlassSheetDetent>? _detents;

  /// The resting detents offered (small = peek floor, medium = half glass,
  /// large = full opaque, fitted = the content's height). A
  /// [GlassSurfaceStyle.solid] sheet is opaque at each of them.
  /// Must be non-empty, and [GlassSheetDetent.fitted] must be the only
  /// detent. Forwarded to the sheet; see [GlassModalSheet.detents].
  Set<GlassSheetDetent> get detents =>
      _detents ??
      (sizing._isAutomatic
          ? const {GlassSheetDetent.medium, GlassSheetDetent.large}
          : (sizing._isFitted && mode == GlassSheetMode.dismissible
              ? const {GlassSheetDetent.fitted}
              : const {GlassSheetDetent.large}));

  /// Whether the sheet can be swiped down to dismiss. When false the sheet
  /// rubber-bands at its lowest detent instead. Forwarded to the sheet.
  final bool dismissible;

  /// Forwarded to the sheet; see [GlassModalSheet.canDismiss].
  final bool Function()? canDismiss;

  /// Whether a tap on [body] outside the sheet dismisses it, as a modal
  /// barrier's would. Applies only in [GlassSheetMode.dismissible]; the swipe
  /// is [dismissible]'s. Default: true.
  final bool barrierDismissible;

  /// Horizontal padding specifically for the 'peek' state.
  final double? peekHorizontalMargin;

  /// Bottom padding specifically for the 'peek' state.
  final double? peekBottomMargin;

  /// Fixed width for the 'peek' state.
  final double? peekWidth;

  /// Corner radius for 'peek' state.
  final double? peekTopBorderRadius;

  /// Corner radius for 'peek' state.
  final double? peekBottomRadius;

  /// Where the sheet sits across a screen with room beside it.
  ///
  /// See [GlassModalSheet.placement].
  final GlassSheetPlacement placement;

  /// Controls how the sheet sizes and positions itself on regular-width
  /// viewports.
  ///
  /// See [GlassModalSheet.sizing].
  final GlassSheetSizing sizing;

  /// Creates a [GlassModalSheetScaffold].
  const GlassModalSheetScaffold({
    super.key,
    required this.body,
    required this.sheet,
    this.halfSize = 0.525,
    this.fullSize,
    this.initialState = GlassSheetState.half,
    this.topBorderRadius = 38,
    this.bottomBorderRadius,
    this.fullTopBorderRadius = 38,
    this.fullBottomBorderRadius,
    this.horizontalMargin = 8.0,
    this.bottomMargin = 8.0,
    this.fillThreshold = 0.85,
    this.settings,
    this.expandedColor,
    this.expandedDarkColor,
    this.surfaceStyle = GlassSurfaceStyle.glass,
    this.controller,
    this.onStateChanged,
    this.mode = GlassSheetMode.dismissible,
    this.peekSize = 90.0,
    this.quality,
    this.platformViewBackdrop = false,
    this.interactionScale = 1.01,
    this.enableInteractionGlow = true,
    this.enableSaturationGlow = true,
    this.peekSettings,
    this.halfSettings,
    this.fullSettings,
    this.stretch = 0.5,
    this.resistance = 0.08,
    this.minDetentResistance,
    this.snapThreshold = 0.4,
    this.velocityThreshold = 700.0,
    this.fillTransition = GlassFillTransition.fade,
    this.showDragIndicator = true,
    this.dragIndicatorColor,
    this.dragIndicatorSemanticLabel,
    this.dragIndicatorSemanticHint,
    this.dragIndicatorWidth,
    this.dragIndicatorHeight,
    this.dragIndicatorTopPadding,
    this.glowColor,
    this.glowRadius = 1.5,
    this.suppressInteractionOnChildren = false,
    this.padding,
    this.enableTopFade = false,
    this.topFadeHeight = 40.0,
    this.maintainContentGlass = true,
    this.fullStateContentSettings,
    Set<GlassSheetDetent>? detents,
    this.dismissible = true,
    this.canDismiss,
    this.barrierDismissible = true,
    this.peekHorizontalMargin,
    this.peekBottomMargin,
    this.peekWidth,
    this.peekTopBorderRadius,
    this.peekBottomRadius,
    this.placement = GlassSheetPlacement.automatic,
    this.sizing = GlassSheetSizing.automatic,
  })  : _detents = detents,
        assert(
            detents == null || detents.length > 0,
            'GlassModalSheetScaffold needs at least one detent — add medium '
            'and/or large, or fitted (small alone is a floor, not a resting '
            'height).');

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: mode == GlassSheetMode.dismissible
              ? GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  // A pointer convenience over the whole page: as a semantic
                  // tap it would merge into whatever node encloses the body.
                  // Screen readers dismiss through the sheet's drag handle,
                  // which carries its own tap action while it is shown
                  // (showDragIndicator); without it the app's own close
                  // control is the way out.
                  excludeFromSemantics: true,
                  onTap: barrierDismissible
                      ? () => controller?.snapToState(GlassSheetState.hidden)
                      : null,
                  child: RepaintBoundary(child: body),
                )
              : RepaintBoundary(child: body),
        ),
        GlassModalSheet(
          halfSize: halfSize,
          fullSize: fullSize,
          initialState: initialState,
          topBorderRadius: topBorderRadius,
          bottomBorderRadius: bottomBorderRadius,
          fullTopBorderRadius: fullTopBorderRadius,
          fullBottomBorderRadius: fullBottomBorderRadius,
          horizontalMargin: horizontalMargin,
          bottomMargin: bottomMargin,
          fillThreshold: fillThreshold,
          settings: settings,
          expandedColor: expandedColor,
          expandedDarkColor: expandedDarkColor,
          surfaceStyle: surfaceStyle,
          controller: controller,
          onStateChanged: onStateChanged,
          mode: mode,
          peekSize: peekSize,
          quality: quality,
          platformViewBackdrop: platformViewBackdrop,
          interactionScale: interactionScale,
          enableInteractionGlow: enableInteractionGlow,
          enableSaturationGlow: enableSaturationGlow,
          peekSettings: peekSettings,
          halfSettings: halfSettings,
          fullSettings: fullSettings,
          stretch: stretch,
          resistance: resistance,
          minDetentResistance: minDetentResistance,
          snapThreshold: snapThreshold,
          velocityThreshold: velocityThreshold,
          fillTransition: fillTransition,
          showDragIndicator: showDragIndicator,
          dragIndicatorColor: dragIndicatorColor,
          dragIndicatorSemanticLabel: dragIndicatorSemanticLabel,
          dragIndicatorSemanticHint: dragIndicatorSemanticHint,
          dragIndicatorWidth: dragIndicatorWidth,
          dragIndicatorHeight: dragIndicatorHeight,
          dragIndicatorTopPadding: dragIndicatorTopPadding,
          glowColor: glowColor,
          glowRadius: glowRadius,
          suppressInteractionOnChildren: suppressInteractionOnChildren,
          padding: padding,
          enableTopFade: enableTopFade,
          topFadeHeight: topFadeHeight,
          maintainContentGlass: maintainContentGlass,
          fullStateContentSettings: fullStateContentSettings,
          detents: detents,
          dismissible: dismissible,
          canDismiss: canDismiss,
          peekHorizontalMargin: peekHorizontalMargin,
          peekBottomMargin: peekBottomMargin,
          peekWidth: peekWidth,
          peekTopBorderRadius: peekTopBorderRadius,
          peekBottomRadius: peekBottomRadius,
          placement: placement,
          sizing: sizing,
          child: sheet,
        ),
      ],
    );
  }
}
