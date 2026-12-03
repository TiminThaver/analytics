/// Descriptive summary of breathing estimates that another estimator already
/// accepted. This is not an independent respiratory-rate measurement, a signal
/// quality score, or a replacement for the whole-night RSA qualification gate.
class SleepRespiratoryWindowSummary {
  final double medianBrpm;
  final int sampleCount;
  final int firstWindowEndSec;
  final int lastWindowEndSec;

  const SleepRespiratoryWindowSummary({
    required this.medianBrpm,
    required this.sampleCount,
    required this.firstWindowEndSec,
    required this.lastWindowEndSec,
  });
}

/// Median of accepted window estimates wholly inside an asserted sleep span.
///
/// The caller supplies qualified, provenance-checked window estimates, never
/// unqualified spectral peaks. The existing sleep-window estimator looks back
/// at most ten minutes, so only ends at least 600 s after onset qualify here.
/// Endpoints are absolute epochs; midnight/DST do not alter membership. Samples
/// can overlap: [sampleCount] is a count of estimates, not independent windows
/// or minutes of coverage. No accuracy/confidence is inferred from the count.
/// Duplicate endpoints use the last supplied valid estimate (newest wins).
SleepRespiratoryWindowSummary? summarizeSleepRespiratoryWindows(
  List<({int epochSeconds, double breathsPerMinute})> windows, {
  required int sleepOnsetSec,
  required int sleepOffsetSec,
}) {
  if (sleepOffsetSec <= sleepOnsetSec) return null;
  final byTime = <int, double>{};
  for (final window in windows) {
    final t = window.epochSeconds;
    final v = window.breathsPerMinute;
    if (t < sleepOnsetSec + 600 ||
        t > sleepOffsetSec ||
        !v.isFinite ||
        v < 6 ||
        v > 30) {
      continue;
    }
    byTime[t] = v;
  }
  if (byTime.isEmpty) return null;
  final values = byTime.values.toList()..sort();
  final middle = values.length ~/ 2;
  final median = values.length.isOdd
      ? values[middle]
      : (values[middle - 1] + values[middle]) / 2;
  final times = byTime.keys.toList()..sort();
  return SleepRespiratoryWindowSummary(
    medianBrpm: median,
    sampleCount: values.length,
    firstWindowEndSec: times.first,
    lastWindowEndSec: times.last,
  );
}
