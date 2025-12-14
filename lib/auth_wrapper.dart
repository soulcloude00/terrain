import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'screens/map_screen.dart';
import 'screens/login_screen.dart';
import 'services/auth_service.dart';

class AuthWrapper extends StatelessWidget {
  const AuthWrapper({super.key});

  @override
  Widget build(BuildContext context) {
    // We assume AuthService is provided at the top level
    final authService = Provider.of<AuthService>(context);

    return StreamBuilder(
      stream: authService.userChanges,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(
              child: CircularProgressIndicator(color: Colors.cyanAccent),
            ),
            backgroundColor: Color(0xFF0B1026),
          );
        }

        if (snapshot.hasData && snapshot.data != null) {
          return const MapScreen();
        }

        return LoginScreen(authService: authService);
      },
    );
  }
}
