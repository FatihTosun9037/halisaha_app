import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';
import '../utils/credentials.dart';
import '../widgets/match_scene.dart';
import 'supabase_auth_service.dart';

enum _Mode { login, register }

enum _Busy { none, password, google }

enum _NameState { idle, checking, available, taken, invalid, unknown }

/// Giriş ekranı. Arkada maç sahnesi döngüde oynar; önde buzlu cam panelde
/// "Giriş yap / Kayıt ol" geçişi, şifreli giriş formu ve Google düğmesi.
///
/// Giriş alanı e-postayı da kullanıcı adını da kabul eder.
class GoogleSignInScreen extends StatefulWidget {
  const GoogleSignInScreen({
    super.key,
    this.onGoogleSignIn,
    this.authService = const SupabaseAuthService(),
  });

  final Future<void> Function()? onGoogleSignIn;
  final SupabaseAuthService authService;

  /// Sahnenin bir tam turu (sahne 60 fps'te ~9,75 sn; biraz hızlı oynar).
  static const loopDuration = Duration(milliseconds: 8200);

  @override
  State<GoogleSignInScreen> createState() => _GoogleSignInScreenState();
}

class _GoogleSignInScreenState extends State<GoogleSignInScreen>
    with TickerProviderStateMixin {
  var _mode = _Mode.login;
  var _busy = _Busy.none;
  var _started = false;
  String? _error;
  String? _notice;

  /// Hata olunca panel kısa bir an sallanır; her hata bu sayacı artırır.
  var _shake = 0;

  final _loginForm = GlobalKey<FormState>();
  final _registerForm = GlobalKey<FormState>();

  final _identifier = TextEditingController();
  final _loginPassword = TextEditingController();
  final _displayName = TextEditingController();
  final _username = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _passwordAgain = TextEditingController();

  var _nameState = _NameState.idle;
  Timer? _nameDebounce;
  var _nameRequest = 0;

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
    _username.addListener(_onUsernameChanged);
    _password.addListener(() => setState(() {}));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (context.reduceMotion) {
      _loop.value = 0.44;
    } else {
      _loop.repeat();
    }
  }

  @override
  void dispose() {
    _nameDebounce?.cancel();
    _enter.dispose();
    _loop.dispose();
    for (final c in [
      _identifier,
      _loginPassword,
      _displayName,
      _username,
      _email,
      _password,
      _passwordAgain,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  // --- Kullanıcı adı müsaitliği -----------------------------------------

  String _lastCheckedName = '';

  void _onUsernameChanged() {
    final name = normalizeUsername(_username.text);
    if (name == _lastCheckedName) return;
    _lastCheckedName = name;
    _nameDebounce?.cancel();
    if (name.isEmpty) {
      setState(() => _nameState = _NameState.idle);
      return;
    }
    if (validateUsername(name) != null) {
      setState(() => _nameState = _NameState.invalid);
      return;
    }
    setState(() => _nameState = _NameState.checking);
    _nameDebounce = Timer(const Duration(milliseconds: 450), () async {
      final request = ++_nameRequest;
      final available = await widget.authService.isUsernameAvailable(name);
      // Bu arada kullanıcı yazmaya devam ettiyse eski cevabı at.
      if (!mounted || request != _nameRequest) return;
      setState(() {
        _nameState = switch (available) {
          true => _NameState.available,
          false => _NameState.taken,
          null => _NameState.unknown,
        };
      });
    });
  }

  // --- Eylemler -----------------------------------------------------------

  void _fail(String message) {
    HapticFeedback.mediumImpact();
    setState(() {
      _error = message;
      _notice = null;
      _shake++;
    });
  }

  void _switchMode(_Mode mode) {
    if (_mode == mode || _busy != _Busy.none) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _mode = mode;
      _error = null;
    });
  }

  Future<void> _run(_Busy kind, Future<void> Function() action) async {
    if (_busy != _Busy.none) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = kind;
      _error = null;
    });
    try {
      await action();
    } on AuthFailure catch (failure) {
      if (mounted) _fail(failure.message);
    } catch (_) {
      if (mounted) _fail('Bağlantı kurulamadı. İnternetini kontrol et.');
    } finally {
      if (mounted) setState(() => _busy = _Busy.none);
    }
  }

  Future<void> _login() async {
    if (!(_loginForm.currentState?.validate() ?? false)) {
      HapticFeedback.selectionClick();
      return;
    }
    await _run(_Busy.password, () async {
      await widget.authService.signInWithPassword(
        identifier: _identifier.text,
        password: _loginPassword.text,
      );
      // Oturum açılınca AuthGate bu ekranı kendisi kaldırır.
    });
  }

  Future<void> _register() async {
    if (!(_registerForm.currentState?.validate() ?? false)) {
      HapticFeedback.selectionClick();
      return;
    }
    if (_nameState == _NameState.taken) {
      _fail('Bu kullanıcı adı alınmış. Başka bir ad dene.');
      return;
    }
    await _run(_Busy.password, () async {
      final signedIn = await widget.authService.signUp(
        email: _email.text,
        password: _password.text,
        username: _username.text,
        displayName: _displayName.text,
      );
      if (signedIn || !mounted) return;
      // E-posta doğrulaması açık: giriş sekmesine dön, adresi hazır yaz.
      setState(() {
        _mode = _Mode.login;
        _identifier.text = _email.text.trim();
        _loginPassword.clear();
        _notice =
            'Hesabın oluşturuldu. E-postana gelen bağlantıya tıkla, '
            'sonra buradan giriş yap.';
      });
    });
  }

  Future<void> _googleSignIn() async {
    await _run(_Busy.google, () async {
      final signIn = widget.onGoogleSignIn;
      if (signIn != null) {
        await signIn();
      } else {
        await widget.authService.signInWithGoogle();
      }
    });
  }

  Future<void> _forgotPassword() async {
    final prefill = looksLikeEmail(_identifier.text) ? _identifier.text : '';
    final sent = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _ResetSheet(
        initialEmail: prefill,
        authService: widget.authService,
      ),
    );
    if (sent == true && mounted) {
      setState(() {
        _error = null;
        _notice =
            'Bu adres kayıtlıysa şifre sıfırlama bağlantısı gönderildi. '
            'Gelen kutunu ve spam klasörünü kontrol et.';
      });
    }
  }

  // --- Çizim --------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final text = Theme.of(context).textTheme;
    final reduce = context.reduceMotion;

    return Scaffold(
      backgroundColor: palette.scaffold,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Döngü başa sararken sahne kısa bir an kararır.
          AnimatedBuilder(
            animation: _loop,
            builder: (context, child) {
              final t = _loop.value;
              final fade =
                  (t / 0.03).clamp(0.0, 1.0) * ((1 - t) / 0.05).clamp(0.0, 1.0);
              return Opacity(opacity: fade, child: child);
            },
            child: MatchScene(progress: _loop),
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: const [0, 0.18, 0.45, 1],
                colors: [
                  palette.scaffold.withValues(alpha: 0.45),
                  palette.scaffold.withValues(alpha: 0),
                  palette.scaffold.withValues(alpha: 0.2),
                  palette.scaffold.withValues(alpha: 0.94),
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
                  padding: const EdgeInsets.fromLTRB(16, 24, 16, 24),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 440),
                    child: _Shake(
                      trigger: _shake,
                      enabled: !reduce,
                      child: _GlassPanel(
                        child: AutofillGroup(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                'Halı Saha Kampüsü',
                                textAlign: TextAlign.center,
                                style: text.headlineMedium,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Saha, maç ve kadroyu tek yerden planla.',
                                textAlign: TextAlign.center,
                                style: text.bodyMedium,
                              ),
                              const SizedBox(height: 20),
                              _ModeSwitch(
                                mode: _mode,
                                onChanged: _switchMode,
                              ),
                              const SizedBox(height: 18),
                              _Banner(error: _error, notice: _notice),
                              // İki form da hep ağaçta durur, yalnızca biri
                              // görünür; yükseklik aradaki farka yumuşakça uyar.
                              AnimatedCrossFade(
                                duration: reduce
                                    ? Duration.zero
                                    : AppMotion.slow,
                                firstCurve: AppMotion.enter,
                                secondCurve: AppMotion.enter,
                                sizeCurve: AppMotion.move,
                                alignment: Alignment.topCenter,
                                crossFadeState: _mode == _Mode.login
                                    ? CrossFadeState.showFirst
                                    : CrossFadeState.showSecond,
                                firstChild: _loginFields(context),
                                secondChild: _registerFields(context),
                              ),
                              const SizedBox(height: 16),
                              const _OrDivider(),
                              const SizedBox(height: 16),
                              _GoogleButton(
                                busy: _busy == _Busy.google,
                                enabled: _busy == _Busy.none,
                                onPressed: _googleSignIn,
                              ),
                            ],
                          ),
                        ),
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

  Widget _loginFields(BuildContext context) {
    final palette = context.palette;
    final busy = _busy == _Busy.password;
    return Form(
      key: _loginForm,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            controller: _identifier,
            enabled: !busy,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            autocorrect: false,
            autofillHints: const [AutofillHints.username, AutofillHints.email],
            decoration: const InputDecoration(
              labelText: 'E-posta veya kullanıcı adı',
              prefixIcon: Icon(Icons.person_outline_rounded),
            ),
            validator: validateIdentifier,
          ),
          const SizedBox(height: 12),
          _PasswordField(
            controller: _loginPassword,
            label: 'Şifre',
            enabled: !busy,
            autofill: AutofillHints.password,
            action: TextInputAction.done,
            onSubmitted: (_) => _login(),
            validator: (value) =>
                (value ?? '').isEmpty ? 'Şifreni yaz.' : null,
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: busy ? null : _forgotPassword,
              style: TextButton.styleFrom(
                foregroundColor: palette.textSoft,
                visualDensity: VisualDensity.compact,
              ),
              child: const Text('Şifremi unuttum'),
            ),
          ),
          const SizedBox(height: 4),
          _PrimaryButton(
            label: 'Giriş yap',
            busyLabel: 'Giriş yapılıyor...',
            busy: busy,
            enabled: _busy == _Busy.none,
            onPressed: _login,
          ),
        ],
      ),
    );
  }

  Widget _registerFields(BuildContext context) {
    final busy = _busy == _Busy.password;
    return Form(
      key: _registerForm,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            controller: _displayName,
            enabled: !busy,
            textInputAction: TextInputAction.next,
            textCapitalization: TextCapitalization.words,
            autofillHints: const [AutofillHints.name],
            decoration: const InputDecoration(
              labelText: 'Ad soyad',
              prefixIcon: Icon(Icons.badge_outlined),
            ),
            validator: validateDisplayName,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _username,
            enabled: !busy,
            textInputAction: TextInputAction.next,
            autocorrect: false,
            autofillHints: const [AutofillHints.newUsername],
            inputFormatters: [
              FilteringTextInputFormatter.deny(RegExp(r'\s')),
              LengthLimitingTextInputFormatter(21),
            ],
            decoration: InputDecoration(
              labelText: 'Kullanıcı adı',
              prefixIcon: const Icon(Icons.alternate_email_rounded),
              suffixIcon: _NameStatusIcon(state: _nameState),
              helperText: _nameHelper(),
            ),
            validator: (value) {
              final error = validateUsername(value);
              if (error != null) return error;
              if (_nameState == _NameState.taken) {
                return 'Bu kullanıcı adı alınmış.';
              }
              return null;
            },
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _email,
            enabled: !busy,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            autocorrect: false,
            autofillHints: const [AutofillHints.email],
            decoration: const InputDecoration(
              labelText: 'E-posta',
              prefixIcon: Icon(Icons.mail_outline_rounded),
            ),
            validator: validateEmail,
          ),
          const SizedBox(height: 12),
          _PasswordField(
            controller: _password,
            label: 'Şifre',
            enabled: !busy,
            autofill: AutofillHints.newPassword,
            action: TextInputAction.next,
            validator: validatePassword,
          ),
          const SizedBox(height: 8),
          _StrengthMeter(value: _password.text),
          const SizedBox(height: 12),
          _PasswordField(
            controller: _passwordAgain,
            label: 'Şifre (tekrar)',
            enabled: !busy,
            autofill: AutofillHints.newPassword,
            action: TextInputAction.done,
            onSubmitted: (_) => _register(),
            validator: (value) =>
                value != _password.text ? 'Şifreler aynı değil.' : null,
          ),
          const SizedBox(height: 18),
          _PrimaryButton(
            label: 'Hesap oluştur',
            busyLabel: 'Hesap oluşturuluyor...',
            busy: busy,
            enabled: _busy == _Busy.none,
            onPressed: _register,
          ),
        ],
      ),
    );
  }

  String? _nameHelper() => switch (_nameState) {
    _NameState.available => 'Bu ad boşta.',
    _NameState.checking => 'Kontrol ediliyor...',
    _NameState.unknown => 'Şu an kontrol edilemedi; kayıtta denenecek.',
    _ => null,
  };
}

