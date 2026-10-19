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
    return Scaffold(
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [palette.mintDeep, palette.scaffold, palette.ink],
          ),
        ),
        child: SafeArea(
          child: AnimatedBuilder(
            animation: Listenable.merge([_enter, _float]),
            builder: (context, _) {
              final enter = Curves.easeOutCubic.transform(_enter.value);
              return Stack(
                children: [
                  Align(
                    alignment: Alignment(-0.85, -0.8 + _float.value * 0.06),
                    child: _Orb(color: palette.sky, diameter: 160),
                  ),
                  Align(
                    alignment: Alignment(1, 0.2 - _float.value * 0.05),
                    child: _Orb(color: palette.clay, diameter: 140),
                  ),
                  Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(24),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 380),
                        child: Opacity(
                          opacity: 0.88 + (0.12 * enter),
                          child: Transform.translate(
                            offset: Offset(0, 18 * (1 - enter)),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                AnimatedPitchMark(
                                  turn: _float.value,
                                  size: 132,
                                ),
                                const SizedBox(height: 20),
                                Text(
                                  'HALISAHA KAMPÜSÜ',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: palette.text,
                                    fontSize: 28,
                                    fontWeight: FontWeight.w900,
                                    shadows: [
                                      Shadow(
                                        color: palette.mint.withValues(
                                          alpha: 0.45,
                                        ),
                                        blurRadius: 16,
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  'Hesabına Google ile devam et',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: palette.textSoft,
                                    fontSize: 16,
                                  ),
                                ),
                                const SizedBox(height: 32),
                                SizedBox(
                                  height: 54,
                                  child: FilledButton.icon(
                                    onPressed: _isBusy ? null : _signIn,
                                    icon: _isBusy
                                        ? SizedBox.square(
                                            dimension: 20,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: palette.onMint,
                                            ),
                                          )
                                        : const Icon(
                                            Icons.g_mobiledata_rounded,
                                            size: 30,
                                          ),
                                    label: Text(
                                      _isBusy
                                          ? 'Google açılıyor...'
                                          : 'Google ile devam et',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    style: FilledButton.styleFrom(
                                      backgroundColor: palette.mint,
                                      foregroundColor: palette.onMint,
                                    ),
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
                                    style: TextStyle(
                                      color: palette.textSoft,
                                      fontSize: 13,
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
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _Orb extends StatelessWidget {
  const _Orb({required this.color, required this.diameter});

  final Color color;
  final double diameter;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: diameter,
        height: diameter,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [
              color.withValues(alpha: 0.32),
              color.withValues(alpha: 0),
            ],
          ),
        ),
      ),
    );
  }
}
