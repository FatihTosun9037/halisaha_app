import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../utils/credentials.dart';
import 'supabase_auth_service.dart';

/// Şifre sıfırlama bağlantısıyla gelen kullanıcının yeni şifre belirlediği
/// ekran. Kaydedince [onDone] çağrılır ve uygulama açılır.
class NewPasswordScreen extends StatefulWidget {
  const NewPasswordScreen({
    super.key,
    required this.onDone,
    this.authService = const SupabaseAuthService(),
  });

  final VoidCallback onDone;
  final SupabaseAuthService authService;

  @override
  State<NewPasswordScreen> createState() => _NewPasswordScreenState();
}

class _NewPasswordScreenState extends State<NewPasswordScreen> {
  final _form = GlobalKey<FormState>();
  final _password = TextEditingController();
  final _again = TextEditingController();
  var _hidden = true;
  var _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _password.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _password.dispose();
    _again.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_form.currentState?.validate() ?? false)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.authService.updatePassword(_password.text);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Yeni şifren kaydedildi.')),
      );
      widget.onDone();
    } on AuthFailure catch (failure) {
      if (mounted) setState(() => _error = failure.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Bağlantı kurulamadı. Tekrar dene.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final text = Theme.of(context).textTheme;
    final score = passwordStrength(_password.text);

    InputDecoration decoration(String label) => InputDecoration(
      labelText: label,
      prefixIcon: const Icon(Icons.lock_outline_rounded),
      suffixIcon: IconButton(
        tooltip: _hidden ? 'Şifreyi göster' : 'Şifreyi gizle',
        onPressed: () => setState(() => _hidden = !_hidden),
        icon: Icon(
          _hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined,
        ),
      ),
    );

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Form(
                key: _form,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Icon(Icons.key_rounded, size: 44, color: palette.mint),
                    const SizedBox(height: 14),
                    Text(
                      'Yeni şifre belirle',
                      textAlign: TextAlign.center,
                      style: text.headlineMedium,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Bundan sonra bu şifreyle giriş yapacaksın.',
                      textAlign: TextAlign.center,
                      style: text.bodyMedium,
                    ),
                    const SizedBox(height: 24),
                    TextFormField(
                      controller: _password,
                      enabled: !_busy,
                      obscureText: _hidden,
                      autofillHints: const [AutofillHints.newPassword],
                      textInputAction: TextInputAction.next,
                      decoration: decoration('Yeni şifre'),
                      validator: validatePassword,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _password.text.isEmpty
                          ? 'En az 8 karakter, bir harf ve bir rakam.'
                          : 'Şifre gücü: ${passwordStrengthLabels[score]}',
                      style: text.bodySmall,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _again,
                      enabled: !_busy,
                      obscureText: _hidden,
                      autofillHints: const [AutofillHints.newPassword],
                      textInputAction: TextInputAction.done,
                      onFieldSubmitted: (_) => _save(),
                      decoration: decoration('Yeni şifre (tekrar)'),
                      validator: (value) =>
                          value != _password.text ? 'Şifreler aynı değil.' : null,
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        _error!,
                        style: text.bodyMedium?.copyWith(color: palette.danger),
                      ),
                    ],
                    const SizedBox(height: 20),
                    FilledButton(
                      onPressed: _busy ? null : _save,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(52),
                      ),
                      child: Text(_busy ? 'Kaydediliyor...' : 'Şifreyi kaydet'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
