import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../core/app_scope.dart';
import '../../core/app_theme.dart';
import '../../models/sath_user.dart';
import '../../widgets/common.dart';
import '../../widgets/gradient_button.dart';
import '../../widgets/profile_form.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key, required this.user});

  final SathUser user;

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _fullNameController;
  late final TextEditingController _ageController;
  late final TextEditingController _cityController;
  late final TextEditingController _areaController;
  late final TextEditingController _bioController;
  late String? _gender;
  late Set<String> _activities;
  late Set<String> _languages;
  late Set<String> _availabilityPrefs;
  late String _photoUrl;
  Uint8List? _photoBytes;
  String _photoExtension = 'jpg';
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final user = widget.user;
    _fullNameController = TextEditingController(text: user.fullName)
      ..addListener(_refreshName);
    _ageController = TextEditingController(
      text: user.age > 0 ? user.age.toString() : '',
    );
    _cityController = TextEditingController(text: user.city);
    _areaController = TextEditingController(text: user.areaName);
    _bioController = TextEditingController(text: user.bio);
    _gender = user.gender.trim().isEmpty ? null : user.gender;
    _activities = user.activityIds.toSet();
    _languages = user.languages.toSet();
    _availabilityPrefs = user.availabilityPrefs.toSet();
    _photoUrl = user.photoUrl;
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
    setState(() {
      _saving = true;
      _error = null;
    });
    final repo = AppScope.of(context).repository;
    final uid = repo.currentUid;
    if (uid == null) {
      setState(() {
        _saving = false;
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
      final updated = widget.user.copyWith(
        fullName: _fullNameController.text.trim(),
        photoUrl: photoUrl,
        age: int.tryParse(_ageController.text.trim()) ?? widget.user.age,
        gender: _gender ?? '',
        bio: _bioController.text.trim(),
        city: _cityController.text.trim(),
        areaName: _areaController.text.trim(),
        activityIds: _activities.toList(),
        languages: _languages.toList(),
        availabilityPrefs: _availabilityPrefs.toList(),
        updatedAt: DateTime.now(),
      );
      await repo.updateProfile(updated);
      if (!mounted) return;
      showSathSnack(context, 'Profile updated.');
      Navigator.of(context).pop();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = error.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Edit profile')),
      body: SafeArea(
        top: false,
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 6, 24, 34),
            children: [
              Text(
                'Keep it real.',
                style: TextStyle(
                  color: context.inkColor,
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.8,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                'A clear photo and honest details help people feel safe meeting you.',
                style: TextStyle(
                  color: context.mutedColor,
                  fontSize: 12,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 20),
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
                label: 'Save changes',
                icon: Icons.check_rounded,
                loading: _saving,
                onPressed: _save,
              ),
              const SizedBox(height: 12),
              Text(
                'Your approximate area is shown on your profile. Your exact GPS location is never shared unless you explicitly opt in during a meetup.',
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
