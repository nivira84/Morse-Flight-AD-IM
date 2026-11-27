import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
      return 'http://localhost:3000';
    }

    return 'http://10.0.2.2:3000';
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

  Future<void> playAsGuest() async {
    _token = null;

    final prefs = await SharedPreferences.getInstance();

    await prefs.remove('token');
    await prefs.remove('player');

    player.value = Player(
      id: 0,
      username: 'Guest',
      email: '',
    );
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

// ============================================================================
// ============================================================================
// GAME SCREEN
// Flutter port of renderGameScreen() / GameFlightScene from the React Native
// app (morse_flight_rn/App.tsx). Colours, sizes and behaviour follow the RN
// version one-to-one.
// ============================================================================

// Colours (GAME + COLORS constants from App.tsx)
class _G {
  static const bg = Color(0xFF0B1220);
  static const panel = Color(0xFF131E33);
  static const panelDeep = Color(0xFF0C1423);
  static const border = Color(0xFF29364C);
  static const gold = Color(0xFFFFB020);
  static const blue = Color(0xFF4FC3F7);
  static const green = Color(0xFF3DDC84);
  static const red = Color(0xFFFF5252);
  static const white = Color(0xFFFFFFFF);
  static const muted = Color(0xFF7D8BA6);

  // Summary dialog colours
  static const navyPanel = Color(0xFF163042);
  static const teal = Color(0xFF1DA59E);
  static const mutedText = Color(0xFFB7C7D1);
}

// Show each letter's Morse code under the keypad (training mode).
// Set to false to hide it, because it gives away the answer.
const bool _showMorseHint = true;

String _showMorse(String code) => code.replaceAll('.', '•').replaceAll('-', '—');

enum _Outcome { done, fail }

// ============================================================================
// SMALL WIDGETS
// ============================================================================

/// Tap target that fades like React Native's TouchableOpacity and dims to
/// 50% when disabled (onTap == null).
class _Tap extends StatefulWidget {
  final VoidCallback? onTap;
  final double pressedOpacity;
  final Widget child;

  const _Tap({
    required this.onTap,
    required this.child,
    this.pressedOpacity = 0.8,
  });

  @override
  State<_Tap> createState() => _TapState();
}

class _TapState extends State<_Tap> {
  bool _down = false;

  void _set(bool v) {
    if (_down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final disabled = widget.onTap == null;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onTap,
      onTapDown: disabled ? null : (_) => _set(true),
      onTapUp: disabled ? null : (_) => _set(false),
      onTapCancel: disabled ? null : () => _set(false),
      child: Opacity(
        opacity: disabled ? 0.5 : (_down ? widget.pressedOpacity : 1),
        child: widget.child,
      ),
    );
  }
}

class _StatBox extends StatelessWidget {
  final String value;
  final String label;
  final Color color;

  const _StatBox({
    required this.value,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              color: color,
              fontSize: 19,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 1),
          Text(
            label,
            style: const TextStyle(
              color: _G.muted,
              fontSize: 10,
              letterSpacing: 1,
            ),
          ),
        ],
      ),
    );
  }
}

class _IndicatorLight extends StatelessWidget {
  final String label;
  final bool active;
  final Color color;

  const _IndicatorLight({
    required this.label,
    required this.active,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Container(
            width: 20,
            height: 20,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: active ? color : const Color(0xFF222B3C),
              boxShadow: active
                  ? [
                      BoxShadow(
                        color: color.withValues(alpha: 0.9),
                        blurRadius: 10,
                      ),
                    ]
                  : null,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: active ? _G.white : _G.muted,
              fontSize: 8,
              letterSpacing: 0.5,
              fontWeight: active ? FontWeight.w700 : FontWeight.normal,
            ),
          ),
        ],
      ),
    );
  }
}

class _GamePanel extends StatelessWidget {
  final Widget child;

  const _GamePanel({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _G.panel,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _G.border),
      ),
      child: child,
    );
  }
}

