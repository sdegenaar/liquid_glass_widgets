import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:liquid_glass_widgets/src/engine/glass_glow.dart';

/// Recorded canvas draw operation in the audited control's coordinate space.
class _RecordedDraw {
  const _RecordedDraw({
    required this.kind,
    required this.rootBounds,
    required this.hasMaskFilter,
    required this.colorAlpha,
    required this.hasShader,
    required this.blendMode,
  });

  final String kind;
  final Rect rootBounds;
  final bool hasMaskFilter;
  final double colorAlpha;
  final bool hasShader;
  final BlendMode blendMode;

  bool get isAdditiveGlow => hasShader && blendMode == BlendMode.plus;
  bool get isZeroAlphaBlur => hasMaskFilter && colorAlpha <= 0.0;

  @override
  String toString() =>
      '_RecordedDraw($kind, bounds=$rootBounds, blur=$hasMaskFilter, '
      'alpha=${colorAlpha.toStringAsFixed(3)}, shader=$hasShader, '
      'blend=$blendMode)';
}

class _PaintAuditReport {
  final List<_RecordedDraw> draws = <_RecordedDraw>[];
  final List<Rect?> canvasSaveLayers = <Rect?>[];
  int fractionalOpacityLayers = 0;
  int saveLayerClips = 0;
  int imageFilterLayers = 0;

  Iterable<_RecordedDraw> get blurredDraws =>
      draws.where((d) => d.hasMaskFilter);
  Iterable<_RecordedDraw> get zeroAlphaBlurredDraws =>
      draws.where((d) => d.isZeroAlphaBlur);
  Iterable<_RecordedDraw> get additiveGlowDraws =>
      draws.where((d) => d.isAdditiveGlow);
  int get totalOffscreenSaveLayers =>
      canvasSaveLayers.length +
      fractionalOpacityLayers +
      saveLayerClips +
      imageFilterLayers;
}

class _AuditCanvas implements Canvas {
  _AuditCanvas(this._delegate, this._report);

  final ui.Canvas _delegate;
  final _PaintAuditReport _report;

  void _record(String kind, Rect localBounds, Paint paint) {
    final matrix = Matrix4.fromFloat64List(_delegate.getTransform());
    final rootBounds = MatrixUtils.transformRect(matrix, localBounds);
    _report.draws.add(
      _RecordedDraw(
        kind: kind,
        rootBounds: rootBounds,
        hasMaskFilter: paint.maskFilter != null,
        colorAlpha: paint.color.a,
        hasShader: paint.shader != null,
        blendMode: paint.blendMode,
      ),
    );
  }

  @override
  void saveLayer(Rect? bounds, Paint paint) {
    final matrix = Matrix4.fromFloat64List(_delegate.getTransform());
    _report.canvasSaveLayers.add(
      bounds == null ? null : MatrixUtils.transformRect(matrix, bounds),
    );
    _delegate.saveLayer(bounds, paint);
  }

  @override
  void drawCircle(Offset c, double radius, Paint paint) {
    _record('circle', Rect.fromCircle(center: c, radius: radius), paint);
    _delegate.drawCircle(c, radius, paint);
  }

  @override
  void drawOval(Rect rect, Paint paint) {
    _record('oval', rect, paint);
    _delegate.drawOval(rect, paint);
  }

  @override
  void drawRect(Rect rect, Paint paint) {
    _record('rect', rect, paint);
    _delegate.drawRect(rect, paint);
  }

  @override
  void drawRRect(RRect rrect, Paint paint) {
    _record('rrect', rrect.outerRect, paint);
    _delegate.drawRRect(rrect, paint);
  }

  @override
  void drawRSuperellipse(ui.RSuperellipse rsuperellipse, Paint paint) {
    _record('rsuperellipse', rsuperellipse.outerRect, paint);
    _delegate.drawRSuperellipse(rsuperellipse, paint);
  }

  @override
  void drawDRRect(RRect outer, RRect inner, Paint paint) {
    _record('drrect', outer.outerRect, paint);
    _delegate.drawDRRect(outer, inner, paint);
  }

  @override
  void drawPath(Path path, Paint paint) {
    _record('path', path.getBounds(), paint);
    _delegate.drawPath(path, paint);
  }

  @override
  void drawArc(
    Rect rect,
    double startAngle,
    double sweepAngle,
    bool useCenter,
    Paint paint,
  ) {
    _record('arc', rect, paint);
    _delegate.drawArc(rect, startAngle, sweepAngle, useCenter, paint);
  }

  @override
  void save() => _delegate.save();

  @override
  void restore() => _delegate.restore();

  @override
  void restoreToCount(int count) => _delegate.restoreToCount(count);

  @override
  int getSaveCount() => _delegate.getSaveCount();

  @override
  void translate(double dx, double dy) => _delegate.translate(dx, dy);

  @override
  void scale(double sx, [double? sy]) => _delegate.scale(sx, sy);

  @override
  void rotate(double radians) => _delegate.rotate(radians);

  @override
  void skew(double sx, double sy) => _delegate.skew(sx, sy);

  @override
  void transform(Float64List matrix4) => _delegate.transform(matrix4);

  @override
  Float64List getTransform() => _delegate.getTransform();

