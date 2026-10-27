import 'package:flutter/material.dart';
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
import '../widgets/pitch_badge.dart';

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
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                RiseIn(
                  index: 0,
                  kind: MotionKind.drift,
                  child: Card(
                    color: context.palette.surface,
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        children: [
                          CircleAvatar(
                            radius: 38,
                            backgroundColor: context.palette.mintDeep,
                            backgroundImage: _profile?.avatarUrl == null
                                ? null
                                : NetworkImage(_profile!.avatarUrl!),
                            child: _profile?.avatarUrl == null
                                ? Icon(
                                    Icons.person,
                                    size: 44,
                                    color: context.palette.onDeep,
                                  )
                                : null,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            _profile?.displayName ?? '',
                            style: TextStyle(
                              color: context.palette.text,
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          if (email != null)
                            Text(
                              email,
                              style: TextStyle(color: context.palette.textSoft),
                            ),
                          if (_profile?.phoneNumber != null) ...[
                            const SizedBox(height: 6),
                            Text(
                              _profile!.phoneNumber!,
                              style: TextStyle(color: context.palette.textSoft),
                            ),
                          ],
                          const SizedBox(height: 16),
                          Text(
                            'Numara: ${phoneVisibilityLabel(_profile?.phoneVisibility)}',
                            style: TextStyle(color: context.palette.textSoft),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '${_profile?.location ?? 'Konum belirtilmedi'} • ${_profile?.position ?? 'Pozisyon belirtilmedi'}',
                            style: TextStyle(color: context.palette.textSoft),
                          ),
                          const SizedBox(height: 16),
                          FilledButton.icon(
                            onPressed: _edit,
                            icon: const Icon(Icons.edit_outlined),
                            label: const Text('Profili düzenle'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                RiseIn(
                  index: 1,
                  kind: MotionKind.drift,
                  child: Card(
                    color: context.palette.surface,
                    child: SwitchListTile(
                      secondary: Icon(
                        Icons.person_search,
                        color: context.palette.mint,
                      ),
                      title: Text(
                        'Beni bulabilsinler',
                        style: TextStyle(color: context.palette.text),
                      ),
                      subtitle: Text(
                        'Açıkken organizatörler boş pozisyon için seni arayabilir.',
                      ),
                      value: _profile?.isDiscoverable ?? false,
                      onChanged: _setDiscoverable,
                    ),
                  ),
                ),
                RiseIn(
                  index: 2,
                  kind: MotionKind.pop,
                  child: Card(
                    color: context.palette.surface,
                    child: ListTile(
                      leading: const PitchBadge(size: 32),
                      title: Text(
                        'Tamamlanan maç',
                        style: TextStyle(color: context.palette.text),
                      ),
                      trailing: Text(
                        '${_profile?.matchesPlayed ?? 0}',
                        style: TextStyle(
                          color: context.palette.text,
                          fontSize: 18,
                        ),
                      ),
                    ),
                  ),
                ),
                RiseIn(
                  index: 3,
                  kind: MotionKind.pop,
                  child: Card(
                    color: context.palette.surface,
                    child: ListTile(
                      leading: Icon(
                        Icons.star,
                        color: Theme.of(context).brightness == Brightness.dark
                            ? context.palette.gold
                            : context.palette.ink,
                      ),
                      title: Text(
                        'Oyuncu puanı',
                        style: TextStyle(color: context.palette.text),
                      ),
                      trailing: Text(
                        '${_profile?.rating ?? 0}',
                        style: TextStyle(
                          color: context.palette.text,
                          fontSize: 18,
                        ),
                      ),
                    ),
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
                    style: const TextStyle(color: Color(0xFFC24141), fontSize: 12),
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
