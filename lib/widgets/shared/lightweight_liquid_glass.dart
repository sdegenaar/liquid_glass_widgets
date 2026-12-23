// ignore_for_file: require_trailing_commas

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show debugPrint, kIsWeb;
import 'package:flutter/cupertino.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import '../../constants/glass_defaults.dart';
import '../../src/engine/glass_face_optics.dart';
import '../../src/engine/internal/transform_tracking_repaint_boundary_mixin.dart';
import '../../src/engine/rendering/liquid_glass_render_object.dart'
    show BackdropPassProvider;
import '../../src/renderer/glass_backdrop_group.dart';
import '../../src/renderer/liquid_glass_renderer.dart';
import '../../src/widgets/shared/oval_clip_policy.dart';
import '../../theme/glass_theme.dart';

import 'inherited_liquid_glass.dart';

/// Returns the [RenderRepaintBoundary] for [key] only when it is fully safe
/// to use — the element must be *active* and the render object *attached*.
///
/// [BuildContext.mounted] is insufficient: it returns `true` for *inactive*
/// elements (lifecycle state = `inactive`). The assert inside
/// [Element.findRenderObject] fires on `inactive`, not just `defunct`.
/// A try-catch is the only public-API-safe guard against this.
///
/// Used by both [_LightweightGlassEffectState] (Ticker) and
/// [_RenderLightweightGlass] (paint) to avoid crashing when
/// [GlassBackgroundSource.enabled] is toggled mid-frame.
RenderRepaintBoundary? _safeGetBoundary(GlobalKey? key) {
  if (key == null) return null;
  final ctx = key.currentContext;
  if (ctx == null) return null;
  try {
    final obj = ctx.findRenderObject();
    if (obj is RenderRepaintBoundary && obj.attached) return obj;
  } catch (_) {
    // Element is transitioning through an inactive lifecycle state.
    // Skip this frame — the Ticker will retry on the next frame.
  }
  return null;
}

/// A lightweight, high-performance glass effect widget optimized for
/// scrollable lists and universal platform compatibility.
///
/// This widget uses a custom fragment shader to achieve iOS 26 liquid glass
/// aesthetics while being 5-10x faster than BackdropFilter-based approaches.
///
/// **Lightweight-Specific Parameters:**
/// - [glowIntensity]: Interactive glow strength (0.0-1.0, button press feedback)
/// - [densityFactor]: Elevation physics (0.0-1.0, simulates nested blur darkening)
///
/// These parameters are only used by the lightweight shader (Skia/Web).
/// On Impeller, glow is handled by [GlassGlow] widget and density is not needed.
class LightweightLiquidGlass extends StatefulWidget {
  /// Creates a lightweight liquid glass effect widget.
  const LightweightLiquidGlass({
    required this.child,
    required this.shape,
    this.settings = const LiquidGlassSettings(),
    this.glowIntensity = 0.0,
    this.densityFactor = 0.0,
    this.indicatorWeight = 0.0,
    this.backgroundKey,
    super.key,
  });

  /// Creates a lightweight glass widget that inherits settings from the
  /// nearest ancestor [LiquidGlassLayer].
  const LightweightLiquidGlass.inLayer({
    required this.child,
    required this.shape,
    this.glowIntensity = 0.0,
    this.densityFactor = 0.0,
    this.indicatorWeight = 0.0,
    this.backgroundKey,
    super.key,
  }) : settings = null;

  /// The widget to display inside the glass effect.
  final Widget child;

  /// The shape of the glass surface.
  final LiquidShape shape;

  /// The glass effect settings.
  final LiquidGlassSettings? settings;

  /// Interactive glow intensity for button press feedback (Skia/Web only).
  ///
  /// Range: 0.0 (no glow) to 1.0 (full glow)
  ///
  /// On Impeller, use [GlassGlow] widget instead. This parameter is ignored.
  /// On Skia/Web, this controls shader-based glow effect.
  ///
  /// Defaults to 0.0.
  final double glowIntensity;

  /// Density factor for elevation physics (Skia/Web only).
  ///
  /// Range: 0.0 (normal) to 1.0 (fully elevated)
  ///
  /// When a parent container provides blur (batch-blur optimization), elevated
  /// buttons use this to simulate the "double-darkening" effect of nested
  /// BackdropFilters without the O(n) performance cost.
  ///
  /// On Impeller, this is not needed as each widget can have its own blur.
  ///
  /// Defaults to 0.0.
  final double densityFactor;

  /// Thicker, brighter aesthetic for indicators (Skia/Web only).
  ///
  /// Range: 0.0 (default) to 1.0 (thick/bright)
  ///
  /// This allows active indicators (like the pill in GlassSegmentedControl) to
  /// have more visual weight without affecting other glass widgets.
  final double indicatorWeight;

  /// Optional background capture key.
  final GlobalKey? backgroundKey;

  // Cache the FragmentProgram (compiled shader code) globally
  static ui.FragmentProgram? _cachedProgram;

  // The load in flight, which every [preWarm] call made meanwhile returns.
  static Future<void>? _preparing;

  // On native: Share one shader instance (efficient)
  // On web: Each widget needs its own instance (CanvasKit requirement)
  static ui.FragmentShader? _sharedShader; // Native only

  // Dummy 1x1 transparent image for when no background is captured.
  // Lazily allocated on first paint to guarantee zero GPU raster work
  // during preWarm() or initialize() before runApp().
  static ui.Image? _dummyImage;

  /// Returns the cached 1×1 transparent dummy image, creating it lazily on demand.
  static ui.Image get dummyImage => _dummyImage ??= _createDummyImage();