  @override
  void clipRect(
    Rect rect, {
    ui.ClipOp clipOp = ui.ClipOp.intersect,
    bool doAntiAlias = true,
  }) =>
      _delegate.clipRect(rect, clipOp: clipOp, doAntiAlias: doAntiAlias);

  @override
  void clipRRect(RRect rrect, {bool doAntiAlias = true}) =>
      _delegate.clipRRect(rrect, doAntiAlias: doAntiAlias);

  @override
  void clipRSuperellipse(
    ui.RSuperellipse rsuperellipse, {
    bool doAntiAlias = true,
  }) =>
      _delegate.clipRSuperellipse(rsuperellipse, doAntiAlias: doAntiAlias);

  @override
  void clipPath(Path path, {bool doAntiAlias = true}) =>
      _delegate.clipPath(path, doAntiAlias: doAntiAlias);

  @override
  Rect getLocalClipBounds() => _delegate.getLocalClipBounds();

  @override
  Rect getDestinationClipBounds() => _delegate.getDestinationClipBounds();

  @override
  void drawColor(Color color, BlendMode blendMode) =>
      _delegate.drawColor(color, blendMode);

  @override
  void drawLine(Offset p1, Offset p2, Paint paint) =>
      _delegate.drawLine(p1, p2, paint);

  @override
  void drawPaint(Paint paint) => _delegate.drawPaint(paint);

  @override
  void drawImage(ui.Image image, Offset offset, Paint paint) =>
      _delegate.drawImage(image, offset, paint);

  @override
  void drawImageRect(ui.Image image, Rect src, Rect dst, Paint paint) =>
      _delegate.drawImageRect(image, src, dst, paint);

  @override
  void drawImageNine(
    ui.Image image,
    Rect center,
    Rect dst,
    Paint paint,
  ) =>
      _delegate.drawImageNine(image, center, dst, paint);

  @override
  void drawPicture(ui.Picture picture) => _delegate.drawPicture(picture);

  @override
  void drawParagraph(ui.Paragraph paragraph, Offset offset) =>
      _delegate.drawParagraph(paragraph, offset);

  @override
  void drawPoints(
    ui.PointMode pointMode,
    List<Offset> points,
    Paint paint,
  ) =>
      _delegate.drawPoints(pointMode, points, paint);

  @override
  void drawRawPoints(
    ui.PointMode pointMode,
    Float32List points,
    Paint paint,
  ) =>
      _delegate.drawRawPoints(pointMode, points, paint);

  @override
  void drawVertices(
    ui.Vertices vertices,
    BlendMode blendMode,
    Paint paint,
  ) =>
      _delegate.drawVertices(vertices, blendMode, paint);

  @override
  void drawAtlas(
    ui.Image atlas,
    List<RSTransform> transforms,
    List<Rect> rects,
    List<Color>? colors,
    BlendMode? blendMode,
    Rect? cullRect,
    Paint paint,
  ) =>
      _delegate.drawAtlas(
        atlas,
        transforms,
        rects,
        colors,
        blendMode,
        cullRect,
        paint,
      );

  @override
  void drawRawAtlas(
    ui.Image atlas,
    Float32List rstTransforms,
    Float32List rects,
    Int32List? colors,
    BlendMode? blendMode,
    Rect? cullRect,
    Paint paint,
  ) =>
      _delegate.drawRawAtlas(
        atlas,
        rstTransforms,
        rects,
        colors,
        blendMode,
        cullRect,
        paint,
      );

  @override
  void drawShadow(
    Path path,
    Color color,
    double elevation,
    bool transparentOccluder,
  ) =>
      _delegate.drawShadow(path, color, elevation, transparentOccluder);
}

/// PaintingContext that descends unconditionally through RepaintBoundaries so
/// every draw command and saveLayer inside a subtree is captured in root space.
class _AuditPaintingContext extends PaintingContext {
  _AuditPaintingContext(
    super.containerLayer,
    super.estimatedBounds,
    this._canvas,
    this._report,
  );

  final _AuditCanvas _canvas;
  final _PaintAuditReport _report;

  @override
  Canvas get canvas => _canvas;

  @override
  void paintChild(RenderObject child, Offset offset) {
    _canvas.save();
    _canvas.translate(offset.dx, offset.dy);
    child.paint(this, Offset.zero);
    _canvas.restore();
  }

  @override
  void pushLayer(
    ContainerLayer childLayer,
    PaintingContextCallback painter,
    Offset offset, {
    Rect? childPaintBounds,
  }) {
    if (childLayer is OpacityLayer) {
      final alpha = childLayer.alpha ?? 255;
      if (alpha > 0 && alpha < 255) {
        _report.fractionalOpacityLayers++;
      }
    } else if (childLayer is ClipPathLayer &&
        childLayer.clipBehavior == Clip.antiAliasWithSaveLayer) {
      _report.saveLayerClips++;
    } else if (childLayer is ClipRRectLayer &&
        childLayer.clipBehavior == Clip.antiAliasWithSaveLayer) {
      _report.saveLayerClips++;
    } else if (childLayer is ClipRectLayer &&
        childLayer.clipBehavior == Clip.antiAliasWithSaveLayer) {
      _report.saveLayerClips++;
    } else if (childLayer is ImageFilterLayer) {
      _report.imageFilterLayers++;
    }
    _canvas.save();
    _canvas.translate(offset.dx, offset.dy);
    painter(this, Offset.zero);
    _canvas.restore();
  }

