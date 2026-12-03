import 'package:flutter/material.dart';
import '../app.dart';
import '../game_history.dart';
import 'dart:math' as math;
import 'game.dart';
import 'package:flutter_svg/flutter_svg.dart';




class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final api = ApiService.instance;

// Converts database difficulty names into player-friendly labels.

  List<Level>? _levels;
  Map<String, String>? _morseCode;
  String? _error;
  bool _starting = false;

  // NEW (UI only): false = tower welcome view (START / EXIT),
  // true = your existing difficulty list.
  bool _showLevels = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  // ════════════════════════════════════════════════════════════════════
  //  BACKEND LOGIC — UNCHANGED from your file
  // ════════════════════════════════════════════════════════════════════

  Future<void> _load() async {
    setState(() => _error = null);

    try {
      final levels = await api.getLevels();
      final morseCode = await api.getMorseCode();

      if (!mounted) return;

      setState(() {
        _levels = levels;
        _morseCode = morseCode;
      });
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString());
      }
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
          builder: (_) => GameScreen(
            session: session,
            morseCode: morseCode,
          ),
        ),
      );
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) {
        setState(() => _starting = false);
      }
    }
  }

  static const _meta = {
    'easy': (Icons.flight_land, Color(0xFF4CD08A), 'Student controller'),
    'medium': (Icons.radar, Color(0xFFFFB300), 'Certified controller'),
    'normal': (Icons.radar, Color(0xFFFFB300), 'Certified controller'),
    'hard': (Icons.local_airport, Color(0xFFFF6B6B), 'Chief of the tower'),
    'difficult': (Icons.local_airport, Color(0xFFFF6B6B), 'Chief of the tower'),
  };


  void _openHistory() {
  showDialog<void>(
    context: context,
    barrierColor: const Color(0xC7081220),
    builder: (_) => _HistoryDialog(future: api.getMyHistory()),
  );
}

  // ════════════════════════════════════════════════════════════════════
  //  UI
  // ════════════════════════════════════════════════════════════════════

  @override
  Widget build(BuildContext context) {
    final name = api.player.value?.username ?? 'Controller';

    return PopScope(
      // Phone "back" button: from the difficulty list go back to the
      // welcome view instead of leaving the screen.
      canPop: !_showLevels,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _showLevels = false);
      },
      child: Scaffold(
        backgroundColor: const Color(0xFF1B3140),
        body: Stack(
          children: [
            // Control tower interior backdrop
            Positioned.fill(
              child: Image.asset(
                'assets/towerinterior.png',
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) =>
                    const ColoredBox(color: Color(0xFF1B3140)),
              ),
            ),

            // Dark veil on the difficulty list so the white text stays readable
            if (_showLevels)
              const Positioned.fill(
                child: ColoredBox(color: Color(0x660B1220)),
              ),

            SafeArea(
              child: Column(
                children: [
                  _topBar(name),
                  Expanded(
                    child: _showLevels ? _levelsView() : _welcomeView(),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

 // ── Top bar: Tower Officer badge | Wings ────────────────────────────

Widget _topBar(String name) {
  return Padding(
    padding: const EdgeInsets.fromLTRB(20, 10, 20, 8),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        if (_showLevels)
          InkWell(
            onTap: () => setState(() => _showLevels = false),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 8,
                vertical: 6,
              ),
              child: SvgPicture.asset(
                'assets/left_plane.svg',
                width: 36,
                height: 36,
              ),
            ),
          )
        else
          const SizedBox(width: 32),

        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.75),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            'Tower Officer: $name',
            style: const TextStyle(
              color: Color(0xFF163042),
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),

        Tooltip(
          message: 'Game history',
          child: InkWell(
            onTap: _openHistory,
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: _PilotWings(),
            ),
          ),
        ),
      ],
    ),
  );
}


  // ── Welcome view: title + START / EXIT ──────────────────────────────
  Widget _welcomeView() {
    final height = MediaQuery.sizeOf(context).height;

    return Padding(
      padding: EdgeInsets.fromLTRB(24, 0, 24, height * 0.3),
      child: Center(
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                '-- --- .-. ... . / ..-. .-.. .. --. .... -',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Color(0xFF102533),
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'MORSE FLIGHT',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Color(0xFF0A161F),
                  fontSize: 42,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Transmit in Morse. Guide the skies.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Color(0xFF102533),
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 34),
              _goldButton('START', () => setState(() => _showLevels = true)),
              const SizedBox(height: 18),
              _goldButton('EXIT', api.logout),
            ],
          ),
        ),
      ),
    );
  }

  Widget _goldButton(String label, VoidCallback onPressed) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 340),
      child: SizedBox(
        width: double.infinity,
        child: Material(
          color: const Color(0xFFF2C96B),
          elevation: 4,
          shadowColor: Colors.black.withValues(alpha: 0.4),
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: onPressed,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 18),
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Color(0xFF0B161E),
                  fontSize: 26,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ── Difficulty list: your original body, content unchanged ──────────
  Widget _levelsView() {
    final name = api.player.value?.username ?? 'Controller';

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Welcome, $name',
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Guide each plane by transmitting the correct Morse signal.\n'
          'Send letters in exact order. 5 planes per flight.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.white70),
        ),
        const SizedBox(height: 16),

        const Panel(
          child: Row(
            children: [
              KeyHint(k: 'V', label: 'DOT  ·'),
              SizedBox(width: 12),
              KeyHint(k: 'N', label: 'DASH  —'),
              SizedBox(width: 12),
            ],
          ),
        ),

        const SizedBox(height: 20),

        const Text(
          'SELECT DIFFICULTY',
          style: TextStyle(
            letterSpacing: 2,
            color: Color(0xFF4FC3F7),
          ),
        ),
        const SizedBox(height: 10),

        if (_error != null)
          Panel(
            child: Column(
              children: [
                Text(
                  _error!,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: _load,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Retry'),
                ),
              ],
            ),
          )
        else if (_levels == null)
          const Padding(
            padding: EdgeInsets.all(32),
            child: Center(
              child: CircularProgressIndicator(),
            ),
          )
        else
          ..._levels!.map(_levelCard),

        const SizedBox(height: 12),

        OutlinedButton.icon(
          onPressed: _morseCode == null
              ? null
              : () => showMorseChart(
                    context,
                    morseCode: _morseCode!,
                  ),
          icon: const Icon(Icons.menu_book_outlined),
          label: const Text('Morse code reference'),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(48),
          ),
        ),
      ],
    );
  }

  Widget _levelCard(Level level) {
    final meta = _meta[level.name.toLowerCase()] ??
        (
          Icons.flight,
          const Color(0xFF4FC3F7),
          'Controller',
        );

    final color = meta.$2;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: _starting ? null : () => _start(level),
        child: Panel(
          borderColor: color.withValues(alpha: 0.5),
          child: Row(
            children: [
              CircleAvatar(
                radius: 26,
                backgroundColor: color.withValues(alpha: 0.18),
                child: Icon(
                  meta.$1,
                  color: color,
                  size: 28,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                      Text(
                          levelDisplayName(level.name).toUpperCase(),
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: color,
                        letterSpacing: 1.5,
                      ),
                    ),
                    Text(
                      '${meta.$3} · transmit '
                      '${level.requiredLetters} letters per plane',
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
              _starting
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                      ),
                    )
                  : const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════
//  NEW (UI only): gold pilot-wings badge
// ══════════════════════════════════════════════════════════════════════
class _PilotWings extends StatelessWidget {
  const _PilotWings();

  static const _navyDark = Color(0xFF102533);
  static const _gold = Color(0xFFF2C96B);
  static const _goldDark = Color(0xFFD9AE4E);

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 64,
      height: 32,
      child: Stack(
        children: [
          Positioned(
            left: 0,
            top: 11,
            child: Transform.rotate(
              angle: -8 * math.pi / 180,
              child: Container(
                width: 20,
                height: 10,
                decoration: const BoxDecoration(
                  color: _goldDark,
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(12),
                    bottomLeft: Radius.circular(3),
                    topRight: Radius.circular(2),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            right: 0,
            top: 11,
            child: Transform.rotate(
              angle: 8 * math.pi / 180,
              child: Container(
                width: 20,
                height: 10,
                decoration: const BoxDecoration(
                  color: _goldDark,
                  borderRadius: BorderRadius.only(
                    topRight: Radius.circular(12),
                    bottomRight: Radius.circular(3),
                    topLeft: Radius.circular(2),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: 16,
            child: Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: _gold,
                shape: BoxShape.circle,
                border: Border.all(color: _navyDark, width: 2),
              ),
              child: Transform.rotate(
                angle: math.pi / 2,
                child: const Icon(Icons.flight, size: 16, color: _navyDark),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════
//  KeyHint — UNCHANGED from your file
// ══════════════════════════════════════════════════════════════════════
class KeyHint extends StatelessWidget {
  final String k;
  final String label;

  const KeyHint({
    super.key,
    required this.k,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: const Color(0xFF1B3050),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: const Color(0xFFFFB300)),
            ),
            child: Text(
              k,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                color: Color(0xFFFFB300),
              ),
            ),
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 11,
                color: Colors.white70,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════
//  "Flight & Game History" dialog
// ══════════════════════════════════════════════════════════════════════
class _HistoryDialog extends StatelessWidget {
  const _HistoryDialog({required this.future});

  final Future<List<GameHistoryItem>> future;

  static const _navyPanel = Color(0xFF163042);
  static const _teal = Color(0xFF1DA59E);
  static const _gold = Color(0xFFF2C96B);
  static const _muted = Color(0xFFB7C7D1);

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
        child: Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: _navyPanel,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: _teal),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Flight & Game History',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 18),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 260),
                child: FutureBuilder<List<GameHistoryItem>>(
                  future: future,
                  builder: (context, snap) {
                    if (snap.connectionState != ConnectionState.done) {
                      return const Padding(
                        padding: EdgeInsets.symmetric(vertical: 28),
                        child: Center(child: CircularProgressIndicator()),
                      );
                    }
                    if (snap.hasError) {
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 20),
                        child: Text(
                          'Could not load history.\n${snap.error}',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: _muted),
                        ),
                      );
                    }
                    final items = snap.data ?? const [];
                    if (items.isEmpty) {
                      return const Padding(
                        padding: EdgeInsets.symmetric(vertical: 24),
                        child: Text(
                          'No flights yet.',
                          style: TextStyle(color: _muted),
                        ),
                      );
                    }
                    return ListView.builder(
                      shrinkWrap: true,
                      itemCount: items.length,
                      itemBuilder: (_, i) => _row(items[i]),
                    );
                  },
                ),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: FilledButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: FilledButton.styleFrom(
                    backgroundColor: _teal,
                    foregroundColor: Colors.white,
                    shape: const StadiumBorder(),
                  ),
                  child: const Text(
                    'Close',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _row(GameHistoryItem item) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: Colors.white.withValues(alpha: 0.12)),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${item.difficultyLabel} Mode',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                item.dateLabel,
                style: const TextStyle(color: _muted, fontSize: 12),
              ),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${item.score} pts',
                style: const TextStyle(
                  color: _gold,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                '${item.correctCount}/${item.totalQuestions} cleared',
                style: const TextStyle(color: _muted, fontSize: 12),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