  static ui.Image _createDummyImage() {
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder);
    final picture = recorder.endRecording();
    final image = picture.toImageSync(1, 1);
    picture.dispose();
    return image;
  }

  /// Whether the lightweight glass shader program is currently cached.
  @visibleForTesting
  static bool get isCachedForTesting => _cachedProgram != null;

  /// Resets static shader state for testing. Call between tests to ensure
  /// each test gets the fallback rendering (no cached shader).
  @visibleForTesting
  static void resetForTesting() {
    _sharedShader?.dispose();
    _sharedShader = null;
    _cachedProgram = null;
    _preparing = null;
    _dummyImage?.dispose();
    _dummyImage = null;
  }

  /// Global pre-warm method - loads and compiles the shader program.
  ///
  /// A call made while the program is loading returns that load, so every
  /// caller resumes once the program is ready (or has failed to load).
  static Future<void> preWarm() {
    if (_cachedProgram != null) return Future<void>.value();
    if (_preparing case final pending?) return pending;
    final load = _load();
    _preparing = load;
    // _load reports its own errors, so this chain never throws.
    load.whenComplete(() {
      if (identical(_preparing, load)) _preparing = null;
    });
    return load;
  }

  static Future<void> _load() async {
    const path = 'packages/liquid_glass_widgets/shaders/lightweight_glass.frag';
    const testPath = 'shaders/lightweight_glass.frag';

    try {
      ui.FragmentProgram program;
      try {
        program = await ui.FragmentProgram.fromAsset(path);
      } catch (_) {
        // Fallback for unit tests where package prefix may not be resolved
        program = await ui.FragmentProgram.fromAsset(testPath);
      }
      _cachedProgram = program;

      // On native platforms, create the shared shader instance
      if (!kIsWeb) {
        _sharedShader?.dispose();
        _sharedShader = program.fragmentShader();
      }
    } catch (e) {
      debugPrint('[LightweightGlass] Pre-warm failed: $e');
    }
  }

  @override
  State<LightweightLiquidGlass> createState() => _LightweightLiquidGlassState();
}

