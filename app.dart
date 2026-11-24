import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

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

class MF {
  static ThemeData theme() {
    final scheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFFFFB300),
      brightness: Brightness.dark,
    ).copyWith(
        primary: const Color(0xFFFFB300),
        onPrimary: Colors.black,
        surface: const Color(0xFF14233B));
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

/// Simple rounded panel used across screens.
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

class Player {
  final int id;
  final String username;
  final String email;
  Player({required this.id, required this.username, required this.email});

  factory Player.fromJson(Map<String, dynamic> j) => Player(
        id: j['player_id'] as int,
        username: j['username'] as String,
        email: j['email'] as String,
      );

  Map<String, dynamic> toJson() =>
      {'player_id': id, 'username': username, 'email': email};
}

class Level {
  final int id;
  final String name;
  final int requiredLetters;
  Level({required this.id, required this.name, required this.requiredLetters});

  factory Level.fromJson(Map<String, dynamic> j) => Level(
        id: j['level_id'] as int,
        name: j['level_name'] as String,
        requiredLetters: j['required_letters'] as int,
      );
}

class Question {
  final int number;
  final String letters;
  final String direction; // 'Landing' | 'Takeoff'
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
        sessionCompleted: j['session_completed'] == true,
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

class ApiException implements Exception {
  final String message;
  final int? statusCode;
  ApiException(this.message, [this.statusCode]);

  /// Expired / invalid token.
  bool get isAuthError => statusCode == 401 || statusCode == 403;

  @override
  String toString() => message;
}

class ApiService {
  ApiService._();
  static final ApiService instance = ApiService._();

  final ValueNotifier<Player?> player = ValueNotifier(null);
  String? _token;
  Map<String, String>? _morseCode;
  static const _timeout = Duration(seconds: 15);

  // ---------- local persistence ----------
  Future<void> restoreSession() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('token');
    final p = prefs.getString('player');
    if (token != null && p != null) {
      _token = token;
      player.value = Player.fromJson(jsonDecode(p) as Map<String, dynamic>);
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
    player.value = Player(id: 0, username: 'Guest', email: '');
  }

  // ---------- http helper ----------
  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        if (_token != null) 'Authorization': 'Bearer $_token',
      };

  Uri _uri(String path) {
    final base = Uri.parse(AppConfig.baseUrl);
    final relativePath = path.startsWith('/') ? path.substring(1) : path;
    return base.resolve(relativePath);
  }

  Future<dynamic> _send(Future<http.Response> Function() call) async {
    http.Response res;
    try {
      res = await call().timeout(_timeout);
    } on TimeoutException {
      throw ApiException('The control tower is not responding (timeout).');
    } catch (_) {
      throw ApiException(
          'Cannot reach the control tower. Is the server running at ${AppConfig.baseUrl}?');
    }

    dynamic body;
    try {
      body = res.body.isEmpty ? null : jsonDecode(res.body);
    } catch (_) {}

    if (res.statusCode >= 200 && res.statusCode < 300) return body;

    final msg = (body is Map && body['message'] != null)
        ? body['message'].toString()
        : 'Request failed (${res.statusCode})';
    throw ApiException(msg, res.statusCode);
  }

  // ---------- auth ----------
  Future<void> register(String username, String email, String password) async {
    await _send(() => http.post(
          _uri('/api/auth/register'),
          headers: _headers,
          body: jsonEncode(
              {'username': username, 'email': email, 'password': password}),
        ));
  }

  Future<void> login(String email, String password) async {
    final data = await _send(() => http.post(
          _uri('/api/auth/login'),
          headers: _headers,
          body: jsonEncode({'email': email, 'password': password}),
        )) as Map<String, dynamic>;

    _token = data['token'] as String;
    final p = Player.fromJson(data['player'] as Map<String, dynamic>);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('token', _token!);
    await prefs.setString('player', jsonEncode(p.toJson()));
    player.value = p;
  }

  // ---------- game ----------
  Future<List<Level>> getLevels() async {
    final data = await _send(() => http.get(_uri('/api/levels')));
    return (data as List)
        .map((l) => Level.fromJson(l as Map<String, dynamic>))
        .toList();
  }

