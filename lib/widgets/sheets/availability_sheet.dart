import 'package:flutter/material.dart';

import '../../core/app_scope.dart';
import '../../core/app_theme.dart';
import '../../core/constants.dart';
import '../../models/availability.dart';
import '../../models/sath_user.dart';
import '../../services/location_service.dart';
import '../activity_art.dart';
import '../activity_picker_sheet.dart';
import '../gradient_button.dart';

Future<Availability?> showAvailabilitySheet(
  BuildContext context, {
  required SathUser user,
  String? initialActivityId,
}) {
  return showModalBottomSheet<Availability>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) =>
        _AvailabilitySheet(user: user, initialActivityId: initialActivityId),
  );
}

class _AvailabilitySheet extends StatefulWidget {
  const _AvailabilitySheet({required this.user, this.initialActivityId});

  final SathUser user;
  final String? initialActivityId;

  @override
  State<_AvailabilitySheet> createState() => _AvailabilitySheetState();
}

class _AvailabilitySheetState extends State<_AvailabilitySheet> {
  final _formKey = GlobalKey<FormState>();
  late ActivityInfo _activity;
  late int _duration;
  late final TextEditingController _areaController;
  late final TextEditingController _cityController;
  bool _locating = true;
  bool _publishing = false;
  String? _locationNote;
  String? _errorText;
  CoarsePlace? _coarsePlace;