class _LightweightLiquidGlassState extends State<LightweightLiquidGlass>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  ui.FragmentShader? _webShader; // Web only: per-widget instance
  bool _isDisposed = false;
  bool _loggedCreation = false;
  ui.Image? _backgroundImage;

  // Lazily allocated only when backgroundKey is non-null so the common case
  // (backgroundKey == null) allocates 0 Tickers and registers 0 observers.
  Ticker? _ticker;
  bool _observingLifecycle = false;
  bool _appPaused = false;
  int _lifecycleGeneration = 0;
  int _captureGeneration = 0;
  Size? _lastCaptureSize;
  Offset? _lastCapturePosition;

  bool _disposeBackgroundImage({bool rebindSampler = true}) {
    final image = _backgroundImage;
    if (image == null) return false;
    // Rebind sampler slot 0 of the active shader (including static
    // _sharedShader on native) to dummyImage BEFORE disposing so no
    // DlRuntimeEffectColorSource retains a disposed GPU texture (Mali Crash 2).
    if (rebindSampler) {
      final shader = _activeShader;
      if (shader != null) {
        shader.setImageSampler(0, LightweightLiquidGlass.dummyImage);
      }
    }
    _backgroundImage = null;
    _lastCaptureSize = null;
    _lastCapturePosition = null;
    image.dispose();
    return true;
  }

  @override
  void initState() {
    super.initState();
    // Synchronous fast path when the program is already cached: bind web shader
    // directly in initState without scheduling a microtask or calling setState()
    // inside initState().
    if (kIsWeb && LightweightLiquidGlass._cachedProgram != null) {
      _webShader = LightweightLiquidGlass._cachedProgram!.fragmentShader();
      if (!_loggedCreation) {
        debugPrint(
            '[LightweightGlass] ✓ Created web shader for ${widget.shape.runtimeType}');
        _loggedCreation = true;
      }
    } else if (LightweightLiquidGlass._cachedProgram == null) {
      _initShader();
    }
    if (widget.backgroundKey != null) {
      _ensureCaptureLifecycle();
      // Defer ticker start until after first frame so the RepaintBoundary is laid out.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _updateTicker();
      });
    }
  }

  void _ensureCaptureLifecycle() {
    if (!_observingLifecycle) {
      WidgetsBinding.instance.addObserver(this);
      _observingLifecycle = true;
    }
    _ticker ??= createTicker(_handleTick);
  }

  /// Start the ticker if a live RepaintBoundary is available for sampling.
  ///
  /// Checks the key's context directly so that a non-null key with no
  /// attached [RepaintBoundary] does NOT start the ticker.
  void _updateTicker({bool notify = true}) {
    // A key that exists but has no attached RepaintBoundary (enabled:false)
    // must not start the ticker — treat it the same as a null key.
    final bool hasBoundary = _safeGetBoundary(widget.backgroundKey) != null;

    if (hasBoundary) {
      _ensureCaptureLifecycle();
      if (!_appPaused && !_ticker!.isActive) {
        _stableFrameCount = 0; // Reset so auto-suspend counts from scratch.
        _ticker!.start();
      }
    } else {
      _captureGeneration++;
      if (_ticker?.isActive ?? false) {
        _ticker!.stop();
      }
      _stableFrameCount = 0;
      final hadImage = _disposeBackgroundImage();
      // Propagate null to the render object immediately when called outside
      // build/didUpdateWidget so it doesn't paint a disposed image.
      if (hadImage && notify && mounted) {
        setState(() {});
      }
    }
  }

  /// Called every frame by the ticker. Captures the background only when
  /// something has actually changed — size, position, or first capture.
  ///
  /// Self-corrects if the boundary disappears at runtime (e.g. adaptive
  /// quality drops to minimal mid-session): stops the ticker immediately
  /// rather than spinning empty for the rest of the widget's lifetime.
  ///
  /// **Battery optimization (Task 2.2):** After [_kStableFrameThreshold]
  /// consecutive ticks detect no geometry change, the ticker self-suspends.
  /// This eliminates the permanent 60 fps cost for static surfaces (bottom
  /// bars, app bars) where the background never changes after initial capture.
  /// The ticker restarts automatically via [didUpdateWidget] or
  /// [_updateTicker] when the background key changes or is re-enabled.
  static const int _kStableFrameThreshold = 3;
  int _stableFrameCount = 0;

  void _handleTick(Duration _) {
    if (_isDisposed) return; // belt-and-suspenders: post-frame callbacks can
    // outlive dispose() on rapid navigation; bail out before any GPU access.
    final key = widget.backgroundKey;
    if (key == null) return;

    final renderObject = _safeGetBoundary(key);
    if (renderObject == null) {
      // The boundary was removed (e.g. background sampling was disabled at
      // runtime). Stop the ticker immediately — zero cost from this point on.
      _captureGeneration++;
      if (_ticker?.isActive ?? false) {
        _ticker!.stop();
      }
      _stableFrameCount = 0;
      final hadImage = _disposeBackgroundImage();
      // Propagate null to the render object immediately — prevents the
      // "Image has been disposed" crash if a repaint fires before the next
      // frame (e.g. button press animation triggering a paint pass).
      if (hadImage && mounted) setState(() {});
      return;
    }
    final boundary = renderObject;

    // debugNeedsPaint is a debug-only late getter — crashes in profile/release.
    // Guard it behind assert() and use the captured local outside.
    bool needsPaint = false;
    assert(() {
      needsPaint = boundary.debugNeedsPaint;
      return true;
    }());
    if (needsPaint) return;

    final currentSize = boundary.size;
    final currentPos = (boundary as RenderBox).localToGlobal(Offset.zero);

    // Only re-capture when geometry changes or on first capture.
    // toImageSync is synchronous and stays in GPU memory — cheap but not free.
    final bool needsCapture = _backgroundImage == null ||
        _lastCaptureSize != currentSize ||
        _lastCapturePosition != currentPos;

    if (needsCapture) {
      _stableFrameCount = 0;
      _captureBackground(boundary, currentSize, currentPos);
    } else {
      // Background hasn't changed — count consecutive stable frames.
      // After _kStableFrameThreshold (~50 ms at 60 fps), self-suspend the
      // ticker. This saves battery on static surfaces (bottom bars, app bars)
      // where the background never changes after initial capture.
      _stableFrameCount++;
      if (_stableFrameCount >= _kStableFrameThreshold &&
          (_ticker?.isActive ?? false)) {
        _ticker!.stop();
      }
    }
  }

  // Guard: prevents concurrent async captures from stacking up.
  // Only one toImage() call can be in-flight at a time.
  bool _capturePending = false;

  /// Initiates an async background capture via [RenderRepaintBoundary.toImage].
  ///
  /// Using [toImage] (Future-based) instead of [toImageSync] is critical:
  /// [toImage] resolves AFTER the GPU compositor has flushed the current frame,
  /// guaranteeing valid pixel content. [toImageSync] races the GPU and returns
  /// an all-black image on the first frame, causing the "black on first load" bug.
  ///
  /// The [_capturePending] flag prevents concurrent captures from stacking up
  /// when the ticker fires multiple times before the first capture completes.
  void _captureBackground(
      RenderRepaintBoundary boundary, Size size, Offset pos) {
    if (_capturePending) return; // Already capturing — wait for it to finish.
    _capturePending = true;
    final gen = _captureGeneration;
    try {
      boundary.toImage(pixelRatio: 1.0).then((image) {
        _capturePending = false;
        if (!mounted || _isDisposed || gen != _captureGeneration) {
          image.dispose();
          return;
        }
        _disposeBackgroundImage();
        _backgroundImage = image;
        _lastCaptureSize = size;
        _lastCapturePosition = pos;
        setState(() {});
      }).catchError((_) {
        // toImage can fail transiently (e.g. widget detached mid-capture).
        // Clear the flag so the ticker will retry on the next frame.
        _capturePending = false;
      });
    } on Object {
      // Synchronous failure (e.g. detached boundary): clear so future ticks
      // are never wedged.
      _capturePending = false;
    }
  }

  @override
  void didUpdateWidget(LightweightLiquidGlass oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.backgroundKey != oldWidget.backgroundKey) {
      // Key object changed — immediately release the previous boundary's
      // texture, invalidate in-flight captures, and reconcile ticker without
      // sync setState during update.
      _captureGeneration++;
      _disposeBackgroundImage();
      _stableFrameCount = 0;
      _updateTicker(notify: false);
    } else if (widget.backgroundKey != null &&
        !_appPaused &&
        !(_ticker?.isActive ?? false)) {
      // Same key object but ticker is stopped. The RepaintBoundary may have
      // been re-added to the tree (e.g. GlassBackgroundSource re-enabled via
      // the BG Sample toggle). Schedule a post-frame check so the boundary
      // is guaranteed to be mounted and the GlobalKey registered before we
      // attempt to restart the Ticker.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_isDisposed) _updateTicker();
      });
    }
  }

  /// Halts background-capture Tickers during app lifecycle transitions.
  ///
  /// Stopping captures on [AppLifecycleState.inactive] / [paused] prevents
  /// GPU texture creation/destruction from racing with [surfaceChanged] on
  /// the raster thread — the root cause of the ANR observed on Vulkan devices.
  /// Captures restart one frame after [resumed] to let the new surface
  /// stabilise before any [toImage] calls.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.inactive:
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
        _lifecycleGeneration++;
        _appPaused = true;
        if (_ticker?.isActive ?? false) _ticker!.stop();
        break;
      case AppLifecycleState.resumed:
        // Restart one frame after resume so surfaceChanged has completed
        // and the raster thread is not holding any surface locks.
        final gen = ++_lifecycleGeneration;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && !_isDisposed && gen == _lifecycleGeneration) {
            _appPaused = false;
            _updateTicker();
          }
        });
        break;
      case AppLifecycleState.detached:
        break;
    }
  }

  Future<void> _initShader() async {
    // Ensure program is loaded
    if (LightweightLiquidGlass._cachedProgram == null) {
      await LightweightLiquidGlass.preWarm();
      if (!mounted || _isDisposed) return;
      // A surface built before the program loaded paints the calibrated
      // shader-free fallback. Nothing else rebuilds a resting surface, so
      // rebuild it now to hand it the shared shader.
      if (!kIsWeb && LightweightLiquidGlass._sharedShader != null) {
        setState(() {});
        return;
      }
    }

    // On web, create a per-widget shader instance once loaded.
    if (kIsWeb &&
        LightweightLiquidGlass._cachedProgram != null &&
        _webShader == null &&
        mounted &&
        !_isDisposed) {
      setState(() {
        _webShader = LightweightLiquidGlass._cachedProgram!.fragmentShader();
        if (!_loggedCreation) {
          debugPrint(
              '[LightweightGlass] ✓ Created web shader for ${widget.shape.runtimeType}');
          _loggedCreation = true;
        }
      });
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    _captureGeneration++;
    if (_observingLifecycle) {
      WidgetsBinding.instance.removeObserver(this);
      _observingLifecycle = false;
    }
    _ticker?.dispose();
    _ticker = null;
    if (!kIsWeb) {
      // Native shares static _sharedShader across widgets: rebind slot 0 to
      // dummyImage BEFORE disposing _backgroundImage so _sharedShader never
      // retains a disposed GPU texture (Mali Crash 2).
      _disposeBackgroundImage();
    } else if (LightweightLiquidGlass._dummyImage != null) {
      _disposeBackgroundImage();
      _webShader?.dispose();
      _webShader = null;
    } else {
      _webShader?.dispose();
      _webShader = null;
      _disposeBackgroundImage(rebindSampler: false);
    }
    super.dispose();
  }

  ui.FragmentShader? get _activeShader {
    return kIsWeb ? _webShader : LightweightLiquidGlass._sharedShader;
  }

  @override
  Widget build(BuildContext context) {
    final inherited =
        context.dependOnInheritedWidgetOfExactType<InheritedLiquidGlass>();
    final settings =
        widget.settings ?? inherited?.settings ?? const LiquidGlassSettings();
    final shader = _activeShader;

    // Optimization: Skip local blur if provided by ancestor and settings match
    final bool skipBlur = (inherited?.isBlurProvidedByAncestor ?? false) &&
        (widget.settings == null ||
            widget.settings?.blur == inherited?.settings.blur);

    // VQ4: Content-adaptive glass strength proxy.
    // The lightweight shader has no backdrop texture, so platform brightness
    // is used as the luma estimate — dark mode → richer glass (0.15),
    // light mode → subtler glass (0.85). Maps to adaptiveStrength [1.2, 0.8]
    // in the shader, matching iOS 26's adaptive material behaviour.
    final isDark = GlassTheme.brightnessOf(context) == Brightness.dark;
    final backdropLuma = isDark ? 0.15 : 0.85;

    // IMPORTANT — always return the same widget tree structure regardless of
    // whether the shader is loaded yet.
    //
    // Previously, a null shader caused an early return of
    // `ClipPath → Container → child`. Once the shader loaded and `setState`
    // fired, the build switched to `ClipPath → _LightweightGlassEffect → child`.
    // Flutter saw a type change at the same slot (Container ≠
    // _LightweightGlassEffect) and tore down the entire subtree, calling
    // `initState` on every descendant StatefulWidget. This broke scroll
    // positions, controllers, and any user State inside the glass surface.
    //
    // Fix: pass the (nullable) shader directly to _LightweightGlassEffect.
    // The render object detects a null shader and paints a tinted passthrough
    // instead of the full glass effect — visually identical to the old fallback
    // but with a stable Element identity.

    final Widget effect = _LightweightGlassEffect(
      shader: shader,
      settings: settings,
      shape: widget.shape,
      skipBlur: skipBlur,
      glowIntensity: widget.glowIntensity,
      densityFactor: widget.densityFactor,
      indicatorWeight: widget.indicatorWeight,
      backdropLuma: backdropLuma,
      backgroundImage: _backgroundImage,
      backgroundKey: widget.backgroundKey,
      backdropKey: GlassBackdropGroup.keyOf(context),
      // Always keep GlassControlledOpacity mounted so element identity stays
      // stable across visibility transitions (1.0 ↔ <1.0) with zero compositing
      // flag overhead at 1.0 or 0.0, and inside BackdropFilterLayer when
      // 0.0 < alpha < 1.0.
      child: GlassControlledOpacity(
        opacity: settings.visibility,
        child: widget.child,
      ),
    );

    // On Web (CanvasKit), clip LiquidOval with native ClipOval instead of
    // ClipPath(OvalBorder()). Off-web, ClipRRect matches lightweight_glass.frag's
    // circular-arc RRect SDF boundary identically (eliminating the corner-shoulder
    // clip/shader mismatch that occurs when a superellipse clip slices into a
    // circular-arc SDF rim), and Flutter PR #177551 (3.41+) forwards ClipRRect
    // to the iOS PlatformView mutator stack so BackdropFilter clips over
    // PlatformViews.
    if (useWebOvalClip && widget.shape is LiquidOval) {
      return ClipOval(child: effect);
    }
    final shapeRadius = widget.shape.toBorderRadius();
    if (shapeRadius != null) {
      return ClipRRect(borderRadius: shapeRadius, child: effect);
    }
    return ClipPath(
      clipper: ShapeBorderClipper(shape: widget.shape.toOutlinedBorder()),
      child: effect,
    );
  }
}

