import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

void main() => runApp(const MorseFlightApp());

String pretty(String m) => m.replaceAll('.', '•').replaceAll('-', '—');

Future<Map<String, String>> _loadMorseCodeFromSqlAsset() async {
  const assetPath = 'database/morse_flight_latest.sql';
  final sql = await rootBundle.loadString(assetPath);
  final insert = RegExp(
    r"INSERT INTO\s+`?morse_letters`?\s*\([^;]*;",
    caseSensitive: false,
    dotAll: true,
  ).firstMatch(sql);
  if (insert == null) {
    throw const FormatException('Morse letters insert was not found.');
  }

  final codes = <String, String>{};
  final rows = RegExp(r"\(\s*'([A-Z])'\s*,\s*'([.-]+)'\s*\)")
      .allMatches(insert.group(0)!);
  for (final row in rows) {
    final letter = row.group(1)!;
    if (codes.containsKey(letter)) {
      throw FormatException('Duplicate Morse letter in SQL asset: $letter.');
    }
    codes[letter] = row.group(2)!;
  }

  const alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';
  if (codes.length != alphabet.length ||
      !alphabet.split('').every(codes.containsKey)) {
    throw const FormatException(
      'SQL asset must contain all 26 Morse letters.',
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
  late Future<Map<String, String>> _morseCodeFuture;

  @override
  void initState() {
    super.initState();
    _loadMorseCode();
  }

  void _loadMorseCode() {
    _morseCodeFuture = _loadMorseCodeFromSqlAsset();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Morse Flight',
        debugShowCheckedModeBanner: false,
        theme: ThemeData.dark(useMaterial3: true).copyWith(
          scaffoldBackgroundColor: const Color(0xFF0B1220),
          colorScheme: const ColorScheme.dark(
              primary: Color(0xFFFFB020), surface: Color(0xFF131E33)),
        ),
        home: FutureBuilder<Map<String, String>>(
          future: _morseCodeFuture,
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
                            'Could not load Morse data from the bundled SQL file.',
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            snapshot.error.toString(),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 16),
                          TextButton(
                            onPressed: () => setState(_loadMorseCode),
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
                body: Center(child: CircularProgressIndicator()),
              );
            }
            return HomeScreen(morseCode: snapshot.data!);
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

  void start() {
    final playerName =
        name.text.trim().isEmpty ? 'Controller' : name.text.trim();
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => GameScreen(
          player: playerName,
          difficulty: diff,
          morseCode: widget.morseCode,
        ),
      ),
    );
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
  const GameScreen({
    super.key,
    required this.player,
    required this.difficulty,
    required this.morseCode,
  });
  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> with TickerProviderStateMixin {
  static const rounds = 10;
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
    setState(() {
      round++;
      plane = api.nextAircraft(d);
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

  Future<void> submit() async {
    if (locked) return; // ONE attempt per aircraft
    locked = true;
    timer?.cancel();
    approach.stop();
    final answer = input.where((e) => e.isNotEmpty).join(' ');
    final ok = api.validate(plane, answer);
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
      Navigator.pushReplacement(
          context,
          MaterialPageRoute(
              builder: (_) => ResultScreen(
                    SessionResult(widget.player, d, score, correct, wrong),
                    morseCode: widget.morseCode,
                  )));
    } else {
      spawn();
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
    return Scaffold(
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
                      onPressed: () => Navigator.pushReplacement(
                        context,
                        MaterialPageRoute(
                          builder: (_) => GameScreen(
                            player: r.player,
                            difficulty: r.difficulty,
                            morseCode: morseCode,
                          ),
                        ),
                      ),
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