  Future<Map<String, String>> getMorseCode() async {
    final cached = _morseCode;
    if (cached != null) return cached;

    final data = await _send(() => http.get(_uri('/api/morse-letters')));
    if (data is! List) {
      throw ApiException('The Morse alphabet response is invalid.');
    }

    final codes = <String, String>{};
    for (final row in data) {
      if (row is! Map) {
        throw ApiException('The Morse alphabet contains an invalid entry.');
      }

      final letter = row['letter'];
      final code = row['morse_code'];
      if (letter is! String ||
          letter.length != 1 ||
          code is! String ||
          code.isEmpty) {
        throw ApiException('The Morse alphabet contains an invalid entry.');
      }

      final normalizedLetter = letter.toUpperCase();
      if (codes.containsKey(normalizedLetter)) {
        throw ApiException('The Morse alphabet contains duplicate letters.');
      }
      codes[normalizedLetter] = code;
    }

    const alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';
    if (codes.length != alphabet.length ||
        !alphabet.split('').every(codes.containsKey)) {
      throw ApiException(
          'The database does not contain a complete Morse alphabet.');
    }

    final result = Map<String, String>.unmodifiable(codes);
    _morseCode = result;
    return result;
  }

  Future<GameSession> createSession(int levelId) async {
    final data = await _send(() => http.post(
          _uri('/api/sessions'),
          headers: _headers,
          body: jsonEncode({'level_id': levelId}),
        ));
    return GameSession.fromJson(data as Map<String, dynamic>);
  }

  Future<AnswerResult> submitAnswer(
      int sessionId, int questionNumber, String answer) async {
    final data = await _send(() => http.post(
          _uri('/api/sessions/$sessionId/answer'),
          headers: _headers,
          body: jsonEncode(
              {'question_number': questionNumber, 'player_answer': answer}),
        ));
    return AnswerResult.fromJson(data as Map<String, dynamic>);
  }

  Future<GameResults> getResults(int sessionId) async {
    final data = await _send(() =>
        http.get(_uri('/api/sessions/$sessionId/results'), headers: _headers));
    return GameResults.fromJson(data as Map<String, dynamic>);
  }

  Future<void> abandon(int sessionId) async {
    await _send(() => http.patch(
          _uri('/api/sessions/$sessionId/abandon'),
          headers: _headers,
        ));
  }
}

String toMorse(String letters, Map<String, String> morseCode) => letters
    .toUpperCase()
    .split('')
    .map((letter) => morseCode[letter] ?? '?')
    .join(' / ');

/// Shows an error. If the token expired it logs out, and main.dart then
/// returns the user to the login screen.
void showError(BuildContext context, Object e) {
  if (e is ApiException && e.isAuthError) {
    ApiService.instance.logout();
    return;
  }
  if (!context.mounted) return;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      backgroundColor: const Color(0xFFFF6B6B),
      content: Text(e.toString(), style: const TextStyle(color: Colors.white)),
    ));
}

/// The player's "copy of the morse code" (reference sheet).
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
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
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
                color: Colors.white24, borderRadius: BorderRadius.circular(2)),
          ),
          const Padding(
            padding: EdgeInsets.all(12),
            child: Text('MORSE CODE REFERENCE',
                style: TextStyle(
                    fontWeight: FontWeight.bold,
                    letterSpacing: 2,
                    fontSize: 16)),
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
                        ? const Color(0xFFFFB300).withValues(alpha: 0.18)
                        : const Color(0xFF1B3050),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                        color: hl ? const Color(0xFFFFB300) : Colors.white10),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(e.key,
                          style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color:
                                  hl ? const Color(0xFFFFB300) : Colors.white)),
                      Text(e.value,
                          style: const TextStyle(
                              fontSize: 18,
                              letterSpacing: 3,
                              color: Color(0xFF4FC3F7))),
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

/// Animated sky: landing planes descend, takeoff planes climb.
class PlaneScene extends StatelessWidget {
  final bool landing;
  final int questionNumber;
  const PlaneScene({
    super.key,
    required this.landing,
    required this.questionNumber,
  });

  double _lerp(double a, double b, double t) => a + (b - a) * t;

