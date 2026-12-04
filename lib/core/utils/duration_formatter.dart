/// Formatting helpers for media durations and subtitle timestamps.
abstract final class DurationFormatter {
  /// Formats [ms] as `MM:SS` (e.g., `00:49`).
  static String formatMmSs(int ms) {
    final safeMs = ms < 0 ? 0 : ms;
    final totalSeconds = safeMs ~/ 1000;
    final minutes = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  /// Formats [ms] as `HH:MM:SS` (e.g., `00:00:47`).
  static String formatHhMmSs(int ms) {
    final safeMs = ms < 0 ? 0 : ms;
    final totalSeconds = safeMs ~/ 1000;
    final hours = (totalSeconds ~/ 3600).toString().padLeft(2, '0');
    final minutes = ((totalSeconds % 3600) ~/ 60).toString().padLeft(2, '0');
    final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$hours:$minutes:$seconds';
  }

  /// Formats [ms] as SRT timestamp `HH:MM:SS,mmm`.
  static String formatSrt(int ms) {
    final safeMs = ms < 0 ? 0 : ms;
    final hours = (safeMs ~/ 3600000).toString().padLeft(2, '0');
    final minutes = ((safeMs % 3600000) ~/ 60000).toString().padLeft(2, '0');
    final seconds = ((safeMs % 60000) ~/ 1000).toString().padLeft(2, '0');
    final millis = (safeMs % 1000).toString().padLeft(3, '0');
    return '$hours:$minutes:$seconds,$millis';
  }

  /// Formats [ms] as ASS timestamp `H:MM:SS.cc` (centiseconds).
  static String formatAss(int ms) {
    final safeMs = ms < 0 ? 0 : ms;
    final hours = (safeMs ~/ 3600000).toString();
    final minutes = ((safeMs % 3600000) ~/ 60000).toString().padLeft(2, '0');
    final seconds = ((safeMs % 60000) ~/ 1000).toString().padLeft(2, '0');
    final centis = ((safeMs % 1000) ~/ 10).toString().padLeft(2, '0');
    return '$hours:$minutes:$seconds.$centis';
  }
}
