// Guards iOS 15–17 Simulator Metal constant-buffer compatibility (#719).
//
// iOS 15.x / 16.x / 17.x Simulators limit each Metal fragment stage to 14
// constant buffer bindings. Flutter's Impeller runtime-stage compiler emits
// one `[[buffer(N)]]` binding per non-sampler GLSL `uniform` declaration.
// Keeping every `.frag` shader strictly <= 12 non-sampler uniforms (in
// addition to `scripts/validate_shaders.sh`'s compiled MSL `[[buffer(N)]]`
// check) guarantees `.premium` and `ProgressiveBlur` never fail pipeline
// creation on older Simulators.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const int _kMaxMetalConstantBuffers = 12;

String _stripCommentsAndPreprocessor(String source) {
  final withoutBlock = source.replaceAll(RegExp(r'/\*[\s\S]*?\*/'), '');
  final buffer = StringBuffer();
  for (final line in withoutBlock.split('\n')) {
    final commentIdx = line.indexOf('//');
    final stripped = commentIdx >= 0 ? line.substring(0, commentIdx) : line;
    if (stripped.trimLeft().startsWith('#')) continue;
    buffer.writeln(stripped);
  }
  return buffer.toString();
}

int _countNonSamplerUniforms(String source) {
  final clean = _stripCommentsAndPreprocessor(source);
  final uniformWord = RegExp(r'\buniform\b');
  final samplerWord = RegExp(r'\bsampler\w*\b');
  final parens = RegExp(r'\([^)]*\)');
  final brackets = RegExp(r'\[[^\]]*\]');
  var count = 0;
  for (final stmt in clean.split(';')) {
    if (uniformWord.hasMatch(stmt) && !samplerWord.hasMatch(stmt)) {
      final stripped = stmt.replaceAll(parens, '').replaceAll(brackets, '');
      final commas = ','.allMatches(stripped).length;
      count += 1 + commas;
    }
  }
  return count;
}

void main() {
  group('iOS 15–17 Simulator Metal constant-buffer budget (#719)', () {
    final shaderDir = Directory('shaders');

    test(
        'every .frag shader declares <= $_kMaxMetalConstantBuffers non-sampler uniforms',
        () {
      final fragFiles = shaderDir
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.frag'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));

      expect(fragFiles, isNotEmpty);

      final offenders = <String>[];
      for (final file in fragFiles) {
        final path = file.path.replaceAll(r'\', '/');
        final count = _countNonSamplerUniforms(file.readAsStringSync());
        if (count > _kMaxMetalConstantBuffers) {
          offenders.add('$path ($count uniforms > $_kMaxMetalConstantBuffers)');
        }
      }

      expect(
        offenders,
        isEmpty,
        reason: 'iOS 15–17 Simulators only support 14 Metal constant buffers. '
            'Pack non-sampler uniforms into vec4 / vec4[] blocks to stay '
            'strictly <= $_kMaxMetalConstantBuffers:\n${offenders.join('\n')}',
      );
    });

    test('packed shaders stay well below the budget', () {
      expect(
        _countNonSamplerUniforms(
          File('shaders/liquid_glass_render.frag').readAsStringSync(),
        ),
        lessThanOrEqualTo(2),
      );
      expect(
        _countNonSamplerUniforms(
          File('shaders/progressive_blur.frag').readAsStringSync(),
        ),
        lessThanOrEqualTo(9),
      );
      expect(
        _countNonSamplerUniforms(
          File('shaders/lightweight_glass.frag').readAsStringSync(),
        ),
        lessThanOrEqualTo(11),
      );
    });
  });
}
