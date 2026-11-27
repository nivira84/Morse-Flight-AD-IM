import 'package:flutter/material.dart';
import '../app.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen>
    with TickerProviderStateMixin  {
  final _formKey = GlobalKey<FormState>();
  final _username = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();

  bool _register = false;
  bool _busy = false;
  bool _hidePw = true;

  late final AnimationController _nearPlaneController;
  late final AnimationController _farPlaneController;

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
}

  @override
  void dispose() {
    _nearPlaneController.dispose();
    _farPlaneController.dispose();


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
  const navy = Color(0xFF102533);
  const panel = Color(0xFF163042);
  const teal = Color(0xFF1DA59E);
  const tealLight = Color(0xFF58B6C0);
  const muted = Color(0xFFB7C7D1);

  final screenWidth = MediaQuery.sizeOf(context).width;
  final isWide = screenWidth >= 760;

  InputDecoration fieldDecoration({
    required String hint,
    required IconData icon,
    Widget? suffix,
  }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: muted),
      prefixIcon: Icon(icon, color: tealLight),
      suffixIcon: suffix,
      filled: true,
      fillColor: const Color(0xFF203D4D),
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 20,
        vertical: 18,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(30),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(30),
        borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(30),
        borderSide: const BorderSide(color: teal, width: 1.5),
      ),
    );
  }

  
