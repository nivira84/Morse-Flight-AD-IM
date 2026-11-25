import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'package:shared_preferences/shared_preferences.dart';

void main() => runApp(const MorseFlightApp());

class Player {
  final int id;
  final String username;
  final String email;

  Player({
    required this.id,
    required this.username,
    required this.email,
  });

  factory Player.fromJson(Map<String, dynamic> json) {
    return Player(
      id: json['player_id'] as int,
      username: json['username'] as String,
      email: json['email'] as String,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'player_id': id,
      'username': username,
      'email': email,
    };
  }
}

class ApiException implements Exception {
  final String message;
  final int? statusCode;

  ApiException(this.message, [this.statusCode]);

  bool get isAuthError => statusCode == 401 || statusCode == 403;

  @override
  String toString() => message;
}

class ApiService {
  ApiService._();

  static final ApiService instance = ApiService._();

  final ValueNotifier<Player?> player = ValueNotifier(null);

  String? _token;

  static const _timeout = Duration(seconds: 15);

  // API headers
  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        if (_token != null) 'Authorization': 'Bearer $_token',
      };

  // API URL
  Uri _uri(String path) {
    final base = Uri.parse(apiBaseUrl);
    final relativePath =
        path.startsWith('/') ? path.substring(1) : path;

    return base.resolve(relativePath);
  }

  // HTTP request handler
  Future<dynamic> _send(
    Future<http.Response> Function() call,
  ) async {
    http.Response response;

    try {
      response = await call().timeout(_timeout);
    } on TimeoutException {
      throw ApiException(
        'The control tower is not responding (timeout).',
      );
    } catch (e) {
      if (e is ApiException) rethrow;

      throw ApiException(
        'Cannot reach the control tower. Is the server running at $apiBaseUrl?',
      );
    }

    dynamic body;

    try {
      body = response.body.isEmpty
          ? null
          : jsonDecode(response.body);
    } catch (_) {}

    if (response.statusCode >= 200 &&
        response.statusCode < 300) {
      return body;
    }

    final message =
        (body is Map && body['message'] != null)
            ? body['message'].toString()
            : 'Request failed (${response.statusCode})';

    throw ApiException(message, response.statusCode);
  }
    // Restore saved login
  Future<void> restoreSession() async {
    final prefs = await SharedPreferences.getInstance();

    final token = prefs.getString('token');
    final savedPlayer = prefs.getString('player');

    if (token != null && savedPlayer != null) {
      _token = token;

      player.value = Player.fromJson(
        jsonDecode(savedPlayer) as Map<String, dynamic>,
      );
    }
  }

  // Login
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

    final loggedInPlayer = Player.fromJson(
      data['player'] as Map<String, dynamic>,
    );

    final prefs = await SharedPreferences.getInstance();

    await prefs.setString('token', _token!);
    await prefs.setString(
      'player',
      jsonEncode(loggedInPlayer.toJson()),
    );

    player.value = loggedInPlayer;
  }

  // Register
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

  // Logout
  Future<void> logout() async {
    _token = null;

    final prefs = await SharedPreferences.getInstance();

    await prefs.remove('token');
    await prefs.remove('player');

    player.value = null;
  }

    // Create a new game session
  Future<Map<String, dynamic>> createSession(int levelId) async {
    final data = await _send(
      () => http.post(
        _uri('/api/sessions'),
        headers: _headers,
        body: jsonEncode({
          'level_id': levelId,
        }),
      ),
    ) as Map<String, dynamic>;

    return data;
  }

  // Submit an answer to the backend
  Future<Map<String, dynamic>> submitAnswer(
    int sessionId,
    int questionNumber,
    String playerAnswer,
  ) async {
    final data = await _send(
      () => http.post(
        _uri('/api/sessions/$sessionId/answer'),
        headers: _headers,
        body: jsonEncode({
          'question_number': questionNumber,
          'player_answer': playerAnswer,
        }),
      ),
    ) as Map<String, dynamic>;

    return data;
  }

    // Get completed game results from the backend
  Future<Map<String, dynamic>> getResults(int sessionId) async {
    final data = await _send(
      () => http.get(
        _uri('/api/sessions/$sessionId/results'),
        headers: _headers,
      ),
    ) as Map<String, dynamic>;

    return data;
  }

    // Mark a game session as abandoned
  Future<void> abandonSession(int sessionId) async {
    await _send(
      () => http.patch(
        _uri('/api/sessions/$sessionId/abandon'),
        headers: _headers,
      ),
    );
  }
}

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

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
        await api.register(
          _username.text.trim(),
          email,
          _password.text,
        );
      }

      await api.login(email, _password.text);

      // Successful login automatically opens HomeScreen.
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString()),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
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
                    const Icon(
                      Icons.cell_tower,
                      size: 64,
                      color: Color(0xFFFFB020),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'MORSE FLIGHT',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 4,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      '· · ·  — — —  · · ·',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Color(0xFFFFB020),
                        letterSpacing: 4,
                      ),
                    ),
                    const SizedBox(height: 28),

                    if (_register) ...[
                      TextFormField(
                        controller: _username,
                        decoration: const InputDecoration(
                          labelText: 'Call sign (username)',
                          prefixIcon: Icon(Icons.badge_outlined),
                        ),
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
                        prefixIcon: Icon(Icons.email_outlined),
                      ),
                      validator: (v) {
                        final s = v?.trim() ?? '';
                        final at = s.indexOf('@');
                        final dot = s.lastIndexOf('.');

                        if (at <= 0 ||
                            dot <= at + 1 ||
                            dot == s.length - 1) {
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
                          icon: Icon(
                            _hidePw
                                ? Icons.visibility_off
                                : Icons.visibility,
                          ),
                          onPressed: () {
                            setState(() => _hidePw = !_hidePw);
                          },
                        ),
                      ),
                      validator: (v) =>
                          (v == null || v.length < 8)
                              ? 'At least 8 characters'
                              : null,
                      onFieldSubmitted: (_) => _submit(),
                    ),
                    const SizedBox(height: 20),

                    FilledButton(
                      onPressed: _busy ? null : _submit,
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFFFFB020),
                        foregroundColor: Colors.black,
                        padding: const EdgeInsets.all(16),
                      ),
                      child: _busy
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                              ),
                            )
                          : Text(
                              _register ? 'CREATE ACCOUNT' : 'LOG IN',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                letterSpacing: 1.5,
                              ),
                            ),
                    ),
                    const SizedBox(height: 8),

                    TextButton(
                      onPressed: _busy
                          ? null
                          : () {
                              setState(() {
                                _register = !_register;
                              });
                            },
                      child: Text(
                        _register
                            ? 'Already a controller? Log in'
                            : 'New controller? Register',
                      ),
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


String pretty(String m) => m.replaceAll('.', '•').replaceAll('-', '—');

String get apiBaseUrl {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
    return 'http://localhost:3000';
  }

  return 'http://10.0.2.2:3000';
}

