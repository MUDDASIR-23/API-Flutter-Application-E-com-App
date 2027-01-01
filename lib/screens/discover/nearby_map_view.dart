import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../core/app_theme.dart';
import '../../core/constants.dart';
import '../../core/formatters.dart';
import '../../core/location_utils.dart';
import '../../data/sath_repository.dart';
import '../../models/activity_post.dart';
import '../../models/availability.dart';
import '../../models/sath_user.dart';
import '../../services/location_service.dart';
import '../../widgets/common.dart';
import '../../widgets/user_avatar.dart';

/// Interactive nearby map for Discover.
///
/// Pins come from the same live repositories as the lists: real Firestore
/// availability/plans in production, or the clearly-labelled local seed in Demo
/// Mode. Every stored coordinate is already rounded to ~1 km, and the map
/// draws an approximate-area circle instead of an exact point.
class NearbyMapView extends StatefulWidget {
  const NearbyMapView({
    super.key,
    required this.user,
    required this.repo,
    required this.query,
    required this.matchesActivity,
    required this.onRequestPerson,
    required this.onRequestPost,
  });

  final SathUser user;
  final SathRepository repo;
  final String query;
  final bool Function(String activityId) matchesActivity;
  final Future<void> Function(Availability availability) onRequestPerson;
  final Future<void> Function(ActivityPost post) onRequestPost;

  @override
  State<NearbyMapView> createState() => _NearbyMapViewState();
}

class _NearbyMapViewState extends State<NearbyMapView> {
  final MapController _mapController = MapController();
  late final Stream<List<Availability>> _peopleStream;
  late final Stream<List<ActivityPost>> _plansStream;

  bool _mapReady = false;
  bool _autoCenterDone = false;
  bool _autoCenterScheduled = false;
  bool _locating = false;
  bool _requestSheetOpen = false;
  String? _selectedPersonUid;
  String? _selectedPostId;

  @override
  void initState() {
    super.initState();
    _peopleStream = widget.repo.watchNearbyAvailability(widget.user.uid);
    _plansStream = widget.repo.watchActivePosts();
    _autoCenterDone = widget.user.hasLocation;
  }

  @override
  void didUpdateWidget(covariant NearbyMapView oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Publish/refresh of the profile can add a coarse location later on.
    if (!oldWidget.user.hasLocation && widget.user.hasLocation) {
      _autoCenterDone = true;
      if (_mapReady) {
        _mapController.move(LatLng(widget.user.lat!, widget.user.lng!), 12.2);
      }
    }
  }

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  // ------------------------------------------------------------------ Data

  /// Demo Mode only ever shows local seed pins and production only ever shows
  /// real Firestore pins, so sample data can never leak into a live map.
  bool _belongsToBackend(bool isDemoItem) => isDemoItem == widget.repo.isDemo;

  bool _matchesQuery(Iterable<String> fields) {
    final query = widget.query.trim().toLowerCase();
    if (query.isEmpty) return true;
    for (final field in fields) {
      if (field.toLowerCase().contains(query)) return true;
    }
    return false;
  }

  List<Availability> _filterPeople(List<Availability> all, DateTime now) {
    return all.where((item) {
      if (!_belongsToBackend(item.isDemo)) return false;
      if (item.uid == widget.user.uid) return false;
      if (item.lat == null || item.lng == null) return false;
      if (!item.isLiveAt(now)) return false;
      if (!widget.matchesActivity(item.activityId)) return false;
      final activity = ActivityCatalog.byId(item.activityId);
      return _matchesQuery([
        item.name,
        item.bio,
        item.areaName,
        item.city,
        activity.title,
        activity.shortTitle,
      ]);
    }).toList();
  }

