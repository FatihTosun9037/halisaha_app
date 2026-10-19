import 'package:flutter/material.dart';

import '../supabase/supabase_config.dart';
import 'google_sign_in_screen.dart';
import 'profile_setup_gate.dart';

class AuthGate extends StatelessWidget {
  const AuthGate({super.key, required this.authenticatedChild});

  final Widget authenticatedChild;

  @override
  Widget build(BuildContext context) {
    final auth = SupabaseConfig.client.auth;

    return StreamBuilder(
      stream: auth.onAuthStateChange,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const GoogleSignInScreen();
        }

        final session = snapshot.data?.session ?? auth.currentSession;
        if (session == null) {
          return const GoogleSignInScreen();
        }

        return ProfileSetupGate(authenticatedChild: authenticatedChild);
      },
    );
  }
}