Widget towerArtwork() {
  final sceneHeight = isWide
      ? MediaQuery.sizeOf(context).height
      : 420.0;

  return SizedBox(
    width: double.infinity,
    height: sceneHeight,
    child: LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;

        return Stack(
          clipBehavior: Clip.hardEdge,
          children: [
            // SKY BACKGROUND
            Positioned.fill(
              child: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0xFF75C9F2),
                      Color(0xFF4FA8E8),
                      Color(0xFF2E83BB),
                    ],
                  ),
                ),
              ),
            ),

            // SKY GLOW
            Positioned(
              top: 70,
              left: w * 0.25,
              child: Container(
                width: 220,
                height: 220,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.12),
                ),
              ),
            ),

            // CLOUDS
            Positioned(
              top: sceneHeight * 0.12,
              left: w * 0.08,
              child: Icon(
                Icons.cloud,
                size: 85,
                color: Colors.white.withValues(alpha: 0.55),
              ),
            ),
            Positioned(
              top: sceneHeight * 0.29,
              right: w * 0.08,
              child: Icon(
                Icons.cloud,
                size: 105,
                color: Colors.white.withValues(alpha: 0.42),
              ),
            ),
            Positioned(
              top: sceneHeight * 0.48,
              left: w * 0.03,
              child: Icon(
                Icons.cloud,
                size: 110,
                color: Colors.white.withValues(alpha: 0.30),
              ),
            ),

            // FAR AIRCRAFT — SLOWER AND SMALLER
            AnimatedBuilder(
              animation: _farPlaneController,
              builder: (context, child) {
                final x = -130 +
                    (w + 260) * _farPlaneController.value;

                return Positioned(
                  left: x,
                  top: sceneHeight * 0.20,
                  child: Transform.rotate(
                    angle: -0.07,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 75,
                          height: 2,
                          color: Colors.white.withValues(alpha: 0.35),
                        ),
                        Transform.rotate(
                          angle: 1.5708,
                          child: const Icon(
                          Icons.flight,
                          size: 38,
                          color: Color(0xFFEAF6FF),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),

            // NEAR AIRCRAFT — FASTER
            AnimatedBuilder(
              animation: _nearPlaneController,
              builder: (context, child) {
                final progress = _nearPlaneController.value;

                final x = -260 + (w + 300) * progress;
                final y = sceneHeight * 0.39 +
                    (progress - 0.5) * 12;

                final scale = 0.95 +
                    (1 - (progress - 0.5).abs() * 0.12);

                return Positioned(
                  left: x,
                  top: y,
                  child: Transform.rotate(
                    angle: -0.10,
                    child: Transform.scale(
                      scale: scale,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 175,
                            height: 3,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  Colors.white.withValues(alpha: 0),
                                  Colors.white.withValues(alpha: 0.8),
                                ],
                              ),
                            ),
                          ),
                          Transform.rotate(
                            angle: 1.5708,
                            child: const Icon(
                              Icons.flight,
                              size: 65,
                              color: Color(0xFFF2C96B),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),

            // TERMINAL BUILDING
            Positioned(
              bottom: 34,
              left: w * 0.06,
              right: w * 0.43,
              child: Container(
                height: 100,
                decoration: BoxDecoration(
                  color: const Color(0xFFF5F8FA),
                  border: Border.all(
                    color: const Color(0xFF75C9F2),
                    width: 2,
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: List.generate(
                        5,
                        (_) => Container(
                          width: 35,
                          height: 25,
                          decoration: BoxDecoration(
                            color: const Color(0xFF75C9F2)
                                .withValues(alpha: 0.65),
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                      ),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: List.generate(
                        5,
                        (_) => Container(
                          width: 35,
                          height: 25,
                          decoration: BoxDecoration(
                            color: const Color(0xFF75C9F2)
                                .withValues(alpha: 0.45),
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // TOWER SHAFT
            Positioned(
              bottom: 34,
              left: w * 0.73 - 32,
              child: Container(
                width: 64,
                height: 220,
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Color(0xFFFFFFFF),
                      Color(0xFFEAF4FA),
                    ],
                  ),
                ),
                child: Align(
                  alignment: Alignment.center,
                  child: Container(
                    width: 5,
                    height: 220,
                    color: Colors.white.withValues(alpha: 0.12),
                  ),
                ),
              ),
            ),

            // CONTROL ROOM WINDOWS
            Positioned(
              bottom: 254,
              left: w * 0.73 - 75,
              child: Container(
                width: 150,
                height: 42,
                decoration: BoxDecoration(
                  color: const Color(0xFFF5F8FA),
                  border: Border.all(
                    color: const Color(0xFF58B6C0),
                    width: 2,
                  ),
                  borderRadius: BorderRadius.circular(5),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF1DA59E)
                          .withValues(alpha: 0.35),
                      blurRadius: 18,
                    ),
                  ],
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: List.generate(
                    3,
                    (_) => Container(
                      width: 34,
                      height: 27,
                      decoration: BoxDecoration(
                        color: const Color(0xFF75C9F2)
                            .withValues(alpha: 0.7),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                ),
              ),
            ),

            // TOWER ROOF
            Positioned(
              bottom: 296,
              left: w * 0.73 - 83,
              child: Container(
                width: 166,
                height: 12,
                decoration: BoxDecoration(
                  color: const Color.fromARGB(255, 1, 13, 20),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),

            // ANTENNA
            Positioned(
              bottom: 308,
              left: w * 0.73 - 2,
              child: Container(
                width: 4,
                height: 34,
                color: const Color(0xFFFFFFFF),
              ),
            ),

            // RUNWAY
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: Container(
                height: 34,
                color: const Color(0xFF303D48),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: List.generate(
                    8,
                    (_) => Container(
                      width: 28,
                      height: 3,
                      color: Colors.white.withValues(alpha: 0.8),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    ),
  );
}



Widget loginPanel() {
  return Container(
    width: isWide ? 440 : double.infinity,
    padding: const EdgeInsets.symmetric(
      horizontal: 32,
      vertical: 34,
    ),
    decoration: BoxDecoration(
      color: panel.withValues(alpha: 0.96),
      borderRadius: BorderRadius.circular(26),
      border: Border.all(
        color: tealLight.withValues(alpha: 0.25),
      ),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.25),
          blurRadius: 30,
          offset: const Offset(0, 14),
        ),
      ],
    ),
    child: Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Icon(
            Icons.flight,
            size: 42,
            color: tealLight,
          ),
          const SizedBox(height: 12),

          const Text(
            'MORSE FLIGHT',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: tealLight,
              fontSize: 29,
              fontWeight: FontWeight.w900,
              letterSpacing: 3,
            ),
          ),
          const SizedBox(height: 7),

          Text(
            _register ? 'Create Pilot Account' : 'Pilot Login',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 17,
              fontWeight: FontWeight.w600,
              letterSpacing: 1,
            ),
          ),
          const SizedBox(height: 28),

          if (_register) ...[
            TextFormField(
              controller: _username,
              style: const TextStyle(color: Colors.white),
              decoration: fieldDecoration(
                hint: 'Pilot Name',
                icon: Icons.badge_outlined,
              ),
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
            decoration: fieldDecoration(
              hint: 'Email',
              icon: Icons.email_outlined,
            ),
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
            decoration: fieldDecoration(
              hint: 'Password',
              icon: Icons.lock_outline,
              suffix: IconButton(
                icon: Icon(
                  _hidePw ? Icons.visibility_off : Icons.visibility,
                  color: muted,
                ),
                onPressed: () {
                  setState(() => _hidePw = !_hidePw);
                },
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

          SizedBox(
            height: 52,
            child: FilledButton(
              onPressed: _busy ? null : _submit,
              style: FilledButton.styleFrom(
                backgroundColor: teal,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(30),
                ),
                elevation: 4,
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
                      _register ? 'CREATE ACCOUNT' : 'LOGIN',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 2,
                      ),
                    ),
            ),
          ),
          const SizedBox(height: 12),

          SizedBox(
            height: 50,
            child: OutlinedButton(
              onPressed: _busy
                  ? null
                  : () {
                      setState(() {
                        _register = !_register;
                      });
                    },
              style: OutlinedButton.styleFrom(
                foregroundColor: tealLight,
                side: const BorderSide(color: tealLight, width: 1.3),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(30),
                ),
              ),
              child: Text(
                _register ? 'BACK TO LOGIN' : 'CREATE ACCOUNT',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.5,
                ),
              ),
            ),
          ),

          const SizedBox(height: 24),
          const Text(
            '• • •   ─ ─ ─   • • •   ✈',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: tealLight,
              fontSize: 16,
              letterSpacing: 2,
            ),
          ),
        ],
      ),
    ),
  );
}


 
return Scaffold(
  backgroundColor: navy,
  body: SafeArea(
    child: isWide
        ? Row(
            children: [
              // LEFT SIDE — LOGIN PANEL (45%)
              Expanded(
                flex: 45,
                child: Container(
                  color: navy,
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 28,
                    vertical: 24,
                  ),
                  child: SingleChildScrollView(
                    child: loginPanel(),
                  ),
                ),
              ),

              // RIGHT SIDE — AIRPORT SCENE (55%)
              Expanded(
                flex: 55,
                child: Container(
                  width: double.infinity,
                  height: double.infinity,
                  color: const Color(0xFF4FA8E8),
                  alignment: Alignment.center,
                  child: towerArtwork(),
                ),
              ),
            ],
          )
        : Container(
            width: double.infinity,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0xFF102533),
                  Color(0xFF0B1B28),
                  Color(0xFF4FA8E8),
                ],
              ),
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(
                horizontal: 22,
                vertical: 30,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  loginPanel(),
                  const SizedBox(height: 24),
                  towerArtwork(),
                ],
              ),
            ),
          ),
  ),
);
}
}