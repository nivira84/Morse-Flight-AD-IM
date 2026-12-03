import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'game_history.dart';

// ============================================================================
// APP CONFIGURATION
// ============================================================================

class AppConfig {
  static const String _configuredBaseUrl = String.fromEnvironment('API_URL');

  static String get baseUrl {
    if (_configuredBaseUrl.isNotEmpty) return _configuredBaseUrl;

    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return 'https://morseflight.onrender.com';
    }

    return 'https://morseflight.onrender.com';
  }
}

// ============================================================================
// THEME
// ============================================================================

class MF {
  static ThemeData theme() {
    final scheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFFFFB300),
      brightness: Brightness.dark,
    ).copyWith(
      primary: const Color(0xFFFFB300),
      onPrimary: Colors.black,
      surface: const Color(0xFF14233B),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: const Color(0xFF0B1424),
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xFF0B1424),
        elevation: 0,
        centerTitle: true,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFF14233B),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(52),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// REUSABLE PANEL
// ============================================================================

class Panel extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final Color? color;
  final Color? borderColor;

  const Panel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.color,
    this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? const Color(0xFF14233B),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor ?? Colors.white10),
      ),
      child: child,
    );
  }
}

// ============================================================================
// DATA MODELS
// ============================================================================

class Player {
  final int id;
  final String username;
  final String email;

  Player({
    required this.id,
    required this.username,
    required this.email,
  });

  factory Player.fromJson(Map<String, dynamic> j) => Player(
        id: j['player_id'] as int,
        username: j['username'] as String,
        email: j['email'] as String,
      );

  Map<String, dynamic> toJson() => {
        'player_id': id,
        'username': username,
        'email': email,
      };
}

class Level {
  final int id;
  final String name;
  final int requiredLetters;

  Level({
    required this.id,
    required this.name,
    required this.requiredLetters,
  });

  factory Level.fromJson(Map<String, dynamic> j) => Level(
        id: j['level_id'] as int,
        name: j['level_name'] as String,
        requiredLetters: j['required_letters'] as int,
      );
}

class Question {
  final int number;
  final String letters;
  final String direction;

  Question({
    required this.number,
    required this.letters,
    required this.direction,
  });

  bool get isLanding => direction == 'Landing';

  factory Question.fromJson(Map<String, dynamic> j) => Question(
        number: j['question_number'] as int,
        letters: j['letters'] as String,
        direction: j['plane_direction'] as String,
      );
}

class GameSession {
  final int sessionId;
  final String levelName;
  final List<Question> questions;

  GameSession({
    required this.sessionId,
    required this.levelName,
    required this.questions,
  });

  factory GameSession.fromJson(Map<String, dynamic> j) => GameSession(
        sessionId: j['session_id'] as int,
        levelName: j['level'] as String,
        questions: (j['questions'] as List)
            .map((q) => Question.fromJson(q as Map<String, dynamic>))
            .toList(),
      );
}

class AnswerResult {
  final bool isCorrect;
  final int score;
  final int correct;
  final int incorrect;
  final bool sessionCompleted;

  AnswerResult({
    required this.isCorrect,
    required this.score,
    required this.correct,
    required this.incorrect,
    required this.sessionCompleted,
  });

  factory AnswerResult.fromJson(Map<String, dynamic> j) => AnswerResult(
        isCorrect: j['is_correct'] == true || j['is_correct'] == 1,
        score: (j['score'] as num).toInt(),
        correct: (j['correct_answers'] as num).toInt(),
        incorrect: (j['incorrect_answers'] as num).toInt(),
        sessionCompleted:
            j['session_completed'] == true || j['session_completed'] == 1,
      );
}

class QuestionResult {
  final int number;
  final String direction;
  final String letters;
  final String playerAnswer;
  final bool isCorrect;

  QuestionResult({
    required this.number,
    required this.direction,
    required this.letters,
    required this.playerAnswer,
    required this.isCorrect,
  });

