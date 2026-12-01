import 'dart:math' as math;

import 'package:openstrap_analytics/onehz.dart';
import 'package:test/test.dart';

final _midnight = DateTime.utc(2026, 8, 15).millisecondsSinceEpoch ~/ 1000;

({List<AccelSample> accel, List<double> hr, List<int> ts}) _twoSleeps({
  bool includeNight = true,
}) {
  final accel = <AccelSample>[], hr = <double>[], ts = <int>[];
  for (var t = _midnight - 12 * 3600; t < _midnight + 9 * 3600; t++) {
    final afternoon = t >= _midnight - 9 * 3600 && t < _midnight - 2 * 3600;
    final night =
        includeNight && t >= _midnight + 2 * 3600 && t < _midnight + 6 * 3600;
    final asleep = afternoon || night;
    final angle = (t % 9) * 10 * math.pi / 180;
    accel.add(AccelSample(t * 1000.0, asleep ? 0 : math.cos(angle), 0,
        asleep ? 1 : math.sin(angle)));
    hr.add(afternoon ? 40 : (night ? 52 : 82));
    ts.add(t);
  }
  return (accel: accel, hr: hr, ts: ts);
}

void main() {
  final both = _twoSleeps();
  final priorOnly = _twoSleeps(includeNight: false);
  final target = (startSec: _midnight, endSec: _midnight + 86400);

  group('main sleep accepted end range', () {
    test('filters the longer previous afternoon before ranking the night', () {
      final legacy = segmentSleep(both.accel, both.hr, tzOffsetSec: 0);
      final scoped = segmentSleep(both.accel, both.hr,
          tzOffsetSec: 0, acceptedEndRange: target);
      expect(legacy.present, isTrue);
      expect(legacy.window!.offsetMs! ~/ 1000, lessThan(_midnight));
      expect(scoped.present, isTrue);
      expect(scoped.window!.onsetMs! ~/ 1000, greaterThan(_midnight));
      expect(scoped.window!.offsetMs! ~/ 1000,
          inInclusiveRange(_midnight + 4 * 3600, _midnight + 7 * 3600));
      expect(scoped.inBedSec, lessThan(legacy.inBedSec!));
      expect(
          segmentSleep(both.accel, both.hr,
                  tzOffsetSec: 0, acceptedEndRange: null)
              .toJson(),
          legacy.toJson());
    });

    test('a prior-only record remains absent for the requested day', () {
      expect(
          segmentSleep(priorOnly.accel, priorOnly.hr, tzOffsetSec: 0).present,
          isTrue);
      final scoped = segmentSleep(priorOnly.accel, priorOnly.hr,
          tzOffsetSec: 0, acceptedEndRange: target);
      expect(scoped.present, isFalse);
      expect(scoped.tstSec, isNull);
    });

    test('end range is half-open and does not constrain a forced window', () {
      final legacy =
          segmentSleep(priorOnly.accel, priorOnly.hr, tzOffsetSec: 0);
      final end = legacy.window!.offsetMs! ~/ 1000;
      expect(
          segmentSleep(priorOnly.accel, priorOnly.hr,
              tzOffsetSec: 0,
              acceptedEndRange: (startSec: end, endSec: end + 1)).present,
          isTrue);
      expect(
          segmentSleep(priorOnly.accel, priorOnly.hr,
              tzOffsetSec: 0,
              acceptedEndRange: (startSec: end - 1, endSec: end)).present,
          isFalse);
      final forced =
          (onsetSec: _midnight - 9 * 3600, offsetSec: _midnight - 5 * 3600);
      expect(
          segmentSleep(both.accel, both.hr,
                  tzOffsetSec: 0,
                  forcedWindow: forced,
                  acceptedEndRange: target)
              .toJson(),
          segmentSleep(both.accel, both.hr,
                  tzOffsetSec: 0, forcedWindow: forced)
              .toJson());
    });
  });

  group('HR-led accepted end range', () {
    test('filters a longer prior dip before selecting the overnight dip', () {
      final baseline = List<double>.filled(120, 82);
      final legacy = hrLedSleepWindow(both.hr, both.ts, hrBaseline: baseline);
      final scoped = hrLedSleepWindow(both.hr, both.ts,
          hrBaseline: baseline, acceptedEndRange: target);
      expect(legacy, isNotNull);
      expect(legacy!.offsetSec, lessThan(_midnight));
      expect(scoped, isNotNull);
      expect(scoped!.onsetSec, greaterThan(_midnight));
      expect(scoped.offsetSec,
          inInclusiveRange(_midnight + 4 * 3600, _midnight + 7 * 3600));
      expect(
          hrLedSleepWindow(both.hr, both.ts,
                  hrBaseline: baseline, acceptedEndRange: null)!
              .offsetSec,
          legacy.offsetSec);
    });

    test('prior-only dip cannot fill another day and boundaries are half-open',
        () {
      final baseline = List<double>.filled(120, 82);
      final legacy =
          hrLedSleepWindow(priorOnly.hr, priorOnly.ts, hrBaseline: baseline)!;
      expect(
          hrLedSleepWindow(priorOnly.hr, priorOnly.ts,
              hrBaseline: baseline, acceptedEndRange: target),
          isNull);
      expect(
          hrLedSleepWindow(priorOnly.hr, priorOnly.ts,
              hrBaseline: baseline,
              acceptedEndRange: (
                startSec: legacy.offsetSec,
                endSec: legacy.offsetSec + 1
              )),
          isNotNull);
      expect(
          hrLedSleepWindow(priorOnly.hr, priorOnly.ts,
              hrBaseline: baseline,
              acceptedEndRange: (
                startSec: legacy.offsetSec - 1,
                endSec: legacy.offsetSec
              )),
          isNull);
    });
  });
}
