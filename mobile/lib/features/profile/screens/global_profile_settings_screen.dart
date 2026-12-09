import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/localization/app_settings.dart';
import '../../../core/services/api_service.dart';
import '../../../core/widgets/app_image.dart';
import '../../../core/widgets/app_video_player.dart';

class GlobalProfileSettingsScreen extends StatefulWidget {
  final VoidCallback onBack;
  final VoidCallback onSignOut;

  const GlobalProfileSettingsScreen({
    super.key,
    required this.onBack,
    required this.onSignOut,
  });

  @override
  State<GlobalProfileSettingsScreen> createState() => _GlobalProfileSettingsScreenState();
}

class _GlobalProfileSettingsScreenState extends State<GlobalProfileSettingsScreen> {
  final AppSettings _settings = AppSettings();
  final ImagePicker _picker = ImagePicker();
  bool _isUploadingAvatar = false;
  List<Map<String, dynamic>> _myPosts = [];
  bool _loadingMyPosts = true;

  @override
  void initState() {
    super.initState();
    _loadMyPosts();
  }

  Future<void> _loadMyPosts() async {
    if (_settings.userEmail.isEmpty) {
      if (mounted) setState(() => _loadingMyPosts = false);
      return;
    }
    final list = await MobileApiService().fetchFeed(
      email: _settings.userEmail,
      authorEmail: _settings.userEmail,
    );
    if (!mounted) return;
    setState(() {
      _myPosts = list;
      _loadingMyPosts = false;
    });
  }