Future<Map<String, String>> _loadMorseCodeFromApi() async {
  final response = await http
      .get(Uri.parse('$apiBaseUrl/api/morse-letters'))
      .timeout(const Duration(seconds: 15));

  if (response.statusCode != 200) {
    throw Exception('Failed to load Morse letters from the server.');
  }

  final List<dynamic> rows = jsonDecode(response.body);

  final codes = <String, String>{};

  for (final row in rows) {
    final letter = row['letter'].toString();
    final morse = row['morse_code'].toString();

    if (codes.containsKey(letter)) {
      throw FormatException('Duplicate Morse letter: $letter');
    }

    codes[letter] = morse;
  }

  const alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';

  if (codes.length != 26 ||
      !alphabet.split('').every(codes.containsKey)) {
    throw const FormatException(
      'The server must return all 26 Morse letters.',
    );
  }

  return Map<String, String>.unmodifiable(codes);
}

enum Difficulty { easy, normal, difficult }

extension DifficultyX on Difficulty {
  String get label => ['EASY', 'NORMAL', 'DIFFICULT'][index];
  int get letters => [2, 3, 5][index];
  int get seconds => [35, 30, 20][index];
  Color get color => [
        const Color(0xFF3DDC84),
        const Color(0xFFFFB020),
        const Color(0xFFFF5252)
      ][index];
}

class Aircraft {
  final bool incoming; // plane_direction: landing / takeoff
  final String letters; // target_sequence
  Aircraft(this.incoming, this.letters);
}

class SessionResult {
  final String player;
  final Difficulty difficulty;
  final int score, correct, incorrect;
  SessionResult(
      this.player, this.difficulty, this.score, this.correct, this.incorrect);
  int get total => correct + incorrect;
  double get accuracy => total == 0 ? 0 : correct / total;
  bool get completed => accuracy >= 0.5;
}

class MorseApi {
  final Map<String, String> morseCode;
  final _r = Random();
  MorseApi(this.morseCode);

  Aircraft nextAircraft(Difficulty d) {
    const abc = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';
    final letters = List.generate(d.letters, (_) => abc[_r.nextInt(26)]).join();
    return Aircraft(_r.nextBool(), letters);
  }

  bool validate(Aircraft a, String answer) =>
      answer == a.letters.split('').map((c) => morseCode[c]!).join(' ');
}

