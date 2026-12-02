import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/localization/app_settings.dart';
import '../../../core/services/api_service.dart';
import '../../../core/widgets/app_image.dart';
import '../../chat/models/chat_model.dart';

/// Real Worldwide Employer & Employee Live GPS Tracker.
/// - Employees CANNOT manually select or spoof their location.
/// - Device automatically requests Location Services / GPS permission and uploads exact lat/lng + street address.
/// - Employers can view any employee's exact live location anywhere in the world on an interactive map + Google Maps.
class LocationTrackerScreen extends StatefulWidget {
  final VoidCallback onBack;
  final Function(ChatUser user) onChatWithArtisan;
  final Function(ChatUser user) onCallArtisan;

  const LocationTrackerScreen({
    super.key,
    required this.onBack,
    required this.onChatWithArtisan,
    required this.onCallArtisan,
  });

  @override
  State<LocationTrackerScreen> createState() => _LocationTrackerScreenState();
}

class _LocationTrackerScreenState extends State<LocationTrackerScreen> {
  final AppSettings _settings = AppSettings();
  final ChatRepository _chatRepo = ChatRepository();
  final MapController _mapController = MapController();
  final TextEditingController _searchCtrl = TextEditingController();

  List<ChatUser> _allUsers = [];
  ChatUser? _selectedUser;
  int _filterMode = 0; // 0: All Worldwide, 1: My Team (Employer), 2: Following
  String _transportMode = 'car'; // 'car' | 'bike' | 'leg'
  bool _isLoading = true;

  String _formatEtaForSelected() {
    if (_selectedUser == null || !_selectedUser!.hasExactGps || _settings.userLatitude == null || _settings.userLongitude == null) {
      return 'Live GPS';
    }
    final distMeters = Geolocator.distanceBetween(
      _settings.userLatitude!,
      _settings.userLongitude!,
      _selectedUser!.latitude!,
      _selectedUser!.longitude!,
    );
    final km = distMeters / 1000.0;
    final speedKmh = _transportMode == 'car' ? 35.0 : (_transportMode == 'bike' ? 22.0 : 5.0);
    final mins = (km / speedKmh * 60.0).ceil().clamp(1, 9999);
    final etaText = mins >= 60 ? '${mins ~/ 60}h ${mins % 60}m' : '$mins min';
    final distText = km < 1 ? '${distMeters.round()}m' : '${km.toStringAsFixed(1)}km';
    return '$distText · $etaText';
  }
  bool _mapReady = false;
  Timer? _livePollTimer;