// --- Parçalar ---------------------------------------------------------------

/// "Giriş yap / Kayıt ol" geçişi. Seçili tarafın arkasında bir hap kayar.
class _ModeSwitch extends StatelessWidget {
  const _ModeSwitch({required this.mode, required this.onChanged});

  final _Mode mode;
  final ValueChanged<_Mode> onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final duration = context.reduceMotion ? Duration.zero : AppMotion.medium;
    final login = mode == _Mode.login;

    Widget option(_Mode value, String label) {
      final selected = mode == value;
      return Expanded(
        child: Semantics(
          button: true,
          selected: selected,
          child: InkWell(
            borderRadius: BorderRadius.circular(AppTheme.controlRadius),
            onTap: () => onChanged(value),
            child: Center(
              child: AnimatedDefaultTextStyle(
                duration: duration,
                style: TextStyle(
                  fontFamily: AppTheme.bodyFont,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: selected ? palette.onMint : palette.textSoft,
                ),
                child: Text(label),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      height: 46,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: palette.scaffold.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(AppTheme.controlRadius + 4),
        border: Border.all(color: palette.line),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          AnimatedAlign(
            duration: duration,
            curve: AppMotion.move,
            alignment: login ? Alignment.centerLeft : Alignment.centerRight,
            child: FractionallySizedBox(
              widthFactor: 0.5,
              heightFactor: 1,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: palette.mint,
                  borderRadius: BorderRadius.circular(AppTheme.controlRadius),
                ),
              ),
            ),
          ),
          Row(
            children: [
              option(_Mode.login, 'Giriş yap'),
              option(_Mode.register, 'Kayıt ol'),
            ],
          ),
        ],
      ),
    );
  }
}

