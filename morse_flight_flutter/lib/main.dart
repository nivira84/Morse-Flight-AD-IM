
import 'package:flutter/material.dart';

import 'app.dart';
import 'pages/homepage.dart';
import 'pages/login.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MorseFlightApp());
}

class MorseFlightApp extends StatefulWidget {
  const MorseFlightApp({super.key});

  @override
  State<MorseFlightApp> createState() => _MorseFlightAppState();
}

class _MorseFlightAppState extends State<MorseFlightApp> {
  late final Future<void> _restoreFuture;

  @override
  void initState() {
    super.initState();
    _restoreFuture = ApiService.instance.restoreSession();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Morse Flight',
      theme: MF.theme(),
      home: FutureBuilder<void>(
        future: _restoreFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Scaffold(
              body: Center(
                child: CircularProgressIndicator(),
              ),
            );
          }

          if (snapshot.hasError) {
            return Scaffold(
              body: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Unable to restore your session.'),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: () {
                        setState(() {
                          _restoreFuture =
                              ApiService.instance.restoreSession();
                        });
                      },
                      child: const Text('RETRY'),
                    ),
                  ],
                ),
              ),
            );
          }

          return ValueListenableBuilder<Player?>(
            valueListenable: ApiService.instance.player,
            builder: (context, player, child) {
              if (player == null) {
                return const AuthScreen();
              }

              return const HomeScreen();
            },
          );
        },
      ),
    );
  }
}
