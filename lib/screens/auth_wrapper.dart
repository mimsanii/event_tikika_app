import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'login_page.dart';
import 'home_page.dart';

/// AuthWrapper checks if user is logged in
/// - If logged in → HomePage
/// - If not logged in → LoginPage
class AuthWrapper extends StatelessWidget {
  const AuthWrapper({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        // Show loading while checking auth state
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            backgroundColor: Color(0xFF1E293B),
            body: Center(
              child: CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF2DD4BF)),
              ),
            ),
          );
        }

        // User is logged in → go to HomePage
        if (snapshot.hasData) {
          return const HomePage();
        }

        // User is not logged in → go to LoginPage
        return const LoginPage();
      },
    );
  }
}
