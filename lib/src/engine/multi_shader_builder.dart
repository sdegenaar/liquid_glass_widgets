// Copyright 2024-2025 Tim Lehmann for whynotmake.it
//
// SPDX-License-Identifier: MIT
//
// Originally from liquid_glass_renderer (whynotmake.it).
// Maintained and evolved in-tree for liquid_glass_widgets.
// See lib/src/engine/ATTRIBUTION.md for provenance and modification history.

// ignore_for_file: public_member_api_docs

import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show listEquals, visibleForTesting;
import 'package:flutter/widgets.dart';

/// A callback used by [MultiShaderBuilder].
typedef MultiShaderBuilderCallback = Widget Function(
  BuildContext context,
  List<ui.FragmentShader> shaders,
  Widget? child,
);

/// A callback used by [NullableMultiShaderBuilder] that always runs from frame
/// 0, receiving `null` for any shader that is still compiling asynchronously.
typedef NullableMultiShaderBuilderCallback = Widget Function(
  BuildContext context,
  List<ui.FragmentShader?> shaders,
  Widget? child,
);

/// A callback used by [ShaderBuilder].
typedef ShaderBuilderCallback = Widget Function(
  BuildContext context,
  ui.FragmentShader shader,
  Widget? child,
);

/// A callback used by [NullableShaderBuilder] that always runs from frame 0,
/// receiving `null` while the shader is still compiling asynchronously.
typedef NullableShaderBuilderCallback = Widget Function(
  BuildContext context,
  ui.FragmentShader? shader,
  Widget? child,
);

/// A widget that loads and caches a single [ui.FragmentProgram] based on an [assetKey].
class ShaderBuilder extends StatelessWidget {
  /// Create a new [ShaderBuilder].
  const ShaderBuilder(
    this.builder, {
    required this.assetKey,
    super.key,
    this.child,
  });

  /// The asset key used to lookup the shader.
  final String assetKey;

  /// The child widget to pass through to the [builder], optional.
  final Widget? child;

  /// The builder that provides access to the [ui.FragmentShader].
  final ShaderBuilderCallback builder;

  @override
  Widget build(BuildContext context) {
    return MultiShaderBuilder(
      (context, shaders, child) => builder(context, shaders.first, child),
      assetKeys: [assetKey],
      child: child,
    );
  }
}

/// Like [ShaderBuilder], but always invokes [builder] from the very first frame
/// — passing `null` while the shader compiles asynchronously and rebuilding
/// in-place with the compiled [ui.FragmentShader] once ready.
///
/// Keeping the same widget wrapper mounted across `null → ready` guarantees
/// zero child subtree remounts (preserving `State`, focus, scroll positions,
/// and animation controllers during lazy shader initialization).
class NullableShaderBuilder extends StatelessWidget {
  /// Create a new [NullableShaderBuilder].
  const NullableShaderBuilder(
    this.builder, {
    required this.assetKey,
    super.key,
    this.child,
  });

  /// The asset key used to lookup the shader.
  final String assetKey;

  /// The child widget to pass through to the [builder], optional.
  final Widget? child;

  /// The builder that receives the nullable [ui.FragmentShader].
  final NullableShaderBuilderCallback builder;

  @override
  Widget build(BuildContext context) {
    return NullableMultiShaderBuilder(
      (context, shaders, child) => builder(context, shaders.first, child),
      assetKeys: [assetKey],
      child: child,
    );
  }
}

/// A widget that loads and caches [ui.FragmentProgram]s based on asset keys.
///
/// Usage of this widget avoids the need for a user authored stateful widget
/// for managing the lifecycle of loading shaders. Once shaders are cached,
/// subsequent usages of them via a [MultiShaderBuilder] will always be
/// available synchronously. These shaders can also be precached imperatively
/// with [MultiShaderBuilder.precacheShader].
///
/// If the shaders are not yet loaded, the provided child widget or a [SizedBox]
/// is returned instead of invoking the builder callback.
class MultiShaderBuilder extends StatefulWidget {
  /// Create a new [MultiShaderBuilder].
  const MultiShaderBuilder(
    this.builder, {
    required this.assetKeys,
    super.key,
    this.child,
  });

  /// The asset keys used to lookup shaders.
  final List<String> assetKeys;

  /// The child widget to pass through to the [builder], optional.
  final Widget? child;

  /// The builder that provides access to [ui.FragmentShader]s.
  final MultiShaderBuilderCallback builder;

  @override
  State<StatefulWidget> createState() {
    return _MultiShaderBuilderState();
  }