  List<ActivityPost> _filterPlans(List<ActivityPost> all, DateTime now) {
    return all.where((post) {
      if (!_belongsToBackend(post.isDemo)) return false;
      if (post.lat == null || post.lng == null) return false;
      if (!post.isLiveAt(now)) return false;
      if (!widget.matchesActivity(post.activityId)) return false;
      final activity = ActivityCatalog.byId(post.activityId);
      return _matchesQuery([
        post.ownerName,
        post.description,
        post.areaName,
        post.city,
        activity.title,
        activity.shortTitle,
      ]);
    }).toList();
  }

  Availability? _selectedPerson(List<Availability> people) {
    final uid = _selectedPersonUid;
    if (uid == null) return null;
    for (final item in people) {
      if (item.uid == uid) return item;
    }
    return null;
  }

  ActivityPost? _selectedPlan(List<ActivityPost> plans) {
    final id = _selectedPostId;
    if (id == null) return null;
    for (final item in plans) {
      if (item.id == id) return item;
    }
    return null;
  }

  // ---------------------------------------------------------------- Camera

  LatLng _centerFor(List<Availability> people, List<ActivityPost> plans) {
    if (widget.user.hasLocation) {
      return LatLng(widget.user.lat!, widget.user.lng!);
    }
    if (people.isNotEmpty) {
      return LatLng(people.first.lat!, people.first.lng!);
    }
    if (plans.isNotEmpty) {
      return LatLng(plans.first.lat!, plans.first.lng!);
    }
    // Neutral fallback; the "Use my location" prompt centres the map.
    return const LatLng(30.3753, 69.3451);
  }

  double _zoomFor(List<Availability> people, List<ActivityPost> plans) {
    if (widget.user.hasLocation || people.isNotEmpty || plans.isNotEmpty) {
      return 12;
    }
    return 4.8;
  }

