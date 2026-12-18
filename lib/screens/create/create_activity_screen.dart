import 'package:flutter/material.dart';

import '../../core/app_scope.dart';
import '../../core/app_theme.dart';
import '../../core/constants.dart';
import '../../core/formatters.dart';
import '../../models/activity_post.dart';
import '../../models/sath_user.dart';
import '../../services/location_service.dart';
import '../../widgets/activity_art.dart';
import '../../widgets/activity_picker_sheet.dart';
import '../../widgets/gradient_button.dart';
import 'matches_screen.dart';

class CreateActivityScreen extends StatefulWidget {
  const CreateActivityScreen({super.key, required this.user});

  final SathUser user;

  @override
  State<CreateActivityScreen> createState() => _CreateActivityScreenState();
}

class _CreateActivityScreenState extends State<CreateActivityScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _descriptionController;
  late final TextEditingController _areaController;
  late final TextEditingController _cityController;
  late ActivityInfo _activity;
  int _duration = 60;
  int _people = 1;
  bool _scheduleLater = false;
  DateTime? _scheduledDate;
  TimeOfDay? _scheduledTime;
  bool _submitting = false;
  String? _error;
  double? _coarseLat;
  double? _coarseLng;

  @override
  void initState() {
    super.initState();
    final preferred = widget.user.activityIds.isNotEmpty
        ? widget.user.activityIds.first
        : 'hangout';
    _activity = ActivityCatalog.byId(preferred);
    _descriptionController = TextEditingController();
    _areaController = TextEditingController(text: widget.user.areaName);
    _cityController = TextEditingController(text: widget.user.city);
    _coarseLat = widget.user.lat;
    _coarseLng = widget.user.lng;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadCoarseLocation();
    });
  }

  Future<void> _loadCoarseLocation() async {
    final repo = AppScope.of(context).repository;
    try {
      final place = await LocationService.currentCoarse(demoMode: repo.isDemo);
      if (!mounted) return;
      setState(() {
        _coarseLat = place.lat;
        _coarseLng = place.lng;
      });
    } catch (_) {
      // The typed area is enough when GPS/location permission is unavailable.
    }
  }

  @override
  void dispose() {
    _descriptionController.dispose();
    _areaController.dispose();
    _cityController.dispose();
    super.dispose();
  }

  DateTime _resolveStartsAt() {
    if (!_scheduleLater) {
      return DateTime.now().add(const Duration(seconds: 5));
    }
    final now = DateTime.now();
    final date = _scheduledDate ?? now;
    final time =
        _scheduledTime ?? TimeOfDay(hour: (now.hour + 1) % 24, minute: 0);
    return DateTime(date.year, date.month, date.day, time.hour, time.minute);
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _scheduledDate ?? now.add(const Duration(hours: 1)),
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 30)),
    );
    if (picked != null && mounted) {
      setState(() {
        _scheduledDate = picked;
        _error = null;
      });
    }
  }

  Future<void> _pickTime() async {
    final now = DateTime.now();
    final picked = await showTimePicker(
      context: context,
      initialTime:
          _scheduledTime ?? TimeOfDay(hour: (now.hour + 1) % 24, minute: 0),
    );
    if (picked != null && mounted) {
      setState(() {
        _scheduledTime = picked;
        _error = null;
      });
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final startsAt = _resolveStartsAt();
    if (_scheduleLater &&
        !startsAt.isAfter(DateTime.now().add(const Duration(minutes: 2)))) {
      setState(
        () => _error = 'Pick a start time at least a few minutes from now.',
      );
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    final repo = AppScope.of(context).repository;
    final now = DateTime.now();
    try {
      final post = await repo.createActivityPost(
        ActivityPost(
          id: '',
          ownerId: widget.user.uid,
          ownerName: widget.user.fullName,
          ownerPhotoUrl: widget.user.photoUrl,
          ownerAge: widget.user.age,
          activityId: _activity.id,
          areaName: _areaController.text.trim(),
          city: _cityController.text.trim(),
          startsAt: startsAt,
          durationMinutes: _duration,
          peopleNeeded: _people,
          description: _descriptionController.text.trim(),
          status: 'active',
          createdAt: now,
          expiresAt: startsAt.add(Duration(minutes: _duration)),
          lat: _coarseLat,
          lng: _coarseLng,
        ),
      );
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => MatchesScreen(user: widget.user, post: post),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = error.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final resolved = _resolveStartsAt();
    return Scaffold(
      appBar: AppBar(title: const Text('Post a plan')),
      body: SafeArea(
        top: false,
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(22, 6, 22, 34),
            children: [
              Text(
                'What\'s the plan?',
                style: TextStyle(
                  color: context.inkColor,
                  fontSize: 25,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.8,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Post it publicly for a short time. People nearby can ask to join — you choose who to meet.',
                style: TextStyle(
                  color: context.mutedColor,
                  fontSize: 12.5,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 20),
              _Label('Activity'),
              const SizedBox(height: 9),
              _ActivitySelector(
                activity: _activity,
                onTap: () async {
                  final selected = await showActivityPicker(
                    context,
                    selectedId: _activity.id,
                  );
                  if (selected != null) {
                    setState(() {
                      _activity = selected;
                      _error = null;
                    });
                  }
                },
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
                          '18+ only. Alongside never promotes tobacco — prefer a smoke-free plan?',
                          style: TextStyle(
                            color: context.mutedColor,
                            fontSize: 11,
                            height: 1.4,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () => setState(
                          () => _activity = ActivityCatalog.byId('chai'),
                        ),
                        child: const Text(
                          'Switch to Chai',
                          style: TextStyle(fontSize: 11.5),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 18),
              _Label('Details'),
              const SizedBox(height: 9),
              TextFormField(
                controller: _descriptionController,
                maxLines: 3,
                maxLength: 200,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  hintText:
                      'e.g. Cutting chai at a café in Gulberg — anyone free?',
                  alignLabelWithHint: true,
                ),
                validator: (value) {
                  final text = (value ?? '').trim();
                  if (text.isEmpty) return 'Add a short description';
                  if (text.length < 5) return 'Add a little more detail';
                  return null;
                },
              ),
              const SizedBox(height: 8),
              _Label('When'),
              const SizedBox(height: 9),
              Row(
                children: [
                  Expanded(
                    child: _ChoiceTile(
                      icon: Icons.bolt_rounded,
                      title: 'Right now',
                      selected: !_scheduleLater,
                      onTap: () => setState(() {
                        _scheduleLater = false;
                        _error = null;
                      }),
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: _ChoiceTile(
                      icon: Icons.event_rounded,
                      title: 'Schedule',
                      selected: _scheduleLater,
                      onTap: () => setState(() {
                        _scheduleLater = true;
                        _error = null;
                      }),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 9),
              if (!_scheduleLater)
                _InfoBanner(
                  icon: Icons.schedule_rounded,
                  text:
                      'Starts right away · expires ${SathFormat.remainingLabel(resolved.add(Duration(minutes: _duration)))}',
                )
              else
                Row(
                  children: [
                    Expanded(
                      child: _PickerTile(
                        icon: Icons.calendar_today_rounded,
                        label: 'Date',
                        value: SathFormat.shortDate(resolved),
                        onTap: _pickDate,
                      ),
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: _PickerTile(
                        icon: Icons.access_time_rounded,
                        label: 'Time',
                        value: SathFormat.clock(resolved),
                        onTap: _pickTime,
                      ),
                    ),
                  ],
                ),
              const SizedBox(height: 18),
              _Label('How long will it last?'),
              const SizedBox(height: 9),
              Wrap(
                spacing: 7,
                runSpacing: 7,
                children: kMeetupDurations.map((minutes) {
                  final selected = _duration == minutes;
                  final label = minutes >= 60
                      ? (minutes % 60 == 0
                            ? '${minutes ~/ 60} hr'
                            : '${minutes ~/ 60} hr ${minutes % 60} min')
                      : '$minutes min';
                  return _PillChoice(
                    label: label,
                    selected: selected,
                    onTap: () => setState(() => _duration = minutes),
                  );
                }).toList(),
              ),
              const SizedBox(height: 18),
              _Label('How many people do you need?'),
              const SizedBox(height: 9),
              Row(
                children: kPeopleNeededOptions.map((count) {
                  final selected = _people == count;
                  return Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(
                        right: count == kPeopleNeededOptions.last ? 0 : 8,
                      ),
                      child: _ChoiceTile(
                        icon: count == 1
                            ? Icons.person_rounded
                            : Icons.group_rounded,
                        title: count == 1 ? '1 person' : '$count people',
                        selected: selected,
                        onTap: () => setState(() => _people = count),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 18),
              _Label('Where?'),
              const SizedBox(height: 9),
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
                      validator: (value) => (value ?? '').trim().isEmpty
                          ? 'Area is required'
                          : null,
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    width: 118,
                    child: TextFormField(
                      controller: _cityController,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(labelText: 'City'),
                      validator: (value) => (value ?? '').trim().isEmpty
                          ? 'City is required'
                          : null,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Share only a public area — never your home address. Match distance uses an approximate ~1 km location.',
                style: TextStyle(
                  color: context.mutedColor,
                  fontSize: 10.3,
                  height: 1.4,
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
              const SizedBox(height: 22),
              GradientButton(
                label: 'Post plan & find matches',
                icon: Icons.auto_awesome_rounded,
                loading: _submitting,
                onPressed: _submit,
              ),
              const SizedBox(height: 10),
              Text(
                'Plans are visible to other signed-in adults and expire automatically.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: context.mutedColor,
                  fontSize: 10.3,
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
      ),
    );
  }
}

class _ActivitySelector extends StatelessWidget {
  const _ActivitySelector({required this.activity, required this.onTap});

  final ActivityInfo activity;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: activity.colors.last.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: activity.colors.last.withValues(alpha: 0.25),
            ),
          ),
          child: Row(
            children: [
              ActivityArt(activity: activity, size: 50),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      activity.title,
                      style: TextStyle(
                        color: context.inkColor,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      activity.tagline,
                      style: TextStyle(color: context.mutedColor, fontSize: 11),
                    ),
                  ],
                ),
              ),
              Text(
                'Change',
                style: TextStyle(
                  color: activity.colors.last,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ChoiceTile extends StatelessWidget {
  const _ChoiceTile({
    required this.icon,
    required this.title,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.primary.withValues(alpha: 0.12)
              : context.cardColor,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(
            color: selected ? AppColors.primary : context.borderColor,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 17,
              color: selected ? AppColors.primary : context.mutedColor,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: selected ? AppColors.primary : context.inkColor,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PillChoice extends StatelessWidget {
  const _PillChoice({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : context.cardColor,
          borderRadius: BorderRadius.circular(30),
          border: Border.all(
            color: selected ? AppColors.primary : context.borderColor,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.white : context.inkColor,
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _InfoBanner extends StatelessWidget {
  const _InfoBanner({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: context.cardHighColor,
        borderRadius: BorderRadius.circular(15),
      ),
      child: Row(
        children: [
          Icon(icon, size: 16, color: AppColors.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(color: context.mutedColor, fontSize: 11),
            ),
          ),
        ],
      ),
    );
  }
}

class _PickerTile extends StatelessWidget {
  const _PickerTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(15),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: context.cardColor,
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: context.borderColor),
          ),
          child: Row(
            children: [
              Icon(icon, size: 17, color: AppColors.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: TextStyle(
                        color: context.mutedColor,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: context.inkColor,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
