import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/localization/app_settings.dart';
import '../../../core/services/api_service.dart';
import '../../../core/widgets/app_image.dart';
import '../../../core/widgets/app_video_player.dart';
import '../../../core/widgets/threaded_comments_sheet.dart';
import '../../../core/widgets/user_profile_sheet.dart';
import '../../../core/widgets/global_search_sheet.dart';
import '../../chat/models/chat_model.dart';
import '../widgets/story_viewer_sheet.dart';

class _LiveFeedPost {
  final int id;
  final String authorName;
  final String authorEmail;
  final String authorAvatar;
  final String badgeTitle;
  final String location;
  final String text;
  final String imageUrl;
  final String videoUrl;
  final bool isVideo;
  final double escrowUsd;
  final bool authorIsVerified;
  final bool authorIsCompany;
  final String authorRole;
  bool authorIsFollowing;
  final bool authorFollowsMe;
  bool authorInMyTeam;
  int authorFollowersCount;
  int likes;
  int commentsCount;
  int sharesCount;
  bool likedByMe;

  _LiveFeedPost({
    required this.id,
    required this.authorName,
    required this.authorEmail,
    required this.authorAvatar,
    required this.badgeTitle,
    required this.location,
    required this.text,
    required this.imageUrl,
    required this.videoUrl,
    required this.isVideo,
    required this.escrowUsd,
    required this.authorIsVerified,
    required this.authorIsCompany,
    required this.authorRole,
    required this.authorIsFollowing,
    this.authorFollowsMe = false,
    required this.authorInMyTeam,
    required this.authorFollowersCount,
    required this.likes,
    required this.commentsCount,
    required this.sharesCount,
    required this.likedByMe,
  });

  factory _LiveFeedPost.fromJson(Map<String, dynamic> j) {
    return _LiveFeedPost(
      id: (j['id'] as num?)?.toInt() ?? 0,
      authorName: (j['author_name'] ?? 'LocalFix Member').toString(),
      authorEmail: (j['author_email'] ?? '').toString(),
      authorAvatar: (j['author_avatar'] ?? '').toString(),
      badgeTitle: (j['badge_title'] ?? 'Member').toString(),
      location: (j['location'] ?? 'Global').toString(),
      text: (j['text'] ?? '').toString(),
      imageUrl: (j['image_url'] ?? '').toString(),
      videoUrl: (j['video_url'] ?? '').toString(),
      isVideo: j['is_video'] == true,
      escrowUsd: double.tryParse((j['escrow_usd'] ?? '0').toString()) ?? 0,
      authorIsVerified: j['author_is_verified'] == true,
      authorIsCompany: j['author_is_company'] == true,
      authorRole: (j['author_role'] ?? 'Customer').toString(),
      authorIsFollowing: j['author_is_following'] == true,
      authorFollowsMe: j['author_follows_me'] == true,
      authorInMyTeam: j['author_in_my_team'] == true,
      authorFollowersCount: (j['author_followers_count'] as num?)?.toInt() ?? 0,
      likes: (j['likes'] as num?)?.toInt() ?? 0,
      commentsCount: (j['comments_count'] as num?)?.toInt() ?? 0,
      sharesCount: (j['shares_count'] as num?)?.toInt() ?? 0,
      likedByMe: j['liked_by_me'] == true,
    );
  }
}

class FacebookFeedScreen extends StatefulWidget {
  final VoidCallback onOpenMessenger;
  final VoidCallback onOpenSearch;
  final VoidCallback onOpenCreatePost;
  final Function(ChatUser user) onOpenArtisanChat;
  final VoidCallback onOpenMarketplace;
  final VoidCallback onOpenEscrowVault;
  final VoidCallback onOpenMenu;
  final VoidCallback? onOpenVideoCall;

  const FacebookFeedScreen({
    super.key,
    required this.onOpenMessenger,
    required this.onOpenSearch,
    required this.onOpenCreatePost,
    required this.onOpenArtisanChat,
    required this.onOpenMarketplace,
    required this.onOpenEscrowVault,
    required this.onOpenMenu,
    this.onOpenVideoCall,
  });

  @override
  State<FacebookFeedScreen> createState() => _FacebookFeedScreenState();
}

class _FacebookFeedScreenState extends State<FacebookFeedScreen> {
  final ChatRepository _chatRepo = ChatRepository();
  final AppSettings _settings = AppSettings();