class _LightweightGlassEffect extends SingleChildRenderObjectWidget {
  const _LightweightGlassEffect({
    required this.shader,
    required this.settings,
    required this.shape,
    required this.skipBlur,
    required this.glowIntensity,
    required this.densityFactor,
    required this.indicatorWeight,
    required this.backdropLuma,
    this.backgroundImage,
    this.backgroundKey,
    this.backdropKey,
    required super.child,
  });

  final ui.FragmentShader? shader;
  final LiquidGlassSettings settings;
  final LiquidShape shape;
  final bool skipBlur;
  final double glowIntensity;
  final double densityFactor;
  final double indicatorWeight;
  final double backdropLuma;
  final ui.Image? backgroundImage;
  final GlobalKey? backgroundKey;
  final BackdropKey? backdropKey;

  @override
  RenderObject createRenderObject(BuildContext context) {
    return _RenderLightweightGlass(
      shader: shader,
      settings: settings,
      shape: shape,
      skipBlur: skipBlur,
      glowIntensity: glowIntensity,
      densityFactor: densityFactor,
      indicatorWeight: indicatorWeight,
      backdropLuma: backdropLuma,
      backgroundImage: backgroundImage,
      backgroundKey: backgroundKey,
      backdropKey: backdropKey,
    );
  }

  @override
  void updateRenderObject(
    BuildContext context,
    covariant _RenderLightweightGlass renderObject,
  ) {
    renderObject
      ..shader = shader
      ..settings = settings
      ..shape = shape
      ..skipBlur = skipBlur
      ..glowIntensity = glowIntensity
      ..densityFactor = densityFactor
      ..indicatorWeight = indicatorWeight
      ..backdropLuma = backdropLuma
      ..backgroundImage = backgroundImage
      ..backgroundKey = backgroundKey
      ..backdropKey = backdropKey;
  }
}