  @override
  void initState() {
    super.initState();
    // Instant 0ms display from cached real employees (never block UI waiting for GPS fix!)
    if (_chatRepo.activeArtisans.isNotEmpty) {
      _allUsers = List<ChatUser>.from(_chatRepo.activeArtisans);
      final withGps = _allUsers.where((u) => u.hasExactGps);
      _selectedUser = withGps.isNotEmpty ? withGps.first : _allUsers.first;
      _isLoading = false;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _refreshAll(promptSettingsIfOff: false);
    });
    _livePollTimer = Timer.periodic(const Duration(seconds: 25), (_) {
      _loadUsersOnly();
    });
  }

  @override
  void dispose() {
    _livePollTimer?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _refreshAll({bool promptSettingsIfOff = false}) async {
    if (_allUsers.isEmpty && mounted) setState(() => _isLoading = true);
    // Run employee fetch and device GPS grab IN PARALLEL so employees appear immediately!
    await Future.wait([
      _loadUsersOnly(),
      _settings.captureDeviceGpsLocation(openSettingsIfOff: promptSettingsIfOff),
    ]);
    if (mounted) {
      setState(() => _isLoading = false);
      if (_selectedUser != null && _selectedUser!.hasExactGps) {
        _moveMapTo(_selectedUser!.latitude!, _selectedUser!.longitude!, zoom: 15.5);
      } else if (_settings.userLatitude != null && _settings.userLongitude != null) {
        _moveMapTo(_settings.userLatitude!, _settings.userLongitude!, zoom: 14.5);
      }
    }
  }

  Future<void> _loadUsersOnly() async {
    final users = await _chatRepo.refreshRealUsers();
    if (!mounted) return;
    setState(() {
      _allUsers = users;
      if (_selectedUser != null) {
        final match = users.where((u) => u.email.toLowerCase() == _selectedUser!.email.toLowerCase());
        _selectedUser = match.isNotEmpty ? match.first : (users.isNotEmpty ? users.first : null);
      } else if (users.isNotEmpty) {
        final withGps = users.where((u) => u.hasExactGps);
        _selectedUser = withGps.isNotEmpty ? withGps.first : users.first;
      }
    });
  }

  void _moveMapTo(double lat, double lng, {double zoom = 16.0}) {
    if (!_mapReady) return;
    try {
      _mapController.move(LatLng(lat, lng), zoom);
    } catch (_) {}
  }

  void _selectEmployee(ChatUser user) {
    setState(() => _selectedUser = user);
    if (user.hasExactGps) {
      _moveMapTo(user.latitude!, user.longitude!, zoom: 16.0);
    }
  }

  Future<void> _toggleTeam(ChatUser user) async {
    if (_settings.userEmail.isEmpty || user.email.isEmpty) return;
    final next = !user.inMyTeam;
    setState(() {
      _allUsers = _allUsers.map((u) => u.email == user.email ? u.copyWith(inMyTeam: next) : u).toList();
      if (_selectedUser?.email == user.email) {
        _selectedUser = _selectedUser!.copyWith(inMyTeam: next);
      }
    });
    final res = await MobileApiService().toggleTeamMember(
      employerEmail: _settings.userEmail,
      employeeEmail: user.email,
      label: user.role,
    );
    if (!mounted) return;
    if (res['success'] == true) {
      final inTeam = res['in_team'] == true;
      setState(() {
        _allUsers = _allUsers.map((u) => u.email == user.email ? u.copyWith(inMyTeam: inTeam) : u).toList();
        if (_selectedUser?.email == user.email) {
          _selectedUser = _selectedUser!.copyWith(inMyTeam: inTeam);
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(inTeam ? '${user.name} added to My Team!' : '${user.name} removed from My Team.'),
          backgroundColor: inTeam ? AppColors.fbGreen : AppColors.primary,
        ),
      );
    }
  }

  Future<void> _toggleFollow(ChatUser user) async {
    if (_settings.userEmail.isEmpty || user.email.isEmpty) return;
    final next = !user.isFollowing;
    final nextCount = next ? user.followersCount + 1 : (user.followersCount > 0 ? user.followersCount - 1 : 0);
    setState(() {
      _allUsers = _allUsers
          .map((u) => u.email == user.email ? u.copyWith(isFollowing: next, followersCount: nextCount) : u)
          .toList();
      if (_selectedUser?.email == user.email) {
        _selectedUser = _selectedUser!.copyWith(isFollowing: next, followersCount: nextCount);
      }
    });
    final res = await MobileApiService().toggleFollow(
      followerEmail: _settings.userEmail,
      followingEmail: user.email,
    );
    if (!mounted) return;
    if (res['success'] == true) {
      final isF = res['is_following'] == true;
      final cnt = (res['followers_count'] as num?)?.toInt() ?? nextCount;
      setState(() {
        _allUsers = _allUsers
            .map((u) => u.email == user.email ? u.copyWith(isFollowing: isF, followersCount: cnt) : u)
            .toList();
        if (_selectedUser?.email == user.email) {
          _selectedUser = _selectedUser!.copyWith(isFollowing: isF, followersCount: cnt);
        }
      });
    }
  }

  Future<void> _openExactPlaceInGoogleMaps(ChatUser user) async {
    if (!user.hasExactGps) return;
    final lat = user.latitude!.toStringAsFixed(6);
    final lng = user.longitude!.toStringAsFixed(6);
    final uri = Uri.parse('https://www.google.com/maps/search/?api=1&query=$lat,$lng');
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Exact GPS: $lat, $lng'), backgroundColor: AppColors.primary),
      );
    }
  }

  String _formatDistanceFromMe(ChatUser user) {
    if (!user.hasExactGps || _settings.userLatitude == null || _settings.userLongitude == null) {
      return user.city.isNotEmpty ? user.city : 'Awaiting GPS';
    }
    final meters = Geolocator.distanceBetween(
      _settings.userLatitude!,
      _settings.userLongitude!,
      user.latitude!,
      user.longitude!,
    );
    if (meters < 1000) {
      return '${meters.toStringAsFixed(0)} m away';
    }
    final km = meters / 1000.0;
    if (km < 100) {
      return '${km.toStringAsFixed(1)} km away';
    }
    return '${km.toStringAsFixed(0)} km away';
  }

  String _formatUpdatedAgo(String? iso) {
    if (iso == null || iso.isEmpty) return 'Live';
    final dt = DateTime.tryParse(iso)?.toLocal();
    if (dt == null) return 'Live';
    final diff = DateTime.now().difference(dt);
    if (diff.inSeconds < 60) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    return '${diff.inDays}d ago';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = _settings.isDarkMode;
    final query = _searchCtrl.text.trim().toLowerCase();
    final teamCount = _allUsers.where((u) => u.inMyTeam).length;
    final followingCount = _allUsers.where((u) => u.isFollowing).length;

    final modeUsers = _filterMode == 1
        ? _allUsers.where((u) => u.inMyTeam).toList()
        : (_filterMode == 2 ? _allUsers.where((u) => u.isFollowing).toList() : _allUsers);

    final filtered = query.isEmpty
        ? modeUsers
        : modeUsers.where((u) {
            return u.name.toLowerCase().contains(query) ||
                u.email.toLowerCase().contains(query) ||
                u.role.toLowerCase().contains(query) ||
                u.exactAddress.toLowerCase().contains(query) ||
                u.city.toLowerCase().contains(query);
          }).toList();

    final ChatUser? activeSelected = filtered.isEmpty
        ? null
        : (filtered.any((u) => u.email == _selectedUser?.email)
            ? filtered.firstWhere((u) => u.email == _selectedUser?.email)
            : filtered.first);

    final trackedCount = filtered.where((u) => u.hasExactGps).length;

    final LatLng initialCenter = activeSelected != null && activeSelected.hasExactGps
        ? LatLng(activeSelected.latitude!, activeSelected.longitude!)
        : (_settings.userLatitude != null && _settings.userLongitude != null
            ? LatLng(_settings.userLatitude!, _settings.userLongitude!)
            : const LatLng(6.5244, 3.3792));

    return Scaffold(
      backgroundColor: AppColors.scaffoldBg(isDark),
      body: SafeArea(
        child: Column(
          children: [
            // 1. Top Header: Auto-GPS Locked Location (NO manual location picker!)
            Container(
              color: AppColors.cardBg(isDark),
              padding: const EdgeInsets.fromLTRB(8, 8, 12, 8),
              child: Column(
                children: [
                  Row(
                    children: [
                      IconButton(
                        icon: Icon(Icons.arrow_back_ios_new_rounded, color: AppColors.iconCol(isDark), size: 20),
                        onPressed: widget.onBack,
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Worldwide Live GPS Tracker',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: AppColors.textPrimaryCol(isDark),
                                fontSize: 15.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Row(
                              children: [
                                Icon(
                                  Icons.my_location_rounded,
                                  size: 12,
                                  color: _settings.locationServiceDisabled || _settings.locationPermissionDenied
                                      ? AppColors.fbLoveRed
                                      : AppColors.fbGreen,
                                ),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    _settings.userExactAddress.isNotEmpty
                                        ? _settings.userExactAddress
                                        : _settings.userCity,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: AppColors.textSecondaryCol(isDark),
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Refresh Live GPS & Employees',
                        icon: _isLoading
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(color: AppColors.primary, strokeWidth: 2),
                              )
                            : const Icon(Icons.refresh_rounded, color: AppColors.primaryAccent, size: 22),
                        onPressed: () => _refreshAll(promptSettingsIfOff: true),
                      ),
                    ],
                  ),

                  // Search any employee worldwide by name, trade, city or street
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 4, 4, 2),
                    child: Container(
                      height: 38,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: AppColors.inputBg(isDark),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: AppColors.borderCol(isDark)),
                      ),
                      child: TextField(
                        controller: _searchCtrl,
                        onChanged: (_) => setState(() {}),
                        style: TextStyle(color: AppColors.textPrimaryCol(isDark), fontSize: 13),
                        decoration: InputDecoration(
                          icon: const Icon(Icons.search_rounded, color: AppColors.primaryAccent, size: 18),
                          hintText: 'Find employee by name, city, or country...',
                          hintStyle: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 12.5),
                          border: InputBorder.none,
                          isDense: true,
                        ),
                      ),
                    ),
                  ),

                  // Employer Filter Tabs: All Worldwide | My Team | Following
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 8, 4, 2),
                    child: Row(
                      children: [
                        _buildFilterChip('All (${_allUsers.length})', 0, isDark),
                        const SizedBox(width: 6),
                        _buildFilterChip('My Team ($teamCount)', 1, isDark, highlightGreen: true),
                        const SizedBox(width: 6),
                        _buildFilterChip('Following ($followingCount)', 2, isDark),
                      ],
                    ),
                  ),

                  // Turn-On Device GPS Prompt Banner (if device location is OFF or denied)
                  if (_settings.locationServiceDisabled || _settings.locationPermissionDenied)
                    GestureDetector(
                      onTap: () => _refreshAll(promptSettingsIfOff: true),
                      child: Container(
                        margin: const EdgeInsets.fromLTRB(8, 8, 4, 2),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                        decoration: BoxDecoration(
                          color: AppColors.fbLoveRed.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.fbLoveRed.withValues(alpha: 0.5)),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.location_off_rounded, color: AppColors.fbLoveRed, size: 18),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _settings.locationServiceDisabled
                                    ? 'Location is OFF. Tap to turn on your device GPS.'
                                    : 'Location permission needed. Tap to allow GPS access.',
                                style: const TextStyle(
                                  color: AppColors.fbLoveRed,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const Text(
                              'TURN ON',
                              style: TextStyle(
                                color: AppColors.fbLoveRed,
                                fontSize: 11,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),

            // 2. Real Worldwide Interactive Map (OpenStreetMap — works anywhere on Earth!)
            Expanded(
              child: Stack(
                children: [
                  FlutterMap(
                    mapController: _mapController,
                    options: MapOptions(
                      initialCenter: initialCenter,
                      initialZoom: _selectedUser?.hasExactGps == true ? 15.0 : 12.0,
                      minZoom: 2.0,
                      maxZoom: 19.0,
                      onMapReady: () {
                        _mapReady = true;
                        if (_selectedUser != null && _selectedUser!.hasExactGps) {
                          _moveMapTo(_selectedUser!.latitude!, _selectedUser!.longitude!, zoom: 15.5);
                        }
                      },
                    ),
                    children: [
                      TileLayer(
                        urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                        userAgentPackageName: 'com.localfix.mobile',
                        errorTileCallback: (_, __, ___) {},
                      ),
                      MarkerLayer(
                        markers: [
                          // Employer / Current User's Own Exact Device GPS Pin
                          if (_settings.userLatitude != null && _settings.userLongitude != null)
                            Marker(
                              point: LatLng(_settings.userLatitude!, _settings.userLongitude!),
                              width: 48,
                              height: 48,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(3),
                                    decoration: BoxDecoration(
                                      color: AppColors.fbBlue,
                                      shape: BoxShape.circle,
                                      border: Border.all(color: Colors.white, width: 2.5),
                                      boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 6)],
                                    ),
                                    child: const Icon(Icons.my_location_rounded, color: Colors.white, size: 16),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                    decoration: BoxDecoration(
                                      color: AppColors.fbBlue,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: const Text(
                                      'You',
                                      style: TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold),
                                    ),
                                  ),
                                ],
                              ),
                            ),

                          // Every Real Registered Employee's Exact Worldwide GPS Pin
                          ...filtered.where((u) => u.hasExactGps).map((u) {
                            final isSelected = _selectedUser?.email == u.email;
                            return Marker(
                              point: LatLng(u.latitude!, u.longitude!),
                              width: isSelected ? 90 : 76,
                              height: isSelected ? 64 : 54,
                              child: GestureDetector(
                                onTap: () => _selectEmployee(u),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(2),
                                      decoration: BoxDecoration(
                                        color: isSelected ? AppColors.primary : Colors.white,
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: isSelected ? Colors.white : AppColors.primary,
                                          width: 2.5,
                                        ),
                                        boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 6)],
                                      ),
                                      child: CircleAvatar(
                                        radius: isSelected ? 16 : 13,
                                        backgroundColor: AppColors.primary,
                                        backgroundImage: (u.avatar != null && u.avatar!.startsWith('http'))
                                            ? appImageProvider(u.avatar!)
                                            : null,
                                        onBackgroundImageError:
                                            (u.avatar != null && u.avatar!.startsWith('http')) ? (_, __) {} : null,
                                        child: (u.avatar == null || !u.avatar!.startsWith('http'))
                                            ? Text(
                                                u.name.isNotEmpty ? u.name[0].toUpperCase() : 'U',
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              )
                                            : null,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                      decoration: BoxDecoration(
                                        color: isSelected ? AppColors.primary : Colors.black87,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        u.name.split(' ').first,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 9.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }),
                        ],
                      ),
                    ],
                  ),

                  // Top-Left Worldwide Live Counter Pill
                  Positioned(
                    top: 10,
                    left: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: AppColors.cardBg(isDark).withValues(alpha: 0.94),
                        borderRadius: BorderRadius.circular(18),
                        boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 8)],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: const BoxDecoration(color: AppColors.fbGreen, shape: BoxShape.circle),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Worldwide GPS · $trackedCount live · ${_formatEtaForSelected()}',
                            style: TextStyle(
                              color: AppColors.textPrimaryCol(isDark),
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Bottom-Left Car / Bike / Leg Transport Selector
                  Positioned(
                    bottom: 12,
                    left: 12,
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: AppColors.cardBg(isDark).withValues(alpha: 0.94),
                        borderRadius: BorderRadius.circular(18),
                        boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 8)],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (final mode in const [
                            ('car', 'Car', Icons.directions_car_rounded),
                            ('bike', 'Bike', Icons.two_wheeler_rounded),
                            ('leg', 'Leg', Icons.directions_walk_rounded),
                          ])
                            GestureDetector(
                              onTap: () => setState(() => _transportMode = mode.$1),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                                decoration: BoxDecoration(
                                  color: _transportMode == mode.$1 ? AppColors.primary : Colors.transparent,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      mode.$3,
                                      size: 13,
                                      color: _transportMode == mode.$1 ? Colors.white : AppColors.textSecondaryCol(isDark),
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      mode.$2,
                                      style: TextStyle(
                                        color: _transportMode == mode.$1 ? Colors.white : AppColors.textSecondaryCol(isDark),
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),

                  // Top-Right Center on My GPS Button
                  Positioned(
                    top: 10,
                    right: 12,
                    child: Column(
                      children: [
                        FloatingActionButton.small(
                          heroTag: 'my_gps_btn',
                          backgroundColor: AppColors.cardBg(isDark),
                          onPressed: () async {
                            await _settings.captureDeviceGpsLocation(openSettingsIfOff: true);
                            if (_settings.userLatitude != null && _settings.userLongitude != null) {
                              _moveMapTo(_settings.userLatitude!, _settings.userLongitude!, zoom: 16.0);
                            }
                            if (mounted) setState(() {});
                          },
                          child: const Icon(Icons.my_location_rounded, color: AppColors.primaryAccent, size: 20),
                        ),
                        const SizedBox(height: 6),
                        FloatingActionButton.small(
                          heroTag: 'world_view_btn',
                          backgroundColor: AppColors.cardBg(isDark),
                          onPressed: () => _moveMapTo(initialCenter.latitude, initialCenter.longitude, zoom: 2.8),
                          child: const Icon(Icons.public_rounded, color: AppColors.primaryAccent, size: 20),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // 3. Bottom Employer Exact Location Panel + Employee Selector
            Container(
              color: AppColors.cardBg(isDark),
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              child: filtered.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.people_outline_rounded, color: AppColors.textSecondaryCol(isDark), size: 32),
                          const SizedBox(height: 6),
                          Text(
                            'No other registered employees found yet',
                            style: TextStyle(
                              color: AppColors.textPrimaryCol(isDark),
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'When employees sign up and turn on location, their exact GPS pin anywhere in the world appears here.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 11.5),
                          ),
                        ],
                      ),
                    )
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Selected Employee Exact Place Details Card
                        if (activeSelected != null) _buildSelectedEmployeeCard(activeSelected, isDark),

                        if (filtered.length > 1) ...[
                          const SizedBox(height: 8),
                          SizedBox(
                            height: 54,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              itemCount: filtered.length,
                              separatorBuilder: (_, __) => const SizedBox(width: 8),
                              itemBuilder: (_, idx) {
                                final u = filtered[idx];
                                final active = _selectedUser?.email == u.email;
                                return GestureDetector(
                                  onTap: () => _selectEmployee(u),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                    decoration: BoxDecoration(
                                      color: active
                                          ? AppColors.primary.withValues(alpha: isDark ? 0.28 : 0.12)
                                          : AppColors.inputBg(isDark),
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(
                                        color: active ? AppColors.primary : AppColors.borderCol(isDark),
                                        width: active ? 1.6 : 1,
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        CircleAvatar(
                                          radius: 16,
                                          backgroundColor: AppColors.primary,
                                          backgroundImage: (u.avatar != null && u.avatar!.startsWith('http'))
                                              ? appImageProvider(u.avatar!)
                                              : null,
                                          onBackgroundImageError:
                                              (u.avatar != null && u.avatar!.startsWith('http')) ? (_, __) {} : null,
                                          child: (u.avatar == null || !u.avatar!.startsWith('http'))
                                              ? Text(
                                                  u.name.isNotEmpty ? u.name[0].toUpperCase() : 'U',
                                                  style: const TextStyle(
                                                    color: Colors.white,
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.bold,
                                                  ),
                                                )
                                              : null,
                                        ),
                                        const SizedBox(width: 8),
                                        Column(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              u.name,
                                              style: TextStyle(
                                                color: AppColors.textPrimaryCol(isDark),
                                                fontSize: 12,
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                            Text(
                                              u.hasExactGps ? _formatDistanceFromMe(u) : 'Waiting for GPS',
                                              style: TextStyle(
                                                color: u.hasExactGps
                                                    ? AppColors.fbGreen
                                                    : AppColors.textSecondaryCol(isDark),
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ],
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterChip(String label, int mode, bool isDark, {bool highlightGreen = false}) {
    final active = _filterMode == mode;
    final activeColor = highlightGreen ? AppColors.fbGreen : AppColors.primary;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _filterMode = mode),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 6),
          decoration: BoxDecoration(
            color: active ? activeColor : AppColors.inputBg(isDark),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: active ? activeColor : AppColors.borderCol(isDark)),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: active ? Colors.white : AppColors.textSecondaryCol(isDark),
              fontSize: 11,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSelectedEmployeeCard(ChatUser user, bool isDark) {
    final hasGps = user.hasExactGps;
    final exactPlace = user.exactAddress.isNotEmpty
        ? user.exactAddress
        : (user.city.isNotEmpty ? user.city : 'Awaiting employee device GPS...');

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: AppColors.clayCard(isDark: isDark, radius: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: AppColors.primary,
                backgroundImage:
                    (user.avatar != null && user.avatar!.startsWith('http')) ? appImageProvider(user.avatar!) : null,
                onBackgroundImageError:
                    (user.avatar != null && user.avatar!.startsWith('http')) ? (_, __) {} : null,
                child: (user.avatar == null || !user.avatar!.startsWith('http'))
                    ? Text(
                        user.name.isNotEmpty ? user.name[0].toUpperCase() : 'U',
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                      )
                    : null,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            user.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: AppColors.textPrimaryCol(isDark),
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: hasGps
                                ? AppColors.fbGreen.withValues(alpha: 0.16)
                                : AppColors.inputBg(isDark),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            hasGps ? _formatUpdatedAgo(user.locationUpdatedAt) : 'No GPS yet',
                            style: TextStyle(
                              color: hasGps ? AppColors.fbGreen : AppColors.textSecondaryCol(isDark),
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    Text(
                      '${user.role} · ${_formatDistanceFromMe(user)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 11.5),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: AppColors.inputBg(isDark),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.location_on_rounded, color: AppColors.fbLoveRed, size: 15),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        exactPlace,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: AppColors.textPrimaryCol(isDark),
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                if (hasGps) ...[
                  const SizedBox(height: 3),
                  Text(
                    'GPS: ${user.latitude!.toStringAsFixed(6)}, ${user.longitude!.toStringAsFixed(6)}'
                    '${user.gpsAccuracy != null ? ' (±${user.gpsAccuracy!.toStringAsFixed(0)}m)' : ''}',
                    style: TextStyle(
                      color: AppColors.textSecondaryCol(isDark),
                      fontSize: 10.5,
                      fontFamily: 'monospace',
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 8),
          // Employer "My Team" + "Follow Pro" Action Pills
          Row(
            children: [
              Expanded(
                child: GestureDetector(
                  onTap: () => _toggleTeam(user),
                  child: Container(
                    height: 32,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    decoration: BoxDecoration(
                      color: user.inMyTeam
                          ? AppColors.fbGreen.withValues(alpha: 0.16)
                          : AppColors.inputBg(isDark),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: user.inMyTeam ? AppColors.fbGreen : AppColors.borderCol(isDark),
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          user.inMyTeam ? Icons.groups_rounded : Icons.group_add_rounded,
                          size: 14,
                          color: user.inMyTeam ? AppColors.fbGreen : AppColors.textSecondaryCol(isDark),
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            user.inMyTeam ? 'In My Team ✓' : '+ Add to My Team',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: user.inMyTeam ? AppColors.fbGreen : AppColors.textPrimaryCol(isDark),
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: GestureDetector(
                  onTap: () => _toggleFollow(user),
                  child: Container(
                    height: 32,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    decoration: BoxDecoration(
                      color: user.isFollowing
                          ? AppColors.primary.withValues(alpha: 0.14)
                          : AppColors.inputBg(isDark),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: user.isFollowing ? AppColors.primaryAccent : AppColors.borderCol(isDark),
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          user.isFollowing ? Icons.check_rounded : Icons.person_add_alt_1_rounded,
                          size: 14,
                          color: user.isFollowing ? AppColors.primaryAccent : AppColors.textSecondaryCol(isDark),
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            user.isFollowing ? 'Following (${user.followersCount})' : '+ Follow Pro',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: user.isFollowing ? AppColors.primaryAccent : AppColors.textPrimaryCol(isDark),
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              if (hasGps) ...[
                Expanded(
                  child: GestureDetector(
                    onTap: () => _openExactPlaceInGoogleMaps(user),
                    child: Container(
                      height: 36,
                      decoration: AppColors.clayButton(radius: 14),
                      alignment: Alignment.center,
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.map_rounded, color: Colors.white, size: 15),
                          SizedBox(width: 5),
                          Flexible(
                            child: Text(
                              'Google Maps',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w800),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => widget.onChatWithArtisan(user),
                  icon: const Icon(Icons.chat_rounded, size: 15),
                  label: const Text('Chat', overflow: TextOverflow.ellipsis),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.primaryAccent,
                    side: const BorderSide(color: AppColors.primaryAccent),
                    minimumSize: const Size(0, 36),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                onPressed: () => widget.onCallArtisan(user),
                style: IconButton.styleFrom(
                  backgroundColor: AppColors.fbGreen.withValues(alpha: 0.15),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                icon: const Icon(Icons.call_rounded, color: AppColors.fbGreen, size: 18),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