  factory QuestionResult.fromJson(Map<String, dynamic> j) => QuestionResult(
        number: (j['question_number'] as num).toInt(),
        direction: j['plane_direction'] as String,
        letters: j['letters'] as String,
        playerAnswer: (j['player_answer'] ?? '') as String,
        isCorrect: j['is_correct'] == true || j['is_correct'] == 1,
      );
}

class GameResults {
  final int score;
  final int total;
  final int correct;
  final int incorrect;
  final List<QuestionResult> questions;

  GameResults({
    required this.score,
    required this.total,
    required this.correct,
    required this.incorrect,
    required this.questions,
  });

  factory GameResults.fromJson(Map<String, dynamic> j) => GameResults(
        score: (j['score'] as num).toInt(),
        total: (j['total_questions'] as num).toInt(),
        correct: (j['correct_answers'] as num).toInt(),
        incorrect: (j['incorrect_answers'] as num).toInt(),
        questions: (j['questions'] as List)
            .map((q) => QuestionResult.fromJson(q as Map<String, dynamic>))
            .toList(),
      );
}

// ============================================================================
// API EXCEPTION
// ============================================================================

class ApiException implements Exception {
  final String message;
  final int? statusCode;

  ApiException(this.message, [this.statusCode]);

  bool get isAuthError => statusCode == 401 || statusCode == 403;

  @override
  String toString() => message;
}

// ============================================================================
// API SERVICE
// ============================================================================

class ApiService {
  ApiService._();

  static final ApiService instance = ApiService._();

  final ValueNotifier<Player?> player = ValueNotifier(null);

  String? _token;
  Map<String, String>? _morseCode;

  static const _timeout = Duration(seconds: 15);

  // --------------------------------------------------------------------------
  // LOCAL PERSISTENCE
  // --------------------------------------------------------------------------

  Future<void> restoreSession() async {
    final prefs = await SharedPreferences.getInstance();

    final token = prefs.getString('token');
    final p = prefs.getString('player');

    if (token != null && p != null) {
      _token = token;
      player.value =
          Player.fromJson(jsonDecode(p) as Map<String, dynamic>);
    }
  }

  Future<void> logout() async {
    _token = null;

    final prefs = await SharedPreferences.getInstance();

    await prefs.remove('token');
    await prefs.remove('player');

    player.value = null;
  }