  @override
  OpacityLayer pushOpacity(
    Offset offset,
    int alpha,
    PaintingContextCallback painter, {
    OpacityLayer? oldLayer,
  }) {
    if (alpha > 0 && alpha < 255) {
      _report.fractionalOpacityLayers++;
    }
    _canvas.save();
    _canvas.translate(offset.dx, offset.dy);
    painter(this, Offset.zero);
    _canvas.restore();
    return oldLayer ?? OpacityLayer(offset: offset, alpha: alpha);
  }

  @override
  ClipPathLayer? pushClipPath(
    bool needsCompositing,
    Offset offset,
    Rect bounds,
    Path clipPath,
    PaintingContextCallback painter, {
    Clip clipBehavior = Clip.antiAlias,
    ClipPathLayer? oldLayer,
  }) {
    if (clipBehavior == Clip.antiAliasWithSaveLayer) {
      _report.saveLayerClips++;
    }
    _canvas.save();
    _canvas.translate(offset.dx, offset.dy);
    _canvas.clipPath(clipPath, doAntiAlias: clipBehavior != Clip.hardEdge);
    painter(this, Offset.zero);
    _canvas.restore();
    return null;
  }

  @override
  ClipRRectLayer? pushClipRRect(
    bool needsCompositing,
    Offset offset,
    Rect bounds,
    RRect clipRRect,
    PaintingContextCallback painter, {
    Clip clipBehavior = Clip.antiAlias,
    ClipRRectLayer? oldLayer,
  }) {
    if (clipBehavior == Clip.antiAliasWithSaveLayer) {
      _report.saveLayerClips++;
    }
    _canvas.save();
    _canvas.translate(offset.dx, offset.dy);
    _canvas.clipRRect(clipRRect, doAntiAlias: clipBehavior != Clip.hardEdge);
    painter(this, Offset.zero);
    _canvas.restore();
    return null;
  }

  @override
  ClipRectLayer? pushClipRect(
    bool needsCompositing,
    Offset offset,
    Rect clipRect,
    PaintingContextCallback painter, {
    Clip clipBehavior = Clip.hardEdge,
    ClipRectLayer? oldLayer,
  }) {
    if (clipBehavior == Clip.antiAliasWithSaveLayer) {
      _report.saveLayerClips++;
    }
    _canvas.save();
    _canvas.translate(offset.dx, offset.dy);
    _canvas.clipRect(clipRect, doAntiAlias: clipBehavior != Clip.hardEdge);
    painter(this, Offset.zero);
    _canvas.restore();
    return null;
  }

  @override
  TransformLayer? pushTransform(
    bool needsCompositing,
    Offset offset,
    Matrix4 transform,
    PaintingContextCallback painter, {
    TransformLayer? oldLayer,
  }) {
    _canvas.save();
    _canvas.translate(offset.dx, offset.dy);
    _canvas.transform(transform.storage);
    painter(this, Offset.zero);
    _canvas.restore();
    return null;
  }

  void finish() => stopRecordingIfNeeded();
}

_PaintAuditReport _auditPaint(RenderObject root) {
  final recorder = ui.PictureRecorder();
  final rawCanvas = ui.Canvas(recorder);
  final report = _PaintAuditReport();
  final auditCanvas = _AuditCanvas(rawCanvas, report);
  final container = ContainerLayer();
  final bounds = root.paintBounds.isEmpty
      ? const Rect.fromLTWH(0, 0, 1000, 1000)
      : root.paintBounds;
  final context = _AuditPaintingContext(container, bounds, auditCanvas, report);
  try {
    root.paint(context, Offset.zero);
    context.finish();
  } finally {
    container.dispose();
    recorder.endRecording().dispose();
  }
  return report;
}

void _expectRectWithin(Rect actual, Rect limit, {required String reason}) {
  const eps = 0.5;
  expect(actual.left, greaterThanOrEqualTo(limit.left - eps), reason: reason);
  expect(actual.top, greaterThanOrEqualTo(limit.top - eps), reason: reason);
  expect(actual.right, lessThanOrEqualTo(limit.right + eps), reason: reason);
  expect(actual.bottom, lessThanOrEqualTo(limit.bottom + eps), reason: reason);
}

Widget _harness(Widget child, {GlassStyle style = GlassStyle.ios27}) {
  return MaterialApp(
    home: GlassTheme(
      data: GlassThemeData(
        brightness: Brightness.light,
        style: style,
      ),
      child: Scaffold(
        body: AdaptiveLiquidGlassLayer(
          child: Center(child: child),
        ),
      ),
    ),
  );
}

