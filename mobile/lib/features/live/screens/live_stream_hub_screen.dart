import 'dart:async';
import 'package:flutter/material.dart';
import '../../../core/localization/app_settings.dart';
import '../../../core/services/api_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_image.dart';
import 'live_stream_screen.dart';

/// TikTok-Style LocalFix LIVE Discover Page:
/// - Horizontal strip of Online / LIVE / Offline ("2m", "5m", "2h", "3d") users
/// - Filter pills: All Live (everyone: follow, non-follow, team, non-team), Following, My Team
/// - 2-Column tall portrait LIVE Streamers Grid just like TikTok LIVE
/// - Prominent "Go Live" button to start broadcasting with real WebRTC camera & mic
class LiveStreamHubScreen extends StatefulWidget {
  final VoidCallback onBack;
  final int? initialStreamId;

  const LiveStreamHubScreen({
    super.key,
    required this.onBack,
    this.initialStreamId,
  });

  @override
  State<LiveStreamHubScreen> createState() => _LiveStreamHubScreenState();
}

class _LiveStreamHubScreenState extends State<LiveStreamHubScreen> {
  final AppSettings _settings = AppSettings();

  int _filterTab = 0; // 0: All Live, 1: Following, 2: My Team
  String _selectedFixerGroup = 'All Fixers';
  bool _isLoading = true;

  static const List<String> _fixerGroups = [
    'All Fixers',
    'Electrical & Solar ⚡',
    'Plumbing & Pipe 🔧',
    'Auto & Mechanics 🚗',
    'Carpentry & Wood 🪚',
    'AC & Cooling ❄️',
    'Building & Masonry 🏗️',
    'Tech & Gadgets 📱',
  ];
  List<Map<String, dynamic>> _streams = [];
  Map<String, dynamic>? _activeWatchingStream;
  bool _openingHostStudio = false;
  bool _didAutoOpenInitial = false;
  Timer? _refreshTimer;