  /// Precache a [ui.FragmentProgram] based on its [assetKey].
  ///
  /// When this future has completed, any newly created [MultiShaderBuilder]s
  /// that reference this asset will be guaranteed to immediately have access to
  /// the shader. Concurrent calls for the same [assetKey] share one in-flight
  /// load.
  static Future<void> precacheShader(String assetKey) {
    if (_ShaderCache.programs.containsKey(assetKey)) {
      return Future<void>.value();
    }
    return _ShaderCache.loadOrJoin(assetKey);
  }

  /// Precache multiple [ui.FragmentProgram]s based on their [assetKeys].
  ///
  /// When this future has completed, any newly created [MultiShaderBuilder]s
  /// that reference these assets will be guaranteed to immediately have access
  /// to the shaders.
  static Future<void> precacheShaders(List<String> assetKeys) {
    return Future.wait(
      assetKeys.map(precacheShader),
    );
  }

  /// Returns `true` if the [ui.FragmentProgram] for [assetKey] is already
  /// compiled and cached.
  static bool isCached(String assetKey) =>
      _ShaderCache.programs.containsKey(assetKey);

  /// Returns the cached [ui.FragmentProgram] for [assetKey], or `null` if it
  /// has not been precached yet.
  // ignore: library_private_types_in_public_api
  static ui.FragmentProgram? cachedProgram(String assetKey) =>
      _ShaderCache.programs[assetKey];

  /// Returns the currently in-flight load future for [assetKey], if any.
  @visibleForTesting
  static Future<ui.FragmentProgram?>? debugInFlightForTesting(
    String assetKey,
  ) =>
      _ShaderCache.inFlight[assetKey];

  /// Optional test loader override replacing [ui.FragmentProgram.fromAsset].
  /// Always reset in `tearDown` via [resetForTesting].
  @visibleForTesting
  static Future<ui.FragmentProgram> Function(String assetKey)?
      debugAssetLoaderForTesting;

  /// Clears cached [ui.FragmentProgram] instances and test hooks.
  @visibleForTesting
  static void resetForTesting() {
    _ShaderCache.programs.clear();
    _ShaderCache.inFlight.clear();
    debugAssetLoaderForTesting = null;
  }
}

/// Like [MultiShaderBuilder], but always calls [builder] from frame 0 (passing
/// `null` entries for shaders that have not finished compiling yet) so the
/// child widget subtree never remounts when lazy shader compilation completes.
class NullableMultiShaderBuilder extends StatefulWidget {
  /// Create a new [NullableMultiShaderBuilder].
  const NullableMultiShaderBuilder(
    this.builder, {
    required this.assetKeys,
    super.key,
    this.child,
  });

  /// The asset keys used to lookup shaders.
  final List<String> assetKeys;

  /// The child widget to pass through to the [builder], optional.
  final Widget? child;

  /// The builder that receives nullable [ui.FragmentShader]s.
  final NullableMultiShaderBuilderCallback builder;

  @override
  State<NullableMultiShaderBuilder> createState() =>
      _NullableMultiShaderBuilderState();
}

const String _kPackagePrefix = 'packages/liquid_glass_widgets/';

abstract final class _ShaderCache {
  static final Map<String, ui.FragmentProgram> programs =
      <String, ui.FragmentProgram>{};
  static final Map<String, Future<ui.FragmentProgram?>> inFlight =
      <String, Future<ui.FragmentProgram?>>{};

  static Future<ui.FragmentProgram> _loadProgramAsset(String assetKey) async {
    final override = MultiShaderBuilder.debugAssetLoaderForTesting;
    if (override != null) {
      return override(assetKey);
    }
    try {
      return await ui.FragmentProgram.fromAsset(assetKey);
    } catch (_) {
      if (assetKey.startsWith(_kPackagePrefix)) {
        return ui.FragmentProgram.fromAsset(
          assetKey.substring(_kPackagePrefix.length),
        );
      }
      rethrow;
    }
  }

  static Future<ui.FragmentProgram?> loadOrJoin(String assetKey) {
    final cached = programs[assetKey];
    if (cached != null) return Future<ui.FragmentProgram?>.value(cached);
    final pending = inFlight[assetKey];
    if (pending != null) return pending;

    late final Future<ui.FragmentProgram?> load;
    load = _loadProgramAsset(assetKey).then<ui.FragmentProgram?>(
      (ui.FragmentProgram program) {
        programs[assetKey] = program;
        return program;
      },
      onError: (Object error, StackTrace stackTrace) {
        FlutterError.reportError(
          FlutterErrorDetails(exception: error, stack: stackTrace),
        );
        return null;
      },
    ).whenComplete(() {
      if (identical(inFlight[assetKey], load)) {
        inFlight.remove(assetKey);
      }
    });
    inFlight[assetKey] = load;
    return load;
  }
}

