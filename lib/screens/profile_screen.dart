import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../auth/supabase_auth_service.dart';
import '../data/profile_repository.dart';
import '../data/repository_exception.dart';
import '../models/player_position.dart';
import '../models/player_profile.dart';
import '../theme/app_theme.dart';
import '../utils/phone_number.dart';
import '../widgets/async_body.dart';
import '../widgets/design_system.dart';
import '../widgets/player_position_field.dart';
import '../widgets/rise_in.dart';
import '../widgets/list_group.dart';
import '../widgets/scoreboard.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, this.repository});

  final ProfileRepository? repository;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late final ProfileRepository _repository;
  PlayerProfile? _profile;
  String? _error;
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? ProfileRepository();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final profile = await _repository.fetchCurrent();
      if (!mounted) return;
      setState(() {
        _profile = profile;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = userVisibleError(error);
        _loading = false;
      });
    }
  }

  Future<void> _edit() async {
    final profile = _profile;
    if (profile == null) return;

    final draft = await showModalBottomSheet<_ProfileEditDraft>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.palette.surface,
      builder: (_) => _ProfileEditSheet(profile: profile),
    );

    if (draft == null || !mounted) return;

    setState(() => _saving = true);
    try {
      await _repository.updateCurrent(
        displayName: draft.displayName,
        location: draft.location,
        position: draft.position,
        phoneNumber: draft.phoneNumber,
        phoneVisibility: draft.phoneVisibility,
      );
      await _load();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(userVisibleError(error))));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _setDiscoverable(bool value) async {
    final profile = _profile;
    if (profile == null) return;
    setState(() => _profile = profile.copyWith(isDiscoverable: value));
    try {
      await _repository.setDiscoverable(value);
    } catch (error) {
      if (!mounted) return;
      setState(() => _profile = profile);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(userVisibleError(error))));
    }
  }

  Future<void> _signOut() async {
    final confirmed = await confirmAction(
      context,
      title: 'Çıkış yapılsın mı?',
      message: 'Hesabına tekrar Google ile dönebilirsin.',
      confirmLabel: 'Çıkış yap',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    try {
      await const SupabaseAuthService().signOut();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Oturum kapatılamadı.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final email = Supabase.instance.client.auth.currentUser?.email;

    return Column(
      children: [
        Expanded(
          child: AsyncBody(
            isLoading: _loading || _saving,
            errorMessage: _error,
            isEmpty: _profile == null,
            emptyIcon: Icons.person_outline,
            emptyMessage: 'Profil henüz oluşmadı. Çıkış yapıp Google ile yeniden deneyin.',
            onRetry: _load,
            child: _profile == null
                ? const SizedBox.shrink()
                : ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      RiseIn(index: 0, child: _PlayerCard(profile: _profile!)),
                      const SizedBox(height: 12),
                      RiseIn(
                        index: 1,
                        child: FilledButton.icon(
                          onPressed: _edit,
                          icon: const Icon(Icons.edit_outlined),
                          label: const Text('Profili düzenle'),
                        ),
                      ),
                      const SizedBox(height: 20),
                      const SectionLabel('Hesap'),
                      RiseIn(
                        index: 2,
                        child: Column(
                          children: [
                            GroupedRow(
                              index: 0,
                              count: 3,
                              onTap: _edit,
                              child: ListRow(
                                leading: const _SettingIcon(Icons.call_outlined),
                                title: _profile!.phoneNumber ?? 'Telefon eklenmedi',
                                subtitle:
                                    'Görünürlük: ${phoneVisibilityLabel(_profile!.phoneVisibility)}',
                                trailing: Icon(
                                  Icons.chevron_right,
                                  color: context.palette.muted,
                                ),
                              ),
                            ),
                            GroupedRow(
                              index: 1,
                              count: 3,
                              onTap: () => _setDiscoverable(
                                !_profile!.isDiscoverable,
                              ),
                              child: ListRow(
                                leading: const _SettingIcon(
                                  Icons.person_search_outlined,
                                ),
                                title: 'Beni bulabilsinler',
                                subtitle:
                                    'Organizatörler boş pozisyon için seni arayabilir.',
                                trailing: Switch(
                                  value: _profile!.isDiscoverable,
                                  onChanged: _setDiscoverable,
                                ),
                              ),
                            ),
                            GroupedRow(
                              index: 2,
                              count: 3,
                              child: ListRow(
                                leading: const _SettingIcon(Icons.mail_outline),
                                title: email ?? 'E-posta yok',
                                subtitle: 'Google hesabı',
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _signOut,
              icon: const Icon(Icons.logout),
              label: const Text('Çıkış yap'),
            ),
          ),
        ),
      ],
    );
  }
}

/// Uygulama temasından bağımsız, her zaman gece renklerinde.
final ThemeData _nightTheme = AppTheme.dark;

/// Oyuncu kartı: avatar, ad, mevki ve skorbord rakamlarıyla istatistikler.
class _PlayerCard extends StatelessWidget {
  const _PlayerCard({required this.profile});

  final PlayerProfile profile;

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: _nightTheme,
      child: Builder(
        builder: (context) {
          final palette = context.palette;
          final text = Theme.of(context).textTheme;
          final position = profile.position?.trim() ?? '';
          final location = profile.location?.trim() ?? '';
          return Container(
            decoration: BoxDecoration(
              color: palette.surface,
              borderRadius: BorderRadius.circular(AppTheme.panelRadius),
              border: Border.all(color: palette.line),
            ),
            clipBehavior: Clip.antiAlias,
            child: CustomPaint(
              painter: PitchLinesPainter(
                color: palette.chalk.withValues(alpha: 0.06),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: palette.gold, width: 2),
                      ),
                      child: PersonAvatar(
                        name: profile.displayName,
                        url: profile.avatarUrl,
                        size: 76,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      profile.displayName,
                      textAlign: TextAlign.center,
                      style: text.headlineSmall,
                    ),
                    if (location.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.place_outlined,
                            size: 15,
                            color: palette.muted,
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              location,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: text.bodyMedium,
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 18),
                    Container(height: 1, color: palette.line),
                    const SizedBox(height: 14),
                    IntrinsicHeight(
                      child: Row(
                        children: [
                          _Stat(
                            value: '${profile.matchesPlayed}',
                            label: 'Maç',
                          ),
                          VerticalDivider(color: palette.line, width: 1),
                          _Stat(
                            value: profile.rating > 0
                                ? profile.rating.toStringAsFixed(1)
                                : '–',
                            label: 'Puan',
                            color: palette.gold,
                          ),
                          VerticalDivider(color: palette.line, width: 1),
                          _Stat(
                            value: position.isEmpty ? '–' : position,
                            label: 'Mevki',
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label, this.color});

  final String value;
  final String label;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Expanded(
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              maxLines: 1,
              style: TextStyle(
                fontFamily: AppTheme.displayFont,
                fontSize: 28,
                fontWeight: FontWeight.w700,
                height: 1.05,
                color: color ?? palette.text,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(label, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }
}

class _SettingIcon extends StatelessWidget {
  const _SettingIcon(this.icon);

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: palette.mintSoft,
        borderRadius: BorderRadius.circular(AppTheme.controlRadius),
      ),
      child: Icon(icon, size: 20, color: palette.mint),
    );
  }
}

class _ProfileEditDraft {
  const _ProfileEditDraft({
    required this.displayName,
    required this.location,
    required this.position,
    required this.phoneNumber,
    required this.phoneVisibility,
  });

  final String displayName;
  final String location;
  final String position;
  final String phoneNumber;
  final String phoneVisibility;
}

class _ProfileEditSheet extends StatefulWidget {
  const _ProfileEditSheet({required this.profile});

  final PlayerProfile profile;

  @override
  State<_ProfileEditSheet> createState() => _ProfileEditSheetState();
}

class _ProfileEditSheetState extends State<_ProfileEditSheet> {
  late final TextEditingController _nameController;
  late final TextEditingController _locationController;
  late final TextEditingController _phoneController;
  String? _position;
  late String _phoneVisibility;
  String? _nameError;
  String? _positionError;
  String? _phoneError;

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
    _phoneVisibility =
        const {
          'hidden',
          'organizer',
          'match',
        }.contains(widget.profile.phoneVisibility)
        ? widget.profile.phoneVisibility
        : 'match';
  }

  @override
  void dispose() {
    _nameController.dispose();
    _locationController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  void _save() {
    final displayName = _nameController.text.trim();
    final location = _locationController.text.trim();
    final phoneNumber = _phoneController.text.trim();
    final position = _position;
    final nameError = displayName.length < 2
        ? 'Ad en az 2 karakter olmalı.'
        : null;
    final positionError = isPlayerPosition(position)
        ? null
        : 'Listeden bir mevki seçin.';
    final phoneError = normalizePhoneNumber(phoneNumber) == null
        ? 'Geçerli bir numara girin. Örnek: 05123456789.'
        : null;
    setState(() {
      _nameError = nameError;
      _positionError = positionError;
      _phoneError = phoneError;
    });
    if (nameError != null || positionError != null || phoneError != null) {
      return;
    }

    final draft = _ProfileEditDraft(
      displayName: displayName,
      location: location,
      position: position!,
      phoneNumber: phoneNumber,
      phoneVisibility: _phoneVisibility,
    );
    FocusScope.of(context).unfocus();
    Navigator.of(context).pop(draft);
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 16,
          bottom: MediaQuery.viewInsetsOf(context).bottom + 16,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Profili düzenle',
                style: TextStyle(
                  color: context.palette.text,
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _nameController,
                decoration: InputDecoration(
                  labelText: 'Ad',
                  errorText: _nameError,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _locationController,
                decoration: const InputDecoration(labelText: 'Konum'),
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
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                key: ValueKey('visibility-$_phoneVisibility'),
                initialValue: _phoneVisibility,
                decoration: const InputDecoration(
                  labelText: 'Numara görünürlüğü',
                ),
                items: const [
                  DropdownMenuItem(value: 'hidden', child: Text('Gizli')),
                  DropdownMenuItem(
                    value: 'organizer',
                    child: Text('Yalnız organizatör'),
                  ),
                  DropdownMenuItem(
                    value: 'match',
                    child: Text('Maçtaki herkes'),
                  ),
                ],
                onChanged: (value) {
                  if (value == null) return;
                  setState(() => _phoneVisibility = value);
                },
              ),
              const SizedBox(height: 16),
              FilledButton(onPressed: _save, child: const Text('Kaydet')),
            ],
          ),
        ),
      ),
    );
  }
}

String phoneVisibilityLabel(String? value) {
  return switch (value) {
    'hidden' => 'gizli',
    'organizer' => 'yalnız organizatör',
    _ => 'maçtaki herkes',
  };
}
