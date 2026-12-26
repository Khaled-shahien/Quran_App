/// Two times of the night, which runs from Maghrib to the next Fajr: its
/// middle, and the start of its last third, the time of the night prayer.
typedef NightTimes = ({DateTime middle, DateTime lastThird});

/// Rounded to the minute, like the prayer times themselves.
NightTimes nightTimes({required DateTime maghrib, required DateTime fajr}) {
  final int minutes = fajr.difference(maghrib).inMinutes;
  return (
    middle: maghrib.add(Duration(minutes: (minutes / 2).round())),
    lastThird: maghrib.add(Duration(minutes: (minutes * 2 / 3).round())),
  );
}