  Future<List<GameHistoryItem>> getMyHistory() async {
    final data = await _send(
      () => http.get(
        _uri('/api/sessions/my-sessions'),
        headers: _headers,
      ),
    );

    final raw = data is Map ? data['history'] : null;
    final list = raw is List ? raw : const [];

    return list
        .map((e) => GameHistoryItem.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  // --------------------------------------------------------------------------
  // HTTP HELPER
  // --------------------------------------------------------------------------

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        if (_token != null) 'Authorization': 'Bearer $_token',
      };

  Uri _uri(String path) {
    final base = Uri.parse(AppConfig.baseUrl);
    final relativePath = path.startsWith('/') ? path.substring(1) : path;

    return base.resolve(relativePath);
  }

  Future<dynamic> _send(
    Future<http.Response> Function() call,
  ) async {
    http.Response res;

    try {
      res = await call().timeout(_timeout);
    } on TimeoutException {
      throw ApiException(
        'The control tower is not responding (timeout).',
      );
    } catch (_) {
      throw ApiException(
        'Cannot reach the control tower. '
        'Is the server running at ${AppConfig.baseUrl}?',
      );
    }

    dynamic body;

    try {
      body = res.body.isEmpty ? null : jsonDecode(res.body);
    } catch (_) {
      body = null;
    }

    if (res.statusCode >= 200 && res.statusCode < 300) {
      return body;
    }

    final msg = (body is Map && body['message'] != null)
        ? body['message'].toString()
        : 'Request failed (${res.statusCode})';

    throw ApiException(msg, res.statusCode);
  }

  // --------------------------------------------------------------------------
  // AUTHENTICATION
  // --------------------------------------------------------------------------

  Future<void> register(
    String username,
    String email,
    String password,
  ) async {
    await _send(
      () => http.post(
        _uri('/api/auth/register'),
        headers: _headers,
        body: jsonEncode({
          'username': username,
          'email': email,
          'password': password,
        }),
      ),
    );
  }

  Future<void> login(String email, String password) async {
    final data = await _send(
      () => http.post(
        _uri('/api/auth/login'),
        headers: _headers,
        body: jsonEncode({
          'email': email,
          'password': password,
        }),
      ),
    ) as Map<String, dynamic>;

    _token = data['token'] as String;

    final p = Player.fromJson(
      data['player'] as Map<String, dynamic>,
    );

    final prefs = await SharedPreferences.getInstance();

    await prefs.setString('token', _token!);
    await prefs.setString('player', jsonEncode(p.toJson()));

    player.value = p;
  }

  // --------------------------------------------------------------------------
  // GAME API
  // --------------------------------------------------------------------------

  Future<List<Level>> getLevels() async {
    final data = await _send(
      () => http.get(_uri('/api/levels')),
    );

    return (data as List)
        .map((l) => Level.fromJson(l as Map<String, dynamic>))
        .toList();
  }

  Future<Map<String, String>> getMorseCode() async {
    final cached = _morseCode;

    if (cached != null) return cached;

    final data = await _send(
      () => http.get(_uri('/api/morse-letters')),
    );

    if (data is! List) {
      throw ApiException('The Morse alphabet response is invalid.');
    }

    final codes = <String, String>{};

    for (final row in data) {
      if (row is! Map) {
        throw ApiException(
          'The Morse alphabet contains an invalid entry.',
        );
      }

      final letter = row['letter'];
      final code = row['morse_code'];

      if (letter is! String ||
          letter.length != 1 ||
          code is! String ||
          code.isEmpty) {
        throw ApiException(
          'The Morse alphabet contains an invalid entry.',
        );
      }

      final normalizedLetter = letter.toUpperCase();

      if (codes.containsKey(normalizedLetter)) {
        throw ApiException(
          'The Morse alphabet contains duplicate letters.',
        );
      }

      codes[normalizedLetter] = code;
    }

    const alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';

    if (codes.length != alphabet.length ||
        !alphabet.split('').every(codes.containsKey)) {
      throw ApiException(
        'The database does not contain a complete Morse alphabet.',
      );
    }

    final result = Map<String, String>.unmodifiable(codes);

    _morseCode = result;

    return result;
  }

  Future<GameSession> createSession(int levelId) async {
    final data = await _send(
      () => http.post(
        _uri('/api/sessions'),
        headers: _headers,
        body: jsonEncode({'level_id': levelId}),
      ),
    );

    return GameSession.fromJson(data as Map<String, dynamic>);
  }

  Future<AnswerResult> submitAnswer(
    int sessionId,
    int questionNumber,
    String answer,
  ) async {
    final data = await _send(
      () => http.post(
        _uri('/api/sessions/$sessionId/answer'),
        headers: _headers,
        body: jsonEncode({
          'question_number': questionNumber,
          'player_answer': answer,
        }),
      ),
    );

    return AnswerResult.fromJson(data as Map<String, dynamic>);
  }

  Future<GameResults> getResults(int sessionId) async {
    final data = await _send(
      () => http.get(
        _uri('/api/sessions/$sessionId/results'),
        headers: _headers,
      ),
    );

    return GameResults.fromJson(data as Map<String, dynamic>);
  }

  Future<void> abandon(int sessionId) async {
    await _send(
      () => http.patch(
        _uri('/api/sessions/$sessionId/abandon'),
        headers: _headers,
      ),
    );
  }
}

// ============================================================================
// GENERAL HELPERS
// ============================================================================

String toMorse(
  String letters,
  Map<String, String> morseCode,
) {
  return letters
      .toUpperCase()
      .split('')
      .map((letter) => morseCode[letter] ?? '?')
      .join(' / ');
}

/// Displays an error. Expired or invalid authentication returns the user
/// to the login screen through the player ValueNotifier in main.dart.
void showError(BuildContext context, Object e) {
  if (e is ApiException && e.isAuthError) {
    ApiService.instance.logout();
    return;
  }

  if (!context.mounted) return;

  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        backgroundColor: const Color(0xFFFF6B6B),
        content: Text(
          e.toString(),
          style: const TextStyle(color: Colors.white),
        ),
      ),
    );
}