  List<_LiveFeedPost> _posts = [];
  List<Map<String, dynamic>> _stories = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    // Instant 0ms paint from in-memory cache (no full-screen spinner when switching tabs!)
    final cached = MobileApiService().cachedFeedPosts;
    if (cached.isNotEmpty) {
      _posts = cached.map(_LiveFeedPost.fromJson).toList();
      _isLoading = false;
    }
    if (MobileApiService().cachedStories.isNotEmpty) {
      _stories = List<Map<String, dynamic>>.from(MobileApiService().cachedStories);
    }
    _loadLiveFeed(showSpinner: _posts.isEmpty);
  }

  Future<void> _loadLiveFeed({bool showSpinner = false}) async {
    if (showSpinner && mounted) setState(() => _isLoading = true);
    final results = await Future.wait([
      MobileApiService().fetchFeed(email: _settings.userEmail),
      MobileApiService().fetchStories(email: _settings.userEmail),
      _chatRepo.refreshRealUsers(),
    ]);
    if (!mounted) return;
    final rawPosts = results[0] as List<Map<String, dynamic>>;
    final rawStories = results[1] as List<Map<String, dynamic>>;
    setState(() {
      _posts = rawPosts.map(_LiveFeedPost.fromJson).toList();
      _stories = rawStories;
      _isLoading = false;
    });
  }

  Future<void> _toggleFollowAuthor(_LiveFeedPost post) async {
    if (_settings.userEmail.isEmpty || post.authorEmail.isEmpty) return;
    final targetEmail = post.authorEmail.toLowerCase();
    final next = !post.authorIsFollowing;
    setState(() {
      for (final p in _posts) {
        if (p.authorEmail.toLowerCase() == targetEmail) {
          p.authorIsFollowing = next;
          p.authorFollowersCount = next ? p.authorFollowersCount + 1 : (p.authorFollowersCount > 0 ? p.authorFollowersCount - 1 : 0);
        }
      }
    });
    final res = await MobileApiService().toggleFollow(
      followerEmail: _settings.userEmail,
      followingEmail: post.authorEmail,
    );
    if (!mounted) return;
    if (res['success'] == true) {
      final serverFollowing = res['is_following'] == true;
      final serverCount = (res['followers_count'] as num?)?.toInt();
      setState(() {
        for (final p in _posts) {
          if (p.authorEmail.toLowerCase() == targetEmail) {
            p.authorIsFollowing = serverFollowing;
            if (serverCount != null) p.authorFollowersCount = serverCount;
          }
        }
      });
    }
  }

  Future<void> _toggleTeamAuthor(_LiveFeedPost post) async {
    if (_settings.userEmail.isEmpty || post.authorEmail.isEmpty) return;
    final targetEmail = post.authorEmail.toLowerCase();
    final next = !post.authorInMyTeam;
    setState(() {
      for (final p in _posts) {
        if (p.authorEmail.toLowerCase() == targetEmail) {
          p.authorInMyTeam = next;
        }
      }
    });
    final res = await MobileApiService().toggleTeamMember(
      employerEmail: _settings.userEmail,
      employeeEmail: post.authorEmail,
      label: post.badgeTitle,
    );
    if (!mounted) return;
    if (res['success'] == true) {
      final inTeam = res['in_team'] == true;
      setState(() {
        for (final p in _posts) {
          if (p.authorEmail.toLowerCase() == targetEmail) {
            p.authorInMyTeam = inTeam;
          }
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            inTeam
                ? '${post.authorName} added to My Team! Track their exact live GPS in Nearby/GPS.'
                : '${post.authorName} removed from My Team.',
          ),
          backgroundColor: inTeam ? AppColors.fbGreen : AppColors.primary,
        ),
      );
    }
  }

  Future<void> _confirmDeletePost(_LiveFeedPost post) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(post.isVideo ? 'Delete Video?' : 'Delete Post?'),
        content: Text(
          post.isVideo
              ? 'This will permanently delete this video from both Home and Watch pages.'
              : 'This will permanently delete this post from your Home feed.',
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
    final ok = await MobileApiService().deleteFeedPost(
      postId: post.id,
      email: _settings.userEmail,
    );
    if (!mounted) return;
    if (ok) {
      setState(() {
        _posts.removeWhere((p) => p.id == post.id);
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(post.isVideo ? 'Video deleted from Home & Watch!' : 'Post deleted.'),
          backgroundColor: AppColors.primary,
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not delete post. Please try again.'),
          backgroundColor: AppColors.fbLoveRed,
        ),
      );
    }
  }

  Future<void> _toggleLike(_LiveFeedPost post) async {
    final prevLiked = post.likedByMe;
    final prevLikes = post.likes;
    setState(() {
      post.likedByMe = !prevLiked;
      post.likes = prevLiked ? (prevLikes > 0 ? prevLikes - 1 : 0) : prevLikes + 1;
    });

    final email = _settings.userEmail.isNotEmpty ? _settings.userEmail : 'guest@localfix.com';
    final res = await MobileApiService().togglePostLike(postId: post.id, email: email);
    if (!mounted) return;
    if (res['success'] == true) {
      setState(() {
        post.likedByMe = res['liked'] == true;
        post.likes = (res['likes'] as num?)?.toInt() ?? post.likes;
      });
    } else {
      setState(() {
        post.likedByMe = prevLiked;
        post.likes = prevLikes;
      });
    }
  }

  void _showRealCommentSheet(BuildContext context, _LiveFeedPost post) {
    showThreadedCommentsSheet(
      context: context,
      title: 'Comments',
      onFetch: () => MobileApiService().fetchPostComments(post.id),
      onSubmit: (text, parentId) => MobileApiService().addPostComment(
        postId: post.id,
        authorName: _settings.userName,
        authorEmail: _settings.userEmail,
        authorAvatar: _settings.userAvatarUrl.startsWith('http') ? _settings.userAvatarUrl : '',
        text: text,
        parentId: parentId,
      ),
      onCountChanged: (newCount) {
        if (mounted) {
          setState(() => post.commentsCount = newCount);
        }
      },
    );
  }

  void _showRealLikesSheet(BuildContext context, _LiveFeedPost post) {
    final isDark = _settings.isDarkMode;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.cardBg(isDark),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (ctx) => FutureBuilder<List<Map<String, dynamic>>>(
        future: MobileApiService().fetchPostLikes(post.id),
        builder: (ctx, snap) {
          final likers = snap.data ?? const [];
          return SafeArea(
            child: SizedBox(
              height: MediaQuery.of(ctx).size.height * 0.55,
              child: Column(
                children: [
                  const SizedBox(height: 10),
                  Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(color: AppColors.dividerCol(isDark), borderRadius: BorderRadius.circular(4)),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                    child: Row(
                      children: [
                        const Icon(Icons.thumb_up_rounded, color: AppColors.primary, size: 18),
                        const SizedBox(width: 8),
                        Text(
                          'People who liked this (${snap.hasData ? likers.length : post.likes})',
                          style: TextStyle(color: AppColors.textPrimaryCol(isDark), fontSize: 15, fontWeight: FontWeight.w900),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1),
                  Expanded(
                    child: snap.connectionState == ConnectionState.waiting
                        ? const Center(child: CircularProgressIndicator(color: AppColors.primary, strokeWidth: 2))
                        : likers.isEmpty
                            ? Center(
                                child: Text(
                                  'No likes yet. Tap Like to be the first!',
                                  style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 13),
                                ),
                              )
                            : ListView.builder(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                                itemCount: likers.length,
                                itemBuilder: (_, idx) {
                                  final lk = likers[idx];
                                  final lName = (lk['name'] ?? 'LocalFix User').toString();
                                  final lEmail = (lk['email'] ?? '').toString();
                                  final lAvatar = (lk['avatar'] ?? '').toString();
                                  final lRole = (lk['role'] ?? 'Customer').toString();
                                  final lTrade = (lk['trade'] ?? '').toString();
                                  final lCity = (lk['city'] ?? '').toString();
                                  return ListTile(
                                    dense: true,
                                    contentPadding: EdgeInsets.zero,
                                    leading: CircleAvatar(
                                      radius: 19,
                                      backgroundColor: AppColors.primary,
                                      backgroundImage: lAvatar.startsWith('http') ? appImageProvider(lAvatar) : null,
                                      child: !lAvatar.startsWith('http')
                                          ? Text(lName.isNotEmpty ? lName[0].toUpperCase() : 'U', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold))
                                          : null,
                                    ),
                                    title: Text(lName, style: TextStyle(color: AppColors.textPrimaryCol(isDark), fontWeight: FontWeight.w800, fontSize: 13.5)),
                                    subtitle: Text(
                                      lTrade.isNotEmpty ? '$lTrade · $lCity' : (lCity.isNotEmpty ? lCity : lRole),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 11.5),
                                    ),
                                    trailing: const Icon(Icons.favorite_rounded, color: AppColors.fbLoveRed, size: 17),
                                    onTap: lEmail.isEmpty
                                        ? null
                                        : () {
                                            Navigator.pop(ctx);
                                            UserProfileSheet.show(
                                              context,
                                              name: lName,
                                              email: lEmail,
                                              avatar: lAvatar,
                                              role: lRole,
                                              trade: lTrade,
                                              city: lCity,
                                              onMessageUser: widget.onOpenArtisanChat,
                                            );
                                          },
                                  );
                                },
                              ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = _settings.isDarkMode;

    return Scaffold(
      backgroundColor: AppColors.scaffoldBg(isDark),
      body: RefreshIndicator(
        color: AppColors.primary,
        onRefresh: _loadLiveFeed,
        child: ListView(
          padding: const EdgeInsets.only(top: 8, bottom: 28),
          children: [
            // 1. "What's on your mind?" Composer
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: _buildWhatsOnYourMindSection(isDark),
            ),

            const SizedBox(height: 12),

            // 2. Real Users Stories Tray (Create Story + Real Registered Members)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: _buildStoriesTray(isDark),
            ),

            const SizedBox(height: 12),

            // 3. Real Database Feed Posts (NO fake posts!)
            if (_isLoading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 40),
                child: Center(child: CircularProgressIndicator(color: AppColors.primary)),
              )
            else if (_posts.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Container(
                  decoration: AppColors.clayCard(isDark: isDark, radius: 22),
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      const Icon(Icons.dynamic_feed_rounded, color: AppColors.primaryAccent, size: 46),
                      const SizedBox(height: 12),
                      Text(
                        'Your Live Feed is Ready',
                        style: TextStyle(
                          color: AppColors.textPrimaryCol(isDark),
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'No posts yet. Upload a real photo or video from your phone to publish the first post!',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 13),
                      ),
                      const SizedBox(height: 16),
                      GestureDetector(
                        onTap: widget.onOpenCreatePost,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
                          decoration: AppColors.clayButton(radius: 22),
                          child: const Text(
                            'Create First Post',
                            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13.5),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else
              ..._posts.map(
                (post) => Padding(
                  padding: const EdgeInsets.fromLTRB(10, 0, 10, 12),
                  child: _buildLivePostCard(post, isDark),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildWhatsOnYourMindSection(bool isDark) {
    return Column(
      children: [
        // Prominent Search Bar right on Home Feed
        GestureDetector(
          onTap: () => GlobalSearchSheet.show(
            context,
            onMessageUser: widget.onOpenArtisanChat,
          ),
          child: Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            decoration: BoxDecoration(
              color: AppColors.cardBg(isDark),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.primary.withValues(alpha: 0.35)),
            ),
            child: Row(
              children: [
                const Icon(Icons.search_rounded, color: AppColors.primaryAccent, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Search fixers, plumbers, electricians, videos...',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 13),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.brandOrange.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Text(
                    'Find Pro',
                    style: TextStyle(color: AppColors.brandOrange, fontSize: 10.5, fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
          ),
        ),
        Container(
          decoration: AppColors.clayCard(isDark: isDark, radius: 22),
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
          child: Column(
            children: [
          Row(
            children: [
              GestureDetector(
                onTap: widget.onOpenMenu,
                child: CircleAvatar(
                  radius: 20,
                  backgroundColor: AppColors.primary,
                  backgroundImage: appImageProvider(_settings.userAvatarUrl),
                  onBackgroundImageError: (_, __) {},
                  child: Text(
                    _settings.userInitials,
                    style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: GestureDetector(
                  onTap: widget.onOpenCreatePost,
                  child: Container(
                    height: 40,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    alignment: Alignment.centerLeft,
                    decoration: BoxDecoration(
                      color: AppColors.inputBg(isDark),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: AppColors.borderCol(isDark), width: 1),
                    ),
                    child: Text(
                      "What's on your mind?",
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 13.5),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              GestureDetector(
                onTap: widget.onOpenCreatePost,
                child: const Icon(Icons.photo_library_outlined, color: AppColors.fbGreen, size: 24),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Divider(color: AppColors.dividerCol(isDark), height: 1),
          const SizedBox(height: 8),
          SizedBox(
            height: 36,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                _buildFeatureQuickAction(
                  icon: Icons.videocam_rounded,
                  iconColor: const Color(0xFFF02849),
                  label: 'Post Video',
                  isDark: isDark,
                  onTap: widget.onOpenCreatePost,
                ),
                const SizedBox(width: 8),
                _buildFeatureQuickAction(
                  icon: Icons.location_on_rounded,
                  iconColor: const Color(0xFF45BD62),
                  label: 'GPS Near You',
                  isDark: isDark,
                  onTap: widget.onOpenSearch,
                ),
                const SizedBox(width: 8),
                _buildFeatureQuickAction(
                  icon: Icons.verified_user_rounded,
                  iconColor: AppColors.primaryAccent,
                  label: 'Escrow Vault',
                  isDark: isDark,
                  onTap: widget.onOpenEscrowVault,
                ),
                const SizedBox(width: 8),
                _buildFeatureQuickAction(
                  icon: Icons.storefront_rounded,
                  iconColor: const Color(0xFFF79E1B),
                  label: 'Marketplace',
                  isDark: isDark,
                  onTap: widget.onOpenMarketplace,
                ),
              ],
            ),
          ),
        ],
      ),
    ),
      ],
    );
  }

  Widget _buildFeatureQuickAction({
    required IconData icon,
    required Color iconColor,
    required String label,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: AppColors.inputBg(isDark),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: iconColor, size: 18),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(color: AppColors.textPrimaryCol(isDark), fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStoriesTray(bool isDark) {
    return Container(
      decoration: AppColors.clayCard(isDark: isDark, radius: 22),
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: SizedBox(
        height: 185,
        child: ListView.builder(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          itemCount: _stories.length + 1,
          itemBuilder: (context, index) {
            if (index == 0) {
              return GestureDetector(
                onTap: () async {
                  final published = await showCreateStorySheet(context);
                  if (published && mounted) {
                    _loadLiveFeed();
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('24-Hour Story published live!'),
                        backgroundColor: AppColors.primary,
                      ),
                    );
                  }
                },
                child: Container(
                  width: 112,
                  margin: const EdgeInsets.only(right: 8),
                  decoration: BoxDecoration(
                    color: AppColors.cardBg(isDark),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.borderCol(isDark)),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: Stack(
                      children: [
                        Positioned(
                          top: 0,
                          left: 0,
                          right: 0,
                          height: 122,
                          child: _settings.userAvatarUrl.startsWith('http')
                              ? appImage(_settings.userAvatarUrl, fit: BoxFit.cover)
                              : Container(
                                  decoration: const BoxDecoration(gradient: AppColors.primaryGradient),
                                  alignment: Alignment.center,
                                  child: Text(
                                    _settings.userInitials,
                                    style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w900),
                                  ),
                                ),
                        ),
                        Positioned(
                          top: 102,
                          left: 0,
                          right: 0,
                          child: Center(
                            child: Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: AppColors.primary,
                                shape: BoxShape.circle,
                                border: Border.all(color: AppColors.cardBg(isDark), width: 3),
                              ),
                              child: const Icon(Icons.add, color: Colors.white, size: 22),
                            ),
                          ),
                        ),
                        Positioned(
                          bottom: 10,
                          left: 4,
                          right: 4,
                          child: Text(
                            'Add 24h Story',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: AppColors.textPrimaryCol(isDark),
                              fontSize: 11.5,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }

            final story = _stories[index - 1];
            final authorName = (story['author_name'] ?? 'Member').toString();
            final authorAvatar = (story['author_avatar'] ?? '').toString();
            final mediaUrl = (story['media_url'] ?? '').toString();
            final isVideo = story['is_video'] == true;
            final caption = (story['caption'] ?? '').toString();
            final remH = (story['remaining_hours'] as num?)?.toInt() ?? 24;

            return GestureDetector(
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => StoryViewerScreen(
                      stories: _stories,
                      initialIndex: index - 1,
                      onMessageAuthor: (u) => widget.onOpenArtisanChat(u),
                      onStoriesChanged: () => _loadLiveFeed(),
                    ),
                  ),
                );
              },
              child: Container(
                width: 112,
                margin: const EdgeInsets.only(right: 8),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  gradient: AppColors.primaryGradient,
                  border: Border.all(color: AppColors.primaryAccent, width: 2),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (!isVideo && mediaUrl.isNotEmpty)
                        appImage(mediaUrl, fit: BoxFit.cover)
                      else if (isVideo)
                        Container(
                          decoration: const BoxDecoration(
                            gradient: LinearGradient(
                              colors: [Color(0xFF162438), Color(0xFF1580D8)],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                          ),
                          child: const Center(
                            child: Icon(Icons.play_circle_fill_rounded, color: Colors.white70, size: 38),
                          ),
                        )
                      else
                        Container(
                          padding: const EdgeInsets.fromLTRB(8, 46, 8, 30),
                          alignment: Alignment.center,
                          child: Text(
                            caption,
                            maxLines: 4,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700),
                          ),
                        ),
                      Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              Colors.black.withValues(alpha: 0.25),
                              Colors.transparent,
                              Colors.black.withValues(alpha: 0.80),
                            ],
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                          ),
                        ),
                        padding: const EdgeInsets.all(7),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(2),
                                  decoration: const BoxDecoration(color: AppColors.primaryAccent, shape: BoxShape.circle),
                                  child: CircleAvatar(
                                    radius: 14,
                                    backgroundColor: AppColors.primary,
                                    backgroundImage: authorAvatar.startsWith('http') ? appImageProvider(authorAvatar) : null,
                                    onBackgroundImageError: authorAvatar.startsWith('http') ? (_, __) {} : null,
                                    child: !authorAvatar.startsWith('http')
                                        ? Text(
                                            authorName.isNotEmpty ? authorName[0].toUpperCase() : 'U',
                                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 11),
                                          )
                                        : null,
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: Colors.black54,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    '${remH}h',
                                    style: const TextStyle(color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.bold),
                                  ),
                                ),
                              ],
                            ),
                            Text(
                              authorName,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11.5,
                                fontWeight: FontWeight.bold,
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
          },
        ),
      ),
    );
  }

  void _showUserProfileWithPosts(_LiveFeedPost post, ChatUser postAuthor) {
    UserProfileSheet.show(
      context,
      name: post.authorName,
      email: post.authorEmail,
      avatar: post.authorAvatar,
      role: post.authorRole,
      trade: post.badgeTitle,
      city: post.location,
      isVerified: post.authorIsVerified,
      isCompanyVerified: post.authorIsCompany,
      followersCount: post.authorFollowersCount,
      isFollowing: post.authorIsFollowing,
      onMessageUser: widget.onOpenArtisanChat,
    );
  }

  // Legacy unused sheet helper kept for reference only
  // ignore: unused_element
  void _legacyShowUserProfileWithPosts(_LiveFeedPost post, ChatUser postAuthor) {
    final isDark = _settings.isDarkMode;
    final isArtisan = post.authorRole.toLowerCase() == 'artisan';
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.cardBg(isDark),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
      builder: (ctx) => FutureBuilder<List<Map<String, dynamic>>>(
        future: MobileApiService().fetchFeed(email: _settings.userEmail, authorEmail: post.authorEmail),
        builder: (ctx, snap) {
          final userPosts = snap.data ?? const [];
          return DraggableScrollableSheet(
            initialChildSize: 0.72,
            minChildSize: 0.45,
            maxChildSize: 0.92,
            expand: false,
            builder: (_, scrollCtrl) => ListView(
              controller: scrollCtrl,
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
              children: [
                Center(
                  child: Container(
                    width: 42,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.borderCol(isDark),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    CircleAvatar(
                      radius: 28,
                      backgroundColor: AppColors.primary,
                      backgroundImage: post.authorAvatar.startsWith('http') ? appImageProvider(post.authorAvatar) : null,
                      onBackgroundImageError: post.authorAvatar.startsWith('http') ? (_, __) {} : null,
                      child: !post.authorAvatar.startsWith('http')
                          ? Text(
                              post.authorName.isNotEmpty ? post.authorName[0].toUpperCase() : 'U',
                              style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                            )
                          : null,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  post.authorName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: AppColors.textPrimaryCol(isDark),
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              if (post.authorIsVerified) ...[
                                const SizedBox(width: 4),
                                Icon(
                                  Icons.verified_rounded,
                                  color: post.authorIsCompany ? const Color(0xFFF59E0B) : AppColors.primaryAccent,
                                  size: 16,
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 3),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: (isArtisan ? AppColors.primary : AppColors.fbBlue).withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              isArtisan ? '🔧 ARTISAN PRO · ${post.badgeTitle}' : '💼 CLIENT / EMPLOYER',
                              style: TextStyle(
                                color: isArtisan ? AppColors.primaryAccent : AppColors.fbBlue,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '${post.location} · ${post.authorFollowersCount} followers',
                            style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 11.5),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    if (isArtisan && post.authorEmail.toLowerCase() != _settings.userEmail.toLowerCase()) ...[
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () {
                            Navigator.pop(ctx);
                            UserProfileSheet.showBookArtisanDialog(
                              context,
                              artisanName: post.authorName,
                              artisanEmail: post.authorEmail,
                              artisanTrade: post.badgeTitle,
                              artisanCity: post.location,
                            );
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.fbGreen,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          ),
                          icon: const Icon(Icons.calendar_month_rounded, size: 16),
                          label: const Text('Book Artisan', style: TextStyle(fontWeight: FontWeight.w800)),
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () {
                          Navigator.pop(ctx);
                          widget.onOpenArtisanChat(postAuthor);
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                        icon: const Icon(Icons.chat_rounded, size: 16),
                        label: const Text('Message', style: TextStyle(fontWeight: FontWeight.w800)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  'ALL POSTS BY ${post.authorName.toUpperCase()} (${userPosts.length})',
                  style: TextStyle(
                    color: AppColors.textSecondaryCol(isDark),
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: 10),
                if (snap.connectionState == ConnectionState.waiting)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 28),
                    child: Center(child: CircularProgressIndicator(color: AppColors.primary)),
                  )
                else if (userPosts.isEmpty)
                  Text(
                    'No posts yet.',
                    style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 13),
                  )
                else
                  ...userPosts.map((p) {
                    final text = (p['text'] ?? '').toString();
                    final img = (p['image_url'] ?? '').toString();
                    final vid = (p['video_url'] ?? '').toString();
                    final isV = p['is_video'] == true && vid.isNotEmpty;
                    final likes = (p['likes'] as num?)?.toInt() ?? 0;
                    final cmts = (p['comments_count'] as num?)?.toInt() ?? 0;
                    return Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.inputBg(isDark),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            text,
                            style: TextStyle(color: AppColors.textPrimaryCol(isDark), fontSize: 13.5, height: 1.35),
                          ),
                          if (isV) ...[
                            const SizedBox(height: 8),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: AppVideoPlayer(videoUrl: vid, height: 190, autoPlay: false),
                            ),
                          ] else if (img.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: SizedBox(height: 180, width: double.infinity, child: appImage(img, fit: BoxFit.cover)),
                            ),
                          ],
                          const SizedBox(height: 6),
                          Text(
                            '👍 $likes · 💬 $cmts comments',
                            style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 11.5),
                          ),
                        ],
                      ),
                    );
                  }),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildLivePostCard(_LiveFeedPost post, bool isDark) {
    final postAuthor = ChatUser(
      id: post.authorEmail.isNotEmpty ? post.authorEmail : '${post.id}',
      name: post.authorName,
      email: post.authorEmail,
      role: post.badgeTitle,
      avatar: post.authorAvatar.isNotEmpty ? post.authorAvatar : null,
    );

    return Container(
      decoration: AppColors.clayCard(isDark: isDark, radius: 22),
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                GestureDetector(
                  onTap: () => _showUserProfileWithPosts(post, postAuthor),
                  child: CircleAvatar(
                    radius: 20,
                    backgroundColor: AppColors.primary,
                    backgroundImage: post.authorAvatar.startsWith('http') ? appImageProvider(post.authorAvatar) : null,
                    onBackgroundImageError: post.authorAvatar.startsWith('http') ? (_, __) {} : null,
                    child: !post.authorAvatar.startsWith('http')
                        ? Text(
                            post.authorName.isNotEmpty ? post.authorName[0].toUpperCase() : 'U',
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                          )
                        : null,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: GestureDetector(
                    onTap: () => _showUserProfileWithPosts(post, postAuthor),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                post.authorName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: AppColors.textPrimaryCol(isDark),
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            if (post.authorIsVerified) ...[
                              const SizedBox(width: 4),
                              Icon(
                                Icons.verified_rounded,
                                color: post.authorIsCompany ? const Color(0xFFF59E0B) : AppColors.primaryAccent,
                                size: 15,
                              ),
                            ],
                            const SizedBox(width: 5),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                              decoration: BoxDecoration(
                                color: (post.authorRole.toLowerCase() == 'artisan'
                                        ? AppColors.primary
                                        : AppColors.fbBlue)
                                    .withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                post.authorRole.toLowerCase() == 'artisan' ? '🔧 Artisan' : '💼 Client',
                                style: TextStyle(
                                  color: post.authorRole.toLowerCase() == 'artisan'
                                      ? AppColors.primaryAccent
                                      : AppColors.fbBlue,
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ),
                        Text(
                          '${post.badgeTitle} · ${post.location}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 11.5),
                        ),
                      ],
                    ),
                  ),
                ),
                if (post.authorEmail.isNotEmpty &&
                    post.authorEmail.toLowerCase() != _settings.userEmail.toLowerCase()) ...[
                  const SizedBox(width: 6),
                  GestureDetector(
                    onTap: () => _toggleFollowAuthor(post),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: post.authorIsFollowing
                            ? AppColors.inputBg(isDark)
                            : AppColors.primary.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: post.authorIsFollowing ? AppColors.borderCol(isDark) : AppColors.primaryAccent,
                        ),
                      ),
                      child: Text(
                        post.authorIsFollowing
                            ? 'Following'
                            : (post.authorFollowsMe ? 'Follow Back' : '+ Follow'),
                        style: TextStyle(
                          color: post.authorIsFollowing ? AppColors.textSecondaryCol(isDark) : AppColors.primaryAccent,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ],
                if (post.authorEmail.isNotEmpty &&
                    _settings.userEmail.isNotEmpty &&
                    post.authorEmail.toLowerCase() == _settings.userEmail.toLowerCase()) ...[
                  const SizedBox(width: 6),
                  GestureDetector(
                    onTap: () => _confirmDeletePost(post),
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: AppColors.fbLoveRed.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.delete_outline_rounded,
                        color: AppColors.fbLoveRed,
                        size: 18,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (post.authorEmail.isNotEmpty &&
              post.authorEmail.toLowerCase() != _settings.userEmail.toLowerCase() &&
              _settings.userRole.toLowerCase() != 'artisan')
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: () => _toggleTeamAuthor(post),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: post.authorInMyTeam
                            ? AppColors.fbGreen.withValues(alpha: 0.15)
                            : AppColors.inputBg(isDark),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: post.authorInMyTeam ? AppColors.fbGreen : AppColors.borderCol(isDark),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            post.authorInMyTeam ? Icons.groups_rounded : Icons.group_add_rounded,
                            size: 13,
                            color: post.authorInMyTeam ? AppColors.fbGreen : AppColors.textSecondaryCol(isDark),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            post.authorInMyTeam ? 'In My Team ✓' : '+ Add to My Team',
                            style: TextStyle(
                              color: post.authorInMyTeam ? AppColors.fbGreen : AppColors.textSecondaryCol(isDark),
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (post.authorFollowersCount > 0) ...[
                    const SizedBox(width: 10),
                    Text(
                      '${post.authorFollowersCount} ${post.authorFollowersCount == 1 ? 'follower' : 'followers'}',
                      style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 11),
                    ),
                  ],
                ],
              ),
            ),

          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
            child: Text(
              post.text,
              style: TextStyle(color: AppColors.textPrimaryCol(isDark), fontSize: 14, height: 1.4),
            ),
          ),

          // Real Uploaded Photo or Video Media (plays inline via native ExoPlayer!)
          if (post.isVideo && post.videoUrl.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: AppVideoPlayer(
                videoUrl: post.videoUrl,
                height: 260,
                autoPlay: false,
                looping: true,
              ),
            )
          else if (post.imageUrl.isNotEmpty)
            Container(
              height: 250,
              width: double.infinity,
              margin: const EdgeInsets.symmetric(vertical: 4),
              color: AppColors.inputBg(isDark),
              child: appImage(post.imageUrl, fit: BoxFit.cover),
            ),

          // Real Likes & Comments Count Bar
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                GestureDetector(
                  onTap: () => _showRealLikesSheet(context, post),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: const BoxDecoration(color: AppColors.primary, shape: BoxShape.circle),
                        child: const Icon(Icons.thumb_up_rounded, color: Colors.white, size: 10),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        post.likes == 1 ? '1 like' : '${post.likes} likes',
                        style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
                Flexible(
                  child: GestureDetector(
                    onTap: () => _showRealCommentSheet(context, post),
                    child: Text(
                      '${post.commentsCount} comments',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 12),
                    ),
                  ),
                ),
              ],
            ),
          ),

          Divider(color: AppColors.dividerCol(isDark), height: 1),

          // Real Interactive Actions: Like, Comment, Chat
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: InkWell(
                    onTap: () => _toggleLike(post),
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            post.likedByMe ? Icons.thumb_up_rounded : Icons.thumb_up_alt_outlined,
                            color: post.likedByMe ? AppColors.primaryAccent : AppColors.textSecondaryCol(isDark),
                            size: 18,
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              'Like',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: post.likedByMe ? AppColors.primaryAccent : AppColors.textSecondaryCol(isDark),
                                fontSize: 12.5,
                                fontWeight: post.likedByMe ? FontWeight.bold : FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Flexible(
                  child: InkWell(
                    onTap: () => _showRealCommentSheet(context, post),
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.chat_bubble_outline_rounded, color: AppColors.textSecondaryCol(isDark), size: 18),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              'Comment',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: AppColors.textSecondaryCol(isDark),
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (post.authorEmail.isNotEmpty &&
                    post.authorEmail.toLowerCase() != _settings.userEmail.toLowerCase())
                  Flexible(
                    child: InkWell(
                      onTap: () => UserProfileSheet.showBookArtisanDialog(
                        context,
                        artisanName: post.authorName,
                        artisanEmail: post.authorEmail,
                        artisanTrade: post.badgeTitle,
                        artisanCity: post.location,
                      ),
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                        decoration: BoxDecoration(
                          color: AppColors.brandOrange,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.calendar_month_rounded, color: Colors.white, size: 14),
                            SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                'Book',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                Flexible(
                  child: InkWell(
                    onTap: () {
                      if (post.authorEmail.isNotEmpty && post.authorEmail.toLowerCase() != _settings.userEmail.toLowerCase()) {
                        widget.onOpenArtisanChat(postAuthor);
                      } else {
                        widget.onOpenMessenger();
                      }
                    },
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                      decoration: BoxDecoration(
                        color: AppColors.primary,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.chat_rounded, color: Colors.white, size: 14),
                          SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              'Chat',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ],
                      ),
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
}
