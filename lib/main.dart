import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:terra_incognita/screens/splash_screen.dart';
import 'firebase_options.dart'; // User must generate this
import 'screens/map_screen.dart';
import 'services/persistence_service.dart';
import 'services/xp_service.dart';
import 'services/auth_service.dart';
import 'services/leaderboard_service.dart'; // Added
import 'auth_wrapper.dart'; // The gatekeeper

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 1. Init Storage
  final persistence = PersistenceService();
  await persistence.init();

  // 2. Init Firebase (Try/Catch in case of config error, but block app if critical)
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } catch (e) {
    debugPrint("Firebase Init Failed: $e");
    // Continue specifically to allow "flutter run" to work for UI checks even if config missing
    // But Auth will fail.
  }

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthService()),
        ChangeNotifierProvider(
          create: (_) => XPService(persistence)..init(),
        ), // Global XP
        ChangeNotifierProvider(
          create: (_) => LeaderboardService(persistence),
        ), // Global Leaderboard
      ],
      child: const TerraIncognitaApp(),
    ),
  );
}

class TerraIncognitaApp extends StatelessWidget {
  const TerraIncognitaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Terra Incognita',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
        useMaterial3: true,
      ),
      home: const SplashScreen(), // Start at wrapper, not MapScreen directly
    );
  }
}