  @override
  void initState() {
    super.initState();
    if (MobileApiService().cachedLiveStreams.isNotEmpty) {
      _streams = List<Map<String, dynamic>>.from(MobileApiService().cachedLiveStreams);
      _isLoading = false;
    }
    _refreshAll(showSpinner: _streams.isEmpty);
    _refreshTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (_activeWatchingStream == null && !_openingHostStudio) {
        _refreshAll(showSpinner: false);
      }
    });
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  Future<void> _refreshAll({bool showSpinner = false}) async {
    if (showSpinner && mounted) setState(() => _isLoading = true);
    final streams = await MobileApiService().fetchLiveStreams(viewerEmail: _settings.userEmail);
    if (!mounted) return;

    Map<String, dynamic>? autoTarget;
    if (widget.initialStreamId != null && !_didAutoOpenInitial) {
      _didAutoOpenInitial = true;
      for (final s in streams) {
        if ((s['id'] as num?)?.toInt() == widget.initialStreamId) {
          autoTarget = s;
          break;
        }
      }
    }

    setState(() {
      _streams = streams;
      _isLoading = false;
      if (autoTarget != null) {
        _activeWatchingStream = autoTarget;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_activeWatchingStream != null) {
      return LiveStreamScreen(
        watchingStream: _activeWatchingStream,
        onBack: () {
          setState(() => _activeWatchingStream = null);
          _refreshAll(showSpinner: false);
        },
      );
    }
    if (_openingHostStudio) {
      return LiveStreamScreen(
        onBack: () {
          setState(() => _openingHostStudio = false);
          _refreshAll(showSpinner: false);
        },
      );
    }

    final activeStreams = _streams.where((s) => s['is_active'] != false).toList();
    final followingStreams = activeStreams.where((s) => s['is_following'] == true).toList();
    final teamStreams = activeStreams.where((s) => s['in_my_team'] == true).toList();
    final tabFiltered = _filterTab == 1
        ? followingStreams
        : (_filterTab == 2 ? teamStreams : activeStreams);
    final visibleStreams = _selectedFixerGroup == 'All Fixers'
        ? tabFiltered
        : tabFiltered.where((s) {
            final grp = (s['fixer_group'] ?? '').toString().toLowerCase();
            final trade = (s['host_trade'] ?? '').toString().toLowerCase();
            final target = _selectedFixerGroup.split(' ').first.toLowerCase();
            return grp == _selectedFixerGroup.toLowerCase() || grp.contains(target) || trade.contains(target);
          }).toList();

    // Strictly show ONLY people who are currently LIVE at this moment (no offline / non-live users)
    final liveNowStreams = visibleStreams;

    return Scaffold(
      backgroundColor: const Color(0xFF12161F),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1B212E),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 20),
          onPressed: widget.onBack,
        ),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
              decoration: BoxDecoration(
                color: Colors.redAccent,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.sensors_rounded, color: Colors.white, size: 13),
                  SizedBox(width: 3),
                  Text('LIVE', style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w900)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            const Text(
              'LocalFix LIVE',
              style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.redAccent,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                elevation: 0,
              ),
              onPressed: () => setState(() => _openingHostStudio = true),
              icon: const Icon(Icons.videocam_rounded, size: 16),
              label: const Text('Go Live', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900)),
            ),
          ),
        ],
      ),
      body: RefreshIndicator(
        color: Colors.redAccent,
        backgroundColor: const Color(0xFF1A1330),
        onRefresh: () => _refreshAll(showSpinner: false),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
          children: [
            // 1. Horizontal Strip — ONLY people who are actively LIVE right now
            if (liveNowStreams.isNotEmpty) ...[
              SizedBox(
                height: 92,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: liveNowStreams.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 12),
                  itemBuilder: (_, idx) {
                    final stream = liveNowStreams[idx];
                    final hostName = (stream['host_name'] ?? 'Live Host').toString();
                    final hostAvatar = (stream['host_avatar'] ?? '').toString();
                    final isVoiceRoom = (stream['room_mode'] ?? 'video').toString() == 'voice_stage';
                    return GestureDetector(
                      onTap: () => setState(() => _activeWatchingStream = stream),
                      child: SizedBox(
                        width: 68,
                        child: Column(
                          children: [
                            Stack(
                              clipBehavior: Clip.none,
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(2.5),
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    gradient: isVoiceRoom
                                        ? const LinearGradient(colors: [Color(0xFF7C3AED), Color(0xFF06B6D4)])
                                        : const LinearGradient(colors: [Colors.redAccent, Color(0xFFEC4899)]),
                                  ),
                                  child: CircleAvatar(
                                    radius: 24,
                                    backgroundColor: AppColors.primary,
                                    backgroundImage: hostAvatar.startsWith('http')
                                        ? appImageProvider(hostAvatar)
                                        : null,
                                    onBackgroundImageError:
                                        hostAvatar.startsWith('http') ? (_, __) {} : null,
                                    child: !hostAvatar.startsWith('http')
                                        ? Text(
                                            hostName.isNotEmpty ? hostName[0].toUpperCase() : 'L',
                                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                                          )
                                        : null,
                                  ),
                                ),
                                Positioned(
                                  bottom: -3,
                                  left: 0,
                                  right: 0,
                                  child: Center(
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                      decoration: BoxDecoration(
                                        color: isVoiceRoom ? const Color(0xFF7C3AED) : Colors.redAccent,
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(color: const Color(0xFF0B0816), width: 1.5),
                                      ),
                                      child: Text(
                                        isVoiceRoom ? 'VOICE' : 'LIVE',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 8,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              hostName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 12),
            ],

            // 2. Filter Tabs: All Live / Following / My Team
            Row(
              children: [
                _buildFilterChip('All Live (${activeStreams.length})', 0),
                const SizedBox(width: 8),
                _buildFilterChip('Following (${followingStreams.length})', 1),
                const SizedBox(width: 8),
                _buildFilterChip('My Team (${teamStreams.length})', 2, highlightGreen: true),
              ],
            ),
            const SizedBox(height: 10),
            // 2B. Different Groups of Fixers Filter Strip
            SizedBox(
              height: 34,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _fixerGroups.length,
                separatorBuilder: (_, __) => const SizedBox(width: 6),
                itemBuilder: (_, idx) {
                  final grp = _fixerGroups[idx];
                  final selected = _selectedFixerGroup == grp;
                  return GestureDetector(
                    onTap: () => setState(() => _selectedFixerGroup = grp),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: selected ? AppColors.primary : const Color(0xFF1A1330),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: selected ? const Color(0xFFC084FC) : Colors.white12,
                        ),
                      ),
                      child: Text(
                        grp,
                        style: TextStyle(
                          color: selected ? Colors.white : Colors.white70,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),

            const SizedBox(height: 14),

            // 3. TikTok-Style 2-Column Portrait LIVE Streamers Grid
            if (_isLoading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 64),
                child: Center(child: CircularProgressIndicator(color: Colors.redAccent)),
              )
            else if (visibleStreams.isEmpty)
              Container(
                padding: const EdgeInsets.all(26),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF1F1638), Color(0xFF140E24)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: Colors.white12),
                ),
                child: Column(
                  children: [
                    Container(
                      width: 68,
                      height: 68,
                      decoration: BoxDecoration(
                        color: Colors.redAccent.withValues(alpha: 0.16),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.sensors_rounded, color: Colors.redAccent, size: 36),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _filterTab == 1
                          ? 'No One You Follow is Live Right Now'
                          : (_filterTab == 2
                              ? 'No Team Member is Live Right Now'
                              : 'No Active Live Streams Right Now'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white, fontSize: 16.5, fontWeight: FontWeight.w900),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Tap "Go Live" to broadcast your camera live like TikTok! Everyone on LocalFix, your followers, and your team will be notified.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white70, fontSize: 12.5, height: 1.4),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.redAccent,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                      ),
                      onPressed: () => setState(() => _openingHostStudio = true),
                      icon: const Icon(Icons.videocam_rounded, size: 19),
                      label: const Text('Start Live Broadcast', style: TextStyle(fontWeight: FontWeight.w900)),
                    ),
                  ],
                ),
              )
            else
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 0.68,
                ),
                itemCount: visibleStreams.length,
                itemBuilder: (_, idx) => _buildTikTokLiveTile(visibleStreams[idx]),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterChip(String label, int index, {bool highlightGreen = false}) {
    final active = _filterTab == index;
    final activeColor = highlightGreen ? AppColors.fbGreen : Colors.redAccent;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _filterTab = index),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
          decoration: BoxDecoration(
            color: active ? activeColor : const Color(0xFF1A1330),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: active ? activeColor : Colors.white12),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: active ? Colors.white : Colors.white70,
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTikTokLiveTile(Map<String, dynamic> stream) {
    final hostName = (stream['host_name'] ?? 'LocalFix Host').toString();
    final hostAvatar = (stream['host_avatar'] ?? '').toString();
    final hostTrade = (stream['host_trade'] ?? stream['host_role'] ?? 'Member').toString();
    final title = (stream['title'] ?? 'Live Fix & Q&A').toString();
    final viewers = (stream['viewer_count'] as num?)?.toInt() ?? 1;
    final likes = (stream['likes_count'] as num?)?.toInt() ?? 0;
    final isFollowing = stream['is_following'] == true;
    final inMyTeam = stream['in_my_team'] == true;
    final isVerified = stream['host_is_verified'] == true;

    return GestureDetector(
      onTap: () => setState(() => _activeWatchingStream = stream),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Portrait Background (Host Avatar Cover or Deep Purple Gradient)
            if (hostAvatar.startsWith('http'))
              Image(
                image: appImageProvider(hostAvatar),
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Color(0xFF4C1D95), Color(0xFF1E1B4B), Color(0xFF0F0A1F)],
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                    ),
                  ),
                ),
              )
            else
              Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(0xFF5B13EC), Color(0xFF1F1638), Color(0xFF0E0A1A)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: Center(
                  child: CircleAvatar(
                    radius: 34,
                    backgroundColor: Colors.white12,
                    child: Text(
                      hostName.isNotEmpty ? hostName[0].toUpperCase() : 'L',
                      style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w900),
                    ),
                  ),
                ),
              ),

            // Dark Scrim for readable text
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Colors.black.withValues(alpha: 0.45),
                    Colors.transparent,
                    Colors.black.withValues(alpha: 0.85),
                  ],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: const [0.0, 0.42, 1.0],
                ),
              ),
            ),

            // Top Badges: LIVE + Viewers + Relation Tag
            Positioned(
              top: 8,
              left: 8,
              right: 8,
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                    decoration: BoxDecoration(
                      color: Colors.redAccent,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.sensors_rounded, color: Colors.white, size: 11),
                        const SizedBox(width: 3),
                        Text(
                          'LIVE · $viewers',
                          style: const TextStyle(color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.w900),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2.5),
                    decoration: BoxDecoration(
                      color: inMyTeam
                          ? AppColors.fbGreen.withValues(alpha: 0.9)
                          : (isFollowing
                              ? AppColors.primary.withValues(alpha: 0.9)
                              : Colors.black54),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      inMyTeam ? 'Team' : (isFollowing ? 'Following' : 'Public'),
                      style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
            ),

            // Bottom Info: Title + Host Name + Likes
            Positioned(
              left: 9,
              right: 9,
              bottom: 9,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      height: 1.2,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Row(
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            Flexible(
                              child: Text(
                                hostName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w700),
                              ),
                            ),
                            if (isVerified) ...[
                              const SizedBox(width: 3),
                              const Icon(Icons.verified_rounded, color: Color(0xFFC084FC), size: 12),
                            ],
                          ],
                        ),
                      ),
                      if (likes > 0)
                        Text(
                          '❤️ $likes',
                          style: const TextStyle(color: Colors.white70, fontSize: 10, fontWeight: FontWeight.w700),
                        ),
                    ],
                  ),
                  Text(
                    hostTrade,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white54, fontSize: 10),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