/// Hata (kırmızı) ya da bilgi (yeşil) şeridi; yoksa yer kaplamaz.
class _Banner extends StatelessWidget {
  const _Banner({this.error, this.notice});

  final String? error;
  final String? notice;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final message = error ?? notice;
    final isError = error != null;
    final color = isError ? palette.danger : palette.mint;
    final duration = context.reduceMotion ? Duration.zero : AppMotion.medium;
    return AnimatedSize(
      duration: duration,
      curve: AppMotion.move,
      child: AnimatedSwitcher(
        duration: duration,
        child: message == null
            ? const SizedBox(width: double.infinity)
            : Padding(
                key: ValueKey(message),
                padding: const EdgeInsets.only(bottom: 14),
                child: Semantics(
                  liveRegion: true,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(
                        AppTheme.controlRadius,
                      ),
                      border: Border.all(color: color.withValues(alpha: 0.45)),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          isError
                              ? Icons.error_outline_rounded
                              : Icons.mark_email_read_outlined,
                          size: 20,
                          color: color,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            message,
                            style: TextStyle(
                              color: palette.text,
                              fontSize: 13.5,
                              height: 1.35,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}

class _PasswordField extends StatefulWidget {
  const _PasswordField({
    required this.controller,
    required this.label,
    required this.enabled,
    required this.autofill,
    required this.action,
    this.validator,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final String label;
  final bool enabled;
  final String autofill;
  final TextInputAction action;
  final FormFieldValidator<String>? validator;
  final ValueChanged<String>? onSubmitted;

  @override
  State<_PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<_PasswordField> {
  var _hidden = true;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: widget.controller,
      enabled: widget.enabled,
      obscureText: _hidden,
      enableSuggestions: false,
      autocorrect: false,
      textInputAction: widget.action,
      autofillHints: [widget.autofill],
      onFieldSubmitted: widget.onSubmitted,
      validator: widget.validator,
      decoration: InputDecoration(
        labelText: widget.label,
        prefixIcon: const Icon(Icons.lock_outline_rounded),
        suffixIcon: IconButton(
          tooltip: _hidden ? 'Şifreyi göster' : 'Şifreyi gizle',
          onPressed: () => setState(() => _hidden = !_hidden),
          icon: AnimatedSwitcher(
            duration: context.reduceMotion ? Duration.zero : AppMotion.fast,
            transitionBuilder: (child, animation) =>
                ScaleTransition(scale: animation, child: child),
            child: Icon(
              _hidden
                  ? Icons.visibility_outlined
                  : Icons.visibility_off_outlined,
              key: ValueKey(_hidden),
            ),
          ),
        ),
      ),
    );
  }
}

/// Dört çentikli şifre gücü göstergesi.
class _StrengthMeter extends StatelessWidget {
  const _StrengthMeter({required this.value});

  final String value;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final score = passwordStrength(value);
    final colors = [
      palette.line,
      palette.danger,
      palette.gold,
      palette.turf,
      palette.mint,
    ];
    final duration = context.reduceMotion ? Duration.zero : AppMotion.medium;
    return Semantics(
      label: 'Şifre gücü: ${passwordStrengthLabels[score]}',
      excludeSemantics: true,
      child: Row(
        children: [
          for (var i = 0; i < 4; i++) ...[
            if (i > 0) const SizedBox(width: 4),
            Expanded(
              child: AnimatedContainer(
                duration: duration,
                curve: AppMotion.enter,
                height: 5,
                decoration: BoxDecoration(
                  color: i < score ? colors[score] : palette.line,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
          ],
          const SizedBox(width: 10),
          SizedBox(
            width: 64,
            child: Text(
              value.isEmpty ? '' : passwordStrengthLabels[score],
              textAlign: TextAlign.end,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: value.isEmpty ? palette.muted : colors[score],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NameStatusIcon extends StatelessWidget {
  const _NameStatusIcon({required this.state});

  final _NameState state;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final Widget icon = switch (state) {
      _NameState.checking => const Padding(
        padding: EdgeInsets.all(14),
        child: SizedBox.square(
          dimension: 18,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      ),
      _NameState.available => Icon(
        Icons.check_circle_rounded,
        color: palette.mint,
      ),
      _NameState.taken || _NameState.invalid => Icon(
        Icons.cancel_rounded,
        color: palette.danger,
      ),
      _NameState.unknown => Icon(Icons.help_outline_rounded, color: palette.muted),
      _NameState.idle => const SizedBox.shrink(),
    };
    return AnimatedSwitcher(
      duration: context.reduceMotion ? Duration.zero : AppMotion.fast,
      transitionBuilder: (child, animation) =>
          ScaleTransition(scale: animation, child: child),
      child: KeyedSubtree(key: ValueKey(state), child: icon),
    );
  }
}

class _PrimaryButton extends StatelessWidget {
  const _PrimaryButton({
    required this.label,
    required this.busyLabel,
    required this.busy,
    required this.enabled,
    required this.onPressed,
  });

  final String label;
  final String busyLabel;
  final bool busy;
  final bool enabled;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return FilledButton(
      onPressed: enabled ? onPressed : null,
      style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
      child: AnimatedSwitcher(
        duration: context.reduceMotion ? Duration.zero : AppMotion.fast,
        child: busy
            ? Row(
                key: const ValueKey('busy'),
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: palette.muted,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(busyLabel),
                ],
              )
            : Text(label, key: const ValueKey('idle')),
      ),
    );
  }
}

class _GoogleButton extends StatelessWidget {
  const _GoogleButton({
    required this.busy,
    required this.enabled,
    required this.onPressed,
  });

  final bool busy;
  final bool enabled;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return OutlinedButton(
      onPressed: enabled ? onPressed : null,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(50),
        backgroundColor: palette.scaffold.withValues(alpha: 0.35),
        side: BorderSide(color: palette.chalk.withValues(alpha: 0.22)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (busy)
            SizedBox.square(
              dimension: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: palette.text,
              ),
            )
          else
            const _GoogleMark(),
          const SizedBox(width: 12),
          Text(busy ? 'Google açılıyor...' : 'Google ile devam et'),
        ],
      ),
    );
  }
}

/// Dört renkli "G" yerine sade, beyaz zeminde renkli harf.
class _GoogleMark extends StatelessWidget {
  const _GoogleMark();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 22,
      height: 22,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
      ),
      child: const Text(
        'G',
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w800,
          color: Color(0xFF4285F4),
          height: 1,
        ),
      ),
    );
  }
}

class _OrDivider extends StatelessWidget {
  const _OrDivider();

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final line = Expanded(
      child: Container(height: 1, color: palette.chalk.withValues(alpha: 0.14)),
    );
    return Row(
      children: [
        line,
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(
            'veya',
            style: TextStyle(color: palette.muted, fontSize: 13),
          ),
        ),
        line,
      ],
    );
  }
}

/// Hata olunca içeriği yatayda kısa bir an sallar.
class _Shake extends StatelessWidget {
  const _Shake({
    required this.trigger,
    required this.enabled,
    required this.child,
  });

  final int trigger;
  final bool enabled;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!enabled || trigger == 0) return child;
    return TweenAnimationBuilder<double>(
      key: ValueKey(trigger),
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 420),
      builder: (context, t, child) => Transform.translate(
        offset: Offset(math.sin(t * math.pi * 5) * 9 * (1 - t), 0),
        child: child,
      ),
      child: child,
    );
  }
}

/// Arkasını bulanıklaştıran yarı saydam panel.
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
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: palette.surface.withValues(alpha: 0.68),
            borderRadius: radius,
            border: Border.all(color: palette.chalk.withValues(alpha: 0.12)),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 24, 22, 22),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// "Şifremi unuttum" alt sayfası.
