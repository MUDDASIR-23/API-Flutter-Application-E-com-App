import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../core/app_scope.dart';
import '../../core/app_theme.dart';
import '../../models/sath_user.dart';
import '../../widgets/brand_logo.dart';
import '../../widgets/gradient_button.dart';
import '../../widgets/profile_form.dart';
import '../safety/community_guidelines_screen.dart';

/// Shown after Google Sign-In when the account has no Alongside profile yet.
class ProfileSetupScreen extends StatefulWidget {
  const ProfileSetupScreen({super.key});

  @override
  State<ProfileSetupScreen> createState() => _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends State<ProfileSetupScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _fullNameController;
  final _ageController = TextEditingController();
  final _cityController = TextEditingController();
  final _areaController = TextEditingController();
  final _bioController = TextEditingController();
  String? _gender;
  Set<String> _activities = {'chai', 'hangout'};
  Set<String> _languages = {'English', 'Urdu'};
  Set<String> _availabilityPrefs = {'Flexible / Anytime'};
  Uint8List? _photoBytes;
  String _photoExtension = 'jpg';
  String _photoUrl = '';
  bool _accepted = false;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _fullNameController = TextEditingController();
    _fullNameController.addListener(_refreshName);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final repo = AppScope.of(context).repository;
      setState(() {
        if (_fullNameController.text.isEmpty) {
          _fullNameController.text = repo.suggestedDisplayName;
        }
        if (_photoUrl.isEmpty) _photoUrl = repo.suggestedPhotoUrl;
      });
    });
  }

  void _refreshName() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _fullNameController.removeListener(_refreshName);
    _fullNameController.dispose();
    _ageController.dispose();
    _cityController.dispose();
    _areaController.dispose();
    _bioController.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    final file = await pickProfilePhoto(context);
    if (file == null) return;
    final bytes = await file.readAsBytes();
    if (!mounted) return;
    setState(() {
      _photoBytes = bytes;
      final dot = file.name.lastIndexOf('.');
      _photoExtension = dot == -1
          ? 'jpg'
          : file.name.substring(dot + 1).toLowerCase();
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_activities.isEmpty) {
      setState(() => _error = 'Pick at least one favourite activity.');
      return;
    }
    if (_languages.isEmpty) {
      setState(() => _error = 'Pick at least one language you speak.');
      return;
    }
    if (!_accepted) {
      setState(
        () => _error = 'Confirm that you are 18+ and accept the guidelines.',
      );
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    final repo = AppScope.of(context).repository;
    final uid = repo.currentUid;
    if (uid == null) {
      setState(() {
        _loading = false;
        _error = 'Your session expired. Please sign in again.';
      });
      return;
    }
    try {
      var photoUrl = _photoUrl;
      if (_photoBytes != null) {
        photoUrl = await repo.uploadProfilePhoto(
          uid: uid,
          bytes: _photoBytes!,
          extension: _photoExtension,
        );
      }
      final profile = SathUser(
        uid: uid,
        fullName: _fullNameController.text.trim(),
        photoUrl: photoUrl,
        age: int.tryParse(_ageController.text.trim()) ?? 0,
        gender: _gender ?? '',
        bio: _bioController.text.trim(),
        city: _cityController.text.trim(),
        areaName: _areaController.text.trim(),
        activityIds: _activities.toList(),
        languages: _languages.toList(),
        availabilityPrefs: _availabilityPrefs.toList(),
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
      await repo.createProfile(profile);
    } catch (error) {
      debugPrint('Alongside: profile setup failed: $error');
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final repo = AppScope.of(context).repository;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Complete your profile'),
        actions: [
          IconButton(
            tooltip: 'Sign out',
            onPressed: _loading ? null : repo.signOut,
            icon: const Icon(Icons.logout_rounded),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 6, 24, 32),
            children: [
              const Center(child: BrandMark(size: 54)),
              const SizedBox(height: 18),
              Text(
                'One last step.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: context.inkColor,
                  fontSize: 25,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.8,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Tell people a little about you so they know who they\'re meeting.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: context.mutedColor,
                  fontSize: 12.5,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 22),
              ProfileForm(
                fullNameController: _fullNameController,
                ageController: _ageController,
                cityController: _cityController,
                areaController: _areaController,
                bioController: _bioController,
                gender: _gender,
                onGenderChanged: (value) => setState(() => _gender = value),
                activities: _activities,
                onActivitiesChanged: (value) =>
                    setState(() => _activities = value),
                languages: _languages,
                onLanguagesChanged: (value) =>
                    setState(() => _languages = value),
                availabilityPrefs: _availabilityPrefs,
                onAvailabilityPrefsChanged: (value) =>
                    setState(() => _availabilityPrefs = value),
                name: _fullNameController.text,
                photoBytes: _photoBytes,
                photoUrl: _photoUrl,
                onPickPhoto: _pickPhoto,
                isSetup: true,
              ),
              const SizedBox(height: 8),
              Container(
                decoration: BoxDecoration(
                  color: context.cardColor,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: context.borderColor),
                ),
                child: CheckboxListTile(
                  value: _accepted,
                  onChanged: _loading
                      ? null
                      : (value) => setState(() => _accepted = value ?? false),
                  controlAffinity: ListTileControlAffinity.leading,
                  activeColor: AppColors.primary,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 10),
                  title: Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        'I am 18 or older and agree to the ',
                        style: TextStyle(
                          color: context.inkColor,
                          fontSize: 11.5,
                          height: 1.4,
                        ),
                      ),
                      GestureDetector(
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const CommunityGuidelinesScreen(),
                          ),
                        ),
                        child: const Text(
                          'Community Guidelines',
                          style: TextStyle(
                            color: AppColors.primary,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.danger.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: AppColors.danger.withValues(alpha: 0.25),
                    ),
                  ),
                  child: Text(
                    _error!,
                    style: const TextStyle(
                      color: AppColors.danger,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 20),
              GradientButton(
                label: 'Finish setup',
                icon: Icons.check_rounded,
                loading: _loading,
                onPressed: _save,
              ),
              const SizedBox(height: 12),
              Text(
                'Your profile is visible to other signed-in adults. Only your approximate area is shown.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: context.mutedColor,
                  fontSize: 10.5,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