  @override
  Widget build(BuildContext context) {
    final tagColor =
        landing ? const Color(0xFF4FC3F7) : const Color(0xFF4CD08A);
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Container(
        height: 150,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF16345C), Color(0xFF0E1F38)],
          ),
        ),
        child: LayoutBuilder(builder: (context, c) {
          return TweenAnimationBuilder<double>(
            key: ValueKey(questionNumber),
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 1100),
            curve: Curves.easeOutCubic,
            builder: (context, t, _) {
              final left = landing
                  ? _lerp(0.04, 0.62, t) * c.maxWidth
                  : _lerp(0.04, 0.82, t) * c.maxWidth;
              final top = landing ? _lerp(8, 78, t) : _lerp(78, 12, t);
              return Stack(children: [
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: 26,
                  child: Container(
                    color: const Color(0xFF223046),
                    alignment: Alignment.center,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: List.generate(
                        9,
                        (_) => Container(
                            width: 18, height: 3, color: Colors.white54),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: left,
                  top: top,
                  child: Icon(
                    landing ? Icons.flight_land : Icons.flight_takeoff,
                    size: 52,
                    color: const Color(0xFFFFB300),
                  ),
                ),
                Positioned(
                  right: 12,
                  top: 10,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: tagColor.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: tagColor),
                    ),
                    child: Text(
                      landing ? 'APPROACHING' : 'DEPARTING',
                      style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1.5,
                          color: tagColor),
                    ),
                  ),
                ),
              ]);
            },
          );
        }),
      ),
    );
  }
}

class AuthScreen extends StatefulWidget {
  final Future<void> Function() onPlayAsGuest;

  const AuthScreen({super.key, required this.onPlayAsGuest});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _username = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _register = false;
  bool _busy = false;
  bool _hidePw = true;