class _ResetSheet extends StatefulWidget {
  const _ResetSheet({required this.initialEmail, required this.authService});

  final String initialEmail;
  final SupabaseAuthService authService;

  @override
  State<_ResetSheet> createState() => _ResetSheetState();
}

class _ResetSheetState extends State<_ResetSheet> {
  late final _email = TextEditingController(text: widget.initialEmail);
  final _form = GlobalKey<FormState>();
  var _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (!(_form.currentState?.validate() ?? false)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.authService.sendPasswordReset(_email.text);
      if (mounted) Navigator.of(context).pop(true);
    } on AuthFailure catch (failure) {
      if (mounted) setState(() => _error = failure.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Bağlantı kurulamadı. Tekrar dene.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        24,
        4,
        24,
        24 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Şifreni sıfırla', style: text.headlineSmall),
            const SizedBox(height: 6),
            Text(
              'Hesabının e-posta adresini yaz; yeni şifre belirlemen için '
              'bir bağlantı gönderelim.',
              style: text.bodyMedium,
            ),
            const SizedBox(height: 18),
            TextFormField(
              controller: _email,
              autofocus: widget.initialEmail.isEmpty,
              enabled: !_busy,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              textInputAction: TextInputAction.send,
              onFieldSubmitted: (_) => _send(),
              decoration: InputDecoration(
                labelText: 'E-posta',
                prefixIcon: const Icon(Icons.mail_outline_rounded),
                errorText: _error,
              ),
              validator: validateEmail,
            ),
            const SizedBox(height: 18),
            _PrimaryButton(
              label: 'Bağlantı gönder',
              busyLabel: 'Gönderiliyor...',
              busy: _busy,
              enabled: !_busy,
              onPressed: _send,
            ),
          ],
        ),
      ),
    );
  }
}