  void _scheduleAutoCenter(
    List<Availability> people,
    List<ActivityPost> plans,
  ) {
    if (_autoCenterDone || _autoCenterScheduled) return;
    _autoCenterScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _autoCenterScheduled = false;
      if (_autoCenterDone || !_mapReady) return;
      _autoCenterDone = true;
      final points = <LatLng>[
        ...people.map((item) => LatLng(item.lat!, item.lng!)),
        ...plans.map((item) => LatLng(item.lat!, item.lng!)),
      ];
      if (points.isEmpty) return;
      if (points.length == 1) {
        _mapController.move(points.first, 12.2);
        return;
      }
      _mapController.fitCamera(
        CameraFit.bounds(
          bounds: LatLngBounds.fromPoints(points),
          padding: const EdgeInsets.all(72),
          maxZoom: 13,
        ),
      );
    });
  }

  Future<void> _useMyLocation() async {
    if (_locating) return;
    setState(() => _locating = true);
    try {
      final place = await LocationService.currentCoarse(
        demoMode: widget.repo.isDemo,
      );
      await widget.repo.updateApproximateLocation(
        lat: place.lat,
        lng: place.lng,
      );
      if (!mounted) return;
      _autoCenterDone = true;
      if (_mapReady) {
        _mapController.move(LatLng(place.lat, place.lng), 12.2);
      }
      showSathSnack(
        context,
        widget.repo.isDemo
            ? 'Demo area applied (about 1 km precision).'
            : 'Approximate area updated (about 1 km precision).',
      );
    } catch (error) {
      if (mounted) showSathSnack(context, error.toString(), error: true);
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  Future<void> _recenterOrLocate() async {
    if (widget.user.hasLocation) {
      if (_mapReady) {
        _mapController.move(LatLng(widget.user.lat!, widget.user.lng!), 12.2);
      }
      return;
    }
    await _useMyLocation();
  }

  Future<void> _requestPerson(Availability item) async {
    // The request sheet handles its own loading/sending state; the map keeps
    // its card still while the modal is open.
    if (_requestSheetOpen) return;
    _requestSheetOpen = true;
    try {
      await widget.onRequestPerson(item);
      if (mounted) setState(() => _selectedPersonUid = null);
    } finally {
      _requestSheetOpen = false;
    }
  }

  Future<void> _requestPlan(ActivityPost post) async {
    if (_requestSheetOpen) return;
    _requestSheetOpen = true;
    try {
      await widget.onRequestPost(post);
      if (mounted) setState(() => _selectedPostId = null);
    } finally {
      _requestSheetOpen = false;
    }
  }

  void _clearSelection() {
    if (_selectedPersonUid == null && _selectedPostId == null) return;
    setState(() {
      _selectedPersonUid = null;
      _selectedPostId = null;
    });
  }

  // ------------------------------------------------------------------ Build

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Availability>>(
      stream: _peopleStream,
      builder: (context, peopleSnap) {
        return StreamBuilder<List<ActivityPost>>(
          stream: _plansStream,
          builder: (context, plansSnap) {
            final now = DateTime.now();
            final people = _filterPeople(
              peopleSnap.data ?? const <Availability>[],
              now,
            );
            final plans = _filterPlans(
              plansSnap.data ?? const <ActivityPost>[],
              now,
            );
            final selectedPerson = _selectedPerson(people);
            final selectedPlan = _selectedPlan(plans);
            final waitingPeople =
                peopleSnap.connectionState == ConnectionState.waiting &&
                !peopleSnap.hasData;
            final waitingPlans =
                plansSnap.connectionState == ConnectionState.waiting &&
                !plansSnap.hasData;
            final loading = waitingPeople || waitingPlans;
            final error = peopleSnap.error ?? plansSnap.error;
            final hasPins = people.isNotEmpty || plans.isNotEmpty;

            if (!loading && hasPins) {
              _scheduleAutoCenter(people, plans);
            }

            final selectedCard = selectedPerson != null
                ? _SelectedPersonCard(
                    item: selectedPerson,
                    me: widget.user,
                    onClose: _clearSelection,
                    onRequest: () => _requestPerson(selectedPerson),
                  )
                : selectedPlan != null
                ? _SelectedPlanCard(
                    post: selectedPlan,
                    me: widget.user,
                    onClose: _clearSelection,
                    onRequest: () => _requestPlan(selectedPlan),
                  )
                : null;

            return Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 88),
              child: Container(
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: context.cardHighColor,
                  borderRadius: BorderRadius.circular(26),
                  border: Border.all(color: context.borderColor),
                ),
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: _buildMap(
                        context,
                        people: people,
                        plans: plans,
                        selectedPerson: selectedPerson,
                        selectedPlan: selectedPlan,
                      ),
                    ),
                    Positioned(
                      left: 12,
                      top: 12,
                      child: _MapOverlayHeader(
                        liveCount: people.length,
                        planCount: plans.length,
                        demo: widget.repo.isDemo,
                      ),
                    ),
                    Positioned(
                      right: 12,
                      top: 12,
                      child: _RoundMapButton(
                        tooltip: widget.user.hasLocation
                            ? 'Recenter on my approximate area'
                            : 'Use my approximate location',
                        busy: _locating,
                        onTap: _recenterOrLocate,
                      ),
                    ),
                    if (selectedCard != null)
                      Positioned(
                        left: 10,
                        right: 10,
                        bottom: 10,
                        child: selectedCard,
                      )
                    else if (loading && !hasPins)
                      Positioned(
                        left: 24,
                        right: 24,
                        bottom: 42,
                        child: _MapNote(
                          child: SathLoader(
                            label: widget.repo.isDemo
                                ? 'Loading demo map…'
                                : 'Loading nearby map…',
                          ),
                        ),
                      )
                    else if (error != null && !hasPins)
                      Positioned(
                        left: 14,
                        right: 14,
                        bottom: 14,
                        child: _MapNote(
                          child: Row(
                            children: [
                              const Icon(
                                Icons.cloud_off_rounded,
                                size: 18,
                                color: AppColors.coral,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  error.toString(),
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: context.mutedColor,
                                    fontSize: 11,
                                    height: 1.35,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    else if (!hasPins)
                      Positioned(
                        left: 12,
                        right: 12,
                        bottom: 12,
                        child: _EmptyPinsCard(
                          showLocate: !widget.user.hasLocation,
                          locating: _locating,
                          onLocate: _useMyLocation,
                        ),
                      )
                    else if (!widget.user.hasLocation)
                      Positioned(
                        left: 12,
                        right: 12,
                        bottom: 12,
                        child: Center(
                          child: _LocatePill(
                            locating: _locating,
                            onTap: _useMyLocation,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildMap(
    BuildContext context, {
    required List<Availability> people,
    required List<ActivityPost> plans,
    required Availability? selectedPerson,
    required ActivityPost? selectedPlan,
  }) {
    final userHasLocation = widget.user.hasLocation;
    final circles = <CircleMarker>[
      if (userHasLocation)
        CircleMarker(
          point: LatLng(widget.user.lat!, widget.user.lng!),
          radius: 680,
          useRadiusInMeter: true,
          color: AppColors.electricBlue.withValues(alpha: 0.10),
          borderColor: AppColors.electricBlue.withValues(alpha: 0.42),
          borderStrokeWidth: 1.2,
        ),
      if (selectedPerson != null)
        CircleMarker(
          point: LatLng(selectedPerson.lat!, selectedPerson.lng!),
          radius: 680,
          useRadiusInMeter: true,
          color: AppColors.mint.withValues(alpha: 0.14),
          borderColor: AppColors.mint.withValues(alpha: 0.6),
          borderStrokeWidth: 1.2,
        ),
      if (selectedPlan != null)
        CircleMarker(
          point: LatLng(selectedPlan.lat!, selectedPlan.lng!),
          radius: 680,
          useRadiusInMeter: true,
          color: AppColors.primary.withValues(alpha: 0.12),
          borderColor: AppColors.primary.withValues(alpha: 0.55),
          borderStrokeWidth: 1.2,
        ),
    ];

    return FlutterMap(
      key: const ValueKey('nearby-map'),
      mapController: _mapController,
      options: MapOptions(
        initialCenter: _centerFor(people, plans),
        initialZoom: _zoomFor(people, plans),
        minZoom: 2,
        maxZoom: 18,
        backgroundColor: context.cardHighColor,
        interactionOptions: const InteractionOptions(
          flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
        ),
        onTap: (_, _) => _clearSelection(),
        onMapReady: () {
          if (!mounted) return;
          _mapReady = true;
          setState(() {});
        },
      ),
      children: [
        TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'com.sath.app',
          maxZoom: 19,
        ),
        if (circles.isNotEmpty) CircleLayer(circles: circles),
        MarkerLayer(
          markers: [
            ...plans.map(
              (plan) => Marker(
                point: LatLng(plan.lat!, plan.lng!),
                width: 58,
                height: 66,
                alignment: Alignment.bottomCenter,
                child: _PlanPin(
                  key: ValueKey('map-plan-${plan.id}'),
                  post: plan,
                  selected: plan.id == _selectedPostId,
                  onTap: () => setState(() {
                    _selectedPostId = plan.id;
                    _selectedPersonUid = null;
                  }),
                ),
              ),
            ),
            ...people.map(
              (person) => Marker(
                point: LatLng(person.lat!, person.lng!),
                width: 66,
                height: 74,
                alignment: Alignment.bottomCenter,
                child: _PersonPin(
                  key: ValueKey('map-person-${person.uid}'),
                  item: person,
                  selected: person.uid == _selectedPersonUid,
                  onTap: () => setState(() {
                    _selectedPersonUid = person.uid;
                    _selectedPostId = null;
                  }),
                ),
              ),
            ),
            if (userHasLocation)
              Marker(
                point: LatLng(widget.user.lat!, widget.user.lng!),
                width: 130,
                height: 60,
                alignment: Alignment.bottomCenter,
                child: const _MePin(key: ValueKey('map-me')),
              ),
          ],
        ),
        SimpleAttributionLayer.singleLink(
          text: '© OpenStreetMap contributors',
          backgroundColor: context.cardColor.withValues(alpha: 0.88),
          foregroundColor: context.mutedColor,
        ),
      ],
    );
  }
}

// ------------------------------------------------------------------ Markers

class _PersonPin extends StatelessWidget {
  const _PersonPin({
    super.key,
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final Availability item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final activity = ActivityCatalog.byId(item.activityId);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOut,
            padding: EdgeInsets.all(selected ? 3.5 : 3),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: activity.gradient,
              border: Border.all(color: Colors.white, width: selected ? 3 : 2),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: selected ? 0.34 : 0.24),
                  blurRadius: selected ? 16 : 9,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                UserAvatar(
                  name: item.name,
                  photoUrl: item.photoUrl,
                  size: selected ? 44 : 38,
                  borderWidth: 0,
                ),
                Positioned(
                  right: -4,
                  bottom: -3,
                  child: Container(
                    padding: const EdgeInsets.all(2.5),
                    decoration: BoxDecoration(
                      color: context.cardColor,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: activity.colors.last.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Text(
                      activity.emoji,
                      style: TextStyle(fontSize: selected ? 11 : 9.5),
                    ),
                  ),
                ),
              ],
            ),
          ),
          CustomPaint(
            size: const Size(12, 7),
            painter: _PinTailPainter(activity.colors.last),
          ),
        ],
      ),
    );
  }
}

class _PlanPin extends StatelessWidget {
  const _PlanPin({
    super.key,
    required this.post,
    required this.selected,
    required this.onTap,
  });

  final ActivityPost post;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final activity = ActivityCatalog.byId(post.activityId);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOut,
            width: selected ? 44 : 38,
            height: selected ? 44 : 38,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: AppColors.brandGradient,
              border: Border.all(color: Colors.white, width: selected ? 3 : 2),
              boxShadow: [
                BoxShadow(
                  color: AppColors.primary.withValues(
                    alpha: selected ? 0.45 : 0.28,
                  ),
                  blurRadius: selected ? 16 : 9,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Text(
              activity.emoji,
              style: TextStyle(fontSize: selected ? 18 : 15),
            ),
          ),
          CustomPaint(
            size: const Size(12, 7),
            painter: _PinTailPainter(AppColors.primaryDeep),
          ),
        ],
      ),
    );
  }
}

class _MePin extends StatelessWidget {
  const _MePin({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            color: context.cardColor.withValues(alpha: 0.94),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: AppColors.electricBlue.withValues(alpha: 0.4),
            ),
          ),
          child: const Text(
            'You · approx.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 8.5,
              fontWeight: FontWeight.w800,
              color: AppColors.electricBlue,
            ),
          ),
        ),
        const SizedBox(height: 2),
        Container(
          width: 22,
          height: 22,
          decoration: BoxDecoration(
            color: AppColors.electricBlue,
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 3),
            boxShadow: [
              BoxShadow(
                color: AppColors.electricBlue.withValues(alpha: 0.4),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PinTailPainter extends CustomPainter {
  const _PinTailPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = ui.Path()
      ..moveTo(0, 0)
      ..lineTo(size.width / 2, size.height)
      ..lineTo(size.width, 0)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _PinTailPainter oldDelegate) =>
      oldDelegate.color != color;
}

// -------------------------------------------------------------- Map overlays

class _MapOverlayHeader extends StatelessWidget {
  const _MapOverlayHeader({
    required this.liveCount,
    required this.planCount,
    required this.demo,
  });

  final int liveCount;
  final int planCount;
  final bool demo;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _Chip(
          icon: Icons.lock_outline_rounded,
          label: 'Approx. areas · exact GPS private',
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            _CountChip(color: AppColors.mint, label: '$liveCount live'),
            const SizedBox(width: 6),
            _CountChip(
              color: AppColors.primary,
              label: '$planCount ${planCount == 1 ? 'plan' : 'plans'}',
            ),
          ],
        ),
        if (demo) ...[
          const SizedBox(height: 6),
          const _Chip(
            icon: Icons.science_outlined,
            label: 'Demo map · sample people only',
            tint: AppColors.amber,
          ),
        ],
      ],
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.icon, required this.label, this.tint});

  final IconData icon;
  final String label;
  final Color? tint;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: context.cardColor.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: (tint ?? context.borderColor).withValues(
            alpha: tint == null ? 1 : 0.35,
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: context.isDark ? 0.3 : 0.1),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12.5, color: tint ?? context.mutedColor),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              color: tint ?? context.mutedColor,
              fontSize: 9.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _CountChip extends StatelessWidget {
  const _CountChip({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: context.cardColor.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: context.isDark ? 0.25 : 0.08),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              color: context.inkColor,
              fontSize: 9.5,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _RoundMapButton extends StatelessWidget {
  const _RoundMapButton({
    required this.tooltip,
    required this.busy,
    required this.onTap,
  });

  final String tooltip;
  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: context.cardColor.withValues(alpha: 0.96),
        shape: const CircleBorder(),
        elevation: 2,
        shadowColor: Colors.black.withValues(alpha: 0.25),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: busy ? null : onTap,
          child: SizedBox(
            width: 42,
            height: 42,
            child: Center(
              child: busy
                  ? const SizedBox(
                      width: 17,
                      height: 17,
                      child: CircularProgressIndicator(strokeWidth: 2.2),
                    )
                  : const Icon(
                      Icons.my_location_rounded,
                      size: 19,
                      color: AppColors.primary,
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MapNote extends StatelessWidget {
  const _MapNote({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.cardColor.withValues(alpha: 0.97),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: context.borderColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: context.isDark ? 0.35 : 0.14),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _LocatePill extends StatelessWidget {
  const _LocatePill({required this.locating, required this.onTap});

  final bool locating;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: context.cardColor.withValues(alpha: 0.97),
      borderRadius: BorderRadius.circular(22),
      elevation: 3,
      shadowColor: Colors.black.withValues(alpha: 0.22),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: locating ? null : onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (locating)
                const SizedBox(
                  width: 13,
                  height: 13,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              else
                const Icon(
                  Icons.my_location_rounded,
                  size: 15,
                  color: AppColors.primary,
                ),
              const SizedBox(width: 7),
              Text(
                locating ? 'Finding your area…' : 'Use my approximate location',
                style: TextStyle(
                  color: context.inkColor,
                  fontSize: 11,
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

class _EmptyPinsCard extends StatelessWidget {
  const _EmptyPinsCard({
    required this.showLocate,
    required this.locating,
    required this.onLocate,
  });

  final bool showLocate;
  final bool locating;
  final VoidCallback onLocate;

  @override
  Widget build(BuildContext context) {
    return _MapNote(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: const Icon(
                  Icons.map_outlined,
                  size: 18,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'No live pins here yet',
                      style: TextStyle(
                        color: context.inkColor,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Go available or post a plan and your approximate area will appear on the map.',
                      style: TextStyle(
                        color: context.mutedColor,
                        fontSize: 10.5,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (showLocate) ...[
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: locating ? null : onLocate,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 40),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(13),
                  ),
                  textStyle: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                icon: locating
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.my_location_rounded, size: 16),
                label: Text(
                  locating
                      ? 'Finding your area…'
                      : 'Use my approximate location',
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ----------------------------------------------------------- Selection cards

class _SelectedPersonCard extends StatelessWidget {
  const _SelectedPersonCard({
    required this.item,
    required this.me,
    required this.onClose,
    required this.onRequest,
  });

  final Availability item;
  final SathUser me;
  final VoidCallback onClose;
  final VoidCallback onRequest;

  @override
  Widget build(BuildContext context) {
    final activity = ActivityCatalog.byId(item.activityId);
    final distance = LocationUtils.distanceKm(
      me.lat,
      me.lng,
      item.lat,
      item.lng,
    );
    return _SelectionShell(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              UserAvatar(
                name: item.name,
                photoUrl: item.photoUrl,
                size: 42,
                borderWidth: 0,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${item.name}, ${item.age}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: context.inkColor,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${activity.emoji} ${activity.title} · ${SathFormat.remainingLabel(item.expiresAt)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: activity.colors.last,
                        fontSize: 10.8,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${item.locationLabel} · ${SathFormat.shortDistance(distance)} away · approx. area',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: context.mutedColor,
                        fontSize: 10.3,
                      ),
                    ),
                  ],
                ),
              ),
              _CloseButton(onTap: onClose),
            ],
          ),
          const SizedBox(height: 10),
          _RequestButton(label: 'Ask to join', onPressed: onRequest),
        ],
      ),
    );
  }
}

class _SelectedPlanCard extends StatelessWidget {
  const _SelectedPlanCard({
    required this.post,
    required this.me,
    required this.onClose,
    required this.onRequest,
  });

  final ActivityPost post;
  final SathUser me;
  final VoidCallback onClose;
  final VoidCallback onRequest;

  @override
  Widget build(BuildContext context) {
    final activity = ActivityCatalog.byId(post.activityId);
    final distance = LocationUtils.distanceKm(
      me.lat,
      me.lng,
      post.lat,
      post.lng,
    );
    final isMine = post.ownerId == me.uid;
    return _SelectionShell(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              UserAvatar(
                name: post.ownerName,
                photoUrl: post.ownerPhotoUrl,
                size: 42,
                borderWidth: 0,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isMine ? 'Your plan' : post.ownerName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: context.inkColor,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${activity.emoji} ${activity.shortTitle} · ${SathFormat.planWhen(post.startsAt)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: activity.colors.last,
                        fontSize: 10.8,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${post.locationLabel} · ${SathFormat.shortDistance(distance)} away · approx. area',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: context.mutedColor,
                        fontSize: 10.3,
                      ),
                    ),
                  ],
                ),
              ),
              _CloseButton(onTap: onClose),
            ],
          ),
          if (post.description.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                post.description.trim(),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: context.mutedColor,
                  fontSize: 11,
                  height: 1.35,
                ),
              ),
            ),
          ],
          const SizedBox(height: 10),
          if (isMine)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 11),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: context.cardHighColor,
                borderRadius: BorderRadius.circular(13),
              ),
              child: Text(
                'This is your plan — manage it from Discover → Plans',
                style: TextStyle(
                  color: context.mutedColor,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            )
          else
            _RequestButton(
              label: 'Ask to join this plan',
              onPressed: onRequest,
            ),
        ],
      ),
    );
  }
}

class _SelectionShell extends StatelessWidget {
  const _SelectionShell({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: context.cardColor.withValues(alpha: 0.98),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: context.borderColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: context.isDark ? 0.42 : 0.16),
            blurRadius: 22,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _CloseButton extends StatelessWidget {
  const _CloseButton({required this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: onTap,
      tooltip: 'Close',
      visualDensity: VisualDensity.compact,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
      icon: Icon(Icons.close_rounded, size: 18, color: context.mutedColor),
    );
  }
}

class _RequestButton extends StatelessWidget {
  const _RequestButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: FilledButton.icon(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          minimumSize: const Size(0, 42),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(13),
          ),
          textStyle: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w800,
          ),
        ),
        icon: const Icon(Icons.waving_hand_rounded, size: 16),
        label: Text(label),
      ),
    );
  }
}