// ---------- App ----------

class MorseFlightApp extends StatefulWidget {
  const MorseFlightApp({super.key});

  @override
  State<MorseFlightApp> createState() => _MorseFlightAppState();
}

class _MorseFlightAppState extends State<MorseFlightApp> {
  late Future<Map<String, String>> _initializeFuture;

  @override
  void initState() {
    super.initState();
    _initializeFuture = _initialize();
  }

  Future<Map<String, String>> _initialize() async {
    await ApiService.instance.restoreSession();
    return await _loadMorseCodeFromApi();
  }

  void _retry() {
    setState(() {
      _initializeFuture = _initialize();
    });
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Morse Flight',
        debugShowCheckedModeBanner: false,
        theme: ThemeData.dark(useMaterial3: true).copyWith(
          scaffoldBackgroundColor: const Color(0xFF0B1220),
          colorScheme: const ColorScheme.dark(
            primary: Color(0xFFFFB020),
            surface: Color(0xFF131E33),
          ),
        ),
        home: FutureBuilder<Map<String, String>>(
          future: _initializeFuture,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Scaffold(
                body: SafeArea(
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text(
                            'Could not load Morse data from the server.',
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            snapshot.error.toString(),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 16),
                          TextButton(
                            onPressed: _retry,
                            child: const Text('RETRY'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }

            if (!snapshot.hasData) {
              return const Scaffold(
                body: Center(
                  child: CircularProgressIndicator(),
                ),
              );
            }

            return ValueListenableBuilder<Player?>(
              valueListenable: ApiService.instance.player,
              builder: (context, player, child) {
                if (player == null) {
                  return AuthScreen();
                }

                return HomeScreen(
                  morseCode: snapshot.data!,
                );
              },
            );
          },
        ),
      );
}

// ---------- Shared widgets ----------
class Panel extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final Color? border;
  const Panel(
      {super.key,
      required this.child,
      this.padding = const EdgeInsets.all(16),
      this.border});
  @override
  Widget build(BuildContext context) => Container(
        padding: padding,
        decoration: BoxDecoration(
          color: const Color(0xFF131E33),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: border ?? Colors.white12),
        ),
        child: child,
      );
}

void showMorseChart(
  BuildContext context,
  Map<String, String> morseCode,
) {
  showModalBottomSheet(
    context: context,
    backgroundColor: const Color(0xFF131E33),
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (_) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('MORSE CODE CHART',
              style: TextStyle(
                  fontWeight: FontWeight.bold,
                  letterSpacing: 2,
                  color: Color(0xFFFFB020))),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: morseCode.entries
                .map((e) => Container(
                      width: 92,
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      decoration: BoxDecoration(
                          color: const Color(0xFF0B1220),
                          borderRadius: BorderRadius.circular(10)),
                      child: Column(children: [
                        Text(e.key,
                            style: const TextStyle(
                                fontSize: 18, fontWeight: FontWeight.bold)),
                        Text(pretty(e.value),
                            style: const TextStyle(
                                color: Color(0xFF4FC3F7), fontSize: 15)),
                      ]),
                    ))
                .toList(),
          ),
        ]),
      ),
    ),
  );
}

void showTutorial(BuildContext context) {
  showModalBottomSheet(
    context: context,
    backgroundColor: const Color(0xFF131E33),
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (_) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Center(
                child: Text('QUICK TUTORIAL',
                    style: TextStyle(
                        fontWeight: FontWeight.bold,
                        letterSpacing: 2,
                        color: Color(0xFFFFB020))),
              ),
              const SizedBox(height: 16),
              _tutorialStep(
                  Icons.visibility_outlined,
                  'Read the assigned letters',
                  'Transmit the Morse code for each letter in order.'),
              _tutorialStep(Icons.touch_app_outlined, 'Key the signal',
                  'Press V for a dot (•) and N for a dash (—).'),
              _tutorialStep(Icons.keyboard_tab, 'Move between letters',
                  'Press Space after finishing a letter. Backspace removes a signal.'),
              _tutorialStep(Icons.cell_tower, 'Transmit in time',
                  'Press Enter or TRANSMIT before the timer ends. You get one attempt per aircraft.'),
            ]),
      ),
    ),
  );
}

Widget _tutorialStep(IconData icon, String title, String detail) => Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, color: const Color(0xFF4FC3F7), size: 20),
        const SizedBox(width: 10),
        Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 2),
            Text(detail,
                style: const TextStyle(color: Color(0xFF7D8BA6), height: 1.3)),
          ]),
        ),
      ]),
    );

