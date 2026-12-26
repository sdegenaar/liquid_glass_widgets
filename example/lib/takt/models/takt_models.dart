import 'package:flutter/foundation.dart';

import '../theme/takt_theme.dart';

/// Operating mode of the Braun rotary timer instrument.
enum TaktTimerMode {
  countdown('Countdown'),
  hiit('Intervals'),
  stopwatch('Stopwatch');

  const TaktTimerMode(this.label);

  final String label;
}

/// Motion behaviour of the analog clock's signature accent second hand.
enum TaktSecondHandStyle {
  sweep('Sweep', 'Continuous 120 Hz Braun gliding motion'),
  tick('Tick', 'Crisp 1 Hz quartz step with micro-rebound'),
  hidden('Hidden', 'Minimalist two-hand monochrome dial');

  const TaktSecondHandStyle(this.label, this.description);

  final String label;
  final String description;
}

/// Sculptural face variations for the full-screen Braun analog clock.
enum TaktClockDialStyle {
  classic12('Classic 12'),
  chronograph('Chronograph'),
  minimal('Studio');

  const TaktClockDialStyle(this.label);

  final String label;
}

/// Bespoke geometric glyph kind drawn inside each Routine bento card.
enum TaktGlyphKind {
  dumbbell('Strength'),
  wheel('Mobility'),
  track('Run'),
  bolt('HIIT'),
  rings('Core'),
  breath('Recovery');

  const TaktGlyphKind(this.label);

  final String label;
}

/// A structured workout or daily ritual routine shown in the pastel bento grid
/// and launchable directly into the rotary timer.
@immutable
class TaktRoutine {
  const TaktRoutine({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.durationMinutes,
    required this.glyph,
    required this.tone,
    this.mode = TaktTimerMode.countdown,
    this.workSeconds = 45,
    this.restSeconds = 15,
    this.rounds = 8,
    this.cues = const [],
  });

  final String id;
  final String title;
  final String subtitle;
  final int durationMinutes;
  final TaktGlyphKind glyph;
  final TaktCardTone tone;
  final TaktTimerMode mode;
  final int workSeconds;
  final int restSeconds;
  final int rounds;
  final List<String> cues;

  /// Formats duration in the signature Braun decimal-hour style (`1.00 hrs`)
  /// for sessions >= 45m, or crisp `min` readout for shorter blocks.
  ({String value, String unit}) get formattedDuration {
    if (durationMinutes >= 45) {
      final hours = durationMinutes / 60.0;
      return (value: hours.toStringAsFixed(2), unit: 'hrs');
    }
    return (value: '$durationMinutes', unit: 'min');
  }

  TaktRoutine copyWith({
    String? id,
    String? title,
    String? subtitle,
    int? durationMinutes,
    TaktGlyphKind? glyph,
    TaktCardTone? tone,
    TaktTimerMode? mode,
    int? workSeconds,
    int? restSeconds,
    int? rounds,
    List<String>? cues,
  }) {
    return TaktRoutine(
      id: id ?? this.id,
      title: title ?? this.title,
      subtitle: subtitle ?? this.subtitle,
      durationMinutes: durationMinutes ?? this.durationMinutes,
      glyph: glyph ?? this.glyph,
      tone: tone ?? this.tone,
      mode: mode ?? this.mode,
      workSeconds: workSeconds ?? this.workSeconds,
      restSeconds: restSeconds ?? this.restSeconds,
      rounds: rounds ?? this.rounds,
      cues: cues ?? this.cues,
    );
  }
}

