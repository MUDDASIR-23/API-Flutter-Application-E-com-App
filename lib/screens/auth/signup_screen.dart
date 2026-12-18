import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../core/app_scope.dart';
import '../../core/app_theme.dart';
import '../../core/validators.dart';
import '../../models/sath_user.dart';
import '../../widgets/gradient_button.dart';
import '../../widgets/profile_form.dart';
import '../safety/community_guidelines_screen.dart';

class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  final _accountFormKey = GlobalKey<FormState>();
  final _profileFormKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  final _fullNameController = TextEditingController();
  final _ageController = TextEditingController();
  final _cityController = TextEditingController();
  final _areaController = TextEditingController();
  final _bioController = TextEditingController();

  int _step = 0;
  bool _obscure = true;
  bool _accepted = false;
  bool _loading = false;
  String? _error;
  String? _gender;
  Set<String> _activities = {'chai', 'walk'};
  Set<String> _languages = {'English', 'Urdu'};
  Set<String> _availabilityPrefs = {'Flexible / Anytime'};
  Uint8List? _photoBytes;
  String _photoExtension = 'jpg';

  @override
  void initState() {
    super.initState();
    _fullNameController.addListener(_refreshName);
  }

  void _refreshName() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _fullNameController.removeListener(_refreshName);
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    _fullNameController.dispose();
    _ageController.dispose();
    _cityController.dispose();
    _areaController.dispose();
    _bioController.dispose();
    super.dispose();
  }

  void _nextStep() {
    if (!_accountFormKey.currentState!.validate()) return;
    setState(() {
      _step = 1;
      _error = null;
    });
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

  Future<void> _createAccount() async {
    if (!_profileFormKey.currentState!.validate()) return;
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
        () => _error = 'Please confirm that you are 18+ and agree to the Community Guidelines.',
      );
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    final repo = AppScope.of(context).repository;
    final age = int.tryParse(_ageController.text.trim()) ?? 0;
    final profile = SathUser(
      uid: repo.currentUid ?? '',
      fullName: _fullNameController.text.trim(),
      photoUrl: '',
      age: age,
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
    try {
      await repo.signUp(
        email: _emailController.text.trim(),
        password: _passwordController.text,
        profile: profile,
      );
      final uid = repo.currentUid;
      if (uid != null && _photoBytes != null) {
        try {
          final url = await repo.uploadProfilePhoto(
            uid: uid,
            bytes: _photoBytes!,
            extension: _photoExtension,
          );
          final saved = await repo.fetchProfile(uid);
          if (saved != null) {
            await repo.updateProfile(saved.copyWith(photoUrl: url));
          }
        } catch (photoError) {
          // The account is already usable; the photo can be added later.
          debugPrint('Alongside: profile photo upload skipped: $photoError');
        }
      }
      if (!mounted) return;
      Navigator.of(context).popUntil((route) => route.isFirst);
    } catch (error) {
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
        leading: IconButton(
          onPressed: _loading
              ? null
              : () {
                  if (_step == 1) {
                    setState(() {
                      _step = 0;
                      _error = null;
                    });
                  } else {
                    Navigator.of(context).pop();
                  }
                },
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        title: const Text('Create your account'),
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 4, 24, 14),
              child: Row(
                children: [
                  _StepDot(
                    index: 1,
                    label: 'Account',
                    active: _step == 0,
                    done: _step > 0,
                  ),
                  Expanded(
                    child: Container(
                      height: 2,
                      margin: const EdgeInsets.symmetric(horizontal: 8),
                      color: _step > 0
                          ? AppColors.primary
                          : context.borderColor,
                    ),
                  ),
                  _StepDot(
                    index: 2,
                    label: 'Profile',
                    active: _step == 1,
                    done: false,
                  ),
                ],
              ),
            ),
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 260),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                child: _step == 0
                    ? _AccountStep(
                        key: const ValueKey('account'),
                        formKey: _accountFormKey,
                        emailController: _emailController,
                        passwordController: _passwordController,
                        confirmController: _confirmController,
                        obscure: _obscure,
                        onToggleObscure: () =>
                            setState(() => _obscure = !_obscure),
                        onNext: _nextStep,
                        isDemo: repo.isDemo,
                      )
                    : _ProfileStep(
                        key: const ValueKey('profile'),
                        formKey: _profileFormKey,
                        fullNameController: _fullNameController,
                        ageController: _ageController,
                        cityController: _cityController,
                        areaController: _areaController,
                        bioController: _bioController,
                        gender: _gender,
                        onGenderChanged: (value) =>
                            setState(() => _gender = value),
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
                        onPickPhoto: _pickPhoto,
                        accepted: _accepted,
                        onAcceptedChanged: (value) =>
                            setState(() => _accepted = value),
                        error: _error,
                        loading: _loading,
                        onCreate: _createAccount,
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StepDot extends StatelessWidget {
  const _StepDot({
    required this.index,
    required this.label,
    required this.active,
    required this.done,
  });

  final int index;
  final String label;
  final bool active;
  final bool done;

  @override
  Widget build(BuildContext context) {
    final color = active || done ? AppColors.primary : context.borderColor;
    return Row(
      children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          width: 26,
          height: 26,
          decoration: BoxDecoration(
            color: active || done ? AppColors.primary : Colors.transparent,
            shape: BoxShape.circle,
            border: Border.all(color: color, width: 1.6),
          ),
          child: Center(
            child: done
                ? const Icon(Icons.check_rounded, size: 15, color: Colors.white)
                : Text(
                    '$index',
                    style: TextStyle(
                      color: active ? Colors.white : context.mutedColor,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
          ),
        ),
        const SizedBox(width: 7),
        Text(
          label,
          style: TextStyle(
            color: active ? context.inkColor : context.mutedColor,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

class _AccountStep extends StatelessWidget {
  const _AccountStep({
    super.key,
    required this.formKey,
    required this.emailController,
    required this.passwordController,
    required this.confirmController,
    required this.obscure,
    required this.onToggleObscure,
    required this.onNext,
    required this.isDemo,
  });

  final GlobalKey<FormState> formKey;
  final TextEditingController emailController;
  final TextEditingController passwordController;
  final TextEditingController confirmController;
  final bool obscure;
  final VoidCallback onToggleObscure;
  final VoidCallback onNext;
  final bool isDemo;

  @override
  Widget build(BuildContext context) {
    return Form(
      key: formKey,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 30),
        children: [
          Text(
            'Start with the basics.',
            style: TextStyle(
              color: context.inkColor,
              fontSize: 24,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.7,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Your email is only used for sign-in, security and account recovery.',
            style: TextStyle(
              color: context.mutedColor,
              fontSize: 12.5,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 24),
          TextFormField(
            controller: emailController,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.email],
            decoration: const InputDecoration(
              labelText: 'Email address',
              prefixIcon: Icon(Icons.alternate_email_rounded, size: 20),
            ),
            validator: Validators.email,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: passwordController,
            obscureText: obscure,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.newPassword],
            decoration: InputDecoration(
              labelText: 'Password',
              helperText: 'At least 8 characters with a letter and a number',
              prefixIcon: const Icon(Icons.lock_outline_rounded, size: 20),
              suffixIcon: IconButton(
                onPressed: onToggleObscure,
                icon: Icon(
                  obscure
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  size: 20,
                ),
              ),
            ),
            validator: Validators.password,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: confirmController,
            obscureText: obscure,
            textInputAction: TextInputAction.done,
            decoration: const InputDecoration(
              labelText: 'Confirm password',
              prefixIcon: Icon(Icons.lock_reset_rounded, size: 20),
            ),
            validator: (value) {
              if ((value ?? '').isEmpty) return 'Confirm your password';
              if (value != passwordController.text) {
                return 'Passwords don\'t match';
              }
              return null;
            },
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: context.cardHighColor,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.shield_outlined,
                  size: 19,
                  color: AppColors.success,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Alongside is strictly 18+. Your exact location is never shown, and you control when you appear as available.',
                    style: TextStyle(
                      color: context.mutedColor,
                      fontSize: 11,
                      height: 1.45,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (isDemo) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.amber.withValues(alpha: 0.07),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: AppColors.amber.withValues(alpha: 0.22),
                ),
              ),
              child: Text(
                'Demo Mode: this account is stored only on this device. You can use any email that isn\'t already a demo account.',
                style: TextStyle(
                  color: context.mutedColor,
                  fontSize: 10.5,
                  height: 1.45,
                ),
              ),
            ),
          ],
          const SizedBox(height: 26),
          GradientButton(
            label: 'Continue',
            icon: Icons.arrow_forward_rounded,
            onPressed: onNext,
          ),
        ],
      ),
    );
  }
}

class _ProfileStep extends StatelessWidget {
  const _ProfileStep({
    super.key,
    required this.formKey,
    required this.fullNameController,
    required this.ageController,
    required this.cityController,
    required this.areaController,
    required this.bioController,
    required this.gender,
    required this.onGenderChanged,
    required this.activities,
    required this.onActivitiesChanged,
    required this.languages,
    required this.onLanguagesChanged,
    required this.availabilityPrefs,
    required this.onAvailabilityPrefsChanged,
    required this.name,
    required this.photoBytes,
    required this.onPickPhoto,
    required this.accepted,
    required this.onAcceptedChanged,
    required this.error,
    required this.loading,
    required this.onCreate,
  });

  final GlobalKey<FormState> formKey;
  final TextEditingController fullNameController;
  final TextEditingController ageController;
  final TextEditingController cityController;
  final TextEditingController areaController;
  final TextEditingController bioController;
  final String? gender;
  final ValueChanged<String?> onGenderChanged;
  final Set<String> activities;
  final ValueChanged<Set<String>> onActivitiesChanged;
  final Set<String> languages;
  final ValueChanged<Set<String>> onLanguagesChanged;
  final Set<String> availabilityPrefs;
  final ValueChanged<Set<String>> onAvailabilityPrefsChanged;
  final String name;
  final Uint8List? photoBytes;
  final VoidCallback onPickPhoto;
  final bool accepted;
  final ValueChanged<bool> onAcceptedChanged;
  final String? error;
  final bool loading;
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    return Form(
      key: formKey,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 30),
        children: [
          Text(
            'Make your profile yours.',
            style: TextStyle(
              color: context.inkColor,
              fontSize: 24,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.7,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'A real name, a recent photo and honest details build trust before you meet.',
            style: TextStyle(
              color: context.mutedColor,
              fontSize: 12.5,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 18),
          ProfileForm(
            fullNameController: fullNameController,
            ageController: ageController,
            cityController: cityController,
            areaController: areaController,
            bioController: bioController,
            gender: gender,
            onGenderChanged: onGenderChanged,
            activities: activities,
            onActivitiesChanged: onActivitiesChanged,
            languages: languages,
            onLanguagesChanged: onLanguagesChanged,
            availabilityPrefs: availabilityPrefs,
            onAvailabilityPrefsChanged: onAvailabilityPrefsChanged,
            name: name,
            photoBytes: photoBytes,
            photoUrl: '',
            onPickPhoto: onPickPhoto,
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
              value: accepted,
              onChanged: loading
                  ? null
                  : (value) => onAcceptedChanged(value ?? false),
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
          if (error != null) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.danger.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: AppColors.danger.withValues(alpha: 0.25),
                ),
              ),
              child: Text(
                error!,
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
            label: 'Create my Alongside account',
            icon: Icons.rocket_launch_rounded,
            loading: loading,
            onPressed: onCreate,
          ),
          const SizedBox(height: 10),
          Text(
            'You can edit your profile, change your availability or delete your account at any time.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: context.mutedColor,
              fontSize: 10.5,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}