// ============================================================================
// FLIGHT SCENE (port of GameFlightScene)
//   landing  : plane descends and touches down
//   takeoff  : plane waits on the runway
//   outcome  : null while waiting. done -> plane exits, fail -> stays, red, fades
//   questionKey changes for every new aircraft and restarts the arrival.
// ============================================================================

class _GameFlightScene extends StatefulWidget {
  final bool landing;
  final bool isNight;
  final String questionKey;
  final _Outcome? outcome;

  const _GameFlightScene({
    required this.landing,
    required this.isNight,
    required this.questionKey,
    required this.outcome,
  });

  @override
  State<_GameFlightScene> createState() => _GameFlightSceneState();
}

class _GameFlightSceneState extends State<_GameFlightScene>
    with TickerProviderStateMixin {
  static const double _sceneHeight = 260;
  static const int _landingMs = 8000; // slow landing

  // Stars: [left %, top %, size]
  static const List<List<double>> _stars = [
    [8, 12, 2], [20, 30, 3], [34, 10, 2], [46, 24, 2], [58, 8, 3],
    [70, 34, 2], [82, 16, 2], [92, 28, 3], [14, 52, 2], [62, 50, 2],
  ];

  late final AnimationController _arrive = AnimationController(vsync: this);
  late final AnimationController _leave = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  @override
  void initState() {
    super.initState();
    _playArrival();
  }

  @override
  void didUpdateWidget(covariant _GameFlightScene old) {
    super.didUpdateWidget(old);

    if (old.questionKey != widget.questionKey) {
      _playArrival();
    }

    if (widget.outcome != null && old.outcome == null) {
      _leave.forward(from: 0);
    }
  }

  void _playArrival() {
    _leave.value = 0;
    _arrive.duration =
        Duration(milliseconds: widget.landing ? _landingMs : 700);
    _arrive.forward(from: 0);
  }

  @override
  void dispose() {
    _arrive.dispose();
    _leave.dispose();
    super.dispose();
  }

  Widget _dot({
    required double left,
    required double top,
    required double size,
    required Color color,
  }) {
    return Positioned(
      left: left,
      top: top,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(shape: BoxShape.circle, color: color),
      ),
    );
  }

  Widget _cloud({
    required double left,
    required double top,
    required double width,
    required double height,
  }) {
    return Positioned(
      left: left,
      top: top,
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.8),
          borderRadius: BorderRadius.circular(14),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final night = widget.isNight;
    final sky = night ? const Color(0xFF13315C) : const Color(0xFF4FA8E8);
    final runwayColor =
        night ? const Color(0xFF232C3A) : const Color(0xFF5B6670);
    final dashColor =
        night ? const Color(0xFF9AA6B6) : const Color(0xFFE3E8EC);

    return SizedBox(
      height: _sceneHeight,
      width: double.infinity,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: LayoutBuilder(
          builder: (context, c) {
            final w = c.maxWidth;

            return Container(
              color: sky,
              child: Stack(
                children: [
                  if (night) ...[
                    for (final s in _stars)
                      Positioned(
                        left: w * s[0] / 100,
                        top: _sceneHeight * s[1] / 100,
                        child: Container(
                          width: s[2],
                          height: s[2],
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white.withValues(alpha: 0.85),
                          ),
                        ),
                      ),
                    _dot(
                      left: w - 24 - 30,
                      top: 16,
                      size: 30,
                      color: const Color(0xFFE8EEF7),
                    ),
                  ] else ...[
                    _dot(
                      left: w - 24 - 30,
                      top: 16,
                      size: 30,
                      color: const Color(0xFFFFE08A),
                    ),
                    _cloud(
                      left: w * 0.12,
                      top: _sceneHeight * 0.18,
                      width: 90,
                      height: 24,
                    ),
                    _cloud(
                      left: w * 0.58,
                      top: _sceneHeight * 0.38,
                      width: 70,
                      height: 20,
                    ),
                  ],

                  // Runway
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: 40,
                    child: Container(
                      color: runwayColor,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: List.generate(
                          10,
                          (_) => Container(
                            width: 12,
                            height: 3,
                            decoration: BoxDecoration(
                              color: dashColor,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),

                  // Plane
                  Positioned(
                    left: 0,
                    bottom: 14,
                    child: AnimatedBuilder(
                      animation: Listenable.merge([_arrive, _leave]),
                      builder: (context, _) => _plane(w),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _plane(double w) {
    final landing = widget.landing;
    final failed = widget.outcome == _Outcome.fail;

    final a = (landing ? Curves.easeInOutSine : Curves.easeOutCubic)
        .transform(_arrive.value);
    final l = Curves.easeInCubic.transform(_leave.value);

    final arriveX = landing ? -80 + (w * 0.45 + 80) * a : w * 0.2;
    final arriveY = landing ? -120 * (1 - a) : 0.0;
    final arriveOpacity = landing ? 1.0 : a;

    final leaveX = failed ? 0.0 : w * l;
    final leaveY = (landing || failed) ? 0.0 : -110 * l;
    final leaveOpacity = failed
        ? 1 - l
        : (l <= 0.85 ? 1.0 : 1 - (l - 0.85) / 0.15);

    final degrees = landing
        ? 12 * (1 - a)
        : (failed ? 0.0 : -20 * l);

    return Opacity(
      opacity: (arriveOpacity * leaveOpacity).clamp(0.0, 1.0),
      child: Transform.translate(
        offset: Offset(arriveX + leaveX, arriveY + leaveY),
        child: Transform.rotate(
          angle: degrees * math.pi / 180,
          child: Text(
            '\u2708\uFE0E',
            style: TextStyle(
              fontSize: 38,
              height: 44 / 38,
              color: failed ? _G.red : Colors.white,
            ),
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// GAME SCREEN
// ============================================================================

class GameScreen extends StatefulWidget {
  final GameSession session;
  final Map<String, String> morseCode;

  const GameScreen({
    super.key,
    required this.session,
    required this.morseCode,
  });

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  final api = ApiService.instance;

  GameSession get session => widget.session;
  List<Question> get questions => session.questions;

  late final int _timeLimit;
  late final List<bool> _nightFlags; // random day/night per aircraft
  Timer? _timer;

  int _index = 0;
  String _input = '';
  int _score = 0;
  int _correct = 0;
  int _wrong = 0;
  int _timeLeft = 30;

  bool _submitted = false; // one attempt per aircraft
  bool _loading = false;
  bool _dialogOpen = false; // abandon or summary dialog pauses the timer
  bool _showHints = true;

  _Outcome? _outcome;
  String? _feedback;
  bool _feedbackOk = true;
  String _error = '';

  int _runId = 0; // bumps on abandon so stale async work does nothing

  @override
  void initState() {
    super.initState();

    _timeLimit = _timeLimitFor();
    _timeLeft = _timeLimit;

    final rnd = math.Random();
    _nightFlags = List.generate(questions.length, (_) => rnd.nextBool());

    _startTimer();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  // Same limits as the RN DIFFICULTIES table: easy 35s, normal 30s, hard 20s.
  int _timeLimitFor() {
    final name = session.levelName.toLowerCase();

    if (name.contains('easy')) return 35;
    if (name.contains('medium') || name.contains('normal')) return 30;
    if (name.contains('hard') || name.contains('difficult')) return 20;

    final letters = questions.isEmpty ? 3 : questions.first.letters.length;

    if (letters <= 2) return 35;
    if (letters == 3) return 30;
    return 20;
  }

  String get _levelLabel {
    final n = session.levelName;
    return n.isEmpty ? '' : n[0].toUpperCase() + n.substring(1).toLowerCase();
  }

  // --------------------------------------------------------------------------
  // TIMER
  // --------------------------------------------------------------------------

  void _startTimer() {
    _timer?.cancel();

    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _submitted || _dialogOpen || _timeLeft <= 0) return;

      setState(() => _timeLeft -= 1);

      // Time is up: auto-transmit
      if (_timeLeft == 0) _submit(auto: true);
    });
  }

  // --------------------------------------------------------------------------
  // MORSE INPUT
  // --------------------------------------------------------------------------

  bool get _locked => _submitted || _loading;

  void _append(String symbol) {
    if (_locked || questions.isEmpty) return;

    final letterCount = questions[_index].letters.length;
    final parts = _input.split('/');

    if (symbol == ' / ') {
      if (_input.trim().isEmpty || _input.trimRight().endsWith('/')) return;
      if (parts.length >= letterCount) return; // already on the last letter
      setState(() => _input += ' / ');
      return;
    }

    if (parts.last.trim().length >= 4) return; // Morse letters max 4 symbols
    setState(() => _input += symbol);
  }

  void _backspace() {
    if (_locked || _input.isEmpty) return;

    setState(() {
      _input = _input.endsWith(' / ')
          ? _input.substring(0, _input.length - 3)
          : _input.substring(0, _input.length - 1);
    });
  }

  // Enter: move to the next letter; on the last letter, transmit
  void _enter() {
    if (_locked || questions.isEmpty) return;

    final parts = _input.split('/').map((p) => p.trim()).toList();

    if (parts.last.isEmpty) return; // current letter is still empty

    if (parts.length < questions[_index].letters.length) {
      _append(' / ');
    } else {
      _submit();
    }
  }

  // Keyboard shortcuts: V = dot, N = dash, Space = next letter,
  // Backspace, Enter = next letter / transmit
  KeyEventResult _onKey(FocusNode node, KeyEvent e) {
    if (e is! KeyDownEvent || _dialogOpen) return KeyEventResult.ignored;

    final k = e.logicalKey;

    if (k == LogicalKeyboardKey.keyV) {
      _append('.');
    } else if (k == LogicalKeyboardKey.keyN) {
      _append('-');
    } else if (k == LogicalKeyboardKey.space) {
      _append(' / ');
    } else if (k == LogicalKeyboardKey.backspace) {
      _backspace();
    } else if (k == LogicalKeyboardKey.enter) {
      _enter();
    } else {
      return KeyEventResult.ignored;
    }

    return KeyEventResult.handled;
  }

  // --------------------------------------------------------------------------
  // SUBMIT / NEXT QUESTION
  // ONE attempt per aircraft: send to the backend, play the exit animation,
  // then the aircraft disappears and the next one arrives.
  // --------------------------------------------------------------------------

  Future<void> _submit({bool auto = false}) async {
    if (questions.isEmpty || _loading || _submitted) return;

    final q = questions[_index];
    final answer = auto ? '' : _input.trim();

    if (answer.isEmpty && !auto && _timeLeft > 0) return;

    final run = _runId;

    setState(() {
      _loading = true;
      _error = '';
      _submitted = true; // locks the keypad: no retries
    });

    try {
      final r = await api.submitAnswer(session.sessionId, q.number, answer);

      if (!mounted || run != _runId) return;

      setState(() {
        _score = r.score;
        _correct = r.correct;
        _wrong = r.incorrect;
        _feedbackOk = r.isCorrect;
        _feedback = r.isCorrect ? 'CLEARED!' : 'MISSED!';
        _outcome = r.isCorrect ? _Outcome.done : _Outcome.fail;
      });

      // let the aircraft leave the screen
      await Future<void>.delayed(const Duration(milliseconds: 1300));

      if (!mounted || run != _runId) return; // player abandoned meanwhile

      if (r.sessionCompleted || _index >= questions.length - 1) {
        GameResults? results;

        try {
          results = await api.getResults(session.sessionId);
        } catch (_) {
          // fall back to the local counters in the summary
        }

        if (!mounted || run != _runId) return;

        _showSummary(results);
      } else {
        _goToNext();
      }
    } catch (e) {
      if (!mounted) return;

      if (e is ApiException && e.isAuthError) {
        api.logout();
        return;
      }

      setState(() {
        _error = e.toString();
        _submitted = false; // request failed, so the attempt did not count
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _goToNext() {
    setState(() {
      _index++;
      _input = '';
      _feedback = null;
      _outcome = null;
      _submitted = false;
      _timeLeft = _timeLimit;
    });

    _startTimer();
  }

  // --------------------------------------------------------------------------
  // ABANDON DIALOG
  // --------------------------------------------------------------------------

  Future<void> _confirmAbandon() async {
    if (_dialogOpen) return;

    setState(() => _dialogOpen = true);

    final leave = await showDialog<bool>(
      context: context,
      barrierColor: const Color.fromRGBO(3, 8, 16, 0.72),
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        elevation: 0,
        insetPadding: const EdgeInsets.all(20),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 500),
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: const Color(0xFF141F36),
              borderRadius: BorderRadius.circular(28),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'ABANDON SHIFT?',
                  style: TextStyle(
                    color: Color(0xFFE8EEF7),
                    fontSize: 24,
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Leaving now will mark this game session as abandoned. '
                  'Are you sure?',
                  style: TextStyle(
                    color: Color(0xFFD5DCE8),
                    fontSize: 14,
                    height: 20 / 14,
                  ),
                ),
                const SizedBox(height: 22),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    _Tap(
                      onTap: () => Navigator.pop(ctx, false),
                      pressedOpacity: 0.7,
                      child: const Text(
                        'CONTINUE PLAYING',
                        style: TextStyle(
                          color: _G.gold,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                    const SizedBox(width: 22),
                    _Tap(
                      onTap: () => Navigator.pop(ctx, true),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 22,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: _G.red,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Text(
                          'ABANDON',
                          style: TextStyle(
                            color: Color(0xFF2A0E0E),
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (!mounted) return;

    if (leave == true) {
      _runId++; // cancels any pending auto-advance
      final id = session.sessionId;

      Navigator.of(context).pop();

      // The player has already left the game, so ignore failures.
      ApiService.instance.abandon(id).catchError((_) {});
    } else {
      setState(() => _dialogOpen = false);
    }
  }

  // --------------------------------------------------------------------------
  // SHIFT COMPLETE DIALOG
  // --------------------------------------------------------------------------

  Future<void> _showSummary(GameResults? results) async {
    setState(() => _dialogOpen = true);

    final action = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      barrierColor: const Color.fromRGBO(8, 18, 26, 0.78),
      builder: (ctx) => PopScope(
        canPop: false,
        child: Dialog(
          backgroundColor: Colors.transparent,
          elevation: 0,
          insetPadding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380),
            child: Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: _G.navyPanel,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: _G.teal),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Shift Complete!',
                    style: TextStyle(
                      color: _G.white,
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'Difficulty: $_levelLabel',
                    style: const TextStyle(
                      color: _G.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Transmissions Cleared: '
                    '${results?.correct ?? _correct} / '
                    '${results?.total ?? questions.length}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: _G.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    '${results?.score ?? _score} PTS',
                    style: const TextStyle(
                      color: Color(0xFFF2C96B),
                      fontSize: 32,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 16),
                  _Tap(
                    onTap: () => Navigator.pop(ctx, 'again'),
                    child: Container(
                      width: double.infinity,
                      constraints: const BoxConstraints(maxWidth: 340),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: _G.teal,
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: const Text(
                        'Play Again',
                        style: TextStyle(
                          color: _G.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 22),
                  _Tap(
                    onTap: () => Navigator.pop(ctx, 'home'),
                    child: Container(
                      width: double.infinity,
                      constraints: const BoxConstraints(maxWidth: 340),
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: _G.mutedText,
                          width: 1.5,
                        ),
                      ),
                      child: const Text(
                        'Back to Tower Home',
                        style: TextStyle(
                          color: _G.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    if (!mounted) return;

    // The Flutter home screen is also the difficulty picker, so both choices
    // return there.
    if (action == 'home') {
      Navigator.of(context).popUntil((route) => route.isFirst);
    } else {
      Navigator.of(context).pop();
    }
  }

  // --------------------------------------------------------------------------
  // UI
  // --------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    if (questions.isEmpty) {
      return Scaffold(
        backgroundColor: _G.bg,
        appBar: AppBar(title: const Text('FLIGHT')),
        body: const Center(
          child: Text('No questions are available for this flight.'),
        ),
      );
    }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmAbandon();
      },
      child: Scaffold(
        backgroundColor: _G.bg,
        body: SafeArea(
          child: Focus(
            autofocus: true,
            onKeyEvent: _onKey,
            child: Column(
              children: [
                _topBar(),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 900),
                        child: _content(),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _topBar() {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        _isAndroid ? 16 : 10,
        20,
        8,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _Tap(
            onTap: _confirmAbandon,
            child: const Padding(
              padding: EdgeInsets.symmetric(vertical: 6, horizontal: 8),
              child: Text(
                '← Back',
                style: TextStyle(
                  color: _G.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          Text(
            '$_levelLabel · ${_index + 1}/${questions.length}',
            style: const TextStyle(
              color: _G.muted,
              fontSize: 13,
              fontWeight: FontWeight.w700,
              letterSpacing: 1,
            ),
          ),
        ],
      ),
    );
  }

  bool get _isAndroid =>
      !kIsWeb && Theme.of(context).platform == TargetPlatform.android;

  Widget _content() {
    final q = questions[_index];
    final isLanding = q.isLanding;
    final isNight = _nightFlags[_index];

    final segments = _input.split('/').map((p) => p.trim()).toList();
    final activeLetter = math.min(segments.length - 1, q.letters.length - 1);
    final locked = _locked;

    final canNextLetter = !locked &&
        segments[activeLetter].isNotEmpty &&
        segments.length < q.letters.length;

    final timePct = (_timeLeft / _timeLimit).clamp(0.0, 1.0);
    final timeColor = _timeLeft <= 5 ? _G.red : _G.blue;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. TIMER AND SCORE
        const SizedBox(height: 2),
        Row(
          children: [
            _StatBox(value: '$_score', label: 'SCORE', color: _G.gold),
            _StatBox(value: '$_correct', label: 'CORRECT', color: _G.green),
            _StatBox(value: '$_wrong', label: 'WRONG', color: _G.red),
            _StatBox(value: '${_timeLeft}s', label: 'TIME', color: timeColor),
          ],
        ),
        const SizedBox(height: 12),
        ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: Container(
            height: 5,
            color: const Color(0xFF1B2538),
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: timePct,
              child: Container(color: timeColor),
            ),
          ),
        ),
        const SizedBox(height: 14),

        // LIGHTS
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _IndicatorLight(
              label: 'INCOMING',
              active: isLanding,
              color: _G.gold,
            ),
            _IndicatorLight(
              label: 'OUTGOING',
              active: !isLanding,
              color: _G.gold,
            ),
            _IndicatorLight(
              label: 'LANDING\nAVAILABLE',
              active: isLanding,
              color: _G.green,
            ),
            _IndicatorLight(
              label: 'TAKEOFF\nAVAILABLE',
              active: !isLanding,
              color: _G.green,
            ),
          ],
        ),
        const SizedBox(height: 14),

        // 2. AIRCRAFT ANIMATION
        _GameFlightScene(
          landing: isLanding,
          isNight: isNight,
          questionKey: '${session.sessionId}-$_index',
          outcome: _outcome,
        ),
        const SizedBox(height: 14),

        // 3. QUESTION
        _GamePanel(
          child: Column(
            children: [
              Text(
                isLanding ? 'REQUESTING LANDING' : 'REQUESTING TAKEOFF',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: _G.gold,
                  fontSize: 10,
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 7,
                runSpacing: 7,
                children: [
                  for (var i = 0; i < q.letters.length; i++)
                    _tile(
                      q.letters[i].toUpperCase(),
                      i < segments.length ? segments[i] : '',
                      i == activeLetter && !_submitted,
                    ),
                ],
              ),
              if (_feedback != null) ...[
                const SizedBox(height: 5),
                Text(
                  _feedback!,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: _feedbackOk ? _G.green : _G.red,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1,
                  ),
                ),
              ],
            ],
          ),
        ),

        if (_error.isNotEmpty) ...[
          const SizedBox(height: 15),
          Text(
            _error,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Color(0xFFF2C96B),
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 17),
        ] else
          const SizedBox(height: 15),

        // 4. DOT AND DASH
        Row(
          children: [
            Expanded(
              child: _keyCard(
                title: 'DOT  •',
                hint: '[V]',
                onTap: locked ? null : () => _append('.'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _keyCard(
                title: 'DASH  —',
                hint: '[N]',
                onTap: locked ? null : () => _append('-'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),

        // 5. BACK AND NEXT LETTER
        Row(
          children: [
            Expanded(
              child: _outlineBtn(
                '⌫  BACK',
                (locked || _input.isEmpty) ? null : _backspace,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _outlineBtn(
                '⇥  NEXT LETTER',
                canNextLetter ? () => _append(' / ') : null,
              ),
            ),
          ],
        ),
        const SizedBox(height: 17),

        // 6. TRANSMIT
        _Tap(
          onTap: (locked || _input.trim().isEmpty) ? null : () => _submit(),
          pressedOpacity: 0.85,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 14),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: _G.green,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Text(
              _loading ? 'SENDING...' : '📡  TRANSMIT',
              style: const TextStyle(
                color: _G.bg,
                fontWeight: FontWeight.w900,
                letterSpacing: 2,
                fontSize: 16,
              ),
            ),
          ),
        ),

        // 7. MORSE CODE
        if (_showMorseHint) ...[
          const SizedBox(height: 17),
          _GamePanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'MORSE CODE',
                      style: TextStyle(
                        color: _G.gold,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.2,
                        fontSize: 14,
                      ),
                    ),
                    _Tap(
                      onTap: () => setState(() => _showHints = !_showHints),
                      pressedOpacity: 0.7,
                      child: Icon(
                        _showHints
                            ? Icons.keyboard_arrow_up
                            : Icons.keyboard_arrow_down,
                        size: 22,
                        color: _G.white,
                      ),
                    ),
                  ],
                ),
                if (_showHints) ...[
                  const SizedBox(height: 7),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final raw in q.letters.split(''))
                        _refChip(
                          raw.toUpperCase(),
                          _showMorse(widget.morseCode[raw.toUpperCase()] ?? ''),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
        const SizedBox(height: 8),
      ],
    );
  }

  Widget _tile(String letter, String typed, bool active) {
    return Container(
      width: 48,
      height: 64,
      decoration: BoxDecoration(
        color: _G.panelDeep,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(
          color: active ? _G.gold : _G.border,
          width: active ? 2 : 1,
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            letter,
            style: const TextStyle(
              color: Color(0xFFE8EEF7),
              fontSize: 23,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          SizedBox(
            height: 13,
            child: Text(
              _showMorse(typed),
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.visible,
              style: const TextStyle(
                color: _G.blue,
                fontSize: 10,
                letterSpacing: 1,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _keyCard({
    required String title,
    required String hint,
    required VoidCallback? onTap,
  }) {
    return _Tap(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: _G.panel,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: _G.gold, width: 1.5),
        ),
        child: Column(
          children: [
            Text(
              title,
              style: const TextStyle(
                color: _G.white,
                fontSize: 17,
                fontWeight: FontWeight.w800,
                letterSpacing: 1,
              ),
            ),
            if (kIsWeb) ...[
              const SizedBox(height: 2),
              Text(
                hint,
                style: const TextStyle(color: _G.muted, fontSize: 9),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _outlineBtn(String label, VoidCallback? onTap) {
    return _Tap(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFFE8EEF7), width: 1.5),
        ),
        child: Text(
          label,
          style: const TextStyle(
            color: _G.gold,
            fontWeight: FontWeight.w800,
            fontSize: 14,
          ),
        ),
      ),
    );
  }

  Widget _refChip(String letter, String code) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
      decoration: BoxDecoration(
        color: _G.panelDeep,
        borderRadius: BorderRadius.circular(9),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            letter,
            style: const TextStyle(
              color: _G.white,
              fontWeight: FontWeight.w800,
              fontSize: 13,
            ),
          ),
          const SizedBox(width: 7),
          Text(
            code,
            style: const TextStyle(
              color: _G.blue,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.5,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }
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