// ---------- Home ----------
class HomeScreen extends StatefulWidget {
  final Map<String, String> morseCode;
  const HomeScreen({super.key, required this.morseCode});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final name = TextEditingController();
  Difficulty diff = Difficulty.easy;

  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  Future<void> start() async {
  final playerName =
      name.text.trim().isEmpty ? 'Controller' : name.text.trim();

  try {
    final levelId = switch (diff) {
      Difficulty.easy => 1,
      Difficulty.normal => 2,
      Difficulty.difficult => 3,
    };

    final session = await ApiService.instance.createSession(levelId);

    if (!mounted) return;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => GameScreen(
          player: playerName,
          difficulty: diff,
          morseCode: widget.morseCode,
          sessionId: session['session_id'] as int,
          questions: session['questions'] as List<dynamic>,
        ),
      ),
    );
  } catch (e) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(e.toString()),
        backgroundColor: Colors.red,
      ),
    );
  }
}

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Panel(
                      padding: const EdgeInsets.all(20),
                      border: Colors.white12,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Icon(Icons.flight_takeoff,
                              size: 64, color: Color(0xFFFFB020)),
                          const SizedBox(height: 8),
                          const Text(
                            'MORSE FLIGHT',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 34,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 4,
                            ),
                          ),
                          const Text(
                            'AIR TRAFFIC CONTROL · MORSE TRAINER',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Color(0xFF7D8BA6),
                              letterSpacing: 2,
                              fontSize: 11,
                            ),
                          ),
                          const SizedBox(height: 28),
                          TextField(
                            controller: name,
                            maxLength: 25,
                            decoration: InputDecoration(
                              labelText: 'Username',
                              hintText: "What's your name?",
                              hintStyle: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.45)),
                              prefixIcon: const Icon(Icons.person_outline),
                              filled: true,
                              fillColor: const Color(0xFF0B1220),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: BorderSide.none,
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'SELECT DIFFICULTY',
                            style: TextStyle(
                                color: Color(0xFF7D8BA6),
                                letterSpacing: 2,
                                fontSize: 12),
                          ),
                          const SizedBox(height: 8),
                          for (final d in Difficulty.values)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(16),
                                onTap: () => setState(() => diff = d),
                                child: Panel(
                                  border: diff == d ? d.color : Colors.white12,
                                  child: Row(children: [
                                    Icon(
                                      diff == d
                                          ? Icons.radio_button_checked
                                          : Icons.radio_button_off,
                                      color: d.color,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            d.label,
                                            style: TextStyle(
                                                fontWeight: FontWeight.bold,
                                                color: d.color),
                                          ),
                                          Text(
                                            '${d.letters} letters · ${d.seconds}s per aircraft',
                                            style: const TextStyle(
                                                color: Color(0xFF7D8BA6),
                                                fontSize: 13),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ]),
                                ),
                              ),
                            ),
                          const SizedBox(height: 12),
                          FilledButton.icon(
                            onPressed: start,
                            icon: const Icon(Icons.play_arrow_rounded),
                            label: const Text(
                              'START SHIFT',
                              style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 2),
                            ),
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFFFFB020),
                              foregroundColor: Colors.black,
                              padding: const EdgeInsets.all(18),
                            ),
                          ),
                          const SizedBox(height: 8),
                          OutlinedButton.icon(
                            onPressed: () =>
                                showMorseChart(context, widget.morseCode),
                            icon: const Icon(Icons.menu_book_outlined),
                            label: const Text('MORSE CHART'),
                            style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.all(14)),
                          ),
                          const SizedBox(height: 8),
                          OutlinedButton.icon(
                            onPressed: () => showTutorial(context),
                            icon: const Icon(Icons.school_outlined),
                            label: const Text('TUTORIAL'),
                            style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.all(14)),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Controls:  V = dot (•)   N = dash (—)   Space = next letter   Enter = transmit\n'
                      'One attempt per aircraft. No retries.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          color: Color(0xFF7D8BA6), fontSize: 12, height: 1.5),
                    ),
                  ]),
            ),
          ),
        ),
      ),
    );
  }
}