/// Curated initial Braun routines matching the pastel bento aesthetic of the
/// reference clip (leading with the blush-pink `1.00 hrs` Strength dumbbell
/// card and butter-cream Mobility/Commute card).
List<TaktRoutine> createDefaultRoutines() => const [
      TaktRoutine(
        id: 'strength',
        title: 'Strength',
        subtitle: 'Upper & Posterior',
        durationMinutes: 60,
        glyph: TaktGlyphKind.dumbbell,
        tone: TaktCardTone.blush,
        mode: TaktTimerMode.countdown,
        cues: ['Warm-up · 8m', 'Compound Lifts · 36m', 'Accessory · 16m'],
      ),
      TaktRoutine(
        id: 'mobility',
        title: 'Mobility Flow',
        subtitle: 'Drive & Spine Prep',
        durationMinutes: 45,
        glyph: TaktGlyphKind.wheel,
        tone: TaktCardTone.butter,
        mode: TaktTimerMode.countdown,
        cues: ['Thoracic Open · 10m', 'Hip Capsules · 20m', 'Decompress · 15m'],
      ),
      TaktRoutine(
        id: 'zone2',
        title: 'Zone 2 Run',
        subtitle: 'Aerobic Cadence',
        durationMinutes: 50,
        glyph: TaktGlyphKind.track,
        tone: TaktCardTone.sage,
        mode: TaktTimerMode.countdown,
        cues: ['Easy Stride · 10m', '142 BPM Steady · 35m', 'Walk Down · 5m'],
      ),
      TaktRoutine(
        id: 'hiit',
        title: 'HIIT 40 / 20',
        subtitle: '12 Rounds · Output',
        durationMinutes: 12,
        glyph: TaktGlyphKind.bolt,
        tone: TaktCardTone.sky,
        mode: TaktTimerMode.hiit,
        workSeconds: 40,
        restSeconds: 20,
        rounds: 12,
        cues: ['40s Sprint / Kettlebell', '20s Nasal Recovery'],
      ),
      TaktRoutine(
        id: 'core',
        title: 'Core Circuit',
        subtitle: 'Hollow & Plank',
        durationMinutes: 20,
        glyph: TaktGlyphKind.rings,
        tone: TaktCardTone.coral,
        mode: TaktTimerMode.hiit,
        workSeconds: 45,
        restSeconds: 15,
        rounds: 10,
        cues: ['Dead Bug · 45s', 'Side Plank · 45s', 'Hollow Hold · 45s'],
      ),
      TaktRoutine(
        id: 'breath',
        title: 'Box Breath',
        subtitle: '4 · 4 · 4 · 4 Reset',
        durationMinutes: 15,
        glyph: TaktGlyphKind.breath,
        tone: TaktCardTone.lavender,
        mode: TaktTimerMode.countdown,
        cues: ['Inhale 4s · Hold 4s', 'Exhale 4s · Hold 4s'],
      ),
      TaktRoutine(
        id: 'kettlebell',
        title: 'Kettlebell EMOM',
        subtitle: '20 Rounds · Power',
        durationMinutes: 20,
        glyph: TaktGlyphKind.dumbbell,
        tone: TaktCardTone.butter,
        mode: TaktTimerMode.hiit,
        workSeconds: 40,
        restSeconds: 20,
        rounds: 20,
        cues: ['Swings · 40s', 'Goblet Squat · 40s'],
      ),
      TaktRoutine(
        id: 'stretch',
        title: 'Decompress',
        subtitle: 'Evening Mobility',
        durationMinutes: 30,
        glyph: TaktGlyphKind.rings,
        tone: TaktCardTone.sage,
        mode: TaktTimerMode.countdown,
        cues: ['Hamstrings · 10m', 'Shoulders · 10m', 'Spine · 10m'],
      ),
    ];

/// Shared city time-offset model for the Clock page's clean studio world bar.
@immutable
class TaktWorldCity {
  const TaktWorldCity({
    required this.city,
    required this.code,
    required this.utcOffsetHours,
  });

  final String city;
  final String code;
  final int utcOffsetHours;

  static const List<TaktWorldCity> studios = [
    TaktWorldCity(city: 'Frankfurt', code: 'FRA', utcOffsetHours: 1),
    TaktWorldCity(city: 'Tokyo', code: 'TYO', utcOffsetHours: 9),
    TaktWorldCity(city: 'Cupertino', code: 'CUP', utcOffsetHours: -8),
  ];
}
