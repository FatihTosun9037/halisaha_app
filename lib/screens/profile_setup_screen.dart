import 'package:material_ui/material_ui.dart';

import '../data/repository_exception.dart';
import '../models/player_position.dart';
import '../models/player_profile.dart';
import '../theme/app_theme.dart';
import '../widgets/pitch_badge.dart';
import '../utils/phone_number.dart';
import '../widgets/player_position_field.dart';

class ProfileSetupScreen extends StatefulWidget {
  const ProfileSetupScreen({
    super.key,
    required this.profile,
    required this.onSave,
    this.onSignOut,
  });

  final PlayerProfile profile;
  final Future<void> Function({
    required String displayName,
    required String location,
    required String position,
    required String phoneNumber,
  })
  onSave;
  final Future<void> Function()? onSignOut;

  @override
  State<ProfileSetupScreen> createState() => _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends State<ProfileSetupScreen> {
  late final TextEditingController _nameController;
  late final TextEditingController _locationController;
  late final TextEditingController _phoneController;
  String? _position;
  String? _nameError;
  String? _positionError;
  String? _phoneError;
  var _saving = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.profile.displayName);
    _locationController = TextEditingController(
      text: widget.profile.location ?? '',
    );
    _phoneController = TextEditingController(
      text: widget.profile.phoneNumber ?? '',
    );
    _position = isPlayerPosition(widget.profile.position)
        ? widget.profile.position
        : null;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _locationController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final displayName = _nameController.text.trim();
    final location = _locationController.text.trim();
    final phoneNumber = _phoneController.text.trim();
    final position = _position;
    final message = _validationMessage(
      displayName: displayName,
      position: position,
      phoneNumber: phoneNumber,
    );
    setState(() {
      _nameError = displayName.length < 2 ? 'Ad en az 2 karakter olmalı.' : null;
      _positionError = isPlayerPosition(position)
          ? null
          : 'Listeden bir mevki seçin.';
      _phoneError = normalizePhoneNumber(phoneNumber) == null
          ? 'Geçerli bir numara girin. Örnek: 05123456789.'
          : null;
    });
    if (message != null) return;

    setState(() => _saving = true);
    try {
      await widget.onSave(
        displayName: displayName,
        location: location,
        position: position!,
        phoneNumber: phoneNumber,
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(userVisibleError(error))));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Center(child: PitchBadge(size: 72)),
                    const SizedBox(height: 16),
                    Text(
                      'Profilini tamamla',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: context.palette.text,
                        fontSize: 28,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Maçlara katılmadan önce adını, mevkini ve telefonunu kaydet.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: context.palette.textSoft, fontSize: 16),
                    ),
                    const SizedBox(height: 28),
                    TextField(
                      controller: _nameController,
                      textInputAction: TextInputAction.next,
                      decoration: InputDecoration(
                        labelText: 'Ad',
                        errorText: _nameError,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _locationController,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: 'Konum (isteğe bağlı)',
                        hintText: 'Kampüs veya ilçe',
                      ),
                    ),
                    const SizedBox(height: 12),
                    PlayerPositionField(
                      value: _position,
                      onChanged: (value) => setState(() {
                        _position = value;
                        _positionError = null;
                      }),
                    ),
                    if (_positionError != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 6, left: 12),
                        child: Text(
                          _positionError!,
                          style: TextStyle(
                            color: context.palette.danger,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _phoneController,
                      keyboardType: TextInputType.phone,
                      decoration: InputDecoration(
                        labelText: 'Telefon numarası',
                        hintText: '05xx xxx xx xx',
                        errorText: _phoneError,
                      ),
                    ),
                    const SizedBox(height: 24),
                    FilledButton(
                      onPressed: _saving ? null : _save,
                      child: Text(_saving ? 'Kaydediliyor...' : 'Devam et'),
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: _saving ? null : widget.onSignOut,
                      child: const Text('Çıkış yap'),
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

String? _validationMessage({
  required String displayName,
  required String? position,
  required String phoneNumber,
}) {
  if (displayName.length < 2) return 'Ad en az 2 karakter olmalı.';
  if (!isPlayerPosition(position)) return 'Listeden bir mevki seçin.';
  if (normalizePhoneNumber(phoneNumber) == null) {
    return 'Geçerli bir numara girin. Örnek: 05123456789.';
  }
  return null;
}
