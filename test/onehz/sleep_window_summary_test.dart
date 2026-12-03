import 'package:openstrap_analytics/onehz.dart';
import 'package:test/test.dart';

void main() {
  const onset = 1796194800; // An absolute sleep span crossing UTC midnight.
  const offset = onset + 8 * 3600;
  ({int epochSeconds, double breathsPerMinute}) w(int t, double value) =>
      (epochSeconds: t, breathsPerMinute: value);

  test('daytime and boundary-straddling readings cannot become sleep readings',
      () {
    final summary = summarizeSleepRespiratoryWindows([
      w(onset - 300, 29),
      w(onset + 599, 28),
      w(onset + 600, 16),
      w(onset + 900, 20),
      w(offset, 18),
      w(offset + 1, 30),
      w(offset + 8 * 3600, 26),
    ], sleepOnsetSec: onset, sleepOffsetSec: offset)!;
    expect(summary.medianBrpm, 18);
    expect(summary.sampleCount, 3);
    expect(summary.firstWindowEndSec, onset + 600);
    expect(summary.lastWindowEndSec, offset);
  });

  test('missing evidence, invalid values and invalid sleep remain absent', () {
    for (final input in [
      <({int epochSeconds, double breathsPerMinute})>[],
      [
        w(onset + 900, double.nan),
        w(onset + 1200, double.infinity),
        w(onset + 1500, 0),
        w(onset + 1800, 31)
      ],
    ]) {
      expect(
          summarizeSleepRespiratoryWindows(input,
              sleepOnsetSec: onset, sleepOffsetSec: offset),
          isNull);
    }
    expect(
        summarizeSleepRespiratoryWindows([w(onset + 900, 16)],
            sleepOnsetSec: onset, sleepOffsetSec: onset),
        isNull);
  });

  test('a corrected duplicate neither inflates support nor biases the median',
      () {
    final summary = summarizeSleepRespiratoryWindows([
      w(onset + 900, 25),
      w(onset + 1200, 18),
      w(onset + 900, 14),
      w(onset + 900, double.nan),
    ], sleepOnsetSec: onset, sleepOffsetSec: offset)!;
    expect(summary.sampleCount, 2);
    expect(summary.medianBrpm, 16);
  });

  test('sparse support is reported literally without invented coverage', () {
    final summary = summarizeSleepRespiratoryWindows([w(onset + 900, 17.4)],
        sleepOnsetSec: onset, sleepOffsetSec: offset)!;
    expect(summary.medianBrpm, 17.4);
    expect(summary.sampleCount, 1);
    expect(summary.firstWindowEndSec, summary.lastWindowEndSec);
  });
}
