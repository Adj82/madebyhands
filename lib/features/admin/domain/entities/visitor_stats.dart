/// Visitor numbers shown on the admin Overview, built from the
/// `site_stats/total` and `site_stats_daily/{YYYY-MM-DD}` documents that
/// `/api/track-visit` maintains. A returning person counts once per day.
class VisitorStats {
  /// Everyone who has ever opened the app (each install counted once).
  final int totalVisitors;
  final int today;
  final int last7Days;
  final int last30Days;
  final int newToday;
  final Map<String, int> platformsLast30Days;

  const VisitorStats({
    this.totalVisitors = 0,
    this.today = 0,
    this.last7Days = 0,
    this.last30Days = 0,
    this.newToday = 0,
    this.platformsLast30Days = const {},
  });

  /// Today's date key (YYYY-MM-DD) in India Standard Time, matching the
  /// server, whatever the admin's device time zone is.
  static String dayKey(DateTime now) => now
      .toUtc()
      .add(const Duration(hours: 5, minutes: 30))
      .toIso8601String()
      .substring(0, 10);

  /// [daily] maps a day key to that day's document data.
  factory VisitorStats.from({
    required Map<String, dynamic>? total,
    required Map<String, Map<String, dynamic>> daily,
    required DateTime now,
  }) {
    final today = dayKey(now);
    final sevenDaysAgo = dayKey(now.subtract(const Duration(days: 6)));
    final thirtyDaysAgo = dayKey(now.subtract(const Duration(days: 29)));

    int number(Object? value) => (value as num?)?.toInt() ?? 0;

    var week = 0;
    var month = 0;
    final platforms = <String, int>{};
    for (final entry in daily.entries) {
      if (entry.key.compareTo(thirtyDaysAgo) < 0 ||
          entry.key.compareTo(today) > 0) {
        continue;
      }
      final visitors = number(entry.value['visitors']);
      month += visitors;
      if (entry.key.compareTo(sevenDaysAgo) >= 0) week += visitors;
      final byPlatform = entry.value['byPlatform'];
      if (byPlatform is Map) {
        byPlatform.forEach((key, value) {
          platforms.update(
            key.toString(),
            (sum) => sum + number(value),
            ifAbsent: () => number(value),
          );
        });
      }
    }

    return VisitorStats(
      totalVisitors: number(total?['uniqueVisitors']),
      today: number(daily[today]?['visitors']),
      newToday: number(daily[today]?['newVisitors']),
      last7Days: week,
      last30Days: month,
      platformsLast30Days: platforms,
    );
  }
}