// ---------- Game ----------
class GameScreen extends StatefulWidget {
  final String player;
  final Difficulty difficulty;
  final Map<String, String> morseCode;
  final int sessionId;
  final List<dynamic> questions;
  const GameScreen({
    super.key,
    required this.player,
    required this.difficulty,
    required this.morseCode,
    required this.sessionId,
    required this.questions,
  });
  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> with TickerProviderStateMixin {
  static const rounds = 5;
  late final MorseApi api;
  final focus = FocusNode();
  late final AnimationController approach;
  late final AnimationController resolve;
  Timer? timer;

  late Aircraft plane;
  List<String> input = [''];
  int round = 0, score = 0, correct = 0, wrong = 0;
  double remaining = 0;
  bool locked = false;
  bool? lastOk;
  bool _allowPop = false;

  Difficulty get d => widget.difficulty;

  @override
  void initState() {
    super.initState();
    api = MorseApi(widget.morseCode);
    approach = AnimationController(
        vsync: this, duration: Duration(seconds: d.seconds));
    resolve = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 1500));
    spawn();
  }

  @override
  void dispose() {
    timer?.cancel();
    approach.dispose();
    resolve.dispose();
    focus.dispose();
    super.dispose();
  }

  void spawn() {
  timer?.cancel();

  final question = widget.questions[round] as Map<String, dynamic>;

  setState(() {
    round++;

    plane = Aircraft(
      question['plane_direction'] == 'Landing',
      question['letters'].toString(),
    );

    input = [''];
    locked = false;
    lastOk = null;
    remaining = d.seconds.toDouble();
  });

  resolve.reset();
  approach.forward(from: 0);

  timer = Timer.periodic(const Duration(milliseconds: 100), (_) {
    if (locked) return;

    setState(() => remaining = max(0, remaining - 0.1));

    if (remaining <= 0) submit();
  });
}

  void signal(String s) {
    if (locked || input.last.length >= 5) return;
    setState(() => input[input.length - 1] += s);
    HapticFeedback.selectionClick();
  }

  void nextLetter() {
    if (locked || input.last.isEmpty || input.length >= plane.letters.length) {
      return;
    }
    setState(() => input.add(''));
  }

  void back() {
    if (locked) return;
    setState(() {
      if (input.last.isNotEmpty) {
        input[input.length - 1] =
            input.last.substring(0, input.last.length - 1);
      } else if (input.length > 1) {
        input.removeLast();
      }
    });
  }

  Future<void> _confirmAbandon() async {
  if (_allowPop) return;

  final shouldAbandon = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: const Color(0xFF131E33),
      title: const Text('ABANDON SHIFT?'),
      content: const Text(
        'Leaving now will mark this game session as abandoned. Are you sure?',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: const Text('CONTINUE PLAYING'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialogContext, true),
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFFFF5252),
          ),
          child: const Text('ABANDON'),
        ),
      ],
    ),
  );

  if (shouldAbandon != true || !mounted) return;

  try {
    await ApiService.instance.abandonSession(widget.sessionId);

    if (!mounted) return;

    timer?.cancel();
    setState(() => _allowPop = true);
    Navigator.pop(context);
  } catch (e) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Could not abandon session: $e'),
        backgroundColor: Colors.red,
      ),
    );
  }
}

  Future<void> submit() async {
  if (locked) return; // ONE attempt per aircraft

  locked = true;
  timer?.cancel();
  approach.stop();

  // Separate Morse letters using /
  // Send a placeholder if the timer expires with no input.
  final answer = input.every((e) => e.isEmpty)
      ? '.'
      : input.where((e) => e.isNotEmpty).join(' / ');

  try {
    // Ask the backend to check the answer
    final response = await ApiService.instance.submitAnswer(
      widget.sessionId,
      round,
      answer,
    );

    if (!mounted) return;

    final ok = response['is_correct'] == true;

    setState(() {
      lastOk = ok;

      if (ok) {
        correct++;
        score += 100 + (remaining * 2).round();
      } else {
        wrong++;
      }
    });

    await resolve.forward(from: 0);
    await Future.delayed(const Duration(milliseconds: 500));

    if (!mounted) return;

    if (round >= rounds) {
  // Retrieve the completed results from the backend
  final results = await ApiService.instance.getResults(
    widget.sessionId,
  );

  if (!mounted) return;

  Navigator.pushReplacement(
    context,
    MaterialPageRoute(
      builder: (_) => ResultScreen(
        SessionResult(
          widget.player,
          d,
          results['score'] as int,
          results['correct_answers'] as int,
          results['incorrect_answers'] as int,
        ),
        morseCode: widget.morseCode,
      ),
    ),
  );
} else {
  spawn();
}
  } catch (e) {
    if (!mounted) return;

    setState(() {
      locked = false;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Could not submit answer: $e'),
        backgroundColor: Colors.red,
      ),
    );
  }
}

  KeyEventResult onKey(FocusNode n, KeyEvent e) {
    if (e is! KeyDownEvent) return KeyEventResult.ignored;
    final k = e.logicalKey;
    if (k == LogicalKeyboardKey.keyV) {
      signal('.');
    } else if (k == LogicalKeyboardKey.keyN) {
      signal('-');
    } else if (k == LogicalKeyboardKey.space) {
      nextLetter();
    } else if (k == LogicalKeyboardKey.backspace) {
      back();
    } else if (k == LogicalKeyboardKey.enter) {
      submit();
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  // Plane position in the sky scene
  Alignment get planePos {
    final t = Curves.easeIn.transform(resolve.value);
    if (plane.incoming) {
      final hold = Alignment.lerp(const Alignment(-1, -0.8),
          const Alignment(-0.1, -0.1), approach.value)!;
      if (lastOk == true) {
        return Alignment.lerp(hold, const Alignment(0.7, 0.72), t)!;
      }
      if (lastOk == false) {
        return Alignment.lerp(
            hold, const Alignment(1.4, -0.9), t)!; // go-around
      }
      return hold;
    }
    const hold = Alignment(-0.6, 0.72);
    if (lastOk == true) {
      return Alignment.lerp(hold, const Alignment(1.4, -1.1), t)!;
    }
    return hold;
  }

  double get planeAngle {
    if (plane.incoming) return lastOk == false ? pi * 0.3 : pi * 0.7;
    return lastOk == true ? pi * 0.3 : pi / 2;
  }

  double get planeOpacity {
    if (lastOk == null) return 1;
    final t = resolve.value;
    if (lastOk == true && plane.incoming) {
      return t < 0.7 ? 1 : (1 - (t - 0.7) / 0.3);
    }
    if (lastOk == false && !plane.incoming) return 1 - t;
    return t < 0.8 ? 1 : 1 - (t - 0.8) / 0.2;
  }

  @override
  Widget build(BuildContext context) {
    final low = remaining <= 5;

    return PopScope(
      canPop: _allowPop,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) {
          _confirmAbandon();
        }
      },
      child: Scaffold(

      appBar: AppBar(
        backgroundColor: const Color(0xFF0B1220),
        title: Text('AIRCRAFT $round / $rounds',
            style: const TextStyle(fontSize: 14, letterSpacing: 2)),
        actions: [
          IconButton(
            icon: const Icon(Icons.menu_book_outlined),
            tooltip: 'Morse chart',
            onPressed: () => showMorseChart(context, widget.morseCode),
          
          ),
        ],
      ),

      body: Focus(
        autofocus: true,
        focusNode: focus,
        onKeyEvent: onKey,
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // HUD
                      Row(children: [
                        _stat('SCORE', '$score', const Color(0xFFFFB020)),
                        _stat('CORRECT', '$correct', const Color(0xFF3DDC84)),
                        _stat('WRONG', '$wrong', const Color(0xFFFF5252)),
                        _stat(
                            'TIME',
                            '${remaining.ceil()}s',
                            low
                                ? const Color(0xFFFF5252)
                                : const Color(0xFF4FC3F7)),
                      ]),
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(
                            value: remaining / d.seconds,
                            minHeight: 8,
                            color: low
                                ? const Color(0xFFFF5252)
                                : const Color(0xFF4FC3F7),
                            backgroundColor: Colors.white10),
                      ),
                      const SizedBox(height: 12),
                      // Four indicator lights
                      Row(children: [
                        _light('INCOMING', plane.incoming,
                            const Color(0xFF4FC3F7)),
                        _light('OUTGOING', !plane.incoming,
                            const Color(0xFFFFB020)),
                        _light('LANDING\nAVAILABLE', plane.incoming,
                            const Color(0xFF3DDC84)),
                        _light('TAKEOFF\nAVAILABLE', !plane.incoming,
                            const Color(0xFF3DDC84)),
                      ]),
                      const SizedBox(height: 12),
                      _sky(),
                      const SizedBox(height: 12),
                      // Assigned letters
                      Panel(
                        child: Column(children: [
                          Text(
                              plane.incoming
                                  ? 'REQUESTING LANDING'
                                  : 'REQUESTING TAKEOFF',
                              style: TextStyle(
                                  color: plane.incoming
                                      ? const Color(0xFF4FC3F7)
                                      : const Color(0xFFFFB020),
                                  letterSpacing: 1.5,
                                  fontSize: 12)),
                          const SizedBox(height: 10),
                          Wrap(
                            alignment: WrapAlignment.center,
                            spacing: 10,
                            runSpacing: 10,
                            children: [
                              for (int i = 0; i < plane.letters.length; i++)
                                _slot(i)
                            ],
                          ),
                        ]),
                      ),
                      const SizedBox(height: 12),
                      // Controls
                      Row(children: [
                        Expanded(child: _key('V', 'DOT  •', () => signal('.'))),
                        const SizedBox(width: 10),
                        Expanded(
                            child: _key('N', 'DASH  —', () => signal('-'))),
                      ]),
                      const SizedBox(height: 10),
                      Row(children: [
                        Expanded(
                            child: OutlinedButton.icon(
                                onPressed: locked ? null : back,
                                icon: const Icon(Icons.backspace_outlined),
                                label: const Text('BACK'))),
                        const SizedBox(width: 8),
                        Expanded(
                            child: OutlinedButton.icon(
                                onPressed: locked ? null : nextLetter,
                                icon: const Icon(Icons.keyboard_tab),
                                label: const Text('NEXT LETTER'))),
                      ]),
                      const SizedBox(height: 10),
                      FilledButton.icon(
                        onPressed: locked ? null : submit,
                        icon: const Icon(Icons.cell_tower),
                        label: const Text('TRANSMIT',
                            style: TextStyle(
                                fontWeight: FontWeight.bold, letterSpacing: 2)),
                        style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF3DDC84),
                            foregroundColor: Colors.black,
                            padding: const EdgeInsets.all(16)),
                      ),
                      if (d == Difficulty.easy) ...[
                        const SizedBox(height: 12),
                        Panel(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const Text(
                                'MORSE CODE',
                                style: TextStyle(
                                  color: Color(0xFFFFB020),
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 2,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Wrap(
                                alignment: WrapAlignment.center,
                                spacing: 10,
                                runSpacing: 10,
                                children: [
                                  for (final letter in plane.letters.split(''))
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 8,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF0B1220),
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            letter,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Text(
                                            pretty(widget.morseCode[letter]!),
                                            style: const TextStyle(
                                              color: Color(0xFF4FC3F7),
                                              letterSpacing: 2,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ]),
              ),
            ),
          ),
        ),
      ),
      ),
    );
  }

  Widget _stat(String l, String v, Color c) => Expanded(
        child: Column(children: [
          Text(v,
              style: TextStyle(
                  fontSize: 20, fontWeight: FontWeight.bold, color: c)),
          Text(l,
              style: const TextStyle(
                  fontSize: 10, color: Color(0xFF7D8BA6), letterSpacing: 1)),
        ]),
      );

  Widget _light(String label, bool on, Color c) => Expanded(
        child: Column(children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: on ? c : Colors.white10,
              boxShadow: on
                  ? [
                      BoxShadow(
                          color: c.withValues(alpha: 0.7),
                          blurRadius: 14,
                          spreadRadius: 2)
                    ]
                  : [],
            ),
          ),
          const SizedBox(height: 4),
          Text(label,
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 9,
                  letterSpacing: 0.5,
                  color: on ? Colors.white : const Color(0xFF7D8BA6))),
        ]),
      );

  Widget _sky() => ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Container(
          height: 190,
          decoration: const BoxDecoration(
            gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFF0F2A4A), Color(0xFF1B3B5F)]),
          ),
          child: AnimatedBuilder(
            animation: Listenable.merge([approach, resolve]),
            builder: (_, __) => Stack(children: [
              // runway
              Align(
                alignment: const Alignment(0, 0.95),
                child: Container(
                  height: 22,
                  color: const Color(0xFF2A3342),
                  alignment: Alignment.center,
                  child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: List.generate(
                          10,
                          (_) => Container(
                              width: 16, height: 3, color: Colors.white54))),
                ),
              ),
              Align(
                alignment: planePos,
                child: Opacity(
                  opacity: planeOpacity.clamp(0.0, 1.0),
                  child: Transform.rotate(
                    angle: planeAngle,
                    child: Icon(Icons.flight,
                        size: 40,
                        color: lastOk == false
                            ? const Color(0xFFFF5252)
                            : Colors.white),
                  ),
                ),
              ),
              if (lastOk != null)
                Center(
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    decoration: BoxDecoration(
                        color: (lastOk!
                                ? const Color(0xFF3DDC84)
                                : const Color(0xFFFF5252))
                            .withValues(alpha: 0.9),
                        borderRadius: BorderRadius.circular(20)),
                    child: Text(
                      lastOk!
                          ? (plane.incoming
                              ? 'CLEARED · LANDED'
                              : 'CLEARED · DEPARTED')
                          : 'TRANSMISSION FAILED',
                      style: const TextStyle(
                          color: Colors.black,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1.5,
                          fontSize: 12),
                    ),
                  ),
                ),
            ]),
          ),
        ),
      );

  Widget _slot(int i) {
    final active = i == input.length - 1 && !locked;
    final typed = i < input.length ? input[i] : '';
    return Container(
      width: 60,
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF0B1220),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
            color: active ? const Color(0xFFFFB020) : Colors.white12,
            width: active ? 2 : 1),
      ),
      child: Column(children: [
        Text(plane.letters[i],
            style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900)),
        const SizedBox(height: 4),
        Text(typed.isEmpty ? '·' : pretty(typed),
            style: TextStyle(
                fontSize: 16,
                color: typed.isEmpty
                    ? const Color(0xFF7D8BA6)
                    : const Color(0xFF4FC3F7),
                letterSpacing: 2)),
      ]),
    );
  }

  Widget _key(String hotkey, String label, VoidCallback onTap) => SizedBox(
        height: 84,
        child: FilledButton(
          onPressed: locked ? null : onTap,
          style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF131E33),
              foregroundColor: Colors.white,
              side: const BorderSide(color: Color(0xFFFFB020), width: 1.5),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16))),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text(label,
                style:
                    const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            Text('[$hotkey]',
                style: const TextStyle(color: Color(0xFF7D8BA6), fontSize: 12)),
          ]),
        ),
      );
}

