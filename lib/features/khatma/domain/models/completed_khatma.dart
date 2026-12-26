import 'khatma_model.dart';

/// A khatma read to the end, kept after its plan makes way for the next one.
class CompletedKhatma {
  const CompletedKhatma({
    required this.id,
    required this.startJuz,
    required this.startedOn,
    required this.finishedOn,
  });

  /// Null while [khatma] is still under way.
  static CompletedKhatma? of(KhatmaModel khatma) {
    final DateTime? finished = khatma.finishedOn;
    if (finished == null) return null;
    return CompletedKhatma(
      id: khatma.id,
      startJuz: khatma.startJuz,
      startedOn: khatma.startDate,
      finishedOn: finished,
    );
  }

  /// Null for an entry that cannot be read, so that one damaged entry does
  /// not hide the others.
  static CompletedKhatma? tryParse(Object? json) {
    if (json is! Map) return null;
    final Object? id = json['id'];
    final DateTime? started = DateTime.tryParse('${json['started_on']}');
    final DateTime? finished = DateTime.tryParse('${json['finished_on']}');
    final Object? juz = json['start_juz'];
    if (id is! String || started == null || finished == null || juz is! num) {
      return null;
    }
    return CompletedKhatma(
      id: id,
      startJuz: juz.toInt().clamp(1, 30),
      startedOn: started,
      finishedOn: finished,
    );
  }

  final String id;
  final int startJuz;
  final DateTime startedOn;
  final DateTime finishedOn;

  /// Calendar days from the first to the last, both included.
  int get days =>
      DateTime.utc(finishedOn.year, finishedOn.month, finishedOn.day)
          .difference(
            DateTime.utc(startedOn.year, startedOn.month, startedOn.day),
          )
          .inDays
          .abs() +
      1;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'start_juz': startJuz,
    'started_on': startedOn.toIso8601String(),
    'finished_on': finishedOn.toIso8601String(),
  };
}