mixin _ShaderLoaderStateMixin<T extends StatefulWidget> on State<T> {
  final Map<String, ui.FragmentProgram> _programs = {};
  final Map<String, ui.FragmentShader> _shaders = {};
  final List<ui.FragmentShader> _pendingDisposal = [];

  List<String> get _assetKeys;

  @override
  void initState() {
    super.initState();
    _loadShaders(_assetKeys);
  }

  @override
  void dispose() {
    // Render objects built from these shaders are unmounted before this state
    // is, so nothing is still drawing with them.
    for (final shader in _shaders.values) {
      shader.dispose();
    }
    _shaders.clear();
    _programs.clear();
    for (final shader in _pendingDisposal) {
      shader.dispose();
    }
    _pendingDisposal.clear();
    super.dispose();
  }

  void _syncAssetKeys(List<String> oldKeys, List<String> newKeys) {
    // Compare by content: ShaderBuilder passes a new list on every build, and
    // reloading would hand out a new FragmentShader on every rebuild.
    if (!listEquals(oldKeys, newKeys)) {
      _loadShaders(newKeys);
    }
  }

  void _loadShaders(List<String> assetKeys) {
    // The shaders this state created for the previous keys. Disposed after the
    // frame rather than now: consumers still hold them until they rebuild with
    // the new ones, and this frame may yet paint with them. Also tracked in
    // [_pendingDisposal] so an immediate dispose() without a post-frame flush
    // still frees them deterministically.
    final replaced = _shaders.values.toList();
    if (replaced.isNotEmpty) {
      _pendingDisposal.addAll(replaced);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        for (final shader in replaced) {
          if (_pendingDisposal.remove(shader)) {
            shader.dispose();
          }
        }
      });
    }
    _programs.clear();
    _shaders.clear();

    final uncachedKeys = <String>{};
    for (final assetKey in assetKeys) {
      if (_shaders.containsKey(assetKey)) continue;
      final cached = _ShaderCache.programs[assetKey];
      if (cached != null) {
        _programs[assetKey] = cached;
        _shaders[assetKey] = cached.fragmentShader();
      } else {
        uncachedKeys.add(assetKey);
      }
    }

    if (uncachedKeys.isEmpty) {
      return;
    }

    // Load uncached shaders, joining any in-flight load for the same asset key
    // so multiple surfaces mounting on frame 1 share one asset read and one
    // CacheRuntimeStage task.
    for (final assetKey in uncachedKeys) {
      _ShaderCache.loadOrJoin(assetKey).then((ui.FragmentProgram? program) {
        if (program == null) return;
        // A load that overlapped another for the same key (the keys changed
        // and changed back) must not replace a shader already handed out.
        if (!mounted ||
            !_assetKeys.contains(assetKey) ||
            _shaders.containsKey(assetKey)) {
          return;
        }
        setState(() {
          _programs[assetKey] = program;
          _shaders[assetKey] = program.fragmentShader();
        });
      });
    }
  }
}

class _MultiShaderBuilderState extends State<MultiShaderBuilder>
    with _ShaderLoaderStateMixin<MultiShaderBuilder> {
  @override
  List<String> get _assetKeys => widget.assetKeys;

  @override
  void didUpdateWidget(covariant MultiShaderBuilder oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncAssetKeys(oldWidget.assetKeys, widget.assetKeys);
  }

  @override
  Widget build(BuildContext context) {
    final allLoaded =
        widget.assetKeys.every((key) => _shaders.containsKey(key));
    if (!allLoaded) {
      return widget.child ?? const SizedBox.shrink();
    }

    final shaders = widget.assetKeys.map((key) => _shaders[key]!).toList();
    return widget.builder(context, shaders, widget.child);
  }
}

class _NullableMultiShaderBuilderState extends State<NullableMultiShaderBuilder>
    with _ShaderLoaderStateMixin<NullableMultiShaderBuilder> {
  @override
  List<String> get _assetKeys => widget.assetKeys;

  @override
  void didUpdateWidget(covariant NullableMultiShaderBuilder oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncAssetKeys(oldWidget.assetKeys, widget.assetKeys);
  }

  @override
  Widget build(BuildContext context) {
    final shaders =
        widget.assetKeys.map((key) => _shaders[key]).toList(growable: false);
    return widget.builder(context, shaders, widget.child);
  }
}