// ---------- Result ----------
class ResultScreen extends StatelessWidget {
  final SessionResult r;
  final Map<String, String> morseCode;
  const ResultScreen(this.r, {super.key, required this.morseCode});

  @override
  Widget build(BuildContext context) {
    final good = r.completed;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Icon(good ? Icons.military_tech : Icons.flight_land,
                        size: 72,
                        color: good
                            ? const Color(0xFFFFB020)
                            : const Color(0xFFFF5252)),
                    const SizedBox(height: 8),
                    Text(good ? 'SHIFT COMPLETE' : 'SHIFT FAILED',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 3,
                            color: good
                                ? const Color(0xFFFFB020)
                                : const Color(0xFFFF5252))),
                    Text('${r.player} · ${r.difficulty.label}',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                            color: Color(0xFF7D8BA6), letterSpacing: 1.5)),
                    const SizedBox(height: 24),
                    Panel(
                      border: const Color(0xFFFFB020),
                      child: Column(children: [
                        const Text('FINAL SCORE',
                            style: TextStyle(
                                color: Color(0xFF7D8BA6),
                                letterSpacing: 2,
                                fontSize: 12)),
                        Text('${r.score}',
                            style: const TextStyle(
                                fontSize: 56,
                                fontWeight: FontWeight.w900,
                                color: Color(0xFFFFB020))),
                      ]),
                    ),
                    const SizedBox(height: 12),
                    Row(children: [
                      Expanded(
                          child: _tile('CORRECT', '${r.correct}',
                              const Color(0xFF3DDC84))),
                      const SizedBox(width: 10),
                      Expanded(
                          child: _tile('INCORRECT', '${r.incorrect}',
                              const Color(0xFFFF5252))),
                      const SizedBox(width: 10),
                      Expanded(
                          child: _tile(
                              'ACCURACY',
                              '${(r.accuracy * 100).round()}%',
                              const Color(0xFF4FC3F7))),
                    ]),
                    const SizedBox(height: 28),
                    FilledButton.icon(
                      onPressed: () async {
                        try {
                          final levelId = switch (r.difficulty) {
                            Difficulty.easy => 1,
                            Difficulty.normal => 2,
                            Difficulty.difficult => 3,
                          };

                        final session = await ApiService.instance.createSession(levelId);

                        if (!context.mounted) return;

                        Navigator.pushReplacement(
                          context,
                        MaterialPageRoute(
                          builder: (_) => GameScreen(
                            player: r.player,
                            difficulty: r.difficulty,
                            morseCode: morseCode,
                            sessionId: session['session_id'] as int,
                            questions: session['questions'] as List<dynamic>,
                          ),
                        ),
                      );
                    } catch (e) {
                      if (!context.mounted) return;

                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(e.toString()),
                          backgroundColor: Colors.red,
                        ),
                      );
                    }
                  },
                      icon: const Icon(Icons.replay),
                      label: const Text('PLAY AGAIN',
                          style: TextStyle(
                              fontWeight: FontWeight.bold, letterSpacing: 2)),
                      style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFFFFB020),
                          foregroundColor: Colors.black,
                          padding: const EdgeInsets.all(16)),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: () =>
                          Navigator.popUntil(context, (route) => route.isFirst),
                      icon: const Icon(Icons.home_outlined),
                      label: const Text('HOME'),
                      style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.all(14)),
                    ),
                  ]),
            ),
          ),
        ),
      ),
    );
  }

  Widget _tile(String l, String v, Color c) => Panel(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Column(children: [
          Text(v,
              style: TextStyle(
                  fontSize: 26, fontWeight: FontWeight.bold, color: c)),
          const SizedBox(height: 2),
          Text(l,
              style: const TextStyle(
                  fontSize: 10, color: Color(0xFF7D8BA6), letterSpacing: 1)),
        ]),
      );
}
