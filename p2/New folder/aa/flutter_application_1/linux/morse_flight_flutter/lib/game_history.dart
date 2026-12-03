/// One finished (or abandoned) game, as returned by
/// GET /api/sessions/my-sessions  ->  { "history": [ ... ] }
///
/// Field mapping is the same one your React Native loadGameHistory() uses:
///   session_id                       -> id
///   date_completed ?? date_played    -> date
///   difficulty                       -> difficulty
///   score                            -> score
///   correct_answers                  -> correctCount
///   total_questions                  -> totalQuestions
class GameHistoryItem {
  final String id;
  final DateTime? date;
  final String difficulty;
  final int score;
  final int correctCount;
  final int totalQuestions;

  const GameHistoryItem({
    required this.id,
    required this.date,
    required this.difficulty,
    required this.score,
    required this.correctCount,
    required this.totalQuestions,
  });

  factory GameHistoryItem.fromJson(Map<String, dynamic> json) {
    final rawDate = json['date_completed'] ?? json['date_played'];

    return GameHistoryItem(
      id: '${json['session_id']}',
      date: rawDate == null ? null : DateTime.tryParse('$rawDate')?.toLocal(),
      difficulty: '${json['difficulty'] ?? ''}',
      score: _toInt(json['score']),
      correctCount: _toInt(json['correct_answers']),
      totalQuestions: _toInt(json['total_questions']),
    );
  }

  /// "easy" -> "Easy"
    String get difficultyLabel => levelDisplayName(difficulty);

  /// "2026-11-27 14:05"
  String get dateLabel {
    final d = date;
    if (d == null) return '—';
    String two(int n) => n.toString().padLeft(2, '0');
    return '${d.year}-${two(d.month)}-${two(d.day)} '
        '${two(d.hour)}:${two(d.minute)}';
  }

  static int _toInt(Object? v) {
    if (v is num) return v.toInt();
    return int.tryParse('${v ?? ''}') ?? 0;
  }
}

/// Name shown to the player, whatever the database calls the level.
String levelDisplayName(String name) {
  switch (name.toLowerCase()) {
    case 'easy':
      return 'Easy';
    case 'medium':
    case 'normal':
      return 'Normal';
    case 'hard':
    case 'difficult':
      return 'Difficult';
    default:
      return name;
  }
}