void main() {
  group('Pressed-state GPU/paint hygiene audit (#629 follow-up)', () {
    testWidgets(
      'GlassButton (circle, wide pill edge press, extreme glowRadius, prominent, transparent) '
      'emits 0 MaskFilter.blur draws, 0 saveLayers, and tightly bounded glow primitives while pressed',
      (tester) async {
        final cases = <({String name, Widget widget, Alignment pressAt})>[
          (
            name: 'default 44x44 circle',
            widget: GlassButton(
              icon: const Icon(CupertinoIcons.add),
              width: 44,
              height: 44,
              onTap: () {},
            ),
            pressAt: Alignment.center,
          ),
          (
            name: 'wide 320x44 pill pressed near left edge',
            widget: GlassButton.custom(
              width: 320,
              height: 44,
              glowRadius: 4.0,
              onTap: () {},
              child: const Text('Continue'),
            ),
            pressAt: Alignment.centerLeft,
          ),
          (
            name: 'extreme glowRadius: 20 on 44x44 button',
            widget: GlassButton(
              icon: const Icon(CupertinoIcons.star),
              width: 44,
              height: 44,
              glowRadius: 20.0,
              onTap: () {},
            ),
            pressAt: Alignment.center,
          ),
          (
            name: 'prominent pill button',
            widget: GlassButton.custom(
              width: 140,
              height: 44,
              style: GlassButtonStyle.prominent,
              onTap: () {},
              child: const Text('Save'),
            ),
            pressAt: Alignment.center,
          ),
          (
            name: 'transparent icon button',
            widget: GlassButton(
              icon: const Icon(CupertinoIcons.xmark),
              width: 44,
              height: 44,
              style: GlassButtonStyle.transparent,
              onTap: () {},
            ),
            pressAt: Alignment.center,
          ),
        ];

        for (final c in cases) {
          await tester.pumpWidget(_harness(c.widget));
          await tester.pumpAndSettle();

          final buttonFinder = find.byType(GlassButton);
          final rect = tester.getRect(buttonFinder);
          final target = c.pressAt == Alignment.centerLeft
              ? Offset(rect.left + 16, rect.center.dy)
              : rect.center;
          final gesture = await tester.startGesture(target);
          await tester.pumpAndSettle();

          final buttonRo = tester.renderObject<RenderBox>(buttonFinder);
          expect(
            tester.binding.hasScheduledFrame,
            isFalse,
            reason: '${c.name}: stationary held press must settle to 0 frames.',
          );
          final report = _auditPaint(buttonRo);

          expect(
            report.additiveGlowDraws,
            isNotEmpty,
            reason: '${c.name}: expected active pressed glow draw.',
          );
          expect(
            report.blurredDraws,
            isEmpty,
            reason:
                '${c.name}: GlassGlow must fold blur analytically with 0 MaskFilter.blur draws (got ${report.blurredDraws}).',
          );
          expect(
            report.totalOffscreenSaveLayers,
            0,
            reason: '${c.name}: expected 0 offscreen saveLayers while pressed.',
          );

          // Native LiquidStretch inflates up to ~17 pt around the button.
          final allowed = (Offset.zero & buttonRo.size).inflate(24.0);
          for (final draw in report.additiveGlowDraws) {
            _expectRectWithin(
              draw.rootBounds,
              allowed,
              reason: '${c.name}: oversized glow primitive $draw > $allowed.',
            );
          }

          await gesture.up();
          await tester.pumpAndSettle();
        }
      },
    );

    testWidgets(
      'GlassButton honors explicit glowBlurRadius override when glowRadius is null',
      (tester) async {
        await tester.pumpWidget(
          _harness(
            GlassButton(
              icon: const Icon(CupertinoIcons.heart),
              glowBlurRadius: 0.0,
              onTap: () {},
            ),
          ),
        );
        final glow = tester.widget<GlassGlow>(find.byType(GlassGlow));
        expect(glow.glowBlurRadius, 0.0);
      },
    );

    testWidgets(
      'GlassIconButton (default circle, roundedSquare, and extreme glowRadius: 20) '
      'emits 0 MaskFilter.blur draws, 0 saveLayers, and bounded glow primitives while pressed',
      (tester) async {
        for (final entry in <({
          String name,
          GlassIconButtonShape shape,
          double? glowRadius,
        })>[
          (
            name: 'default circle',
            shape: GlassIconButtonShape.circle,
            glowRadius: null
          ),
          (
            name: 'roundedSquare',
            shape: GlassIconButtonShape.roundedSquare,
            glowRadius: null,
          ),
          (
            name: 'circle glowRadius 20',
            shape: GlassIconButtonShape.circle,
            glowRadius: 20.0,
          ),
        ]) {
          await tester.pumpWidget(
            _harness(
              GlassIconButton(
                icon: const Icon(CupertinoIcons.ellipsis),
                shape: entry.shape,
                glowRadius: entry.glowRadius,
                onPressed: () {},
              ),
            ),
          );
          await tester.pumpAndSettle();

          final finder = find.byType(GlassIconButton);
          final gesture = await tester.startGesture(tester.getCenter(finder));
          await tester.pumpAndSettle();

          final ro = tester.renderObject<RenderBox>(finder);
          expect(tester.binding.hasScheduledFrame, isFalse, reason: entry.name);
          final report = _auditPaint(ro);
          expect(report.additiveGlowDraws, isNotEmpty, reason: entry.name);
          expect(report.blurredDraws, isEmpty, reason: entry.name);
          expect(report.totalOffscreenSaveLayers, 0, reason: entry.name);

          final allowed = (Offset.zero & ro.size).inflate(24.0);
          for (final draw in report.additiveGlowDraws) {
            _expectRectWithin(draw.rootBounds, allowed, reason: entry.name);
          }

          await gesture.up();
          await tester.pumpAndSettle();
        }
      },
    );

    testWidgets(
      'GlassToggle (off and on) emits 0 MaskFilter.blur draws, 0 saveLayers, '
      'and bounded glow primitives while pressed',
      (tester) async {
        for (final value in [false, true]) {
          await tester.pumpWidget(
            _harness(
              GlassToggle.button(
                value: value,
                label: 'Bold',
                onChanged: (_) {},
              ),
            ),
          );
          await tester.pumpAndSettle();

          final finder = find.byType(GlassToggle);
          final gesture = await tester.startGesture(tester.getCenter(finder));
          await tester.pumpAndSettle();

          final ro = tester.renderObject<RenderBox>(finder);
          expect(tester.binding.hasScheduledFrame, isFalse,
              reason: 'value=$value');
          final report = _auditPaint(ro);
          expect(report.additiveGlowDraws, isNotEmpty, reason: 'value=$value');
          expect(report.blurredDraws, isEmpty, reason: 'value=$value');
          expect(report.totalOffscreenSaveLayers, 0, reason: 'value=$value');

          final allowed = (Offset.zero & ro.size).inflate(24.0);
          for (final draw in report.additiveGlowDraws) {
            _expectRectWithin(draw.rootBounds, allowed, reason: 'value=$value');
          }

          await gesture.up();
          await tester.pumpAndSettle();
        }
      },
    );

    testWidgets(
      'GlassSwitch (iOS 27 and classic) skips zero-alpha resting thumbShadow blurs, '
      'omits dead lazy GlassGlow mid-ramp and settled, pushes 0 saveLayers, and settles while held',
      (tester) async {
        for (final style in [GlassStyle.ios27, GlassStyle.classic]) {
          await tester.pumpWidget(
            _harness(
              GlassSwitch(value: false, onChanged: (_) {}),
              style: style,
            ),
          );
          await tester.pumpAndSettle();

          final finder = find.byType(GlassSwitch);
          final gesture = await tester.startGesture(tester.getCenter(finder));

          // Mid-ramp: no dead GlassGlow mounted and at most 1 fractional
          // opacity layer (materialContent's intentional Impeller fade).
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 60));
          expect(
            find.descendant(of: finder, matching: find.byType(GlassGlow)),
            findsNothing,
            reason: '$style: GlassSwitch must not mount dead lazy GlassGlow.',
          );
          final midReport = _auditPaint(tester.renderObject<RenderBox>(finder));
          expect(midReport.fractionalOpacityLayers, lessThanOrEqualTo(1));
          expect(midReport.imageFilterLayers, 0);

          await tester.pumpAndSettle();
          expect(tester.binding.hasScheduledFrame, isFalse, reason: '$style');

          final ro = tester.renderObject<RenderBox>(finder);
          final report = _auditPaint(ro);

          expect(
            report.blurredDraws,
            isNotEmpty,
            reason: '$style: expected lifted LensInnerShadowPainter draw.',
          );
          expect(
            report.zeroAlphaBlurredDraws,
            isEmpty,
            reason:
                '$style: faded resting thumbShadow must not emit zero-alpha MaskFilter.blur draws while pressed.',
          );
          expect(
            report.totalOffscreenSaveLayers,
            0,
            reason: '$style: expected 0 offscreen saveLayers while held.',
          );
          expect(
            find.descendant(of: finder, matching: find.byType(GlassGlow)),
            findsNothing,
            reason: '$style: GlassSwitch must not mount dead lazy GlassGlow.',
          );

          final allowed = (Offset.zero & ro.size).inflate(48.0);
          for (final draw in report.blurredDraws) {
            _expectRectWithin(
              draw.rootBounds,
              allowed,
              reason: '$style: oversized blur draw $draw > $allowed.',
            );
          }

          await gesture.up();
          await tester.pumpAndSettle();
        }
      },
    );

    testWidgets(
      'GlassSlider (iOS 27 and classic with custom glow) skips zero-alpha resting '
      'thumbShadow blurs, paints an active zero-blur clipped inline glow when enabled, '
      'adds no OpacityLayer for the glow mid-ramp, and settles while held',
      (tester) async {
        for (final entry in <({
          GlassStyle style,
          Color? glowColor,
          bool expectGlow,
        })>[
          (style: GlassStyle.ios27, glowColor: null, expectGlow: false),
          (
            style: GlassStyle.classic,
            glowColor: const Color(0x33FFFFFF),
            expectGlow: true,
          ),
        ]) {
          await tester.pumpWidget(
            _harness(
              SizedBox(
                width: 260,
                child: GlassSlider(
                  value: 0.5,
                  glowColor: entry.glowColor,
                  onChanged: (_) {},
                ),
              ),
              style: entry.style,
            ),
          );
          await tester.pumpAndSettle();

          final finder = find.byType(GlassSlider);
          final gesture = await tester.startGesture(tester.getCenter(finder));

          // Mid-ramp: thumb glow uses inline CustomPaint (0 extra OpacityLayer
          // beyond materialContent's single intentional Impeller fade).
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 60));
          expect(
            find.descendant(of: finder, matching: find.byType(GlassGlow)),
            findsNothing,
          );
          final midReport = _auditPaint(tester.renderObject<RenderBox>(finder));
          expect(midReport.fractionalOpacityLayers, lessThanOrEqualTo(1));
          expect(midReport.imageFilterLayers, 0);

          await tester.pumpAndSettle();
          expect(
            tester.binding.hasScheduledFrame,
            isFalse,
            reason: '${entry.style}',
          );

          final ro = tester.renderObject<RenderBox>(finder);
          final report = _auditPaint(ro);

          expect(
            report.blurredDraws,
            isNotEmpty,
            reason: '${entry.style}: expected lifted LensInnerShadowPainter.',
          );
          expect(
            report.zeroAlphaBlurredDraws,
            isEmpty,
            reason:
                '${entry.style}: faded resting thumbShadow must not emit zero-alpha MaskFilter.blur draws while pressed.',
          );
          expect(
            report.totalOffscreenSaveLayers,
            0,
            reason:
                '${entry.style}: expected 0 offscreen saveLayers while held.',
          );
          if (entry.expectGlow) {
            expect(
              report.additiveGlowDraws,
              isNotEmpty,
              reason:
                  '${entry.style}: expected active inline additive thumb glow draw.',
            );
            expect(
              report.additiveGlowDraws.where((d) => d.hasMaskFilter),
              isEmpty,
            );
          } else {
            expect(report.additiveGlowDraws, isEmpty);
          }

          final allowed = (Offset.zero & ro.size).inflate(48.0);
          for (final draw in [
            ...report.blurredDraws,
            ...report.additiveGlowDraws,
          ]) {
            _expectRectWithin(
              draw.rootBounds,
              allowed,
              reason: '${entry.style}: oversized draw $draw > $allowed.',
            );
          }

          await gesture.up();
          await tester.pumpAndSettle();
        }
      },
    );

    testWidgets(
      'GlassSegmentedControl (fixed and scrollable) emits 0 zero-alpha blurs, '
      '0 fractional opacity layers, and at most 1 clip saveLayer while held pressed',
      (tester) async {
        const segments = <GlassSegment>[
          GlassSegment(label: 'Day'),
          GlassSegment(label: 'Week'),
          GlassSegment(label: 'Month'),
          GlassSegment(label: 'Year'),
        ];

        for (final scrollable in [false, true]) {
          await tester.pumpWidget(
            _harness(
              SizedBox(
                width: scrollable ? 240 : 320,
                child: scrollable
                    ? GlassSegmentedControl.scrollable(
                        segments: segments,
                        selectedIndex: 0,
                        onSegmentSelected: (_) {},
                      )
                    : GlassSegmentedControl(
                        segments: segments.sublist(0, 3),
                        selectedIndex: 0,
                        onSegmentSelected: (_) {},
                      ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          final finder = find.byType(GlassSegmentedControl);
          final rect = tester.getRect(finder);
          final gesture = await tester.startGesture(
            Offset(rect.left + 40, rect.center.dy),
          );
          await tester.pumpAndSettle();
          final ro = tester.renderObject<RenderBox>(finder);
          expect(
            tester.binding.hasScheduledFrame,
            isFalse,
            reason: 'scrollable=$scrollable',
          );
          final report = _auditPaint(ro);
          expect(report.imageFilterLayers, 0);

          expect(
            report.blurredDraws,
            isNotEmpty,
            reason:
                'scrollable=$scrollable: expected lifted lens inner shadow.',
          );
          expect(
            report.zeroAlphaBlurredDraws,
            isEmpty,
            reason: 'scrollable=$scrollable: no zero-alpha blurs while held.',
          );
          expect(
            report.canvasSaveLayers,
            isEmpty,
            reason: 'scrollable=$scrollable: no Canvas.saveLayer while held.',
          );
          expect(
            report.fractionalOpacityLayers,
            0,
            reason:
                'scrollable=$scrollable: no fractional OpacityLayer while held.',
          );
          expect(
            report.saveLayerClips,
            lessThanOrEqualTo(1),
            reason:
                'scrollable=$scrollable: at most 1 lens mask clip saveLayer.',
          );

          final allowed = (Offset.zero & ro.size).inflate(48.0);
          for (final draw in report.blurredDraws) {
            _expectRectWithin(
              draw.rootBounds,
              allowed,
              reason: 'scrollable=$scrollable: oversized blur $draw.',
            );
          }

          await gesture.up();
          await tester.pumpAndSettle();
        }
      },
    );

    testWidgets(
      'GlassTabBar.bottom bounds wide interaction glow with 0 glow blurs and at most 1 clip saveLayer while pressed',
      (tester) async {
        const tabs = <GlassTab>[
          GlassTab(icon: Icon(CupertinoIcons.home), label: 'Home'),
          GlassTab(icon: Icon(CupertinoIcons.search), label: 'Search'),
          GlassTab(icon: Icon(CupertinoIcons.person), label: 'Profile'),
        ];

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Align(
                alignment: Alignment.bottomCenter,
                child: GlassTabBar.bottom(
                  tabs: tabs,
                  selectedIndex: 0,
                  interactionGlowRadius: 5.0,
                  onTabSelected: (_) {},
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final barFinder = find.byType(GlassTabBar);
        final rect = tester.getRect(barFinder);
        final gesture = await tester.startGesture(
          Offset(rect.left + 48, rect.center.dy),
        );
        await tester.pumpAndSettle();

        final barRo = tester.renderObject<RenderBox>(barFinder);
        expect(tester.binding.hasScheduledFrame, isFalse);
        final report = _auditPaint(barRo);

        expect(report.additiveGlowDraws, isNotEmpty);
        expect(
          report.additiveGlowDraws.where((d) => d.hasMaskFilter),
          isEmpty,
          reason: 'Tab bar press glow must not use MaskFilter.blur.',
        );
        expect(report.zeroAlphaBlurredDraws, isEmpty);
        expect(report.canvasSaveLayers, isEmpty);
        expect(report.fractionalOpacityLayers, 0);
        expect(report.saveLayerClips, lessThanOrEqualTo(1));
        expect(report.imageFilterLayers, 0);

        final allowedGlow = (Offset.zero & barRo.size).inflate(20.0);
        for (final draw in report.additiveGlowDraws) {
          _expectRectWithin(
            draw.rootBounds,
            allowedGlow,
            reason: 'Tab bar glow primitive escaped bounds: $draw.',
          );
        }

        await gesture.up();
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'GlassTabBar.searchable clips every GlassGlow and avoids OpacityLayer on collapsed PressAmbientLift',
      (tester) async {
        const tabs = <GlassTab>[
          GlassTab(icon: Icon(CupertinoIcons.home), label: 'Home'),
          GlassTab(icon: Icon(CupertinoIcons.music_note), label: 'Music'),
          GlassTab(icon: Icon(CupertinoIcons.person), label: 'Profile'),
        ];
        final controller = TextEditingController();
        addTearDown(controller.dispose);

        // 1. Default collapsed search pill uses PressAmbientLift with 0 OpacityLayer
        // and settles with 0 scheduled frames; pressing the main searchable tab
        // track keeps its glow bounded and free of MaskFilter.blur.
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Align(
                alignment: Alignment.bottomCenter,
                child: GlassTabBar.searchable(
                  tabs: tabs,
                  selectedIndex: 0,
                  onTabSelected: (_) {},
                  searchConfig: GlassSearchBarConfig(
                    controller: controller,
                    onSearchToggle: (_) {},
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final searchPill = find.byKey(const ValueKey('pill-collapsed')).last;
        final gesture = await tester.startGesture(tester.getCenter(searchPill));
        await tester.pumpAndSettle();
        expect(tester.binding.hasScheduledFrame, isFalse);
        final pillReport = _auditPaint(tester.renderObject(searchPill));
        expect(
          pillReport.draws.where((d) => d.kind == 'rect' && d.colorAlpha > 0),
          isNotEmpty,
          reason: 'Expected active PressAmbientLift fill rect while held.',
        );
        expect(pillReport.totalOffscreenSaveLayers, 0);
        expect(pillReport.blurredDraws, isEmpty);
        await gesture.cancel();
        await tester.pumpAndSettle();

        final barRect = tester.getRect(find.byType(GlassTabBar));
        final trackGesture = await tester.startGesture(
          Offset(barRect.left + 48, barRect.center.dy),
        );
        await tester.pumpAndSettle();
        expect(tester.binding.hasScheduledFrame, isFalse);
        final barRo = tester.renderObject<RenderBox>(find.byType(GlassTabBar));
        final trackReport = _auditPaint(barRo);
        expect(trackReport.additiveGlowDraws, isNotEmpty);
        expect(
          trackReport.additiveGlowDraws.where((d) => d.hasMaskFilter),
          isEmpty,
        );
        expect(trackReport.zeroAlphaBlurredDraws, isEmpty);
        expect(trackReport.fractionalOpacityLayers, 0);
        expect(trackReport.imageFilterLayers, 0);
        expect(trackReport.saveLayerClips, lessThanOrEqualTo(1));
        for (final draw in trackReport.additiveGlowDraws) {
          _expectRectWithin(
            draw.rootBounds,
            (Offset.zero & barRo.size).inflate(20.0),
            reason: 'Searchable tab track glow escaped bounds: $draw.',
          );
        }
        await trackGesture.up();
        await tester.pumpAndSettle();

        // 2. Expanded search pill and custom-glow collapsed/minimized pills all
        // supply non-null clippers AND emit active, clipped, zero-blur glows on press.
        for (final isSearchActive in [false, true]) {
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: Align(
                  alignment: Alignment.bottomCenter,
                  child: GlassTabBar.searchable(
                    tabs: tabs,
                    selectedIndex: 0,
                    isSearchActive: isSearchActive,
                    interactionGlowColor: const Color(0x33FFFFFF),
                    onTabSelected: (_) {},
                    searchConfig: GlassSearchBarConfig(
                      controller: controller,
                      onSearchToggle: (_) {},
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          final glows = tester.widgetList<GlassGlow>(find.byType(GlassGlow));
          expect(glows, isNotEmpty);
          for (final glow in glows) {
            expect(
              glow.clipper,
              isNotNull,
              reason:
                  'GlassTabBar.searchable (active=$isSearchActive) mounted an unclipped GlassGlow.',
            );
          }

          final targetGlow = find.byType(GlassGlowLayer).last;
          final glowRo = tester.renderObject<RenderBox>(targetGlow);
          final press = await tester.startGesture(tester.getCenter(targetGlow));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 250));
          final glowReport = _auditPaint(glowRo);
          expect(
            glowReport.additiveGlowDraws,
            isNotEmpty,
            reason:
                'GlassTabBar.searchable (active=$isSearchActive): expected active pill glow.',
          );
          expect(
            glowReport.additiveGlowDraws.where((d) => d.hasMaskFilter),
            isEmpty,
          );
          for (final draw in glowReport.additiveGlowDraws) {
            _expectRectWithin(
              draw.rootBounds,
              (Offset.zero & glowRo.size).inflate(1.0),
              reason:
                  'GlassTabBar.searchable (active=$isSearchActive) pill glow escaped layer bounds: $draw.',
            );
          }
          await press.cancel();
          await tester.pumpAndSettle();
        }
      },
    );

    testWidgets(
      'GlassPullDownButton emits 0 MaskFilter.blur glow draws both on held trigger '
      'and while continuously swiping onto the opened menu platter',
      (tester) async {
        // 1. Trigger held down without immediate continuous swipe.
        await tester.pumpWidget(
          _harness(
            GlassPullDownButton(
              enableContinuousSwipe: false,
              items: [
                GlassMenuItem(title: 'Copy', onTap: () {}),
                GlassMenuItem(title: 'Share', onTap: () {}),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();

        final triggerFinder = find.byType(GlassPullDownButton);
        final triggerGesture =
            await tester.startGesture(tester.getCenter(triggerFinder));
        await tester.pumpAndSettle();

        final triggerRo = tester.renderObject<RenderBox>(triggerFinder);
        expect(tester.binding.hasScheduledFrame, isFalse);
        final triggerReport = _auditPaint(triggerRo);
        expect(triggerReport.additiveGlowDraws, isNotEmpty);
        expect(triggerReport.blurredDraws, isEmpty);
        expect(triggerReport.totalOffscreenSaveLayers, 0);
        _expectRectWithin(
          triggerReport.additiveGlowDraws.first.rootBounds,
          (Offset.zero & triggerRo.size).inflate(24.0),
          reason: 'Pull-down trigger glow primitive escaped bounds.',
        );
        await triggerGesture.cancel();
        await tester.pumpAndSettle();

        // 2. Default continuous swipe opens GlassMenu and feeds touch glow
        // (previously blurRadius: 40 MaskFilter.blur with 120 pt padding).
        await tester.pumpWidget(
          _harness(
            GlassPullDownButton(
              items: [
                GlassMenuItem(title: 'Copy', onTap: () {}),
                GlassMenuItem(title: 'Share', onTap: () {}),
                GlassMenuItem(title: 'Delete', onTap: () {}),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();

        final swipeGesture = await tester.startGesture(
          tester.getCenter(find.byType(GlassPullDownButton)),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        final shareItem = find.text('Share');
        expect(shareItem, findsOneWidget);
        await swipeGesture.moveTo(tester.getCenter(shareItem));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        // Assert directly on the opened GlassMenu platter's GlassGlowLayer
        // (distinct from the trigger button's own smaller layer).
        final platterLayer = find.ancestor(
          of: shareItem,
          matching: find.byType(GlassGlowLayer),
        );
        expect(platterLayer, findsOneWidget);
        final platterRo = tester.renderObject<RenderBox>(platterLayer);
        final platterReport = _auditPaint(platterRo);
        expect(
          platterReport.additiveGlowDraws,
          isNotEmpty,
          reason:
              'Expected active additive glow draw specifically on the opened GlassMenu platter.',
        );
        expect(
          platterReport.additiveGlowDraws.where((d) => d.hasMaskFilter),
          isEmpty,
          reason:
              'GlassPullDownButton/GlassMenu platter glow must not use MaskFilter.blur.',
        );
        expect(platterReport.imageFilterLayers, 0);
        final platterAllowed = (Offset.zero & platterRo.size).inflate(1.0);
        for (final draw in platterReport.additiveGlowDraws) {
          _expectRectWithin(
            draw.rootBounds,
            platterAllowed,
            reason: 'Menu platter glow primitive escaped layer bounds: $draw.',
          );
        }

        await swipeGesture.cancel();
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'GlassTextField clips its GlassGlow to widget.shape and emits 0 MaskFilter.blur while pressed',
      (tester) async {
        await tester.pumpWidget(
          _harness(
            const SizedBox(
              width: 240,
              child: GlassTextField(placeholder: 'Search'),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final glow = tester.widget<GlassGlow>(find.byType(GlassGlow));
        expect(glow.clipper, isNotNull);

        final layerFinder = find.byType(GlassGlowLayer);
        final press = await tester.startGesture(tester.getCenter(layerFinder));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 150));
        final layerRo = tester.renderObject<RenderBox>(layerFinder);
        final report = _auditPaint(layerRo);
        expect(report.additiveGlowDraws, isNotEmpty);
        expect(report.blurredDraws, isEmpty);
        for (final draw in report.additiveGlowDraws) {
          _expectRectWithin(
            draw.rootBounds,
            (Offset.zero & layerRo.size).inflate(1.0),
            reason: 'GlassTextField glow escaped bounds: $draw.',
          );
        }
        await press.cancel();
        await tester.pumpAndSettle();
      },
    );
  });
}
