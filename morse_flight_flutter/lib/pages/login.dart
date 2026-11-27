import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../app.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen>
    with TickerProviderStateMixin {
  // ── Palette (taken from the React design) ───────────────────────────
  static const _navy = Color(0xFF102533);
  static const _teal = Color(0xFF1DA59E);
  static const _fieldFill = Color(0xFF465B6B);
  static const _hint = Color(0xFFB7C7D1);

  static const _sky = Color(0xFF2EA8E5);
  static const _cloud = Color(0xFFC9E7FA);
  static const _terminal = Color(0xFFCFD9E0);
  static const _terminalWindow = Color(0xFF2D4A60);
  static const _towerShaft = Color(0xFFE0E8ED);
  static const _towerFrame = Color(0xFF3A7CB0);
  static const _towerGlass = Color(0xFFB9E0F8);
  static const _dark = Color(0xFF1E2D3D);
  static const _runwayColor = Color(0xFF3C444C);
  static const _runwayStripe = Color(0xFFF5C65A);

  final _formKey = GlobalKey<FormState>();
  final _username = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();

  bool _register = false;
  bool _busy = false;
  bool _hidePw = true;

  late final AnimationController _nearPlaneController;
  late final AnimationController _farPlaneController;
  late final AnimationController _leftPlaneController;

  @override
  void initState() {
    super.initState();

    _nearPlaneController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 7),
    )..repeat();

    _farPlaneController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 12),
    )..repeat();

    _leftPlaneController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 14),
    )..repeat();
  }

  @override
  void dispose() {
    _nearPlaneController.dispose();
    _farPlaneController.dispose();
    _leftPlaneController.dispose();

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

  // ════════════════════════════════════════════════════════════════════
  //  LEFT SIDE — LOGIN FORM
  // ════════════════════════════════════════════════════════════════════

  InputDecoration _fieldDecoration({required String hint, Widget? suffix}) {
    OutlineInputBorder border([Color? color]) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(30),
          borderSide: color == null
              ? BorderSide.none
              : BorderSide(color: color, width: 1.3),
        );

    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: _hint, fontSize: 14),
      suffixIcon: suffix,
      filled: true,
      fillColor: _fieldFill,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
      errorStyle: const TextStyle(color: Color(0xFFFF8A80)),
      border: border(),
      enabledBorder: border(),
      focusedBorder: border(_teal),
      errorBorder: border(const Color(0xFFFF8A80)),
      focusedErrorBorder: border(const Color(0xFFFF8A80)),
    );
  }

  /// "• • •  — — —  • • •  ✈" line under the buttons.
  Widget _flightPath() {
    Widget dot() => Container(
          width: 4,
          height: 4,
          margin: const EdgeInsets.symmetric(horizontal: 6),
          decoration: const BoxDecoration(color: _teal, shape: BoxShape.circle),
        );

    Widget dash() => Container(
          width: 16,
          height: 2,
          margin: const EdgeInsets.symmetric(horizontal: 4),
          color: _teal,
        );

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        dot(), dot(), dot(),
        dash(), dash(), dash(),
        dot(), dot(), dot(),
        const SizedBox(width: 6),
        Transform.rotate(
          angle: math.pi / 2,
          child: const Icon(Icons.flight, size: 18, color: _teal),
        ),
      ],
    );
  }

  Widget _loginForm() {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 340),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'MORSE FLIGHT',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: _teal,
                fontSize: 32,
                fontWeight: FontWeight.w900,
                letterSpacing: 1.5,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              _register ? 'Create Pilot Account' : 'Pilot Login',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 19,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 22),

            if (_register) ...[
              TextFormField(
                controller: _username,
                style: const TextStyle(color: Colors.white),
                decoration: _fieldDecoration(hint: 'Pilot Name'),
                validator: (value) {
                  final name = value?.trim() ?? '';
                  if (name.length < 3 || name.length > 25) {
                    return 'Name must be 3–25 characters';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 14),
            ],

            TextFormField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              style: const TextStyle(color: Colors.white),
              decoration: _fieldDecoration(hint: 'Email'),
              validator: (value) {
                final email = value?.trim() ?? '';
                final at = email.indexOf('@');
                final dot = email.lastIndexOf('.');
                if (at <= 0 || dot <= at + 1 || dot == email.length - 1) {
                  return 'Enter a valid email address';
                }
                return null;
              },
            ),
            const SizedBox(height: 14),

            TextFormField(
              controller: _password,
              obscureText: _hidePw,
              style: const TextStyle(color: Colors.white),
              decoration: _fieldDecoration(
                hint: 'Password',
                suffix: IconButton(
                  splashRadius: 18,
                  icon: Icon(
                    _hidePw ? Icons.visibility_off : Icons.visibility,
                    color: _hint,
                    size: 20,
                  ),
                  onPressed: () => setState(() => _hidePw = !_hidePw),
                ),
              ),
              validator: (value) {
                if (value == null || value.length < 8) {
                  return 'Password must be at least 8 characters';
                }
                return null;
              },
              onFieldSubmitted: (_) => _submit(),
            ),
            const SizedBox(height: 22),

            // Login / submit
            SizedBox(
              height: 49,
              child: FilledButton(
                onPressed: _busy ? null : _submit,
                style: FilledButton.styleFrom(
                  backgroundColor: _teal,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: _teal.withValues(alpha: 0.5),
                  shape: const StadiumBorder(),
                ),
                child: _busy
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Text(
                        _register ? 'Create Account' : 'Login',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
              ),
            ),
            const SizedBox(height: 12),

            // Toggle login / register
            SizedBox(
              height: 48,
              child: OutlinedButton(
                onPressed: _busy
                    ? null
                    : () => setState(() => _register = !_register),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: const BorderSide(color: Colors.white, width: 1),
                  shape: const StadiumBorder(),
                ),
                child: Text(
                  _register ? 'Back to Login' : 'Create Account',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 28),

            _flightPath(),
          ],
        ),
      ),
    );
  }

  /// Dark panel with the form centred and a small teal plane drifting by.
  Widget _leftPanel() {
    return Container(
      color: _navy,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final w = constraints.maxWidth;
          final h = constraints.maxHeight;

          return Stack(
            clipBehavior: Clip.hardEdge,
            children: [
              AnimatedBuilder(
                animation: _leftPlaneController,
                builder: (context, child) {
                  final p = _leftPlaneController.value;
                  return Positioned(
                    left: -60 + (w + 120) * p,
                    top: h * 0.27 + math.sin(p * math.pi * 2) * 8,
                    child: Transform.rotate(
                      angle: math.pi / 2 - 0.25,
                      child: const Icon(Icons.flight, size: 34, color: _teal),
                    ),
                  );
                },
              ),
              Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 28,
                    vertical: 24,
                  ),
                  child: _loginForm(),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  // ════════════════════════════════════════════════════════════════════
  //  RIGHT SIDE — AIRPORT SCENE
  // ════════════════════════════════════════════════════════════════════

  Widget _cloudPill({
    required double top,
    required double left,
    required double width,
    required double height,
  }) {
    return Positioned(
      top: top,
      left: left,
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: _cloud,
          borderRadius: BorderRadius.circular(height / 2),
        ),
      ),
    );
  }

  /// A plane pointing right with a trail behind it.
  Widget _planeWithTrail({
    required double iconSize,
    required double trailWidth,
    required double trailHeight,
    required Color color,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: trailWidth,
          height: trailHeight,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(trailHeight),
            gradient: LinearGradient(
              colors: [color.withValues(alpha: 0.2), color],
            ),
          ),
        ),
        Transform.rotate(
          angle: math.pi / 2,
          child: Icon(Icons.flight, size: iconSize, color: color),
        ),
      ],
    );
  }

  Widget _terminalBuilding() {
    Widget windowRow() => Row(
          children: List.generate(5, (i) {
            return Expanded(
              child: Container(
                height: 24,
                margin: EdgeInsets.only(right: i == 4 ? 0 : 35 / 3),
                decoration: BoxDecoration(
                  color: _terminalWindow,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            );
          }),
        );

    return Container(
      height: 110,
      padding: const EdgeInsets.fromLTRB(16, 26, 16, 0),
      decoration: const BoxDecoration(
        color: _terminal,
        borderRadius: BorderRadius.vertical(top: Radius.circular(8)),
      ),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Column(
            children: [
              windowRow(),
              const SizedBox(height: 10),
              windowRow(),
            ],
          ),
          // Door
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: Align(
              alignment: Alignment.bottomCenter,
              child: Container(
                width: 44,
                height: 26,
                decoration: const BoxDecoration(
                  color: _dark,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(6)),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _controlTower() {
    const shaftHeight = 220.0;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Antenna
        Container(width: 3, height: 34, color: _dark),
        // Roof
        Container(
          width: 104,
          height: 16,
          decoration: const BoxDecoration(
            color: _dark,
            borderRadius: BorderRadius.vertical(top: Radius.circular(8)),
          ),
        ),
        // Cab with 3 windows
        Container(
          width: 92,
          height: 36,
          decoration: const BoxDecoration(
            color: _towerFrame,
            borderRadius: BorderRadius.vertical(
              bottom: Radius.circular(2),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: List.generate(
              3,
              (_) => Container(
                width: 22,
                height: 24,
                decoration: BoxDecoration(
                  color: _towerGlass,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
          ),
        ),
        // Shaft with teal band
        Container(
          width: 46,
          height: shaftHeight,
          color: _towerShaft,
          child: Stack(
            children: [
              Positioned(
                top: 50,
                left: 0,
                right: 0,
                child: Container(height: 20, color: _teal),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _runway() {
    return Container(
      height: 34,
      color: _runwayColor,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: List.generate(
          4,
          (_) => Container(
            width: 36,
            height: 5,
            decoration: BoxDecoration(
              color: _runwayStripe,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
        ),
      ),
    );
  }

  Widget _airportScene({required double height}) {
    return SizedBox(
      width: double.infinity,
      height: height,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final w = constraints.maxWidth;
          final h = constraints.maxHeight;
          const runwayHeight = 34.0;

          return ClipRect(
            child: Container(
              color: _sky,
              child: Stack(
                clipBehavior: Clip.hardEdge,
                children: [
                  // Clouds
                  _cloudPill(top: h * 0.086, left: w * 0.10, width: 90, height: 28),
                  _cloudPill(top: h * 0.305, left: w * 0.81, width: 110, height: 32),
                  _cloudPill(top: h * 0.62, left: w * 0.04, width: 130, height: 38),

                  // Far plane — smaller, slower, faded
                  AnimatedBuilder(
                    animation: _farPlaneController,
                    builder: (context, child) {
                      final x = -160 + (w + 260) * _farPlaneController.value;
                      return Positioned(
                        left: x,
                        top: h * 0.40,
                        child: Transform.rotate(
                          angle: -0.07,
                          child: _planeWithTrail(
                            iconSize: 46,
                            trailWidth: 70,
                            trailHeight: 3,
                            color: Colors.white.withValues(alpha: 0.65),
                          ),
                        ),
                      );
                    },
                  ),

                  // Near plane — bigger, faster
                  AnimatedBuilder(
                    animation: _nearPlaneController,
                    builder: (context, child) {
                      final p = _nearPlaneController.value;
                      final x = -280 + (w + 340) * p;
                      final y = h * 0.50 + (p - 0.5) * 16;
                      return Positioned(
                        left: x,
                        top: y,
                        child: Transform.rotate(
                          angle: -0.10,
                          child: _planeWithTrail(
                            iconSize: 96,
                            trailWidth: 130,
                            trailHeight: 5,
                            color: Colors.white,
                          ),
                        ),
                      );
                    },
                  ),

                  // Terminal building
                  Positioned(
                    bottom: runwayHeight,
                    left: w * 0.014,
                    width: w * 0.578,
                    child: _terminalBuilding(),
                  ),

                  // Control tower (centred at 85.6% of the width)
                  Positioned(
                    bottom: runwayHeight,
                    left: w * 0.856 - 52,
                    width: 104,
                    child: Center(child: _controlTower()),
                  ),

                  // Runway
                  Positioned(
                    bottom: 0,
                    left: 0,
                    right: 0,
                    child: _runway(),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  // ════════════════════════════════════════════════════════════════════
  //  PAGE
  // ════════════════════════════════════════════════════════════════════

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.sizeOf(context).width >= 760;

    return Scaffold(
      backgroundColor: _navy,
      body: isWide
          ? Row(
              children: [
                Expanded(flex: 7, child: _leftPanel()),
                Expanded(
                  flex: 8,
                  child: _airportScene(
                    height: MediaQuery.sizeOf(context).height,
                  ),
                ),
              ],
            )
          : SafeArea(
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 28,
                        vertical: 36,
                      ),
                      child: Center(child: _loginForm()),
                    ),
                    _airportScene(height: 420),
                  ],
                ),
              ),
            ),
    );
  }
}