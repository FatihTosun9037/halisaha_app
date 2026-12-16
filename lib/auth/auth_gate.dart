import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../supabase/supabase_config.dart';
import 'google_sign_in_screen.dart';
import 'new_password_screen.dart';
import 'profile_setup_gate.dart';

/// Oturuma göre giriş ekranını ya da uygulamayı gösterir. Şifre sıfırlama
/// bağlantısıyla gelinmişse önce yeni şifre ekranı açılır.
class AuthGate extends StatefulWidget {
  const AuthGate({super.key, required this.authenticatedChild});

  final Widget authenticatedChild;

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  late final StreamSubscription<AuthState> _subscription;
  Session? _session = SupabaseConfig.client.auth.currentSession;
  var _recovering = false;
  var _failed = false;

  @override
  void initState() {
    super.initState();
    _subscription = SupabaseConfig.client.auth.onAuthStateChange.listen(
      (state) {
        if (!mounted) return;
        setState(() {
          _failed = false;
          _session = state.session;
          if (state.event == AuthChangeEvent.passwordRecovery) {
            _recovering = true;
          } else if (state.event == AuthChangeEvent.signedOut) {
            _recovering = false;
          }
        });
      },
      onError: (Object _) {
        if (mounted) setState(() => _failed = true);
      },
    );
  }

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final session = _session;
    if (_failed || session == null) return const GoogleSignInScreen();
    if (_recovering) {
      return NewPasswordScreen(
        onDone: () => setState(() => _recovering = false),
      );
    }
    return ProfileSetupGate(authenticatedChild: widget.authenticatedChild);
  }
}
