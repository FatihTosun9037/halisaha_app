import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../widgets/animated_pitch_mark.dart';
import 'supabase_auth_service.dart';

class GoogleSignInScreen extends StatefulWidget {
  const GoogleSignInScreen({super.key, this.onGoogleSignIn});

  final Future<void> Function()? onGoogleSignIn;

  @override
  State<GoogleSignInScreen> createState() => _GoogleSignInScreenState();
}

class _GoogleSignInScreenState extends State<GoogleSignInScreen>
    with TickerProviderStateMixin {
  bool _isBusy = false;
  late final AnimationController _enter = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );
  late final AnimationController _float = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2800),
  );

  @override
  void initState() {
    super.initState();
    _enter.forward();
    _float.repeat();
  }

  @override
  void dispose() {
    _enter.dispose();
    _float.dispose();
    super.dispose();
  }

  Future<void> _signIn() async {
    setState(() => _isBusy = true);
    try {
      final signIn = widget.onGoogleSignIn;
      if (signIn != null) {
        await signIn();
      } else {
        await const SupabaseAuthService().signInWithGoogle();
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Google ile giriş başlatılamadı.')),
        );
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final text = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: AnimatedBuilder(
          animation: Listenable.merge([_enter, _float]),
          builder: (context, _) {
            final enter = Curves.easeOutCubic.transform(_enter.value);
            return Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Opacity(
                    opacity: 0.45 + (0.55 * enter),
                    child: Transform.translate(
                      offset: Offset(0, 18 * (1 - enter)),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          AnimatedPitchMark(turn: _float.value, size: 112),
                          const SizedBox(height: 20),
                          Text(
                            'Halı Saha Kampüsü',
                            textAlign: TextAlign.center,
                            style: text.headlineMedium,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Saha, maç ve kadroyu tek yerden planla.',
                            textAlign: TextAlign.center,
                            style: text.bodyLarge?.copyWith(
                              color: palette.textSoft,
                            ),
                          ),
                          const SizedBox(height: 28),
                          FilledButton.icon(
                            onPressed: _isBusy ? null : _signIn,
                            icon: _isBusy
                                ? SizedBox.square(
                                    dimension: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: palette.onMint,
                                    ),
                                  )
                                : const Icon(Icons.login_rounded),
                            label: Text(
                              _isBusy
                                  ? 'Google açılıyor...'
                                  : 'Google ile devam et',
                            ),
                          ),
                          if (_isBusy) ...[
                            const SizedBox(height: 16),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: LinearProgressIndicator(
                                minHeight: 6,
                                backgroundColor: palette.line,
                                color: palette.mint,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Hesap doğrulanıyor',
                              textAlign: TextAlign.center,
                              style: text.bodyMedium?.copyWith(
                                color: palette.textSoft,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
