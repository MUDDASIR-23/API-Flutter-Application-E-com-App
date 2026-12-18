import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../core/app_theme.dart';
import '../core/constants.dart';
import '../core/validators.dart';
import 'user_avatar.dart';

Future<XFile?> pickProfilePhoto(BuildContext context) async {
  try {
    final picker = ImagePicker();
    return await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 900,
      maxHeight: 900,
      imageQuality: 72,
    );
  } catch (error) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Could not open the photo picker. Check photo permissions and try again.',
          ),
        ),
      );
    }
    return null;
  }
}

/// Shared profile fields used during sign-up, Google profile setup and editing.
class ProfileForm extends StatelessWidget {
  const ProfileForm({
    super.key,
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
    required this.photoUrl,
    required this.onPickPhoto,
    this.isSetup = false,
  });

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
  final String photoUrl;
  final VoidCallback onPickPhoto;
  final bool isSetup;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Center(
          child: Column(
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  _EditableAvatar(
                    name: name.isEmpty ? 'Alongside' : name,
                    bytes: photoBytes,
                    photoUrl: photoUrl,
                  ),
                  Positioned(
                    right: -4,
                    bottom: -4,
                    child: Material(
                      color: AppColors.primary,
                      shape: const CircleBorder(),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: onPickPhoto,
                        child: const Padding(
                          padding: EdgeInsets.all(8),
                          child: Icon(
                            Icons.camera_alt_rounded,
                            size: 16,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextButton(
                onPressed: onPickPhoto,
                child: Text(
                  photoBytes != null || photoUrl.isNotEmpty
                      ? 'Change photo'
                      : 'Add a profile photo',
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 3,
              child: TextFormField(
                controller: fullNameController,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                maxLength: 60,
                decoration: const InputDecoration(
                  labelText: 'Full name',
                  counterText: '',
                  prefixIcon: Icon(Icons.person_outline_rounded, size: 20),
                ),
                validator: (value) {
                  final base = Validators.required(value, 'Name');
                  if (base != null) return base;
                  if ((value ?? '').trim().length > 60) {
                    return 'Keep your name under 60 characters';
                  }
                  return null;
                },
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextFormField(
                controller: ageController,
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(labelText: 'Age'),
                validator: Validators.age,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: cityController,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(
            labelText: 'City',
            prefixIcon: Icon(Icons.location_city_rounded, size: 20),
          ),
          validator: (value) => Validators.required(value, 'City'),
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: areaController,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(
            labelText: 'Area / neighbourhood',
            prefixIcon: Icon(Icons.place_outlined, size: 20),
            helperText: 'Approximate area only — never your address',
          ),
          validator: (value) => Validators.required(value, 'Area'),
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: bioController,
          maxLines: 3,
          maxLength: 160,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            labelText: 'Short bio',
            hintText: 'A sentence or two about you and what you\'re up for.',
            alignLabelWithHint: true,
          ),
          validator: Validators.optionalBio,
        ),
        const SizedBox(height: 6),
        _FormLabel(
          'Gender',
          subtitle: 'Optional — shown on your profile if you choose.',
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: kGenderOptions.map((option) {
            final selected = gender == option;
            return ChoiceChip(
              label: Text(option),
              selected: selected,
              onSelected: (value) {
                onGenderChanged(value ? option : null);
              },
              labelStyle: TextStyle(
                color: selected ? Colors.white : context.inkColor,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
              selectedColor: AppColors.primary,
              backgroundColor: context.cardHighColor,
            );
          }).toList(),
        ),
        const SizedBox(height: 20),
        _FormLabel(
          'Favourite activities',
          subtitle:
              'Pick at least one. These also power shared-interest hints.',
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: ActivityCatalog.all.map((activity) {
            final selected = activities.contains(activity.id);
            return FilterChip(
              avatar: Text(
                activity.emoji,
                style: const TextStyle(fontSize: 14),
              ),
              label: Text(activity.shortTitle),
              selected: selected,
              showCheckmark: false,
              onSelected: (value) {
                final next = {...activities};
                if (value) {
                  next.add(activity.id);
                } else {
                  next.remove(activity.id);
                }
                onActivitiesChanged(next);
              },
              labelStyle: TextStyle(
                color: selected ? Colors.white : context.inkColor,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
              selectedColor: activity.colors.last,
              backgroundColor: context.cardHighColor,
              side: BorderSide(
                color: selected ? Colors.transparent : context.borderColor,
              ),
            );
          }).toList(),
        ),
        if (activities.contains('smoke')) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.amber.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: AppColors.amber.withValues(alpha: 0.22),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.info_outline_rounded,
                  size: 17,
                  color: AppColors.amber,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Smoke Together is 18+ only and never promotes tobacco. Alongside doesn\'t sell or recommend tobacco products — smoke-free plans like Chai or Just Talk are always welcome.',
                    style: TextStyle(
                      color: context.mutedColor,
                      fontSize: 10.5,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 20),
        _FormLabel('Languages you speak'),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: kLanguages.map((language) {
            final selected = languages.contains(language);
            return FilterChip(
              label: Text(language),
              selected: selected,
              showCheckmark: false,
              onSelected: (value) {
                final next = {...languages};
                if (value) {
                  next.add(language);
                } else {
                  next.remove(language);
                }
                onLanguagesChanged(next);
              },
              labelStyle: TextStyle(
                color: selected ? Colors.white : context.inkColor,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
              selectedColor: AppColors.electricBlue,
              backgroundColor: context.cardHighColor,
              side: BorderSide(
                color: selected ? Colors.transparent : context.borderColor,
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 20),
        _FormLabel(
          'When are you usually free?',
          subtitle: 'Optional. Helps us surface better-timed people.',
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: kAvailabilityPreferences.map((preference) {
            final selected = availabilityPrefs.contains(preference);
            return FilterChip(
              label: Text(preference),
              selected: selected,
              showCheckmark: false,
              onSelected: (value) {
                final next = {...availabilityPrefs};
                if (value) {
                  next.add(preference);
                } else {
                  next.remove(preference);
                }
                onAvailabilityPrefsChanged(next);
              },
              labelStyle: TextStyle(
                color: selected ? Colors.white : context.inkColor,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
              selectedColor: AppColors.mint,
              backgroundColor: context.cardHighColor,
              side: BorderSide(
                color: selected ? Colors.transparent : context.borderColor,
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 10),
        Text(
          'Only adults 18+ can use Alongside. Your exact location is never shown to others.',
          style: TextStyle(
            color: context.mutedColor,
            fontSize: 10.5,
            height: 1.4,
          ),
        ),
      ],
    );
  }
}

class _EditableAvatar extends StatelessWidget {
  const _EditableAvatar({
    required this.name,
    required this.bytes,
    required this.photoUrl,
  });

  final String name;
  final Uint8List? bytes;
  final String photoUrl;

  @override
  Widget build(BuildContext context) {
    if (bytes != null) {
      return Container(
        width: 96,
        height: 96,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: context.borderColor, width: 2),
        ),
        child: ClipOval(child: Image.memory(bytes!, fit: BoxFit.cover)),
      );
    }
    return UserAvatar(name: name, photoUrl: photoUrl, size: 96);
  }
}

class _FormLabel extends StatelessWidget {
  const _FormLabel(this.label, {this.subtitle});
  final String label;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: context.inkColor,
            fontSize: 12.5,
            fontWeight: FontWeight.w800,
          ),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 2),
          Text(
            subtitle!,
            style: TextStyle(color: context.mutedColor, fontSize: 10.5),
          ),
        ],
      ],
    );
  }
}
