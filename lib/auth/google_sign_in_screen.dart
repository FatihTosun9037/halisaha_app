import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../widgets/match_scene.dart';
import 'supabase_auth_service.dart';

/// Giriş ekranı: arkada maç sahnesi normal hızda sürekli döner, önde buzlu
/// cam bir panelde isim ve Google ile giriş düğmesi durur.
class GoogleSignInScreen extends StatefulWidget {
  const GoogleSignInScreen({super.key, this.onGoogleSignIn});

  final Future<void> Function()? onGoogleSignIn;

  /// Sahnenin bir tam turu (sahne 60 fps'te ~9,75 sn; biraz hızlı oynar).
  static const loopDuration = Duration(milliseconds: 8200);

  @override
  State<GoogleSignInScreen> createState() => _GoogleSignInScreenState();
}

class _GoogleSignInScreenState extends State<GoogleSignInScreen>
    with TickerProviderStateMixin {
  bool _isBusy = false;
  var _started = false;

  late final AnimationController _enter = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  late final AnimationController _loop = AnimationController(
    vsync: this,
    duration: GoogleSignInScreen.loopDuration,
  );

  @override
  void initState() {
    super.initState();
    _enter.forward();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (context.reduceMotion) {
      // Hareketsiz: vuruş anında durur.
      _loop.value = 0.44;
    } else {
      _loop.repeat();
    }
  }

  @override
  void dispose() {
    _enter.dispose();
    _loop.dispose();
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
      backgroundColor: palette.scaffold,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Döngü başa sararken sahne kısa bir an kararır: gol sahnesinden
          // gökyüzüne sert bir kesme olmasın.
          AnimatedBuilder(
            animation: _loop,
            builder: (context, child) {
              final t = _loop.value;
              final fade = (t / 0.03).clamp(0.0, 1.0) *
                  ((1 - t) / 0.05).clamp(0.0, 1.0);
              return Opacity(opacity: fade, child: child);
            },
            child: MatchScene(progress: _loop),
          ),
          // Alt yarı koyulaşır: panel ve yazılar sahneyle yarışmasın.
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: const [0, 0.18, 0.5, 1],
                colors: [
                  palette.scaffold.withValues(alpha: 0.45),
                  palette.scaffold.withValues(alpha: 0),
                  palette.scaffold.withValues(alpha: 0.15),
                  palette.scaffold.withValues(alpha: 0.92),
                ],
              ),
            ),
          ),
          SafeArea(
            child: AnimatedBuilder(
              animation: _enter,
              builder: (context, child) {
                final enter = Curves.easeOutCubic.transform(_enter.value);
                return Opacity(
                  opacity: 0.45 + (0.55 * enter),
                  child: Transform.translate(
                    offset: Offset(0, 24 * (1 - enter)),
                    child: child,
                  ),
                );
              },
              child: Align(
                alignment: Alignment.bottomCenter,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 440),
                    child: _GlassPanel(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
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
                          const SizedBox(height: 24),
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
            ),
          ),
        ],
      ),
    );
  }
}

/// Arkasını bulanıklaştıran yarı saydam panel: sahne arkadan sezilir ama
/// yazıların okunmasını engellemez.
class _GlassPanel extends StatelessWidget {
  const _GlassPanel({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    const radius = BorderRadius.all(Radius.circular(AppTheme.panelRadius));
    return ClipRRect(
      borderRadius: radius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: palette.surface.withValues(alpha: 0.62),
            borderRadius: radius,
            border: Border.all(color: palette.chalk.withValues(alpha: 0.12)),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 26, 24, 24),
            child: child,
          ),
        ),
      ),
    );
  }
}