  @override
  void dispose() {
    _username.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _busy = true);
    final api = ApiService.instance;
    try {
      final email = _email.text.trim().toLowerCase();
      if (_register) {
        await api.register(_username.text.trim(), email, _password.text);
      }
      await api.login(email, _password.text);
      // main.dart switches to HomeScreen automatically.
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _playAsGuest() async {
    setState(() => _busy = true);
    try {
      await widget.onPlayAsGuest();
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Form(
                key: _formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Icon(Icons.cell_tower,
                        size: 64, color: Color(0xFFFFB300)),
                    const SizedBox(height: 8),
                    const Text('MORSE FLIGHT',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            fontSize: 30,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 4)),
                    const SizedBox(height: 4),
                    const Text('· · ·  — — —  · · ·',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            color: Color(0xFF4FC3F7), letterSpacing: 4)),
                    const SizedBox(height: 28),
                    if (_register) ...[
                      TextFormField(
                        controller: _username,
                        decoration: const InputDecoration(
                            labelText: 'Call sign (username)',
                            prefixIcon: Icon(Icons.badge_outlined)),
                        validator: (v) {
                          final s = v?.trim() ?? '';
                          if (s.length < 3 || s.length > 25) {
                            return 'Username must be 3–25 characters';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                    ],
                    TextFormField(
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(
                          labelText: 'Email',
                          prefixIcon: Icon(Icons.email_outlined)),
                      validator: (v) {
                        final s = v?.trim() ?? '';
                        final at = s.indexOf('@');
                        final dot = s.lastIndexOf('.');
                        if (at <= 0 || dot <= at + 1 || dot == s.length - 1) {
                          return 'Enter a valid email address';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _password,
                      obscureText: _hidePw,
                      decoration: InputDecoration(
                        labelText: 'Password',
                        prefixIcon: const Icon(Icons.lock_outline),
                        suffixIcon: IconButton(
                          icon: Icon(_hidePw
                              ? Icons.visibility_off
                              : Icons.visibility),
                          onPressed: () => setState(() => _hidePw = !_hidePw),
                        ),
                      ),
                      validator: (v) => (v == null || v.length < 8)
                          ? 'At least 8 characters'
                          : null,
                      onFieldSubmitted: (_) => _submit(),
                    ),
                    const SizedBox(height: 20),
                    FilledButton(
                      onPressed: _busy ? null : _submit,
                      child: _busy
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(strokeWidth: 2))
                          : Text(_register ? 'CREATE ACCOUNT' : 'LOG IN',
                              style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 1.5)),
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: _busy
                          ? null
                          : () => setState(() => _register = !_register),
                      child: Text(_register
                          ? 'Already a controller? Log in'
                          : 'New controller? Register'),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton(
                      onPressed: _busy ? null : _playAsGuest,
                      child: const Text('PLAY AS GUEST'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final api = ApiService.instance;
  List<Level>? _levels;
  Map<String, String>? _morseCode;
  String? _error;
  bool _starting = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final levels = await api.getLevels();
      final morseCode = await api.getMorseCode();
      if (mounted) {
        setState(() {
          _levels = levels;
          _morseCode = morseCode;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  Future<void> _start(Level level) async {
    if (_starting) return;
    setState(() => _starting = true);
    try {
      final morseCode = _morseCode;
      if (morseCode == null) {
        throw StateError('The Morse alphabet has not loaded.');
      }
      final session = await api.createSession(level.id);
      if (!mounted) return;
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => GameScreen(session: session, morseCode: morseCode),
        ),
      );
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  static const _meta = {
    'easy': (Icons.flight_land, Color(0xFF4CD08A), 'Student controller'),
    'medium': (Icons.radar, Color(0xFFFFB300), 'Certified controller'),
    'hard': (Icons.local_airport, Color(0xFFFF6B6B), 'Chief of the tower'),
  };

  @override
  Widget build(BuildContext context) {
    final name = api.player.value?.username ?? 'Controller';
    return Scaffold(
      appBar: AppBar(
        title: const Text('CONTROL TOWER',
            style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 3)),
        actions: [
          IconButton(
            tooltip: 'Log out',
            icon: const Icon(Icons.logout),
            onPressed: api.logout,
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text('Welcome, $name',
                style:
                    const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            const Text(
              'Guide each plane by transmitting the correct Morse signal.\n'
              'Send letters in exact order. 5 planes per flight.',
              style: TextStyle(color: Colors.white70),
            ),
            const SizedBox(height: 16),
            const Panel(
              child: Row(children: [
                _KeyHint(k: 'V', label: 'DOT  ·'),
                SizedBox(width: 12),
                _KeyHint(k: 'N', label: 'DASH  —'),
                SizedBox(width: 12),
                _KeyHint(k: '␣', label: 'NEXT LETTER'),
              ]),
            ),
            const SizedBox(height: 20),
            const Text('SELECT DIFFICULTY',
                style: TextStyle(letterSpacing: 2, color: Color(0xFF4FC3F7))),
            const SizedBox(height: 10),
            if (_error != null)
              Panel(
                child: Column(children: [
                  Text(_error!, textAlign: TextAlign.center),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: _load,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Retry'),
                  ),
                ]),
              )
            else if (_levels == null)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator()),
              )
            else
              ..._levels!.map(_levelCard),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _morseCode == null
                  ? null
                  : () => showMorseChart(context, morseCode: _morseCode!),
              icon: const Icon(Icons.menu_book_outlined),
              label: const Text('Morse code reference'),
              style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(48)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _levelCard(Level l) {
    final meta = _meta[l.name.toLowerCase()] ??
        (Icons.flight, const Color(0xFF4FC3F7), 'Controller');
    final color = meta.$2;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: _starting ? null : () => _start(l),
        child: Panel(
          borderColor: color.withValues(alpha: 0.5),
          child: Row(children: [
            CircleAvatar(
              radius: 26,
              backgroundColor: color.withValues(alpha: 0.18),
              child: Icon(meta.$1, color: color, size: 28),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l.name.toUpperCase(),
                      style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: color,
                          letterSpacing: 1.5)),
                  Text(
                    '${meta.$3} · transmit ${l.requiredLetters} letters per plane',
                    style: const TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                ],
              ),
            ),
            _starting
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.chevron_right),
          ]),
        ),
      ),
    );
  }
}

class _KeyHint extends StatelessWidget {
  final String k;
  final String label;
  const _KeyHint({required this.k, required this.label});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Row(children: [
        Container(
          width: 28,
          height: 28,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: const Color(0xFF1B3050),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: const Color(0xFFFFB300)),
          ),
          child: Text(k,
              style: const TextStyle(
                  fontWeight: FontWeight.bold, color: Color(0xFFFFB300))),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(label,
              style: const TextStyle(fontSize: 11, color: Colors.white70)),
        ),
      ]),
    );
  }
}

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
  static const _maxSymbols = 4; // longest real Morse letter

  int _index = 0;
  int _active = 0; // which letter slot is being keyed
  late List<String> _slots;
  bool _submitting = false;

  GameSession get session => widget.session;
  Question get q => session.questions[_index];

  @override
  void initState() {
    super.initState();
    _resetSlots();
  }

  void _resetSlots() {
    _slots = List.filled(q.letters.length, '');
    _active = 0;
  }

  // ---------- keying ----------
  void _add(String symbol) {
    if (_submitting || _slots[_active].length >= _maxSymbols) return;
    HapticFeedback.selectionClick();
    setState(() => _slots[_active] += symbol);
  }

  void _nextLetter() {
    if (_submitting || _slots[_active].isEmpty) return;
    if (_active < _slots.length - 1) setState(() => _active++);
  }

  void _backspace() {
    if (_submitting) return;
    setState(() {
      if (_slots[_active].isNotEmpty) {
        _slots[_active] =
            _slots[_active].substring(0, _slots[_active].length - 1);
      } else if (_active > 0) {
        _active--;
      }
    });
  }

  void _clear() {
    if (_submitting) return;
    setState(_resetSlots);
  }

  bool get _complete => _slots.every((s) => s.isNotEmpty);

  KeyEventResult _onKey(FocusNode node, KeyEvent e) {
    if (e is! KeyDownEvent) return KeyEventResult.ignored;
    final k = e.logicalKey;
    if (k == LogicalKeyboardKey.keyV) {
      _add('.');
    } else if (k == LogicalKeyboardKey.keyN) {
      _add('-');
    } else if (k == LogicalKeyboardKey.space || k == LogicalKeyboardKey.slash) {
      _nextLetter();
    } else if (k == LogicalKeyboardKey.backspace) {
      _backspace();
    } else if (k == LogicalKeyboardKey.enter) {
      _transmit();
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  // ---------- submit ----------
  Future<void> _transmit() async {
    if (!_complete || _submitting) return;
    setState(() => _submitting = true);
    try {
      final answer = _slots.join(' / '); // matches backend format
      final r = await api.submitAnswer(session.sessionId, q.number, answer);
      if (!mounted) return;
      if (r.isCorrect) {
        await _showFeedback(r);
      }
      if (!mounted) return;

      if (r.sessionCompleted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => ResultsScreen(
              sessionId: session.sessionId,
              levelName: session.levelName,
              morseCode: widget.morseCode,
            ),
          ),
        );
      } else {
        setState(() {
          _index++;
          _resetSlots();
          _submitting = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _submitting = false);
        showError(context, e);
      }
    }
  }

  Future<void> _showFeedback(AnswerResult r) {
    final ok = r.isCorrect;
    return showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF14233B),
        title: Row(children: [
          Icon(ok ? Icons.check_circle : Icons.cancel,
              color: ok ? const Color(0xFF4CD08A) : const Color(0xFFFF6B6B)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(ok ? 'Signal received!' : 'Signal garbled',
                style: TextStyle(
                    color: ok
                        ? const Color(0xFF4CD08A)
                        : const Color(0xFFFF6B6B))),
          ),
        ]),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(ok
                ? 'Flight MF-${100 + q.number} is cleared to ${q.isLanding ? 'land' : 'take off'}.'
                : 'Flight MF-${100 + q.number} could not be cleared.'),
            if (!ok) ...[
              const SizedBox(height: 12),
              const Text('Correct signal:',
                  style: TextStyle(color: Colors.white70)),
              Text('${q.letters}  →  ${toMorse(q.letters, widget.morseCode)}',
                  style: const TextStyle(
                      color: Color(0xFF4FC3F7),
                      fontSize: 16,
                      letterSpacing: 2)),
            ],
            const SizedBox(height: 12),
            Text('Score: ${r.score} / ${session.questions.length}',
                style: const TextStyle(fontWeight: FontWeight.bold)),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(r.sessionCompleted ? 'SEE RESULTS' : 'NEXT PLANE'),
          ),
        ],
      ),
    );
  }

  Future<bool> _confirmAbandon() async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF14233B),
        title: const Text('Abandon this flight?'),
        content: const Text(
            'Your session will be marked as abandoned and progress will be lost.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('STAY')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('ABANDON',
                  style: TextStyle(color: Color(0xFFFF6B6B)))),
        ],
      ),
    );
    if (leave != true) return false;
    try {
      await api.abandon(session.sessionId);
    } catch (e) {
      if (mounted) showError(context, e);
    }
    return true;
  }

  // ---------- UI ----------
  @override
  Widget build(BuildContext context) {
    final total = session.questions.length;
    final showMorseHints = session.levelName.toLowerCase() == 'easy';
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final navigator = Navigator.of(context);
        if (await _confirmAbandon() && mounted) navigator.pop();
      },
      child: Focus(
        autofocus: true,
        onKeyEvent: _onKey,
        child: Scaffold(
          appBar: AppBar(
            title: Text(
                '${session.levelName.toUpperCase()}  ·  PLANE ${_index + 1}/$total',
                style: const TextStyle(fontSize: 15, letterSpacing: 2)),
            actions: [
              IconButton(
                tooltip: 'Morse code',
                icon: const Icon(Icons.menu_book_outlined),
                onPressed: () => showMorseChart(
                  context,
                  morseCode: widget.morseCode,
                  highlight: q.letters,
                ),
              ),
            ],
          ),
          body: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  LinearProgressIndicator(
                    value: _index / total,
                    minHeight: 6,
                    borderRadius: BorderRadius.circular(3),
                    color: const Color(0xFFFFB300),
                    backgroundColor: const Color(0xFF14233B),
                  ),
                  const SizedBox(height: 14),
                  PlaneScene(landing: q.isLanding, questionNumber: q.number),
                  const SizedBox(height: 14),
                  Text(
                    'FLIGHT MF-${100 + q.number} — REQUESTING ${q.isLanding ? 'LANDING' : 'TAKEOFF'}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        letterSpacing: 1.5, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  Panel(
                    child: Column(children: [
                      const Text('TRANSMIT THESE LETTERS IN ORDER',
                          style: TextStyle(
                              fontSize: 11,
                              letterSpacing: 2,
                              color: Color(0xFF4FC3F7))),
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: q.letters.split('').map((l) {
                          final letter = l.toUpperCase();
                          return Container(
                            margin: const EdgeInsets.symmetric(horizontal: 5),
                            width: showMorseHints ? 80 : 52,
                            height: showMorseHints ? 82 : 60,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: const Color(0xFF1B3050),
                              borderRadius: BorderRadius.circular(10),
                              border:
                                  Border.all(color: const Color(0xFFFFB300)),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(letter,
                                    style: const TextStyle(
                                        fontSize: 30,
                                        fontWeight: FontWeight.w900,
                                        color: Color(0xFFFFB300))),
                                if (showMorseHints) ...[
                                  const SizedBox(height: 2),
                                  Text(
                                    widget.morseCode[letter]!
                                        .replaceAll('.', '·')
                                        .replaceAll('-', '—')
                                        .split('')
                                        .join(' '),
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFF4FC3F7),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          );
                        }).toList(),
                      ),
                    ]),
                  ),
                  const SizedBox(height: 12),
                  _signalDisplay(),
                  const SizedBox(height: 14),
                  _keyer(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// One slot per letter, showing the dots/dashes keyed so far.
  Widget _signalDisplay() {
    return Panel(
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: 8,
        runSpacing: 8,
        children: List.generate(_slots.length, (i) {
          final isActive = i == _active;
          return GestureDetector(
            onTap: _submitting ? null : () => setState(() => _active = i),
            child: Container(
              constraints: const BoxConstraints(minWidth: 64),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              decoration: BoxDecoration(
                color: isActive
                    ? const Color(0xFFFFB300).withValues(alpha: 0.12)
                    : const Color(0xFF1B3050),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                    color: isActive ? const Color(0xFFFFB300) : Colors.white12,
                    width: isActive ? 2 : 1),
              ),
              child: Column(children: [
                Text('LETTER ${i + 1}',
                    style: const TextStyle(fontSize: 9, color: Colors.white54)),
                const SizedBox(height: 2),
                Text(
                  _slots[i].isEmpty
                      ? '–'
                      : _slots[i].replaceAll('-', '—').split('').join(' '),
                  style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF4FC3F7)),
                ),
              ]),
            ),
          );
        }),
      ),
    );
  }

  Widget _keyer() {
    return Column(children: [
      Row(children: [
        Expanded(child: _bigKey('V', '·', 'DOT', () => _add('.'))),
        const SizedBox(width: 12),
        Expanded(child: _bigKey('N', '—', 'DASH', () => _add('-'))),
      ]),
      const SizedBox(height: 10),
      Row(children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: _nextLetter,
            icon: const Icon(Icons.keyboard_tab),
            label: const Text('NEXT LETTER'),
          ),
        ),
        const SizedBox(width: 8),
        IconButton.outlined(
          tooltip: 'Backspace',
          onPressed: _backspace,
          icon: const Icon(Icons.backspace_outlined),
        ),
        const SizedBox(width: 4),
        IconButton.outlined(
          tooltip: 'Clear',
          onPressed: _clear,
          icon: const Icon(Icons.delete_outline),
        ),
      ]),
      const SizedBox(height: 12),
      FilledButton.icon(
        onPressed: (_complete && !_submitting) ? _transmit : null,
        icon: _submitting
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2))
            : const Icon(Icons.cell_tower),
        label: const Text('TRANSMIT SIGNAL',
            style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1.5)),
      ),
    ]);
  }

  Widget _bigKey(
      String hotkey, String glyph, String label, VoidCallback onTap) {
    return Material(
      color: const Color(0xFF1B3050),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          height: 96,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
                color: const Color(0xFFFFB300).withValues(alpha: 0.6),
                width: 2),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(glyph,
                  style: const TextStyle(
                      fontSize: 40,
                      fontWeight: FontWeight.w900,
                      color: Color(0xFFFFB300))),
              Text('$label  [$hotkey]',
                  style: const TextStyle(letterSpacing: 2, fontSize: 12)),
            ],
          ),
        ),
      ),
    );
  }
}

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
      if (mounted) setState(() => _results = r);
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
        title: const Text('FLIGHT REPORT',
            style: TextStyle(letterSpacing: 3, fontWeight: FontWeight.bold)),
      ),
      body: SafeArea(
        child: _error != null
            ? Center(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(_error!),
                  const SizedBox(height: 8),
                  OutlinedButton(onPressed: _load, child: const Text('Retry')),
                  TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Back to tower')),
                ]),
              )
            : r == null
                ? const Center(child: CircularProgressIndicator())
                : ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      Panel(
                        borderColor: const Color(0xFFFFB300),
                        child: Column(children: [
                          Text(_rank(r.correct, r.total),
                              style: const TextStyle(
                                  color: Color(0xFFFFB300),
                                  letterSpacing: 3,
                                  fontWeight: FontWeight.bold)),
                          const SizedBox(height: 6),
                          Text('${r.score} / ${r.total}',
                              style: const TextStyle(
                                  fontSize: 54, fontWeight: FontWeight.w900)),
                          Text('${widget.levelName} level',
                              style: const TextStyle(color: Colors.white70)),
                          const SizedBox(height: 10),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                            children: [
                              _stat(Icons.check_circle, const Color(0xFF4CD08A),
                                  '${r.correct}', 'Cleared'),
                              _stat(Icons.cancel, const Color(0xFFFF6B6B),
                                  '${r.incorrect}', 'Missed'),
                            ],
                          ),
                        ]),
                      ),
                      const SizedBox(height: 16),
                      const Text('PLANE BY PLANE',
                          style: TextStyle(
                              letterSpacing: 2, color: Color(0xFF4FC3F7))),
                      const SizedBox(height: 8),
                      ...r.questions.map(_questionTile),
                      const SizedBox(height: 16),
                      FilledButton.icon(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.replay),
                        label: const Text('BACK TO TOWER',
                            style: TextStyle(
                                fontWeight: FontWeight.bold,
                                letterSpacing: 1.5)),
                      ),
                    ],
                  ),
      ),
    );
  }

  Widget _stat(IconData icon, Color c, String value, String label) => Column(
        children: [
          Icon(icon, color: c),
          Text(value,
              style:
                  const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
          Text(label,
              style: const TextStyle(fontSize: 12, color: Colors.white70)),
        ],
      );

  Widget _questionTile(QuestionResult q) {
    final c = q.isCorrect ? const Color(0xFF4CD08A) : const Color(0xFFFF6B6B);
    final landing = q.direction == 'Landing';
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Panel(
        borderColor: c.withValues(alpha: 0.5),
        padding: const EdgeInsets.all(12),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(landing ? Icons.flight_land : Icons.flight_takeoff,
              color: const Color(0xFFFFB300)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('MF-${100 + q.number} · ${q.direction} · ${q.letters}',
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                Text('Expected  ${toMorse(q.letters, widget.morseCode)}',
                    style: const TextStyle(
                        color: Color(0xFF4FC3F7), fontSize: 13)),
                Text(
                    'You sent   ${q.playerAnswer.isEmpty ? '—' : q.playerAnswer}',
                    style: TextStyle(color: c, fontSize: 13)),
              ],
            ),
          ),
          Icon(q.isCorrect ? Icons.check_circle : Icons.cancel, color: c),
        ]),
      ),
    );
  }
}
