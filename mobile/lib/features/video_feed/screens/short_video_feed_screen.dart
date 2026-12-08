import 'dart:ui';
import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/localization/app_settings.dart';
import '../../../core/services/api_service.dart';
import '../../../core/widgets/app_image.dart';
import '../../../core/widgets/app_video_player.dart';
import '../../../core/widgets/threaded_comments_sheet.dart';
import '../../../core/widgets/user_profile_sheet.dart';

class _LiveReel {
  final int id;
  final String creatorName;
  final String creatorEmail;
  final String creatorAvatar;
  final String tradeTag;
  final String title;
  final String caption;
  final String location;
  final String thumbnailUrl;
  final String videoUrl;
  final double priceUsd;
  int likes;
  int commentsCount;
  bool likedByMe;

  _LiveReel({
    required this.id,
    required this.creatorName,
    required this.creatorEmail,
    required this.creatorAvatar,
    required this.tradeTag,
    required this.title,
    required this.caption,
    required this.location,
    required this.thumbnailUrl,
    required this.videoUrl,
    required this.priceUsd,
    required this.likes,
    required this.commentsCount,
    required this.likedByMe,
  });

  factory _LiveReel.fromJson(Map<String, dynamic> j) {
    return _LiveReel(
      id: (j['id'] as num?)?.toInt() ?? 0,
      creatorName: (j['creator_name'] ?? 'LocalFix Creator').toString(),
      creatorEmail: (j['creator_email'] ?? '').toString(),
      creatorAvatar: (j['creator_avatar'] ?? '').toString(),
      tradeTag: (j['trade_tag'] ?? 'LOCALFIX VIDEO').toString(),
      title: (j['title'] ?? '').toString(),
      caption: (j['caption'] ?? '').toString(),
      location: (j['location'] ?? 'Global').toString(),
      thumbnailUrl: (j['thumbnail_url'] ?? '').toString(),
      videoUrl: (j['video_url'] ?? '').toString(),
      priceUsd: double.tryParse((j['price_usd'] ?? '45').toString()) ?? 45,
      likes: (j['likes'] as num?)?.toInt() ?? 0,
      commentsCount: (j['comments_count'] as num?)?.toInt() ?? 0,
      likedByMe: j['liked_by_me'] == true,
    );
  }
}

class ShortVideoFeedScreen extends StatefulWidget {
  final VoidCallback onBookDirectService;
  final VoidCallback onCreatorProfile;
  final int currentNavIndex;
  final ValueChanged<int> onNavTap;
  final VoidCallback onFabTap;

  const ShortVideoFeedScreen({
    super.key,
    required this.onBookDirectService,
    required this.onCreatorProfile,
    required this.currentNavIndex,
    required this.onNavTap,
    required this.onFabTap,
  });

  @override
  State<ShortVideoFeedScreen> createState() => _ShortVideoFeedScreenState();
}

class _ShortVideoFeedScreenState extends State<ShortVideoFeedScreen> {
  final AppSettings _settings = AppSettings();
  final PageController _pageController = PageController();

  List<_LiveReel> _reels = [];
  bool _isLoading = true;
  int _selectedFeedTab = 0;

