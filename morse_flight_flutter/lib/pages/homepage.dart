import 'package:flutter/material.dart';
import '../app.dart';
import 'game.dart';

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
    'easy': (
      Icons.flight_land,
      Color(0xFF4CD08A),
      'Student controller',
    ),
    'medium': (
      Icons.radar,
      Color(0xFFFFB300),
      'Certified controller',
    ),
    'hard': (
      Icons.local_airport,
      Color(0xFFFF6B6B),
      'Chief of the tower',
    ),
  };

  @override
  Widget build(BuildContext context) {
    final name = api.player.value?.username ?? 'Controller';

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'CONTROL TOWER',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            letterSpacing: 3,
          ),
        ),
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
            Text(
              'Welcome, $name',
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Guide each plane by transmitting the correct Morse signal.\n'
              'Send letters in exact order. 5 planes per flight.',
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
                  KeyHint(k: '␣', label: 'NEXT LETTER'),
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
        ),
      ),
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
                      level.name.toUpperCase(),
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