  Future<void> _deleteMyPost(int postId) async {
    final ok = await MobileApiService().deleteFeedPost(postId: postId, email: _settings.userEmail);
    if (!mounted) return;
    if (ok) {
      setState(() => _myPosts.removeWhere((p) => (p['id'] as num?)?.toInt() == postId));
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Post deleted.'), backgroundColor: AppColors.primary),
      );
    }
  }

  /// Full Facebook-style Past Video & Post Viewer on YOUR OWN Profile:
  /// Plays past videos, lets you delete, Like, see EVERY commenter & add replies, and see EVERY liker!
  void _openMyPostViewer(Map<String, dynamic> post, bool isDark) {
    final postId = (post['id'] as num?)?.toInt() ?? 0;
    final txt = (post['text'] ?? '').toString();
    final img = (post['image_url'] ?? '').toString();
    final vid = (post['video_url'] ?? '').toString();
    final isVid = vid.startsWith('http');

    bool likedByMe = post['liked_by_me'] == true;
    int likesCount = (post['likes'] as num?)?.toInt() ?? 0;
    int activeTab = 0; // 0 = Comments, 1 = People Who Liked
    bool loadingMeta = true;
    List<Map<String, dynamic>> comments = [];
    List<Map<String, dynamic>> likers = [];
    final commentCtrl = TextEditingController();
    bool sendingComment = false;
    bool initialized = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.cardBg(isDark),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          if (!initialized) {
            initialized = true;
            if (postId > 0) {
              Future.wait([
                MobileApiService().fetchPostComments(postId),
                MobileApiService().fetchPostLikes(postId),
              ]).then((results) {
                if (!ctx.mounted) return;
                setModalState(() {
                  comments = results[0];
                  likers = results[1];
                  if (likers.length > likesCount) likesCount = likers.length;
                  loadingMeta = false;
                });
              });
            } else {
              loadingMeta = false;
            }
          }

          return SafeArea(
            child: SizedBox(
              height: MediaQuery.of(ctx).size.height * 0.88,
              child: Padding(
                padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 10, 8, 6),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              isVid ? 'My Past Video' : 'My Past Post',
                              style: TextStyle(color: AppColors.textPrimaryCol(isDark), fontWeight: FontWeight.w900, fontSize: 15),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete_outline_rounded, color: AppColors.fbLoveRed, size: 20),
                            onPressed: () {
                              Navigator.pop(ctx);
                              _deleteMyPost(postId);
                            },
                          ),
                          IconButton(
                            icon: Icon(Icons.close_rounded, color: AppColors.iconCol(isDark)),
                            onPressed: () => Navigator.pop(ctx),
                          ),
                        ],
                      ),
                    ),
                    const Divider(height: 1),
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.all(14),
                        children: [
                          if (isVid)
                            ClipRRect(
                              borderRadius: BorderRadius.circular(14),
                              child: AppVideoPlayer(videoUrl: vid, height: 280, autoPlay: true),
                            )
                          else if (img.startsWith('http'))
                            ClipRRect(
                              borderRadius: BorderRadius.circular(14),
                              child: appImage(img, width: double.infinity, height: 240, fit: BoxFit.cover),
                            ),
                          if (txt.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            Text(txt, style: TextStyle(color: AppColors.textPrimaryCol(isDark), fontSize: 13.5, height: 1.4)),
                          ],
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              GestureDetector(
                                onTap: () async {
                                  if (postId <= 0 || _settings.userEmail.isEmpty) return;
                                  setModalState(() {
                                    likedByMe = !likedByMe;
                                    likesCount = (likesCount + (likedByMe ? 1 : -1)).clamp(0, 999999);
                                  });
                                  final res = await MobileApiService().togglePostLike(
                                    postId: postId,
                                    email: _settings.userEmail,
                                  );
                                  final freshLikers = await MobileApiService().fetchPostLikes(postId);
                                  if (!ctx.mounted) return;
                                  setModalState(() {
                                    if (res['likes'] is num) likesCount = (res['likes'] as num).toInt();
                                    likers = freshLikers;
                                    post['likes'] = likesCount;
                                    post['liked_by_me'] = likedByMe;
                                  });
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                                  decoration: BoxDecoration(
                                    color: likedByMe ? AppColors.fbLoveRed.withValues(alpha: 0.16) : AppColors.inputBg(isDark),
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        likedByMe ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                                        color: likedByMe ? AppColors.fbLoveRed : AppColors.textSecondaryCol(isDark),
                                        size: 16,
                                      ),
                                      const SizedBox(width: 5),
                                      Text(
                                        likedByMe ? 'Liked' : 'Like',
                                        style: TextStyle(
                                          color: likedByMe ? AppColors.fbLoveRed : AppColors.textPrimaryCol(isDark),
                                          fontSize: 12,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: GestureDetector(
                                  onTap: () => setModalState(() => activeTab = 0),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(vertical: 7),
                                    decoration: BoxDecoration(
                                      color: activeTab == 0 ? AppColors.primary : AppColors.inputBg(isDark),
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                    alignment: Alignment.center,
                                    child: Text(
                                      '💬 Comments (${comments.length})',
                                      style: TextStyle(
                                        color: activeTab == 0 ? Colors.white : AppColors.textPrimaryCol(isDark),
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: GestureDetector(
                                  onTap: () => setModalState(() => activeTab = 1),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(vertical: 7),
                                    decoration: BoxDecoration(
                                      color: activeTab == 1 ? AppColors.fbLoveRed : AppColors.inputBg(isDark),
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                    alignment: Alignment.center,
                                    child: Text(
                                      '❤️ Likes ($likesCount)',
                                      style: TextStyle(
                                        color: activeTab == 1 ? Colors.white : AppColors.textPrimaryCol(isDark),
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          if (loadingMeta)
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 24),
                              child: Center(child: CircularProgressIndicator(color: AppColors.primary, strokeWidth: 2)),
                            )
                          else if (activeTab == 1) ...[
                            if (likers.isEmpty)
                              Padding(
                                padding: const EdgeInsets.symmetric(vertical: 20),
                                child: Center(
                                  child: Text('No likes yet.', style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 12.5)),
                                ),
                              )
                            else
                              ...likers.map((lk) {
                                final lName = (lk['name'] ?? 'LocalFix User').toString();
                                final lAvatar = (lk['avatar'] ?? '').toString();
                                final lTrade = (lk['trade'] ?? '').toString();
                                final lCity = (lk['city'] ?? '').toString();
                                return ListTile(
                                  dense: true,
                                  contentPadding: EdgeInsets.zero,
                                  leading: CircleAvatar(
                                    radius: 18,
                                    backgroundColor: AppColors.primary,
                                    backgroundImage: lAvatar.startsWith('http') ? appImageProvider(lAvatar) : null,
                                    child: !lAvatar.startsWith('http')
                                        ? Text(lName.isNotEmpty ? lName[0].toUpperCase() : 'U', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12))
                                        : null,
                                  ),
                                  title: Text(lName, style: TextStyle(color: AppColors.textPrimaryCol(isDark), fontWeight: FontWeight.w800, fontSize: 13)),
                                  subtitle: Text(
                                    lTrade.isNotEmpty ? '$lTrade · $lCity' : lCity,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 11),
                                  ),
                                  trailing: const Icon(Icons.favorite_rounded, color: AppColors.fbLoveRed, size: 16),
                                );
                              }),
                          ] else ...[
                            if (comments.isEmpty)
                              Padding(
                                padding: const EdgeInsets.symmetric(vertical: 20),
                                child: Center(
                                  child: Text('No comments yet. Reply below!', style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 12.5)),
                                ),
                              )
                            else
                              ...comments.map((cm) {
                                final cName = (cm['author_name'] ?? 'Member').toString();
                                final cAvatar = (cm['author_avatar'] ?? '').toString();
                                final cText = (cm['text'] ?? '').toString();
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      CircleAvatar(
                                        radius: 16,
                                        backgroundColor: AppColors.primary,
                                        backgroundImage: cAvatar.startsWith('http') ? appImageProvider(cAvatar) : null,
                                        child: !cAvatar.startsWith('http')
                                            ? Text(cName.isNotEmpty ? cName[0].toUpperCase() : 'U', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 11))
                                            : null,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                                          decoration: BoxDecoration(
                                            color: AppColors.inputBg(isDark),
                                            borderRadius: BorderRadius.circular(14),
                                          ),
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(cName, style: TextStyle(color: AppColors.textPrimaryCol(isDark), fontWeight: FontWeight.w800, fontSize: 12)),
                                              const SizedBox(height: 2),
                                              Text(cText, style: TextStyle(color: AppColors.textPrimaryCol(isDark), fontSize: 12.5, height: 1.35)),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              }),
                          ],
                        ],
                      ),
                    ),
                    if (postId > 0)
                      Container(
                        padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                        decoration: BoxDecoration(
                          color: AppColors.cardBg(isDark),
                          border: Border(top: BorderSide(color: AppColors.dividerCol(isDark))),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: commentCtrl,
                                style: TextStyle(color: AppColors.textPrimaryCol(isDark), fontSize: 13),
                                decoration: InputDecoration(
                                  hintText: 'Write a comment or reply...',
                                  hintStyle: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 12.5),
                                  filled: true,
                                  fillColor: AppColors.inputBg(isDark),
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: BorderSide.none),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            IconButton(
                              onPressed: sendingComment
                                  ? null
                                  : () async {
                                      final text = commentCtrl.text.trim();
                                      if (text.isEmpty || _settings.userEmail.isEmpty) return;
                                      setModalState(() => sendingComment = true);
                                      await MobileApiService().addPostComment(
                                        postId: postId,
                                        authorName: _settings.userName,
                                        authorEmail: _settings.userEmail,
                                        authorAvatar: _settings.userAvatarUrl,
                                        text: text,
                                      );
                                      if (!ctx.mounted) return;
                                      commentCtrl.clear();
                                      final fresh = await MobileApiService().fetchPostComments(postId);
                                      if (!ctx.mounted) return;
                                      setModalState(() {
                                        sendingComment = false;
                                        comments = fresh;
                                        activeTab = 0;
                                        post['comments_count'] = fresh.length;
                                      });
                                    },
                              icon: sendingComment
                                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary))
                                  : const Icon(Icons.send_rounded, color: AppColors.primary),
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
    );
  }

  Future<void> _pickAndUploadAvatar(ImageSource source, {StateSetter? modalSetter}) async {
    try {
      final XFile? picked = await _picker.pickImage(
        source: source,
        imageQuality: 82,
        maxWidth: 900,
      );
      if (picked == null) return;
      setState(() => _isUploadingAvatar = true);
      modalSetter?.call(() {});

      final uploadedUrl = await _settings.uploadProfilePicture(picked.path);
      if (!mounted) return;
      setState(() => _isUploadingAvatar = false);
      modalSetter?.call(() {});

      if (uploadedUrl != null && uploadedUrl.isNotEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Profile picture uploaded & saved!'),
            backgroundColor: AppColors.primary,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not upload photo. Please check internet connection.'),
            backgroundColor: AppColors.fbLoveRed,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _isUploadingAvatar = false);
      modalSetter?.call(() {});
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not access ${source == ImageSource.camera ? "camera" : "gallery"}: $e'),
          backgroundColor: AppColors.fbLoveRed,
        ),
      );
    }
  }

  void _showUploadAvatarChooser() {
    final isDark = _settings.isDarkMode;
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.cardBg(isDark),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Upload Profile Picture',
                style: TextStyle(
                  color: AppColors.textPrimaryCol(isDark),
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 14),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const CircleAvatar(
                  backgroundColor: AppColors.primary,
                  child: Icon(Icons.photo_library_rounded, color: Colors.white, size: 20),
                ),
                title: Text(
                  'Choose from Photo Gallery',
                  style: TextStyle(color: AppColors.textPrimaryCol(isDark), fontWeight: FontWeight.w700),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickAndUploadAvatar(ImageSource.gallery);
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const CircleAvatar(
                  backgroundColor: AppColors.primaryAccent,
                  child: Icon(Icons.camera_alt_rounded, color: Colors.white, size: 20),
                ),
                title: Text(
                  'Take Photo with Camera',
                  style: TextStyle(color: AppColors.textPrimaryCol(isDark), fontWeight: FontWeight.w700),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickAndUploadAvatar(ImageSource.camera);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showEditProfileModal() {
    final isDark = _settings.isDarkMode;
    final nameCtrl = TextEditingController(text: _settings.userName);
    final handleCtrl = TextEditingController(text: _settings.userHandle);
    final emailCtrl = TextEditingController(text: _settings.userEmail);
    final phoneCtrl = TextEditingController(text: _settings.userPhone);
    final tradeCtrl = TextEditingController(text: _settings.userTrade);
    final bioCtrl = TextEditingController(text: _settings.userBio);
    final calloutCtrl = TextEditingController(
      text: _settings.userCalloutRate > 0 ? _settings.userCalloutRate.toStringAsFixed(0) : '',
    );
    String selectedRole = _settings.userRole;
    bool priceNegotiable = _settings.userPriceNegotiable;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.cardBg(isDark),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final currentAvatar = _settings.userAvatarUrl;
            final hasRealAvatar = currentAvatar.startsWith('http');
            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 16,
                left: 20,
                right: 20,
                top: 14,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 44,
                        height: 4,
                        decoration: BoxDecoration(
                          color: AppColors.borderCol(isDark),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Edit Full Profile',
                      style: TextStyle(
                        color: AppColors.textPrimaryCol(isDark),
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Real Profile Photo Upload Section
                    Text(
                      'PROFILE PICTURE',
                      style: TextStyle(
                        color: AppColors.textSecondaryCol(isDark),
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Stack(
                          alignment: Alignment.center,
                          children: [
                            CircleAvatar(
                              radius: 30,
                              backgroundColor: AppColors.primary,
                              backgroundImage: hasRealAvatar ? appImageProvider(currentAvatar) : null,
                              onBackgroundImageError: hasRealAvatar ? (_, __) {} : null,
                              child: !hasRealAvatar
                                  ? Text(
                                      _settings.userInitials,
                                      style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                                    )
                                  : null,
                            ),
                            if (_isUploadingAvatar)
                              const SizedBox(
                                width: 24,
                                height: 24,
                                child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5),
                              ),
                          ],
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: _isUploadingAvatar
                                      ? null
                                      : () => _pickAndUploadAvatar(ImageSource.gallery, modalSetter: setModalState),
                                  icon: const Icon(Icons.photo_library_rounded, size: 16),
                                  label: const Text('Gallery', overflow: TextOverflow.ellipsis),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: AppColors.primaryAccent,
                                    side: const BorderSide(color: AppColors.primaryAccent),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: _isUploadingAvatar
                                      ? null
                                      : () => _pickAndUploadAvatar(ImageSource.camera, modalSetter: setModalState),
                                  icon: const Icon(Icons.camera_alt_rounded, size: 16),
                                  label: const Text('Camera', overflow: TextOverflow.ellipsis),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: AppColors.primaryAccent,
                                    side: const BorderSide(color: AppColors.primaryAccent),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // Role Selector
                    Row(
                      children: ['Customer', 'Artisan'].map((role) {
                        final active = selectedRole == role;
                        return Expanded(
                          child: GestureDetector(
                            onTap: () => setModalState(() => selectedRole = role),
                            child: Container(
                              margin: EdgeInsets.only(right: role == 'Customer' ? 8 : 0),
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              decoration: BoxDecoration(
                                color: active ? AppColors.primary : AppColors.inputBg(isDark),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                role,
                                style: TextStyle(
                                  color: active ? Colors.white : AppColors.textPrimaryCol(isDark),
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 12),

                    _buildEditField('Full Name', nameCtrl, Icons.person_outline_rounded, isDark),
                    _buildEditField('Username / Handle', handleCtrl, Icons.alternate_email_rounded, isDark),
                    _buildEditField('Email Address', emailCtrl, Icons.email_outlined, isDark),
                    _buildEditField('Phone Number', phoneCtrl, Icons.phone_outlined, isDark),
                    _buildEditField('Profession / Trade', tradeCtrl, Icons.work_outline_rounded, isDark),

                    // Auto-GPS Locked Location (Users CANNOT pick or type location manually)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: isDark ? 0.16 : 0.07),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.my_location_rounded, color: AppColors.primaryAccent, size: 20),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'GPS Location (Auto-Detected & Locked)',
                                    style: TextStyle(
                                      color: AppColors.textPrimaryCol(isDark),
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    _settings.userExactAddress.isNotEmpty
                                        ? _settings.userExactAddress
                                        : _settings.userCity,
                                    style: TextStyle(
                                      color: AppColors.textSecondaryCol(isDark),
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            TextButton(
                              onPressed: () async {
                                await _settings.captureDeviceGpsLocation(openSettingsIfOff: true);
                                if (ctx.mounted) setModalState(() {});
                              },
                              child: const Text('Sync GPS', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                            ),
                          ],
                        ),
                      ),
                    ),

                    if (selectedRole.toLowerCase() == 'artisan') ...[
                      Text(
                        'Repair Pricing Policy (No Callout Fee)',
                        style: TextStyle(
                          color: AppColors.textSecondaryCol(isDark),
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Expanded(
                            child: GestureDetector(
                              onTap: () => setModalState(() => priceNegotiable = true),
                              child: Container(
                                padding: const EdgeInsets.symmetric(vertical: 10),
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: priceNegotiable ? AppColors.fbGreen.withValues(alpha: 0.16) : AppColors.inputBg(isDark),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: priceNegotiable ? AppColors.fbGreen : AppColors.borderCol(isDark),
                                  ),
                                ),
                                child: Text(
                                  '✓ Negotiable',
                                  style: TextStyle(
                                    color: priceNegotiable ? AppColors.fbGreen : AppColors.textSecondaryCol(isDark),
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: GestureDetector(
                              onTap: () => setModalState(() => priceNegotiable = false),
                              child: Container(
                                padding: const EdgeInsets.symmetric(vertical: 10),
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: !priceNegotiable ? const Color(0xFFF59E0B).withValues(alpha: 0.16) : AppColors.inputBg(isDark),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: !priceNegotiable ? const Color(0xFFF59E0B) : AppColors.borderCol(isDark),
                                  ),
                                ),
                                child: Text(
                                  'Fixed (Not Negotiable)',
                                  style: TextStyle(
                                    color: !priceNegotiable ? const Color(0xFFF59E0B) : AppColors.textSecondaryCol(isDark),
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                    ],

                    _buildEditField('Bio / About You', bioCtrl, Icons.info_outline_rounded, isDark, maxLines: 2),

                    const SizedBox(height: 14),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        minimumSize: const Size(double.infinity, 50),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        elevation: 4,
                      ),
                      icon: const Icon(Icons.save_rounded, size: 18),
                      label: const Text(
                        'Save Profile Changes',
                        style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w800),
                      ),
                      onPressed: () {
                        setState(() {
                          _settings.updateProfile(
                            name: nameCtrl.text,
                            handle: handleCtrl.text,
                            email: emailCtrl.text,
                            phone: phoneCtrl.text,
                            trade: tradeCtrl.text,
                            bio: bioCtrl.text,
                            role: selectedRole,
                            calloutRate: double.tryParse(calloutCtrl.text.trim()),
                            priceNegotiable: priceNegotiable,
                          );
                        });
                        Navigator.pop(ctx);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Profile updated & stored permanently!'),
                            backgroundColor: AppColors.primary,
                          ),
                        );
                      },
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

  void _showCountryIdVerificationModal() {
    final isDark = _settings.isDarkMode;
    final countryCtrl = TextEditingController(
      text: _settings.idCountry.isNotEmpty ? _settings.idCountry : _settings.currentCountry.name,
    );
    final idNumCtrl = TextEditingController(text: _settings.idNumber);
    final phoneCtrl = TextEditingController(text: _settings.userPhone);
    final addrCtrl = TextEditingController(
      text: _settings.userExactAddress.isNotEmpty ? _settings.userExactAddress : _settings.userCity,
    );
    String selectedIdType = _settings.idType.isNotEmpty ? _settings.idType : 'national_id';
    String docUrl = _settings.idDocumentUrl;
    String selfieUrl = _settings.selfieUrl;
    bool uploading = false;
    bool submitting = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.cardBg(isDark),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(20, 16, 20, MediaQuery.of(ctx).viewInsets.bottom + 20),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Country ID Verification (7-Day AI Review)',
                    style: TextStyle(
                      color: AppColors.textPrimaryCol(isDark),
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Upload a clear photo of your government-issued Country ID & Selfie. Our backend AI checks your info and verifies your account within 7 days.',
                    style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 12),
                  ),
                  const SizedBox(height: 14),
                  _buildEditField('Country *', countryCtrl, Icons.public_rounded, isDark),
                  DropdownButtonFormField<String>(
                    initialValue: selectedIdType,
                    dropdownColor: AppColors.cardBg(isDark),
                    decoration: InputDecoration(
                      labelText: 'Government ID Type *',
                      filled: true,
                      fillColor: AppColors.inputBg(isDark),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    items: const [
                      DropdownMenuItem(value: 'national_id', child: Text('National ID / NIN')),
                      DropdownMenuItem(value: 'passport', child: Text('International Passport')),
                      DropdownMenuItem(value: 'drivers_license', child: Text("Driver's License")),
                      DropdownMenuItem(value: 'voters_card', child: Text("Voter's / Resident Card")),
                    ],
                    onChanged: (v) => setModalState(() => selectedIdType = v ?? 'national_id'),
                  ),
                  const SizedBox(height: 10),
                  _buildEditField('ID Number *', idNumCtrl, Icons.badge_outlined, isDark),
                  _buildEditField('Phone Number *', phoneCtrl, Icons.phone_outlined, isDark),
                  _buildEditField('Current Address *', addrCtrl, Icons.location_on_outlined, isDark),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: uploading
                              ? null
                              : () async {
                                  final picked = await _picker.pickImage(source: ImageSource.gallery, imageQuality: 80);
                                  if (picked == null) return;
                                  setModalState(() => uploading = true);
                                  final url = await MobileApiService().uploadMediaFile(picked.path);
                                  if (ctx.mounted) {
                                    setModalState(() {
                                      uploading = false;
                                      docUrl = url ?? picked.path;
                                    });
                                  }
                                },
                          icon: Icon(
                            docUrl.isNotEmpty ? Icons.check_circle_rounded : Icons.upload_file_rounded,
                            color: docUrl.isNotEmpty ? AppColors.fbGreen : AppColors.primaryAccent,
                            size: 18,
                          ),
                          label: Text(
                            docUrl.isNotEmpty ? 'ID Photo Ready' : 'Upload ID Photo *',
                            style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: uploading
                              ? null
                              : () async {
                                  final picked = await _picker.pickImage(source: ImageSource.camera, imageQuality: 80);
                                  if (picked == null) return;
                                  setModalState(() => uploading = true);
                                  final url = await MobileApiService().uploadMediaFile(picked.path);
                                  if (ctx.mounted) {
                                    setModalState(() {
                                      uploading = false;
                                      selfieUrl = url ?? picked.path;
                                    });
                                  }
                                },
                          icon: Icon(
                            selfieUrl.isNotEmpty ? Icons.check_circle_rounded : Icons.camera_alt_rounded,
                            color: selfieUrl.isNotEmpty ? AppColors.fbGreen : AppColors.primaryAccent,
                            size: 18,
                          ),
                          label: Text(
                            selfieUrl.isNotEmpty ? 'Selfie Ready' : 'Take Selfie',
                            style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      icon: submitting
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                            )
                          : const Icon(Icons.verified_user_rounded, size: 18),
                      label: Text(
                        submitting ? 'AI Checking Details...' : 'Submit for 7-Day AI Verification',
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
                      ),
                      onPressed: submitting
                          ? null
                          : () async {
                              if (countryCtrl.text.trim().isEmpty || idNumCtrl.text.trim().length < 5 || docUrl.isEmpty) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Please enter your country, valid ID number, and upload your ID photo.'),
                                  ),
                                );
                                return;
                              }
                              setModalState(() => submitting = true);
                              await _settings.submitIdentityVerification(
                                country: countryCtrl.text.trim(),
                                type: selectedIdType,
                                number: idNumCtrl.text.trim(),
                                phone: phoneCtrl.text.trim(),
                                address: addrCtrl.text.trim(),
                                docUrl: docUrl,
                                selfie: selfieUrl,
                              );
                              if (!ctx.mounted) return;
                              setModalState(() => submitting = false);
                              setState(() {});
                              Navigator.pop(ctx);
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Country ID submitted! AI backend check complete — verifying within 7 days.'),
                                  backgroundColor: AppColors.fbGreen,
                                ),
                              );
                            },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEditField(
    String label,
    TextEditingController controller,
    IconData icon,
    bool isDark, {
    int maxLines = 1,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              color: AppColors.textSecondaryCol(isDark),
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: AppColors.inputBg(isDark),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.borderCol(isDark)),
            ),
            child: TextField(
              controller: controller,
              maxLines: maxLines,
              style: TextStyle(color: AppColors.textPrimaryCol(isDark), fontSize: 13.5),
              decoration: InputDecoration(
                icon: Icon(icon, color: AppColors.primaryAccent, size: 18),
                border: InputBorder.none,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showVerificationPlanSheet() {
    final isDark = _settings.isDarkMode;
    bool busy = false;
    String? pendingPlan;
    String? pendingRef;
    String? pendingProvider;
    String? statusMsg;

    final plans = [
      {'id': 'weekly', 'title': 'Weekly Verified', 'duration': '7 Days', 'usd': 2.99, 'tag': 'Quick Boost'},
      {'id': 'monthly', 'title': 'Monthly Verified', 'duration': '30 Days', 'usd': 8.99, 'tag': 'Most Popular'},
      {'id': 'yearly', 'title': 'Yearly Verified', 'duration': '365 Days', 'usd': 79.99, 'tag': 'Best Value'},
    ];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.cardBg(isDark),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 22),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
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
                      const Icon(Icons.verified_rounded, color: AppColors.primaryAccent, size: 24),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Paid Verification Badge Plans',
                          style: TextStyle(
                            color: AppColors.textPrimaryCol(isDark),
                            fontSize: 17.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Real payment is verified directly with Paystack/Stripe before your badge activates for 7 days, 30 days, or 1 year.',
                    style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 12),
                  ),
                  if (statusMsg != null) ...[
                    const SizedBox(height: 10),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.fbLoveRed.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.fbLoveRed.withValues(alpha: 0.4)),
                      ),
                      child: Text(
                        statusMsg!,
                        style: const TextStyle(color: AppColors.fbLoveRed, fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                  if (pendingRef != null && pendingPlan != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.fbGreen.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.fbGreen),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Payment Checkout Opened (${pendingPlan!.toUpperCase()})',
                            style: TextStyle(
                              color: AppColors.textPrimaryCol(isDark),
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'After completing payment in your browser, tap below to verify & unlock your badge immediately.',
                            style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 11.5),
                          ),
                          const SizedBox(height: 10),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton(
                              onPressed: busy
                                  ? null
                                  : () async {
                                      setSheetState(() {
                                        busy = true;
                                        statusMsg = null;
                                      });
                                      final res = await _settings.verifyPaidVerificationPlan(
                                        plan: pendingPlan!,
                                        reference: pendingRef!,
                                        provider: pendingProvider ?? 'paystack',
                                      );
                                      if (!ctx.mounted) return;
                                      setSheetState(() => busy = false);
                                      if (res['success'] == true) {
                                        Navigator.pop(ctx);
                                        if (mounted) {
                                          setState(() {});
                                          ScaffoldMessenger.of(context).showSnackBar(
                                            const SnackBar(
                                              content: Text('Payment verified! Your Verification Badge is now active!'),
                                              backgroundColor: AppColors.fbGreen,
                                            ),
                                          );
                                        }
                                      } else {
                                        setSheetState(() {
                                          statusMsg = (res['error'] ?? 'Payment not confirmed yet.').toString();
                                        });
                                      }
                                    },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.fbGreen,
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                              ),
                              child: const Text('I Have Paid · Verify & Activate Badge', style: TextStyle(fontWeight: FontWeight.w800)),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  ...plans.map((p) {
                    final planId = p['id'] as String;
                    final price = _settings.formatAmount((p['usd'] as num).toDouble());
                    return Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.inputBg(isDark),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: planId == 'monthly' ? AppColors.primaryAccent : AppColors.borderCol(isDark),
                          width: planId == 'monthly' ? 1.8 : 1,
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        p['title'] as String,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: AppColors.textPrimaryCol(isDark),
                                          fontSize: 14.5,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: AppColors.primary.withValues(alpha: 0.14),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        p['tag'] as String,
                                        style: const TextStyle(
                                          color: AppColors.primaryAccent,
                                          fontSize: 10,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Verified badge for ${p['duration']} · $price',
                                  style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 12),
                                ),
                              ],
                            ),
                          ),
                          ElevatedButton(
                            onPressed: busy
                                ? null
                                : () async {
                                    setSheetState(() {
                                      busy = true;
                                      statusMsg = null;
                                    });
                                    final checkout = await MobileApiService().startVerificationCheckout(
                                      email: _settings.userEmail,
                                      plan: planId,
                                      currency: _settings.currentCountry.currencyCode,
                                    );
                                    if (!ctx.mounted) return;
                                    setSheetState(() => busy = false);
                                    if (checkout['success'] == true && checkout['checkout_url'] != null) {
                                      setSheetState(() {
                                        pendingPlan = planId;
                                        pendingRef = checkout['reference']?.toString();
                                        pendingProvider = checkout['provider']?.toString() ?? 'paystack';
                                      });
                                      try {
                                        await launchUrl(
                                          Uri.parse(checkout['checkout_url'].toString()),
                                          mode: LaunchMode.externalApplication,
                                        );
                                      } catch (_) {}
                                    } else {
                                      setSheetState(() {
                                        statusMsg = (checkout['error'] ??
                                                'Real payment gateway required before granting a Verified Badge.')
                                            .toString();
                                      });
                                    }
                                  },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                            ),
                            child: Text('Pay $price', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _showCountryCurrencyPicker() {
    final isDark = _settings.isDarkMode;
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.cardBg(isDark),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return Container(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                child: Text(
                  'Select Country & Local Currency',
                  style: TextStyle(
                    color: AppColors.textPrimaryCol(isDark),
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                child: Text(
                  'All marketplace goods, hourly quotes, and escrow funds will display in this local currency.',
                  style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 12),
                ),
              ),
              Divider(color: AppColors.dividerCol(isDark), height: 16),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: _settings.supportedCountries.length,
                  separatorBuilder: (_, __) => Divider(color: AppColors.dividerCol(isDark), height: 1),
                  itemBuilder: (context, index) {
                    final item = _settings.supportedCountries[index];
                    final isSelected = item.code == _settings.currentCountry.code;

                    return ListTile(
                      dense: true,
                      leading: Text(item.flag, style: const TextStyle(fontSize: 24)),
                      title: Text(
                        item.name,
                        style: TextStyle(
                          color: isSelected ? AppColors.primaryAccent : AppColors.textPrimaryCol(isDark),
                          fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                        ),
                      ),
                      subtitle: Text(
                        '${item.currencyCode} (${item.symbol})',
                        style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 11),
                      ),
                      trailing: isSelected
                          ? const Icon(Icons.check_circle_rounded, color: AppColors.primary, size: 20)
                          : null,
                      onTap: () {
                        setState(() => _settings.setCountry(index));
                        Navigator.pop(context);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Updated currency to ${item.currencyCode} (${item.symbol})'),
                            backgroundColor: AppColors.primary,
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showSpokenLanguagesSheet() {
    final isDark = _settings.isDarkMode;
    final selected = Set<String>.from(_settings.spokenLanguages);
    final customCtrl = TextEditingController();
    const commonLangs = [
      'English',
      'French',
      'Spanish',
      'Arabic',
      'Portuguese',
      'Yoruba',
      'Igbo',
      'Hausa',
      'Nigerian Pidgin',
      'Swahili',
      'Hindi',
      'Mandarin',
      'German',
      'Italian',
      'Turkish',
      'Russian',
    ];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.cardBg(isDark),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(20, 16, 20, MediaQuery.of(ctx).viewInsets.bottom + 20),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Languages You Speak (${selected.length})',
                        style: TextStyle(
                          color: AppColors.textPrimaryCol(isDark),
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      TextButton(
                        onPressed: () async {
                          await _settings.updateSpokenLanguages(selected.toList());
                          if (ctx.mounted) Navigator.pop(ctx);
                          if (mounted) setState(() {});
                        },
                        child: const Text('Save', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
                      ),
                    ],
                  ),
                  Text(
                    'Select all languages you speak or add any language below. Both the count and language names appear on your profile.',
                    style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 12),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: {
                      ...commonLangs,
                      ...selected,
                    }.map((lang) {
                      final isChosen = selected.contains(lang);
                      return FilterChip(
                        label: Text(lang),
                        selected: isChosen,
                        selectedColor: AppColors.primary.withValues(alpha: 0.20),
                        checkmarkColor: AppColors.primary,
                        labelStyle: TextStyle(
                          color: isChosen ? AppColors.primary : AppColors.textPrimaryCol(isDark),
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                        onSelected: (val) {
                          setSheetState(() {
                            if (val) {
                              selected.add(lang);
                            } else if (selected.length > 1) {
                              selected.remove(lang);
                            }
                          });
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: customCtrl,
                          style: TextStyle(color: AppColors.textPrimaryCol(isDark), fontSize: 13),
                          decoration: InputDecoration(
                            hintText: 'Add another language (e.g. Twi, Zulu, Urdu...)',
                            hintStyle: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 12),
                            filled: true,
                            fillColor: AppColors.inputBg(isDark),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        onPressed: () {
                          final val = customCtrl.text.trim();
                          if (val.length >= 2) {
                            setSheetState(() {
                              selected.add(val);
                              customCtrl.clear();
                            });
                          }
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        child: const Text('Add'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _showLanguagePicker() {
    final isDark = _settings.isDarkMode;
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.cardBg(isDark),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return Container(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                child: Text(
                  'Select App Language',
                  style: TextStyle(
                    color: AppColors.textPrimaryCol(isDark),
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Divider(color: AppColors.dividerCol(isDark), height: 16),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: _settings.supportedLanguages.length,
                  separatorBuilder: (_, __) => Divider(color: AppColors.dividerCol(isDark), height: 1),
                  itemBuilder: (context, index) {
                    final lang = _settings.supportedLanguages[index];
                    final isSelected = lang == _settings.selectedLanguage;

                    return ListTile(
                      dense: true,
                      title: Text(
                        lang,
                        style: TextStyle(
                          color: isSelected ? AppColors.primaryAccent : AppColors.textPrimaryCol(isDark),
                          fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                        ),
                      ),
                      trailing: isSelected
                          ? const Icon(Icons.check_circle_rounded, color: AppColors.primary, size: 20)
                          : null,
                      onTap: () {
                        setState(() => _settings.setLanguage(lang));
                        Navigator.pop(context);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Language set to $lang'),
                            backgroundColor: AppColors.primary,
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = _settings.isDarkMode;
    final currentCountry = _settings.currentCountry;

    return Scaffold(
      backgroundColor: AppColors.scaffoldBg(isDark),
      appBar: AppBar(
        backgroundColor: AppColors.cardBg(isDark),
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new_rounded, color: AppColors.iconCol(isDark), size: 20),
          onPressed: widget.onBack,
        ),
        title: Text(
          'Profile & Preferences',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: AppColors.textPrimaryCol(isDark), fontSize: 16.5, fontWeight: FontWeight.w800),
        ),
        actions: [
          TextButton.icon(
            onPressed: _showEditProfileModal,
            icon: const Icon(Icons.edit_rounded, color: AppColors.primaryAccent, size: 16),
            label: const Text(
              'Edit',
              style: TextStyle(color: AppColors.primaryAccent, fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // 1. Editable User Profile Clay Card
            Container(
              padding: const EdgeInsets.all(18),
              decoration: AppColors.clayCard(isDark: isDark, radius: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      GestureDetector(
                        onTap: _showUploadAvatarChooser,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            CircleAvatar(
                              radius: 32,
                              backgroundColor: AppColors.primary,
                              backgroundImage: _settings.userAvatarUrl.startsWith('http')
                                  ? appImageProvider(_settings.userAvatarUrl)
                                  : null,
                              onBackgroundImageError: _settings.userAvatarUrl.startsWith('http') ? (_, __) {} : null,
                              child: !_settings.userAvatarUrl.startsWith('http')
                                  ? Text(
                                      _settings.userInitials,
                                      style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                                    )
                                  : null,
                            ),
                            if (_isUploadingAvatar)
                              const SizedBox(
                                width: 24,
                                height: 24,
                                child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5),
                              ),
                            Positioned(
                              bottom: 0,
                              right: 0,
                              child: Container(
                                padding: const EdgeInsets.all(5),
                                decoration: BoxDecoration(
                                  color: AppColors.primary,
                                  shape: BoxShape.circle,
                                  border: Border.all(color: AppColors.cardBg(isDark), width: 2),
                                ),
                                child: const Icon(Icons.camera_alt_rounded, color: Colors.white, size: 12),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    _settings.userName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: AppColors.textPrimaryCol(isDark),
                                      fontSize: 16.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                if (_settings.isVerified) ...[
                                  const SizedBox(width: 4),
                                  Icon(
                                    Icons.verified_rounded,
                                    color: _settings.isCompanyVerified ? const Color(0xFFF59E0B) : AppColors.primary,
                                    size: 16,
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 4),
                            GestureDetector(
                              onTap: _settings.isVerified ? null : _showVerificationPlanSheet,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: _settings.isVerified
                                      ? AppColors.fbGreen.withValues(alpha: 0.16)
                                      : AppColors.primary.withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  _settings.isVerified
                                      ? '✓ Verified Member'
                                      : '✨ Get Verified Badge (Paid Plans)',
                                  style: TextStyle(
                                    color: _settings.isVerified
                                        ? AppColors.fbGreen
                                        : AppColors.primaryAccent,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 3),
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: _settings.userRole.toLowerCase() == 'artisan'
                                        ? AppColors.primary.withValues(alpha: 0.16)
                                        : AppColors.fbBlue.withValues(alpha: 0.16),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    _settings.userRole.toLowerCase() == 'artisan'
                                        ? '🔧 ARTISAN PRO'
                                        : '💼 CLIENT / EMPLOYER',
                                    style: TextStyle(
                                      color: _settings.userRole.toLowerCase() == 'artisan'
                                          ? AppColors.primaryAccent
                                          : AppColors.fbBlue,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ),
                                Text(
                                  _settings.userHandle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: AppColors.primaryAccent,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${_settings.userTrade} · ${_settings.userCity}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 11.5),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _settings.userBio,
                    style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 12.5, height: 1.4),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 12,
                    runSpacing: 6,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.email_outlined, size: 14, color: AppColors.primaryAccent),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              _settings.userEmail,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 11.5),
                            ),
                          ),
                        ],
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.phone_outlined, size: 14, color: AppColors.primaryAccent),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              _settings.userPhone,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 11.5),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  GestureDetector(
                    onTap: _showEditProfileModal,
                    child: Container(
                      width: double.infinity,
                      height: 42,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: AppColors.clayButton(radius: 22),
                      alignment: Alignment.center,
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.edit_note_rounded, color: Colors.white, size: 18),
                          SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              'Edit Any Profile Detail',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w800),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 14),

            // Paid / Company Verification Badge Card (Weekly / Monthly / Yearly)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: AppColors.clayCard(isDark: isDark, radius: 22),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: (_settings.isCompanyVerified ? const Color(0xFFF59E0B) : AppColors.primary)
                          .withValues(alpha: 0.14),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.verified_rounded,
                      color: _settings.isCompanyVerified ? const Color(0xFFF59E0B) : AppColors.primaryAccent,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _settings.isCompanyVerified
                              ? 'Official Company Verified'
                              : (_settings.isVerified
                                  ? 'Premium Verified (${_settings.verifiedPlan.toUpperCase()})'
                                  : 'Get Verified Badge'),
                          style: TextStyle(
                            color: AppColors.textPrimaryCol(isDark),
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _settings.isCompanyVerified
                              ? 'Permanent official LocalFix company badge'
                              : (_settings.isVerified
                                  ? 'Active until ${_settings.verifiedUntil.split('T').first}'
                                  : 'Only company & paid subscribers receive the verified badge'),
                          style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 11.5),
                        ),
                      ],
                    ),
                  ),
                  if (!_settings.isCompanyVerified)
                    ElevatedButton(
                      onPressed: _showVerificationPlanSheet,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      child: Text(
                        _settings.isVerified ? 'Extend' : 'Upgrade',
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                      ),
                    ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // My Published Fix Posts Section (All User's Own Posts on Their Profile!)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    'MY PUBLISHED FIX POSTS (${_myPosts.length})',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: AppColors.textSecondaryCol(isDark),
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.6,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: _loadMyPosts,
                  child: const Text('Refresh', style: TextStyle(color: AppColors.primaryAccent, fontSize: 12)),
                ),
              ],
            ),
            if (_loadingMyPosts)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Center(child: CircularProgressIndicator(color: AppColors.primary)),
              )
            else if (_myPosts.isEmpty)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: AppColors.clayCard(isDark: isDark, radius: 18),
                child: Text(
                  'You have not published any fix photos or videos yet. Posts you publish will appear here on your profile.',
                  style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 12.5),
                ),
              )
            else
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 4,
                  crossAxisSpacing: 6,
                  mainAxisSpacing: 6,
                  childAspectRatio: 0.72,
                ),
                itemCount: _myPosts.length,
                itemBuilder: (_, idx) {
                  final p = _myPosts[idx];
                  final pid = (p['id'] as num?)?.toInt() ?? 0;
                  final text = (p['text'] ?? '').toString();
                  final imgUrl = (p['image_url'] ?? '').toString();
                  final vidUrl = (p['video_url'] ?? '').toString();
                  final isVid = p['is_video'] == true && vidUrl.isNotEmpty;
                  final likes = (p['likes'] as num?)?.toInt() ?? 0;
                  final comments = (p['comments_count'] as num?)?.toInt() ?? 0;

                  return GestureDetector(
                    onTap: () => _openMyPostViewer(p, isDark),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        color: AppColors.inputBg(isDark),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            if (imgUrl.startsWith('http'))
                              appImage(imgUrl, fit: BoxFit.cover)
                            else
                              Container(
                                padding: const EdgeInsets.all(6),
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: isVid
                                        ? const [Color(0xFF162438), Color(0xFF12161F)]
                                        : const [Color(0xFF1B212E), Color(0xFF232B3B)],
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                  ),
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  text.isNotEmpty ? text : (isVid ? 'Video' : 'Post'),
                                  maxLines: 4,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(color: Colors.white70, fontSize: 9.5, fontWeight: FontWeight.w600),
                                ),
                              ),
                            if (isVid)
                              Center(
                                child: Container(
                                  padding: const EdgeInsets.all(5),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.55),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 18),
                                ),
                              ),
                            Positioned(
                              left: 4,
                              bottom: 4,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1.5),
                                decoration: BoxDecoration(
                                  color: Colors.black54,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  '👍 $likes',
                                  style: const TextStyle(color: Colors.white, fontSize: 8.5, fontWeight: FontWeight.w800),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),

            const SizedBox(height: 20),

            // 2. Appearance (Light & Dark Mode)
            Text(
              'APPEARANCE & THEME',
              style: TextStyle(
                color: AppColors.textSecondaryCol(isDark),
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.8,
              ),
            ),
            const SizedBox(height: 8),
            Container(
              decoration: AppColors.clayCard(isDark: isDark, radius: 20),
              child: Material(
                type: MaterialType.transparency,
                child: SwitchListTile(
                  activeColor: AppColors.primary,
                  value: isDark,
                  onChanged: (val) => setState(() => _settings.setDarkMode(val)),
                  secondary: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(color: AppColors.inputBg(isDark), shape: BoxShape.circle),
                    child: Icon(
                      isDark ? Icons.dark_mode_rounded : Icons.light_mode_rounded,
                      color: AppColors.primaryAccent,
                      size: 20,
                    ),
                  ),
                  title: Text(
                    isDark ? 'Dark Mode Active' : 'Light Mode Active',
                    style: TextStyle(
                      color: AppColors.textPrimaryCol(isDark),
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                  subtitle: Text(
                    'Switch between Purple Light & Obsidian Dark',
                    style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 11.5),
                  ),
                ),
              ),
            ),

            const SizedBox(height: 20),

            // 3. International Location & Currency
            Text(
              'INTERNATIONAL REGION & CURRENCY',
              style: TextStyle(
                color: AppColors.textSecondaryCol(isDark),
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.8,
              ),
            ),
            const SizedBox(height: 8),

            Container(
              decoration: AppColors.clayCard(isDark: isDark, radius: 20),
              child: Material(
                type: MaterialType.transparency,
                child: Column(
                  children: [
                    ListTile(
                      onTap: _showCountryCurrencyPicker,
                      leading: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(color: AppColors.inputBg(isDark), shape: BoxShape.circle),
                        child: Text(currentCountry.flag, style: const TextStyle(fontSize: 18)),
                      ),
                      title: Text(
                        'Currency (Auto-GPS Location)',
                        style: TextStyle(
                          color: AppColors.textPrimaryCol(isDark),
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                      subtitle: Text(
                        '${currentCountry.name} (${currentCountry.currencyCode} - ${currentCountry.symbol}) · Updates automatically when your location changes',
                        style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 11.5),
                      ),
                      trailing: Icon(Icons.my_location_rounded, color: AppColors.primaryAccent, size: 20),
                    ),
                    Divider(color: AppColors.dividerCol(isDark), height: 1, indent: 60),
                    // Languages Spoken on Profile (Count + Language Chips)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  const Icon(Icons.record_voice_over_rounded, color: AppColors.primaryAccent, size: 18),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Languages Spoken (${_settings.spokenLanguages.length})',
                                    style: TextStyle(
                                      color: AppColors.textPrimaryCol(isDark),
                                      fontWeight: FontWeight.w800,
                                      fontSize: 14,
                                    ),
                                  ),
                                ],
                              ),
                              TextButton.icon(
                                onPressed: _showSpokenLanguagesSheet,
                                icon: const Icon(Icons.add_rounded, size: 16),
                                label: const Text('Edit', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: _settings.spokenLanguages.map((lang) {
                              return Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                decoration: BoxDecoration(
                                  color: AppColors.primary.withValues(alpha: isDark ? 0.22 : 0.10),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: AppColors.primary.withValues(alpha: 0.30)),
                                ),
                                child: Text(
                                  lang,
                                  style: TextStyle(
                                    color: isDark ? const Color(0xFFD8B4FE) : AppColors.primary,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ],
                      ),
                    ),
                    Divider(color: AppColors.dividerCol(isDark), height: 1, indent: 60),
                    ListTile(
                      onTap: _showLanguagePicker,
                      leading: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(color: AppColors.inputBg(isDark), shape: BoxShape.circle),
                        child: const Icon(Icons.translate_rounded, color: AppColors.primaryAccent, size: 18),
                      ),
                      title: Text(
                        'App Display Language',
                        style: TextStyle(
                          color: AppColors.textPrimaryCol(isDark),
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                      subtitle: Text(
                        _settings.selectedLanguage,
                        style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 12),
                      ),
                      trailing: Icon(Icons.chevron_right, color: AppColors.iconCol(isDark)),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 20),

            // 4. Notifications Preferences
            Text(
              'NOTIFICATION PREFERENCES',
              style: TextStyle(
                color: AppColors.textSecondaryCol(isDark),
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.8,
              ),
            ),
            const SizedBox(height: 8),

            Container(
              decoration: AppColors.clayCard(isDark: isDark, radius: 20),
              child: Material(
                type: MaterialType.transparency,
                child: Column(
                  children: [
                    SwitchListTile(
                      activeColor: AppColors.primary,
                      value: _settings.pushNotifications,
                      onChanged: (val) => setState(() => _settings.setNotifications(push: val)),
                      secondary: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(color: AppColors.inputBg(isDark), shape: BoxShape.circle),
                        child: const Icon(Icons.notifications_active_outlined, color: AppColors.fbGreen, size: 18),
                      ),
                      title: Text(
                        'Push Notifications',
                        style: TextStyle(
                          color: AppColors.textPrimaryCol(isDark),
                          fontWeight: FontWeight.bold,
                          fontSize: 13.5,
                        ),
                      ),
                      subtitle: Text(
                        'Receive instant trade and system alerts',
                        style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 11),
                      ),
                    ),
                    Divider(color: AppColors.dividerCol(isDark), height: 1, indent: 60),
                    SwitchListTile(
                      activeColor: AppColors.primary,
                      value: _settings.escrowMilestoneAlerts,
                      onChanged: (val) => setState(() => _settings.setNotifications(escrow: val)),
                      secondary: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(color: AppColors.inputBg(isDark), shape: BoxShape.circle),
                        child: const Icon(Icons.shield_outlined, color: Color(0xFF10B981), size: 18),
                      ),
                      title: Text(
                        'Escrow & Milestone Alerts',
                        style: TextStyle(
                          color: AppColors.textPrimaryCol(isDark),
                          fontWeight: FontWeight.bold,
                          fontSize: 13.5,
                        ),
                      ),
                      subtitle: Text(
                        'Alerts when funds are deposited or released',
                        style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 11),
                      ),
                    ),
                    Divider(color: AppColors.dividerCol(isDark), height: 1, indent: 60),
                    SwitchListTile(
                      activeColor: AppColors.primary,
                      value: _settings.chatMessageAlerts,
                      onChanged: (val) => setState(() => _settings.setNotifications(chat: val)),
                      secondary: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(color: AppColors.inputBg(isDark), shape: BoxShape.circle),
                        child: const Icon(Icons.chat_bubble_outline_rounded, color: AppColors.primaryVivid, size: 18),
                      ),
                      title: Text(
                        'Message & Call Notifications',
                        style: TextStyle(
                          color: AppColors.textPrimaryCol(isDark),
                          fontWeight: FontWeight.bold,
                          fontSize: 13.5,
                        ),
                      ),
                      subtitle: Text(
                        'Sound and vibration on incoming chats',
                        style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 11),
                      ),
                    ),
                    Divider(color: AppColors.dividerCol(isDark), height: 1, indent: 60),
                    SwitchListTile(
                      activeColor: AppColors.primary,
                      value: _settings.nearbyArtisanDispatches,
                      onChanged: (val) => setState(() => _settings.setNotifications(dispatches: val)),
                      secondary: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(color: AppColors.inputBg(isDark), shape: BoxShape.circle),
                        child: const Icon(Icons.my_location_rounded, color: Color(0xFFF79E1B), size: 18),
                      ),
                      title: Text(
                        'Nearby Artisan Dispatches',
                        style: TextStyle(
                          color: AppColors.textPrimaryCol(isDark),
                          fontWeight: FontWeight.bold,
                          fontSize: 13.5,
                        ),
                      ),
                      subtitle: Text(
                        'Notify when a specialist arrives in your zone',
                        style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 11),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 20),

            // Sign Out Button
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.cardBg(isDark),
                foregroundColor: AppColors.fbLoveRed,
                side: const BorderSide(color: AppColors.fbLoveRed),
                minimumSize: const Size(double.infinity, 48),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
                elevation: 0,
              ),
              onPressed: () {
                _settings.logout();
                widget.onSignOut();
              },
              icon: const Icon(Icons.logout_rounded, size: 18),
              label: const Text('Sign Out of LocalFix', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
            ),

            const SizedBox(height: 36),
          ],
        ),
      ),
    );
  }
}
