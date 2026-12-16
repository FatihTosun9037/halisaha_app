import 'package:material_ui/material_ui.dart';

import '../data/profile_repository.dart';
import '../data/repository_exception.dart';
import '../models/player_profile.dart';
import '../screens/profile_setup_screen.dart';
import '../theme/app_theme.dart';
import 'supabase_auth_service.dart';

class ProfileSetupGate extends StatefulWidget {
  const ProfileSetupGate({
    super.key,
    required this.authenticatedChild,
    this.repository,
  });

  final Widget authenticatedChild;
  final ProfileRepository? repository;

  @override
  State<ProfileSetupGate> createState() => _ProfileSetupGateState();
}

class _ProfileSetupGateState extends State<ProfileSetupGate> {
  late final ProfileRepository _repository;
  PlayerProfile? _profile;
  String? _error;
  var _loading = true;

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

  Future<void> _save({
    required String displayName,
    required String location,
    required String position,
    required String phoneNumber,
  }) async {
    await _repository.updateCurrent(
      displayName: displayName,
      location: location,
      position: position,
      phoneNumber: phoneNumber,
    );
    await _load();
  }

  Future<void> _signOut() async {
    await const SupabaseAuthService().signOut();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Scaffold(
        backgroundColor: context.palette.scaffold,
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final profile = _profile;
    if (_error != null || profile == null) {
      return Scaffold(
        backgroundColor: context.palette.scaffold,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _error ?? 'Profil yüklenemedi.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: _load,
                  child: const Text('Yeniden dene'),
                ),
                TextButton(
                  onPressed: _signOut,
                  child: const Text('Çıkış yap'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (!profile.isReadyForApp) {
      return ProfileSetupScreen(
        profile: profile,
        onSave: _save,
        onSignOut: _signOut,
      );
    }

    return widget.authenticatedChild;
  }
}