  @override
  void initState() {
    super.initState();
    final cached = MobileApiService().cachedReels;
    if (cached.isNotEmpty) {
      _reels = cached.map(_LiveReel.fromJson).toList();
      _isLoading = false;
    }
    _loadReels(showSpinner: _reels.isEmpty);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _loadReels({bool showSpinner = false}) async {
    if (showSpinner && mounted) setState(() => _isLoading = true);
    final raw = await MobileApiService().fetchReels(email: _settings.userEmail);
    if (!mounted) return;
    setState(() {
      _reels = raw.map(_LiveReel.fromJson).toList();
      _isLoading = false;
    });
  }

  Future<void> _toggleReelLike(_LiveReel reel) async {
    final prevLiked = reel.likedByMe;
    final prevLikes = reel.likes;
    setState(() {
      reel.likedByMe = !prevLiked;
      reel.likes = prevLiked ? (prevLikes > 0 ? prevLikes - 1 : 0) : prevLikes + 1;
    });
    final res = await MobileApiService().toggleReelLike(
      reelId: reel.id,
      email: _settings.userEmail.isNotEmpty ? _settings.userEmail : 'guest@localfix.com',
    );
    if (!mounted) return;
    if (res['success'] == true) {
      setState(() {
        reel.likedByMe = res['liked'] == true;
        reel.likes = (res['likes'] as num?)?.toInt() ?? reel.likes;
      });
    } else {
      setState(() {
        reel.likedByMe = prevLiked;
        reel.likes = prevLikes;
      });
    }
  }

  void _showReelComments(_LiveReel reel) {
    showThreadedCommentsSheet(
      context: context,
      title: 'Video Comments',
      onFetch: () => MobileApiService().fetchReelComments(reel.id),
      onSubmit: (text, parentId) => MobileApiService().addReelComment(
        reelId: reel.id,
        authorName: _settings.userName,
        authorEmail: _settings.userEmail,
        text: text,
        parentId: parentId,
      ),
      onCountChanged: (newCount) {
        if (mounted) {
          setState(() => reel.commentsCount = newCount);
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = _settings.isDarkMode;

    return Scaffold(
      backgroundColor: isDark ? AppColors.fbDarkBg : AppColors.fbLightBg,
      body: Stack(
        children: [
          if (_isLoading)
            const Center(child: CircularProgressIndicator(color: AppColors.primary))
          else if (_reels.isEmpty)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Container(
                  decoration: AppColors.clayCard(isDark: isDark, radius: 24),
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.smart_display_rounded, color: AppColors.primaryAccent, size: 54),
                      const SizedBox(height: 12),
                      Text(
                        'No Videos Published Yet',
                        style: TextStyle(
                          color: AppColors.textPrimaryCol(isDark),
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Upload a real video from your phone to showcase your work on Watch!',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 13),
                      ),
                      const SizedBox(height: 18),
                      GestureDetector(
                        onTap: widget.onFabTap,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                          decoration: AppColors.clayButton(radius: 24),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.video_call_rounded, color: Colors.white, size: 18),
                              SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  'Publish First Video',
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13.5),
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
            )
          else
            PageView.builder(
              controller: _pageController,
              scrollDirection: Axis.vertical,
              itemCount: _reels.length,
              itemBuilder: (context, index) => _buildReelPage(_reels[index]),
            ),

          // Top Floating Tabs + Post Button
          Positioned(
            top: 12,
            left: 12,
            right: 12,
            child: Row(
              children: [
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(24),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.45),
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
                        ),
                        child: Row(
                          children: [
                            _buildTopTabPill('For You', 0),
                            _buildTopTabPill('Following', 1),
                            _buildTopTabPill('Nearby', 2),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: widget.onFabTap,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                    decoration: AppColors.clayButton(radius: 22),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.video_call_rounded, color: Colors.white, size: 18),
                        SizedBox(width: 4),
                        Text('Post', style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w800)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopTabPill(String label, int index) {
    final isSelected = _selectedFeedTab == index;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          setState(() => _selectedFeedTab = index);
          _loadReels();
        },
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 7),
          decoration: BoxDecoration(
            color: isSelected ? AppColors.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(20),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: isSelected ? Colors.white : Colors.white70,
              fontSize: 11.5,
              fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildReelPage(_LiveReel reel) {
    return Stack(
      fit: StackFit.expand,
      children: [
        if (reel.videoUrl.isNotEmpty)
          AppVideoPlayer(
            videoUrl: reel.videoUrl,
            autoPlay: true,
            looping: true,
            fullScreenCover: true,
          )
        else if (reel.thumbnailUrl.isNotEmpty)
          appImage(reel.thumbnailUrl, fit: BoxFit.cover)
        else
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFF162438), Color(0xFF1580D8), Color(0xFF12161F)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: const Center(
              child: Icon(Icons.play_circle_fill_rounded, color: Colors.white54, size: 78),
            ),
          ),

        IgnorePointer(
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Colors.black.withValues(alpha: 0.45),
                  Colors.transparent,
                  const Color(0xFF12161F).withValues(alpha: 0.85),
                ],
                stops: const [0.0, 0.48, 1.0],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
            ),
          ),
        ),

        // Right-side Real Like & Comment Rail
        Positioned(
          right: 12,
          bottom: 130,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildGlassRailButton(
                icon: reel.likedByMe ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                iconColor: reel.likedByMe ? const Color(0xFFFF4D6D) : Colors.white,
                label: '${reel.likes}',
                onTap: () => _toggleReelLike(reel),
              ),
              const SizedBox(height: 14),
              _buildGlassRailButton(
                icon: Icons.chat_bubble_rounded,
                iconColor: Colors.white,
                label: '${reel.commentsCount}',
                onTap: () => _showReelComments(reel),
              ),
            ],
          ),
        ),

        // Bottom Glass Creator Card
        Positioned(
          left: 12,
          right: 76,
          bottom: 16,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(22),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFF1B212E).withValues(alpha: 0.78),
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                      decoration: BoxDecoration(
                        color: AppColors.primary,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        reel.tradeTag,
                        style: const TextStyle(color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.w800),
                      ),
                    ),
                    const SizedBox(height: 8),
                    GestureDetector(
                      onTap: () => UserProfileSheet.show(
                        context,
                        name: reel.creatorName,
                        email: reel.creatorEmail,
                        role: 'Artisan',
                        trade: reel.tradeTag,
                        city: reel.location,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            reel.creatorName,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                              decoration: TextDecoration.underline,
                              decorationColor: Colors.white38,
                            ),
                          ),
                          Text(
                            '${reel.location} · Tap to view profile',
                            style: const TextStyle(color: Colors.white70, fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      reel.caption.isNotEmpty ? reel.caption : reel.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white, fontSize: 12.5),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: GestureDetector(
                            onTap: () => UserProfileSheet.showBookArtisanDialog(
                              context,
                              artisanName: reel.creatorName,
                              artisanEmail: reel.creatorEmail,
                              artisanTrade: reel.tradeTag,
                              artisanCity: reel.location,
                            ),
                            child: Container(
                              height: 36,
                              decoration: AppColors.clayButton(radius: 18),
                              alignment: Alignment.center,
                              child: const Text(
                                '📅 Book Artisan',
                                style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w800),
                              ),
                            ),
                          ),
                        ),
                        if (reel.creatorEmail.trim().toLowerCase() == _settings.userEmail.trim().toLowerCase() &&
                            _settings.userEmail.trim().isNotEmpty) ...[
                          const SizedBox(width: 8),
                          GestureDetector(
                            onTap: () async {
                              final confirmed = await showDialog<bool>(
                                context: context,
                                builder: (ctx) => AlertDialog(
                                  title: const Text('Delete Video?'),
                                  content: const Text(
                                    'This will permanently delete this video from both Watch and Home pages.',
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed: () => Navigator.pop(ctx, false),
                                      child: const Text('Cancel'),
                                    ),
                                    TextButton(
                                      onPressed: () => Navigator.pop(ctx, true),
                                      style: TextButton.styleFrom(foregroundColor: AppColors.fbLoveRed),
                                      child: const Text('Delete', style: TextStyle(fontWeight: FontWeight.w800)),
                                    ),
                                  ],
                                ),
                              );
                              if (confirmed != true) return;
                              final ok = await MobileApiService().deleteReel(
                                reelId: reel.id,
                                email: _settings.userEmail,
                              );
                              if (!mounted) return;
                              if (ok) {
                                setState(() {
                                  _reels.removeWhere((r) => r.id == reel.id);
                                });
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Video deleted from Watch & Home.'),
                                    backgroundColor: AppColors.primary,
                                  ),
                                );
                              }
                            },
                            child: Container(
                              height: 36,
                              padding: const EdgeInsets.symmetric(horizontal: 12),
                              decoration: BoxDecoration(
                                color: AppColors.fbLoveRed.withValues(alpha: 0.85),
                                borderRadius: BorderRadius.circular(18),
                              ),
                              alignment: Alignment.center,
                              child: const Icon(Icons.delete_outline_rounded, color: Colors.white, size: 18),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildGlassRailButton({
    required IconData icon,
    required Color iconColor,
    required String label,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          ClipOval(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
              child: Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.42),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
                ),
                child: Icon(icon, color: iconColor, size: 23),
              ),
            ),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}