// ============================================================================
// MORSE CODE REFERENCE
// ============================================================================

void showMorseChart(
  BuildContext context, {
  required Map<String, String> morseCode,
  String highlight = '',
}) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: const Color(0xFF14233B),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(20),
      ),
    ),
    builder: (_) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      maxChildSize: 0.95,
      builder: (ctx, scroll) => Column(
        children: [
          const SizedBox(height: 10),
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.white24,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const Padding(
            padding: EdgeInsets.all(12),
            child: Text(
              'MORSE CODE REFERENCE',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                letterSpacing: 2,
                fontSize: 16,
              ),
            ),
          ),
          Expanded(
            child: GridView.count(
              controller: scroll,
              crossAxisCount: 3,
              childAspectRatio: 1.7,
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              children: morseCode.entries.map((e) {
                final hl = highlight.toUpperCase().contains(e.key);

                return Container(
                  decoration: BoxDecoration(
                    color: hl
                        ? const Color(0xFFFFB300)
                            .withValues(alpha: 0.18)
                        : const Color(0xFF1B3050),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: hl
                          ? const Color(0xFFFFB300)
                          : Colors.white10,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        e.key,
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: hl
                              ? const Color(0xFFFFB300)
                              : Colors.white,
                        ),
                      ),
                      Text(
                        e.value,
                        style: const TextStyle(
                          fontSize: 18,
                          letterSpacing: 3,
                          color: Color(0xFF4FC3F7),
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    ),
  );
}

// ============================================================================
// TUTORIAL
// ============================================================================

void showTutorial(BuildContext context) {
  showModalBottomSheet(
    context: context,
    backgroundColor: const Color(0xFF131E33),
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(20),
      ),
    ),
    builder: (_) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Center(
              child: Text(
                'QUICK TUTORIAL',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  letterSpacing: 2,
                  color: Color(0xFFFFB020),
                ),
              ),
            ),
            const SizedBox(height: 16),
            _tutorialStep(
              Icons.visibility_outlined,
              'Read the assigned letters',
              'Transmit the Morse code for each letter in order.',
            ),
            _tutorialStep(
              Icons.touch_app_outlined,
              'Key the signal',
              'Press V for a dot (•) and N for a dash (—).',
            ),
            _tutorialStep(
              Icons.keyboard_tab,
              'Move between letters',
              'Press Space after finishing a letter. Backspace removes a signal.',
            ),
            _tutorialStep(
              Icons.cell_tower,
              'Transmit in time',
              'Press Enter or TRANSMIT before the timer ends. You get one attempt per aircraft.',
            ),
          ],
        ),
      ),
    ),
  );
}