  @override
  void initState() {
    super.initState();
    final preferred = widget.user.activityIds.isNotEmpty
        ? widget.user.activityIds.first
        : 'hangout';
    _activity = ActivityCatalog.byId(widget.initialActivityId ?? preferred);
    _duration = 30;
    _areaController = TextEditingController(text: widget.user.areaName);
    _cityController = TextEditingController(text: widget.user.city);
    // AppScope.of(context) is not allowed during initState, so start the
    // coarse location lookup once the first frame has mounted.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _detectLocation();
    });
  }

  @override
  void dispose() {
    _areaController.dispose();
    _cityController.dispose();
    super.dispose();
  }

  Future<void> _detectLocation() async {
    final repo = AppScope.of(context).repository;
    setState(() {
      _locating = true;
      _locationNote = null;
    });
    try {
      final place = await LocationService.currentCoarse(demoMode: repo.isDemo);
      if (!mounted) return;
      setState(() {
        _coarsePlace = place;
        _locating = false;
        _locationNote = repo.isDemo
            ? 'Demo area added (about 1 km precision).'
            : 'Approximate location added (about 1 km precision).';
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _locating = false;
        _coarsePlace = null;
        _locationNote =
            'Using your typed area only. Exact GPS is never shared.';
      });
    }
  }

  Future<void> _publish() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _publishing = true;
      _errorText = null;
    });
    try {
      final repo = AppScope.of(context).repository;
      final availability = Availability(
        uid: widget.user.uid,
        name: widget.user.fullName,
        age: widget.user.age,
        photoUrl: widget.user.photoUrl,
        bio: widget.user.bio,
        city: _cityController.text.trim(),
        areaName: _areaController.text.trim(),
        activityId: _activity.id,
        durationMinutes: _duration,
        activityIds: widget.user.activityIds,
        languages: widget.user.languages,
        gender: widget.user.gender,
        lat: _coarsePlace?.lat ?? widget.user.lat,
        lng: _coarsePlace?.lng ?? widget.user.lng,
        geohash: _coarsePlace?.geohash ?? widget.user.geohash,
        active: true,
        createdAt: DateTime.now(),
        expiresAt: DateTime.now().add(Duration(minutes: _duration)),
        isDemo: repo.isDemo,
      );
      await repo.publishAvailability(availability);
      if (!mounted) return;
      Navigator.of(context).pop(availability);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _publishing = false;
        _errorText = error.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(22, 14, 22, 24),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: context.borderColor,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      gradient: AppColors.mintGradient,
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: const Icon(
                      Icons.bolt_rounded,
                      color: Colors.white,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'I\'m Available Now',
                          style: TextStyle(
                            color: context.inkColor,
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.4,
                          ),
                        ),
                        Text(
                          'Let compatible people nearby see you for a short window.',
                          style: TextStyle(
                            color: context.mutedColor,
                            fontSize: 11.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              _Label('What are you free for?'),
              const SizedBox(height: 10),
              Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: () async {
                    final selected = await showActivityPicker(
                      context,
                      selectedId: _activity.id,
                    );
                    if (selected != null) {
                      setState(() {
                        _activity = selected;
                        _errorText = null;
                      });
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: _activity.colors.last.withValues(alpha: 0.09),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: _activity.colors.last.withValues(alpha: 0.25),
                      ),
                    ),
                    child: Row(
                      children: [
                        ActivityArt(activity: _activity, size: 50),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _activity.title,
                                style: TextStyle(
                                  color: context.inkColor,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                _activity.tagline,
                                style: TextStyle(
                                  color: context.mutedColor,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          'Change',
                          style: TextStyle(
                            color: _activity.colors.last,
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (_activity.adultOnly) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: context.cardHighColor,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.info_outline_rounded,
                        size: 18,
                        color: AppColors.danger,
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          '18+ only. Prefer a smoke-free plan?',
                          style: TextStyle(
                            color: context.mutedColor,
                            fontSize: 11.5,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () {
                          setState(() {
                            _activity = ActivityCatalog.byId('chai');
                          });
                        },
                        child: const Text(
                          'Switch to Chai',
                          style: TextStyle(fontSize: 11.5),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 20),
              _Label('How long are you free?'),
              const SizedBox(height: 10),
              Row(
                children: kAvailabilityDurations.map((minutes) {
                  final selected = _duration == minutes;
                  return Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(
                        right: minutes == kAvailabilityDurations.last ? 0 : 8,
                      ),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () => setState(() => _duration = minutes),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          decoration: BoxDecoration(
                            gradient: selected ? AppColors.mintGradient : null,
                            color: selected ? null : context.cardHighColor,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: selected
                                  ? Colors.transparent
                                  : context.borderColor,
                            ),
                          ),
                          child: Column(
                            children: [
                              Text(
                                '$minutes',
                                style: TextStyle(
                                  color: selected
                                      ? Colors.white
                                      : context.inkColor,
                                  fontSize: 19,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              Text(
                                'minutes',
                                style: TextStyle(
                                  color: selected
                                      ? Colors.white.withValues(alpha: 0.85)
                                      : context.mutedColor,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 20),
              _Label('Approximate meetup area'),
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _areaController,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Area / neighbourhood',
                        prefixIcon: Icon(Icons.place_outlined, size: 19),
                      ),
                      validator: (value) =>
                          ValidatorsLocal.required(value, 'Area'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    width: 118,
                    child: TextFormField(
                      controller: _cityController,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(labelText: 'City'),
                      validator: (value) =>
                          ValidatorsLocal.required(value, 'City'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: context.cardHighColor,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    if (_locating)
                      const SizedBox(
                        width: 15,
                        height: 15,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    else
                      Icon(
                        _coarsePlace == null
                            ? Icons.location_off_outlined
                            : Icons.my_location_rounded,
                        size: 16,
                        color: _coarsePlace == null
                            ? context.mutedColor
                            : AppColors.mint,
                      ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        _locating
                            ? 'Finding your approximate area…'
                            : (_locationNote ??
                                  'Only an approximate area is shared.'),
                        style: TextStyle(
                          color: context.mutedColor,
                          fontSize: 10.5,
                          height: 1.35,
                        ),
                      ),
                    ),
                    if (!_locating)
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        onPressed: _detectLocation,
                        icon: Icon(
                          Icons.refresh_rounded,
                          size: 17,
                          color: context.mutedColor,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Your exact coordinates are never shown. Pick a public place when you meet.',
                style: TextStyle(
                  color: context.mutedColor,
                  fontSize: 10,
                  height: 1.4,
                ),
              ),
              if (_errorText != null) ...[
                const SizedBox(height: 10),
                Text(
                  _errorText!,
                  style: const TextStyle(
                    color: AppColors.danger,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              const SizedBox(height: 18),
              GradientButton(
                label: 'Go live for $_duration minutes',
                icon: Icons.bolt_rounded,
                gradient: AppColors.mintGradient,
                loading: _publishing,
                onPressed: _publish,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        color: context.inkColor,
        fontSize: 12.5,
        fontWeight: FontWeight.w800,
        letterSpacing: 0.1,
      ),
    );
  }
}

class ValidatorsLocal {
  ValidatorsLocal._();
  static String? required(String? value, String label) {
    if ((value ?? '').trim().isEmpty) return '$label required';
    return null;
  }
}