class _RenderLightweightGlass extends RenderProxyBox
    with TransformTrackingRenderObjectMixin
    implements BackdropPassProvider {
  _RenderLightweightGlass({
    required ui.FragmentShader? shader,
    required LiquidGlassSettings settings,
    required LiquidShape shape,
    required bool skipBlur,
    required double glowIntensity,
    required double densityFactor,
    required double indicatorWeight,
    required double backdropLuma,
    ui.Image? backgroundImage,
    GlobalKey? backgroundKey,
    BackdropKey? backdropKey,
  })  : _shader = shader,
        _settings = settings,
        _shape = shape,
        _skipBlur = skipBlur,
        _glowIntensity = glowIntensity,
        _densityFactor = densityFactor,
        _indicatorWeight = indicatorWeight,
        _backdropLuma = backdropLuma,
        _backgroundImage = backgroundImage,
        _backgroundKey = backgroundKey,
        _backdropKey = backdropKey,
        _cachedLightCos = math.cos(settings.lightAngle),
        _cachedLightSin = -math.sin(settings.lightAngle);

  @override
  void onTransformChanged() {
    markNeedsPaint();
  }

  ui.FragmentShader? _shader;
  ui.FragmentShader? get shader => _shader;
  set shader(ui.FragmentShader? value) {
    if (_shader == value) return;
    final wasCompositing = alwaysNeedsCompositing;
    _shader = value;
    // alwaysNeedsCompositing depends on _shader (null → non-null on first async
    // load). Notify the framework so _updateCompositingBits() re-evaluates;
    // without this the stale needsCompositing=false bit persists.
    if (wasCompositing != alwaysNeedsCompositing) {
      markNeedsCompositingBitsUpdate();
    }
    markNeedsPaint();
  }

  LiquidGlassSettings _settings;
  LiquidGlassSettings get settings => _settings;
  set settings(LiquidGlassSettings value) {
    if (_settings == value) return;
    // Invalidate cached filter when blur or saturation changes.
    if (value.effectiveBlur != _settings.effectiveBlur ||
        value.effectiveSaturation != _settings.effectiveSaturation) {
      _cachedBlurFilter = null;
    }
    // Recompute trig only when lightAngle actually changes.
    if (value.lightAngle != _settings.lightAngle) {
      _cachedLightCos = math.cos(value.lightAngle);
      _cachedLightSin = -math.sin(value.lightAngle);
    }
    final wasCompositing = alwaysNeedsCompositing;
    _settings = value;
    // alwaysNeedsCompositing depends on effectiveBlur. Re-evaluate the
    // compositing bit when blur crosses zero so ancestor clips match whether
    // paint() pushes a BackdropFilterLayer.
    if (wasCompositing != alwaysNeedsCompositing) {
      markNeedsCompositingBitsUpdate();
    }
    markNeedsPaint();
  }

  LiquidShape _shape;
  LiquidShape get shape => _shape;
  set shape(LiquidShape value) {
    if (_shape == value) return;
    _shape = value;
    markNeedsPaint();
  }

  bool _skipBlur;
  bool get skipBlur => _skipBlur;
  set skipBlur(bool value) {
    if (_skipBlur == value) return;
    final wasCompositing = alwaysNeedsCompositing;
    _skipBlur = value;
    // alwaysNeedsCompositing depends on _skipBlur. Re-evaluate the compositing
    // bit when ancestor-blur skipping toggles.
    if (wasCompositing != alwaysNeedsCompositing) {
      markNeedsCompositingBitsUpdate();
    }
    markNeedsPaint();
  }

  double _glowIntensity;
  double get glowIntensity => _glowIntensity;
  set glowIntensity(double value) {
    if (_glowIntensity == value) return;
    _glowIntensity = value;
    markNeedsPaint();
  }

  double _densityFactor;
  double get densityFactor => _densityFactor;
  set densityFactor(double value) {
    if (_densityFactor == value) return;
    _densityFactor = value;
    markNeedsPaint();
  }

  double _indicatorWeight;
  double get indicatorWeight => _indicatorWeight;
  set indicatorWeight(double value) {
    if (_indicatorWeight == value) return;
    _indicatorWeight = value;
    markNeedsPaint();
  }

  double _backdropLuma;
  double get backdropLuma => _backdropLuma;
  set backdropLuma(double value) {
    if (_backdropLuma == value) return;
    _backdropLuma = value;
    markNeedsPaint();
  }

  ui.Image? _backgroundImage;
  set backgroundImage(ui.Image? value) {
    if (_backgroundImage == value) return;
    _backgroundImage = value;
    markNeedsPaint();
  }

  GlobalKey? _backgroundKey;
  set backgroundKey(GlobalKey? value) {
    if (_backgroundKey == value) return;
    final wasCompositing = alwaysNeedsCompositing;
    _backgroundKey = value;
    // alwaysNeedsCompositing (and needsTransformTracking) depends on
    // _backgroundKey because only the background-capture path reads
    // localToGlobal() and pushes GeometryTransformTrackingLayer.
    if (wasCompositing != alwaysNeedsCompositing) {
      markNeedsCompositingBitsUpdate();
    }
    markNeedsPaint();
  }

  BackdropKey? _backdropKey;
  set backdropKey(BackdropKey? value) {
    if (identical(_backdropKey, value)) return;
    _backdropKey = value;
    markNeedsPaint();
  }

  final LayerHandle<BackdropFilterLayer> _backdropLayerHandle =
      LayerHandle<BackdropFilterLayer>();

  @override
  Rect? get activeBackdropPassRectLocal =>
      hasSize && _backdropLayerHandle.layer != null
          ? (Offset.zero & size)
          : null;

  @override
  void dispose() {
    _backdropLayerHandle.layer = null;
    _cachedBlurFilter = null;
    _cachedFaceOpticsSettings = null;
    super.dispose();
  }

  // ── Cached light direction (Task 1.3) ─────────────────────────────────────
  // Matches the caching pattern in LiquidGlassRenderObject._cachedLightDir.
  // Avoids recomputing cos/sin on every _updateShaderUniforms call.
  double _cachedLightCos;
  double _cachedLightSin;

  // Cached CoreAnimation face optics — recomputed only when settings or
  // shortest side changes, avoiding per-paint allocations at 120 Hz.
  ResolvedGlassFaceOptics _cachedFaceOptics = ResolvedGlassFaceOptics.disabled;
  LiquidGlassSettings? _cachedFaceOpticsSettings;
  double _cachedFaceOpticsShortestSide = -1.0;

  // ── Cached backdrop filter (Task 1.2) ─────────────────────────────────────
  // The composed blur+saturation ImageFilter is rebuilt only when blur sigma
  // or saturation changes — not on every frame. Eliminates a 20-element
  // List<double> allocation + 2 object allocations per frame per glass widget.
  ui.ImageFilter? _cachedBlurFilter;
  double _cachedFilterBlur = -1;
  double _cachedFilterSat = -1;

  /// Returns the cached blur+saturation filter, rebuilding only when the
  /// blur sigma or saturation has changed since the last call.
  ui.ImageFilter _getBlurFilter(double blurSigma, double sat) {
    if (_cachedBlurFilter != null &&
        _cachedFilterBlur == blurSigma &&
        _cachedFilterSat == sat) {
      return _cachedBlurFilter!;
    }

    if ((sat - 1.0).abs() <= 0.01) {
      _cachedBlurFilter = ui.ImageFilter.blur(
        sigmaX: blurSigma,
        sigmaY: blurSigma,
      );
      _cachedFilterBlur = blurSigma;
      _cachedFilterSat = sat;
      return _cachedBlurFilter!;
    }

    // Standard saturation ColorFilter matrix (ITU-R BT.709 luminance weights).
    const double rw = 0.2126, gw = 0.7152, bw = 0.0722;
    final ui.ColorFilter satFilter = ui.ColorFilter.matrix(<double>[
      rw + (1 - rw) * sat,
      gw - gw * sat,
      bw - bw * sat,
      0,
      0,
      rw - rw * sat,
      gw + (1 - gw) * sat,
      bw - bw * sat,
      0,
      0,
      rw - rw * sat,
      gw - gw * sat,
      bw + (1 - bw) * sat,
      0,
      0,
      0,
      0,
      0,
      1,
      0,
    ]);

    _cachedBlurFilter = ui.ImageFilter.compose(
      outer: satFilter,
      inner: ui.ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
    );
    _cachedFilterBlur = blurSigma;
    _cachedFilterSat = sat;
    return _cachedBlurFilter!;
  }

  // Only push GeometryTransformTrackingLayer when sampling an external
  // background RepaintBoundary (`_backgroundKey != null`), which computes
  // `localToGlobal()` offsets relative to that boundary. The common Standard
  // path (`_backgroundKey == null`) evaluates `lightweight_glass.frag` purely
  // from `canvas.getTransform()` + `FlutterFragCoord()` (Picture-local), so
  // skipping transform tracking avoids an extra composited layer, a picture
  // split, per-frame `getTransformTo(null)` walks, and spurious scroll/sheet
  // repaints.
  @override
  bool get needsTransformTracking => _shader != null && _backgroundKey != null;

  // Composite on demand: only when `paint()` actually pushes a composited
  // layer (`BackdropFilterLayer` for live blur or `GeometryTransformTrackingLayer`
  // for `_backgroundKey`). On zero-blur / ancestor-blurred surfaces without a
  // `backgroundKey`, no layer is pushed so ancestor `ClipOval` / `ClipRRect` /
  // `ClipPath` stay on their fast non-composited canvas clip path without
  // leaking child corners (preserving #644 while fixing #650).
  @override
  bool get alwaysNeedsCompositing =>
      _shader != null &&
      ((!_skipBlur && _settings.effectiveBlur > 0) || _backgroundKey != null);

  @override
  void paint(PaintingContext context, Offset offset) {
    if (child == null || _settings.visibility <= 0.0) {
      _backdropLayerHandle.layer = null;
      layer = null;
      return;
    }

    if (_shader == null) {
      _backdropLayerHandle.layer = null;
      // Calibrated Canvas-only glass fallback while the shader compiles on
      // first mount: zero pushLayer calls so alwaysNeedsCompositing remains
      // false and non-composited ancestor clips stay intact for the child.
      final canvas = context.canvas;
      final rect = offset & size;
      final double vis = _settings.visibility.clamp(0.0, 1.0);
      final baseColor = _settings.effectiveGlassColor;
      if (_settings.bodyMode == GlassBodyMode.clear) {
        if (baseColor.a > 0) {
          canvas.drawRect(rect, Paint()..color = baseColor);
        }
      } else {
        final double frostFloor = _settings.effectiveFrost > 0
            ? (0.16 * _settings.frostOpacity * vis)
            : 0.0;
        final double fillAlpha = math
            .max(baseColor.a, math.max(0.15 * vis, frostFloor))
            .clamp(0.0, 0.85);
        if (fillAlpha > 0) {
          canvas.drawRect(
            rect,
            Paint()..color = baseColor.withValues(alpha: fillAlpha),
          );
        }
      }
      final double whiten = (_settings.whitenStrength * vis).clamp(0.0, 1.0);
      if (whiten > 0.005) {
        canvas.drawRect(
          rect,
          Paint()
            ..color = Color.fromRGBO(
              255,
              255,
              255,
              (whiten * 0.45).clamp(0.0, 0.65),
            ),
        );
      }
      if (_shape.effectiveRadius > 0.0 && vis > 0.01) {
        final double rimAlpha =
            ((_backdropLuma >= 0.5 ? 0.30 : 0.18) * vis).clamp(0.0, 0.45);
        canvas.drawPath(
          _shape.getOuterPath(rect),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.0
            ..color = Color.fromRGBO(255, 255, 255, rimAlpha),
        );
      }
      // TransformTrackingRenderObjectMixin.paint skips pushing its composited
      // tracking layer while `needsTransformTracking` is false (_shader == null)
      // so non-composited ancestor ClipOval / ClipRRect / ClipPath clips remain
      // intact for the child.
      super.paint(context, offset);
      return;
    }

    final blurSigma = _settings.effectiveBlur;
    if (blurSigma > 0 && !_skipBlur) {
      // Compose blur + saturation to match Premium's background treatment.
      // Premium applies Gaussian blur then boosts saturation on the blurred result,
      // giving it richer, deeper colours (the "blue sky through glass" effect).
      // We replicate this by composing: outer=saturationFilter, inner=blurFilter.
      // Result: the blurred background seen through Standard glass is saturated
      // identically to Premium — no background texture capture required.
      //
      // The filter is cached on the render object and only rebuilt when blur
      // sigma or saturation changes — see _getBlurFilter().
      final filter = _getBlurFilter(
        blurSigma,
        _settings.effectiveSaturation,
      );

      final backdropLayer = (_backdropLayerHandle.layer ??=
          BackdropFilterLayer())
        ..filter = filter
        ..backdropKey = _backdropKey;
      context.pushLayer(
        backdropLayer,
        (context, offset) {
          _paintGlassContent(context, offset);
        },
        offset,
      );
    } else {
      _backdropLayerHandle.layer = null;
      _paintGlassContent(context, offset);
    }
  }

  void _paintGlassContent(PaintingContext context, Offset offset) {
    final canvas = context.canvas;
    final matrix = canvas.getTransform();

    final canvasPhysicalX = matrix[12];
    final canvasPhysicalY = matrix[13];
    final scaleX = matrix[0];
    final scaleY = matrix[5];

    final uOrigin = Offset(
      canvasPhysicalX + (offset.dx * scaleX),
      canvasPhysicalY + (offset.dy * scaleY),
    );

    final uScale = Offset(scaleX, scaleY);

    Offset bgRelativeOffset = Offset.zero;
    Size bgSize = const Size(1, 1);

    if (_backgroundKey != null && _backgroundImage != null) {
      final boundary = _safeGetBoundary(_backgroundKey);
      if (boundary != null) {
        final bgGlobalPos = boundary.localToGlobal(Offset.zero);
        final indGlobalPos = localToGlobal(Offset.zero);
        bgRelativeOffset = indGlobalPos - bgGlobalPos;
        bgSize = Size(
          _backgroundImage!.width.toDouble(),
          _backgroundImage!.height.toDouble(),
        );
      }
    }

    _updateShaderUniforms(size, uOrigin, uScale, bgRelativeOffset, bgSize);

    if (_backgroundImage != null) {
      _shader!.setImageSampler(
        0,
        _backgroundImage!,
        filterQuality: FilterQuality.medium, // coverage:ignore-line
      );
    } else {
      _shader!.setImageSampler(
        0,
        LightweightLiquidGlass.dummyImage,
        filterQuality: FilterQuality.medium, // coverage:ignore-line
      );
    }

    final paint = Paint()..shader = _shader!;
    canvas.drawRect(offset & size, paint);

    super.paint(context, offset);
  }

  void _updateShaderUniforms(Size size, Offset physicalOrigin,
      Offset physicalScale, Offset bgOrigin, Size bgSize) {
    // _updateShaderUniforms is only ever called from _paintGlassContent,
    // which is only reached when _shader != null (guarded in paint()).
    // The assertion makes the non-nullability explicit for the analyser.
    final shader = _shader!;
    int index = 0;

    // 0, 1: uSize (vec2) - Layout Pixels (Logical)
    shader.setFloat(index++, size.width);
    shader.setFloat(index++, size.height);

    // 2, 3: uOrigin (vec2) - Physical Pixels (Window Absolute)
    shader.setFloat(index++, physicalOrigin.dx);
    shader.setFloat(index++, physicalOrigin.dy);

    // 4, 5, 6, 7: uGlassColor (vec4)
    //
    // Pass glassColor.alpha unchanged — the shader applies a Fresnel-based
    // modulation in Stage 2.5 (lightweight_glass.frag) so the alpha creates
    // a depth gradient (full at rim, 12% at center) instead of a flat fill.
    // This correctly approximates the 3D SDF Fresnel of the Premium path.
    //
    // Whiten veil: lift glassColor toward white by a ramp of
    // [LiquidGlassSettings.whitenStrength]. This is the Standard-path
    // approximation of the Premium shader's whiten — the Fresnel modulation
    // keeps the center lighter (content reads through) and the rim brighter.
    // Because it is a tint overlay rather than a backdrop color operation, it
    // also works over platform views, where BackdropFilter color ops don't
    // apply. The gain calibrates the veil so a single whitenStrength value
    // reads close to the Premium path's gated whiten at the same value.
    // Material uniforms are uploaded at their resting strength and scaled once
    // as a premultiplied output in lightweight_glass.frag via uRimConfig.w
    // (uVisibility). Passing effective* values here as well would fade body
    // alpha, rim, and specular quadratically (t²), while constant frost/darken
    // floors in the shader would never reach zero without uVisibility.
    final double whitenStrength =
        _settings.whitenStrength.clamp(0.0, 1.0).toDouble();
    const double kWhitenVeilGain = 1.5;
    final double whitenVeil =
        (whitenStrength * kWhitenVeilGain).clamp(0.0, 1.0).toDouble();
    final color = whitenVeil <= 0.0
        ? _settings.glassColor
        // Whitelisted: Used in Color.lerp for glass veil tint math anchor, not a theme color.
        : Color.lerp(
            _settings.glassColor, const Color(0xFFFFFFFF), whitenVeil)!;
    shader.setFloat(index++, (color.r * 255.0).round().clamp(0, 255) / 255.0);
    shader.setFloat(index++, (color.g * 255.0).round().clamp(0, 255) / 255.0);
    shader.setFloat(index++, (color.b * 255.0).round().clamp(0, 255) / 255.0);
    shader.setFloat(index++, color.a.clamp(0.0, 1.0));

    // 8: uThickness (float)
    shader.setFloat(index++, _settings.thickness);

    // 9, 10: uLightDirection (vec2) - [cos(angle), -sin(angle)]
    // lightAngle is in radians (per LiquidGlassSettings API).
    // Uses cached values — trig only recomputed when lightAngle changes.
    shader.setFloat(index++, _cachedLightCos);
    shader.setFloat(index++, _cachedLightSin);

    // 11: uLightIntensity (float)
    shader.setFloat(index++, _settings.lightIntensity);

    // 12: uAmbientStrength (float)
    //
    // Problem: LiquidGlassSettings.figma() hardcodes ambientStrength to 0.1.
    // In the lightweight shader, bodyColor = glassColor.rgb * (ambient + boost),
    // so white * 0.21 ≈ dark grey — far darker than the user intends.
    //
    // Fix: Derive a floor from the glass color's "brightness intent":
    //   brightnessIntent = alpha × luminance × 0.6
    //
    // The alpha encodes HOW OPAQUE the user wants the glass (opacity intent).
    // The luminance encodes HOW BRIGHT the glass color is.
    // Together they express: "how bright do you want the glass body to appear?"
    //
    // Examples:
    //   white @ alpha 0.6  (figma case): 0.6×1.0×0.6=0.36 → max(0.1,0.36)=0.36 ✓ Fixed
    //   white @ alpha 0.12 (standard):   0.12×1.0×0.6=0.07 → max(0.4,0.07)=0.4  ✓ Unchanged
    //   white @ alpha 0.2  (interactive):0.2×1.0×0.6=0.12  → max(0.3,0.12)=0.3  ✓ Unchanged
    //   white @ alpha 0.08 (bottomBar):  0.08×1.0×0.6=0.05 → max(0.5,0.05)=0.5  ✓ Unchanged
    //   dark glass @ alpha 0.8:          0.8×0.12×0.6=0.06 → max(0.1,0.06)=0.1  ✓ Unchanged
    //
    // This only affects the Skia/Web lightweight shader path.
    // Impeller uses a different physical model and is completely unaffected.
    final gc = _settings.glassColor;
    final glassLuminance =
        0.2126 * gc.r + 0.7152 * gc.g + 0.0722 * gc.b; // ITU-R Rec.709
    final brightnessIntent = gc.a * glassLuminance * 0.6;
    final effectiveAmbient = math.max(
      _settings.ambientStrength,
      brightnessIntent,
    );
    shader.setFloat(index++, effectiveAmbient);

    // 13: uSaturation (float)
    shader.setFloat(index++, _settings.saturation);

    // 14: uRefractiveIndex (float)
    shader.setFloat(index++, _settings.refractiveIndex);

    // 15: uChromaticAberration (float)
    shader.setFloat(index++, (_settings.chromaticAberration).clamp(0.0, 1.0));

    // 16: uCornerRadius (float) - Logical
    // For vertically asymmetric shapes, -1.0 selects per-corner radii.
    // Slots 24-27 (uData6) will carry the four per-corner radii in that case.
    final maxRadius = math.min(size.width, size.height) / 2.0;
    double cornerRadius = 0.0;
    double topLeftR = 0.0;
    double topRightR = 0.0;
    double bottomRightR = 0.0;
    double bottomLeftR = 0.0;
    bool isAsymmetric = false;

    switch (_shape) {
      case LiquidVerticalRoundedRectangle(
          :final topRadius,
          :final bottomRadius
        ):
      case LiquidVerticalRoundedSuperellipse(
          :final topRadius,
          :final bottomRadius
        ):
        // Match the clip for both circular and superellipse vertical shapes.
        // Using effectiveRadius here would apply the larger radius to all corners.
        final topR = GlassDefaults.safeRadius(topRadius).clamp(0.0, maxRadius);
        final botR =
            GlassDefaults.safeRadius(bottomRadius).clamp(0.0, maxRadius);
        topLeftR = topR;
        topRightR = topR;
        bottomRightR = botR;
        bottomLeftR = botR;
        isAsymmetric = true;
      case LiquidRoundedRectangle(:final borderRadius):
      case LiquidRoundedSuperellipse(:final borderRadius):
      case LiquidArrowedRoundedSuperellipse(:final borderRadius):
        cornerRadius =
            GlassDefaults.safeRadius(borderRadius).clamp(0.0, maxRadius);
      case LiquidOval():
        cornerRadius = maxRadius;
    }

    shader.setFloat(index++, isAsymmetric ? -1.0 : cornerRadius);

    // 17, 18: uScale (vec2) - Physical Scale (Includes DPR + Transforms)
    shader.setFloat(index++, physicalScale.dx);
    shader.setFloat(index++, physicalScale.dy);

    // 19: uGlowIntensity (float) - Interactive glow strength (0.0-1.0)
    shader.setFloat(index++, _glowIntensity.clamp(0.0, 1.0));

    // 20: uDensityFactor (float) - Elevation physics (0.0-1.0)
    shader.setFloat(index++, _densityFactor.clamp(0.0, 1.0));

    // 21: uIndicatorWeight (float) - Indicator style (0.0-1.0)
    shader.setFloat(index++, _indicatorWeight.clamp(0.0, 1.0));

    // 22 (uData5.z): uSpecularSharpnessF (float-encoded int)
    // 0.0=soft(n=8), 1.0=medium(n=16), 2.0=sharp(n=32)
    // PP2: Flutter's FragmentShader API only exposes setFloat (no setInt). We pass
    // 0.0/1.0/2.0 exactly and the shader does int(round()) to recover the integer.
    // The GPU compiler still sees literal-constant exponents per if/else branch.
    // NOTE: Previously declared as a separate `uniform float uSpecularSharpnessF`
    // at slot 24, but Dart only wrote 23 floats — so slot 24 was always 0 (soft).
    // Fixed: packed into uData5.z so the slot index matches exactly.
    shader.setFloat(index++, _settings.specularSharpness.glslIndex.toDouble());

    // 23 (uData5.w): backdropLuma — VQ4 content-adaptive strength
    // 0.15 = dark platform (richer glass), 0.85 = light platform (subtler glass)
    shader.setFloat(index++, _backdropLuma.clamp(0.0, 1.0));

    // 24..27 (uData6): per-corner radii for asymmetric shapes (GlassModalSheet).
    shader.setFloat(index++, topLeftR);
    shader.setFloat(index++, topRightR);
    shader.setFloat(index++, bottomRightR);
    shader.setFloat(index++, bottomLeftR);

    // 28..31 (uData7): Background texture tracking
    shader.setFloat(index++, bgOrigin.dx);
    shader.setFloat(index++, bgOrigin.dy);
    shader.setFloat(index++, bgSize.width);
    shader.setFloat(index++, bgSize.height);

    // 32: uEdgeAbsorption — Beer-Lambert meniscus rim darkening [0..1].
    // Passed directly — what the caller sets is what the shader gets.
    shader.setFloat(index++, _settings.edgeAbsorption.clamp(0.0, 1.0));

    // 33: uFresnelStrength — grazing-angle Fresnel rim scale [0..∞].
    // Matches the uniform wired in liquid_glass_render.frag via uEdgeConfig.y.
    // Default 1.0 = calibrated iOS 26 baseline (0.10 * adaptiveStrength in shader).
    shader.setFloat(index++, _settings.fresnelStrength.clamp(0.0, 4.0));

    // 34: uBodyMode — 0.0 = adaptive, 1.0 = clear.
    shader.setFloat(
        index++, _settings.bodyMode == GlassBodyMode.clear ? 1.0 : 0.0);

    // 35..38 (uRimConfig): (rimShade, rimLight, rimShadeEnds, visibility)
    shader.setFloat(index++, _settings.rimShade.clamp(0.0, 4.0));
    shader.setFloat(index++, _settings.rimLight.clamp(0.0, 4.0));
    shader.setFloat(index++, _settings.rimShadeEnds.clamp(0.0, 1.0));
    shader.setFloat(index++, _settings.visibility.clamp(0.0, 1.0));

    // 39..42 (uFace): CoreAnimation glassFace tone transform
    final shortestSide = math.min(size.width, size.height);
    if (!identical(_cachedFaceOpticsSettings, _settings) ||
        _cachedFaceOpticsShortestSide != shortestSide) {
      _cachedFaceOptics = resolveGlassFaceOptics(_settings, shortestSide);
      _cachedFaceOpticsSettings = _settings;
      _cachedFaceOpticsShortestSide = shortestSide;
    }
    shader.setFloat(index++, _cachedFaceOptics.faceBlack);
    shader.setFloat(index++, _cachedFaceOptics.faceWhite);
    shader.setFloat(index++, _cachedFaceOptics.faceMaxLuma);
    shader.setFloat(index++, _cachedFaceOptics.faceFillAlpha);
  }
}