Widget _tutorialStep(
  IconData icon,
  String title,
  String detail,
) {
  return Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          icon,
          color: const Color(0xFF4FC3F7),
          size: 20,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 2),
              Text(
                detail,
                style: const TextStyle(
                  color: Color(0xFF7D8BA6),
                  height: 1.3,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

// RESULTS SCREEN
// ============================================================================

class ResultsScreen extends StatefulWidget {
  final int sessionId;
  final String levelName;
  final Map<String, String> morseCode;

  const ResultsScreen({
    super.key,
    required this.sessionId,
    required this.levelName,
    required this.morseCode,
  });

  @override
  State<ResultsScreen> createState() => _ResultsScreenState();
}

class _ResultsScreenState extends State<ResultsScreen> {
  GameResults? _results;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);

    try {
      final r = await ApiService.instance.getResults(widget.sessionId);

      if (mounted) {
        setState(() => _results = r);
      }
    } catch (e) {
      if (!mounted) return;

      showError(context, e);

      setState(() => _error = e.toString());
    }
  }

  String _rank(int correct, int total) {
    final pct = total == 0 ? 0 : correct / total;

    if (pct == 1) return 'CHIEF OF THE TOWER';
    if (pct >= 0.8) return 'SENIOR CONTROLLER';
    if (pct >= 0.5) return 'CONTROLLER';

    return 'TRAINEE';
  }

  @override
  Widget build(BuildContext context) {
    final r = _results;

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text(
          'FLIGHT REPORT',
          style: TextStyle(
            letterSpacing: 3,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: SafeArea(
        child: _error != null
            ? Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(_error!),
                    const SizedBox(height: 8),
                    OutlinedButton(
                      onPressed: _load,
                      child: const Text('Retry'),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Back to tower'),
                    ),
                  ],
                ),
              )
            : r == null
                ? const Center(
                    child: CircularProgressIndicator(),
                  )
                : ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      Panel(
                        borderColor: const Color(0xFFFFB300),
                        child: Column(
                          children: [
                            Text(
                              _rank(r.correct, r.total),
                              style: const TextStyle(
                                color: Color(0xFFFFB300),
                                letterSpacing: 3,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '${r.score} / ${r.total}',
                              style: const TextStyle(
                                fontSize: 54,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            Text(
                              '${levelDisplayName(widget.levelName)} level',
                              style: const TextStyle(
                                color: Colors.white70,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              mainAxisAlignment:
                                  MainAxisAlignment.spaceEvenly,
                              children: [
                                _stat(
                                  Icons.check_circle,
                                  const Color(0xFF4CD08A),
                                  '${r.correct}',
                                  'Cleared',
                                ),
                                _stat(
                                  Icons.cancel,
                                  const Color(0xFFFF6B6B),
                                  '${r.incorrect}',
                                  'Missed',
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'PLANE BY PLANE',
                        style: TextStyle(
                          letterSpacing: 2,
                          color: Color(0xFF4FC3F7),
                        ),
                      ),
                      const SizedBox(height: 8),
                      ...r.questions.map(_questionTile),
                      const SizedBox(height: 16),
                      FilledButton.icon(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.replay),
                        label: const Text(
                          'BACK TO TOWER',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1.5,
                          ),
                        ),
                      ),
                    ],
                  ),
      ),
    );
  }

  Widget _stat(
    IconData icon,
    Color c,
    String value,
    String label,
  ) {
    return Column(
      children: [
        Icon(icon, color: c),
        Text(
          value,
          style: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.bold,
          ),
        ),
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            color: Colors.white70,
          ),
        ),
      ],
    );
  }

  Widget _questionTile(QuestionResult q) {
    final c = q.isCorrect
        ? const Color(0xFF4CD08A)
        : const Color(0xFFFF6B6B);

    final landing = q.direction == 'Landing';

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Panel(
        borderColor: c.withValues(alpha: 0.5),
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              landing ? Icons.flight_land : Icons.flight_takeoff,
              color: const Color(0xFFFFB300),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'MF-${100 + q.number} · ${q.direction} · ${q.letters}',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Expected  ${toMorse(q.letters, widget.morseCode)}',
                    style: const TextStyle(
                      color: Color(0xFF4FC3F7),
                      fontSize: 13,
                    ),
                  ),
                  Text(
                    'You sent   ${q.playerAnswer.isEmpty ? '—' : q.playerAnswer}',
                    style: TextStyle(
                      color: c,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              q.isCorrect ? Icons.check_circle : Icons.cancel,
              color: c,
            ),
          ],
        ),
      ),
    );
  }
}
