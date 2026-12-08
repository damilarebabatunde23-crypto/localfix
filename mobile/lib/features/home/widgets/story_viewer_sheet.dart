import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/localization/app_settings.dart';
import '../../../core/services/api_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_image.dart';
import '../../../core/widgets/app_video_player.dart';
import '../../chat/models/chat_model.dart';

/// Opens a sleek bottom sheet letting any user publish a 24-Hour Work/Job Story
/// (Photo, Video, or Quick Text Status). Automatically expires after 24 hours.
Future<bool> showCreateStorySheet(BuildContext context) async {
  final settings = AppSettings();
  final isDark = settings.isDarkMode;
  final picker = ImagePicker();
  final captionCtrl = TextEditingController();

  String? pickedPath;
  bool pickedIsVideo = false;
  bool publishing = false;
  bool published = false;

  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.cardBg(isDark),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
    ),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheetState) {
        Future<void> pickPhoto(ImageSource src) async {
          try {
            final f = await picker.pickImage(source: src, imageQuality: 82, maxWidth: 1280);
            if (f != null && ctx.mounted) {
              setSheetState(() {
                pickedPath = f.path;
                pickedIsVideo = false;
              });
            }
          } catch (_) {}
        }

        Future<void> pickVideo(ImageSource src) async {
          try {
            final f = await picker.pickVideo(source: src, maxDuration: const Duration(seconds: 45));
            if (f != null && ctx.mounted) {
              setSheetState(() {
                pickedPath = f.path;
                pickedIsVideo = true;
              });
            }
          } catch (_) {}
        }

        Future<void> submitStory() async {
          final caption = captionCtrl.text.trim();
          if (pickedPath == null && caption.isEmpty) {
            ScaffoldMessenger.of(ctx).showSnackBar(
              const SnackBar(
                content: Text('Attach a photo/video or write a quick 24h status update.'),
                backgroundColor: AppColors.fbLoveRed,
              ),
            );
            return;
          }
          setSheetState(() => publishing = true);

          String uploadedUrl = '';
          if (pickedPath != null && File(pickedPath!).existsSync()) {
            final url = await MobileApiService().uploadMediaFile(pickedPath!);
            if (url == null || url.isEmpty) {
              if (ctx.mounted) {
                setSheetState(() => publishing = false);
                ScaffoldMessenger.of(ctx).showSnackBar(
                  const SnackBar(
                    content: Text('Could not upload story media. Please check internet connection.'),
                    backgroundColor: AppColors.fbLoveRed,
                  ),
                );
              }
              return;
            }
            uploadedUrl = url;
          }

          final res = await MobileApiService().createStory(
            authorEmail: settings.userEmail,
            authorName: settings.userName,
            authorAvatar: settings.userAvatarUrl.startsWith('http') ? settings.userAvatarUrl : '',
            authorRole: settings.userTrade,
            mediaUrl: uploadedUrl,
            isVideo: pickedIsVideo,
            caption: caption,
            location: settings.userCity,
          );

          if (!ctx.mounted) return;
          setSheetState(() => publishing = false);
          if (res['success'] == true) {
            published = true;
            Navigator.pop(ctx);
          } else {
            final modAction = (res['moderation_action'] ?? '').toString();
            final errMsg = (res['error'] ?? 'Could not publish story.').toString();
            if (modAction.isNotEmpty) {
              final isLocked = modAction.contains('locked');
              await showDialog<void>(
                context: ctx,
                builder: (dCtx) => AlertDialog(
                  backgroundColor: AppColors.cardBg(isDark),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                  title: Row(
                    children: [
                      Icon(
                        isLocked ? Icons.lock_rounded : Icons.warning_amber_rounded,
                        color: isLocked ? AppColors.fbLoveRed : const Color(0xFFF59E0B),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          isLocked ? 'Account Locked' : 'Fixes-Only Warning',
                          style: TextStyle(color: AppColors.textPrimaryCol(isDark), fontWeight: FontWeight.w800),
                        ),
                      ),
                    ],
                  ),
                  content: Text(errMsg, style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 13.5)),
                  actions: [
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: isLocked ? AppColors.fbLoveRed : AppColors.primary,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: () => Navigator.pop(dCtx),
                      child: const Text('I Understand'),
                    ),
                  ],
                ),
              );
            } else {
              ScaffoldMessenger.of(ctx).showSnackBar(
                SnackBar(content: Text(errMsg), backgroundColor: AppColors.fbLoveRed),
              );
            }
          }
        }

        return Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 14,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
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
                    const Icon(Icons.auto_stories_rounded, color: AppColors.primaryAccent, size: 22),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Add 24-Hour Work / Job Story',
                        style: TextStyle(
                          color: AppColors.textPrimaryCol(isDark),
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'Share a quick job update, before/after clip, or availability status. Auto-expires in 24 hours.',
                  style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 12),
                ),
                const SizedBox(height: 14),

                if (pickedPath != null) ...[
                  Stack(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(18),
                        child: pickedIsVideo
                            ? AppVideoPlayer(videoUrl: pickedPath!, height: 210, autoPlay: false)
                            : Image.file(
                                File(pickedPath!),
                                height: 210,
                                width: double.infinity,
                                fit: BoxFit.cover,
                              ),
                      ),
                      Positioned(
                        top: 8,
                        right: 8,
                        child: GestureDetector(
                          onTap: () => setSheetState(() {
                            pickedPath = null;
                            pickedIsVideo = false;
                          }),
                          child: Container(
                            padding: const EdgeInsets.all(6),
                            decoration: const BoxDecoration(color: Colors.black54, shape: BoxShape.circle),
                            child: const Icon(Icons.close_rounded, color: Colors.white, size: 18),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                ],

                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: publishing ? null : () => pickPhoto(ImageSource.gallery),
                        icon: const Icon(Icons.photo_library_rounded, size: 17),
                        label: const Text('Photo', overflow: TextOverflow.ellipsis),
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
                        onPressed: publishing ? null : () => pickVideo(ImageSource.gallery),
                        icon: const Icon(Icons.videocam_rounded, size: 17),
                        label: const Text('Video', overflow: TextOverflow.ellipsis),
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
                        onPressed: publishing ? null : () => pickPhoto(ImageSource.camera),
                        icon: const Icon(Icons.camera_alt_rounded, size: 17),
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
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppColors.inputBg(isDark),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.borderCol(isDark)),
                  ),
                  child: TextField(
                    controller: captionCtrl,
                    maxLines: 2,
                    style: TextStyle(color: AppColors.textPrimaryCol(isDark), fontSize: 13.5),
                    decoration: InputDecoration(
                      hintText: 'Add caption (e.g. "Available for solar/electrical repairs today!")',
                      hintStyle: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 12.5),
                      border: InputBorder.none,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                GestureDetector(
                  onTap: publishing ? null : submitStory,
                  child: Container(
                    width: double.infinity,
                    height: 46,
                    decoration: AppColors.clayButton(radius: 24),
                    alignment: Alignment.center,
                    child: publishing
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5),
                          )
                        : const Text(
                            'Publish 24-Hour Story',
                            style: TextStyle(color: Colors.white, fontSize: 14.5, fontWeight: FontWeight.w800),
                          ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );

  captionCtrl.dispose();
  return published;
}

/// Full-screen interactive 24-Hour Story Viewer (supports Photo, Video & Text Stories).
class StoryViewerScreen extends StatefulWidget {
  final List<Map<String, dynamic>> stories;
  final int initialIndex;
  final Function(ChatUser user) onMessageAuthor;
  final VoidCallback onStoriesChanged;

  const StoryViewerScreen({
    super.key,
    required this.stories,
    required this.initialIndex,
    required this.onMessageAuthor,
    required this.onStoriesChanged,
  });

  @override
  State<StoryViewerScreen> createState() => _StoryViewerScreenState();
}

class _StoryViewerScreenState extends State<StoryViewerScreen> {
  final AppSettings _settings = AppSettings();
  late List<Map<String, dynamic>> _stories;
  late int _currentIndex;
  Timer? _autoAdvanceTimer;

  @override
  void initState() {
    super.initState();
    _stories = widget.stories.map((e) => Map<String, dynamic>.from(e)).toList();
    _currentIndex = widget.initialIndex.clamp(0, _stories.length - 1);
    _onStoryShown();
  }

  @override
  void dispose() {
    _autoAdvanceTimer?.cancel();
    super.dispose();
  }

  void _onStoryShown() {
    _autoAdvanceTimer?.cancel();
    if (_stories.isEmpty) return;
    final story = _stories[_currentIndex];
    final storyId = (story['id'] as num?)?.toInt();
    if (storyId != null) {
      MobileApiService()
          .markStoryViewed(
            storyId,
            viewerEmail: _settings.userEmail,
            viewerName: _settings.userName,
            viewerAvatar: _settings.userAvatarUrl.startsWith('http') ? _settings.userAvatarUrl : '',
          )
          .then((newCount) {
        if (newCount != null && mounted) {
          setState(() => story['views_count'] = newCount);
        }
      });
    }
    final isVideo = story['is_video'] == true && (story['media_url'] ?? '').toString().isNotEmpty;
    if (!isVideo) {
      _autoAdvanceTimer = Timer(const Duration(seconds: 6), _nextStory);
    }
  }

  Future<void> _showViewersSheet(int storyId) async {
    _autoAdvanceTimer?.cancel();
    final isDark = _settings.isDarkMode;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.cardBg(isDark),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => FutureBuilder<List<Map<String, dynamic>>>(
        future: MobileApiService().fetchStoryViewers(storyId),
        builder: (ctx, snap) {
          final viewers = snap.data ?? const [];
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.borderCol(isDark),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      const Icon(Icons.visibility_rounded, color: AppColors.primaryAccent, size: 20),
                      const SizedBox(width: 8),
                      Text(
                        'Story Viewers (${viewers.length})',
                        style: TextStyle(
                          color: AppColors.textPrimaryCol(isDark),
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (snap.connectionState == ConnectionState.waiting)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 24),
                      child: Center(child: CircularProgressIndicator(color: AppColors.primary)),
                    )
                  else if (viewers.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 20),
                      child: Center(
                        child: Text(
                          'No other users have viewed this status yet.',
                          style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 13),
                        ),
                      ),
                    )
                  else
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 320),
                      child: ListView.builder(
                        shrinkWrap: true,
                        itemCount: viewers.length,
                        itemBuilder: (_, i) {
                          final v = viewers[i];
                          final name = (v['name'] ?? 'Member').toString();
                          final email = (v['email'] ?? '').toString();
                          final avatar = (v['avatar'] ?? '').toString();
                          return ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: CircleAvatar(
                              radius: 18,
                              backgroundColor: AppColors.primary,
                              backgroundImage: avatar.startsWith('http') ? appImageProvider(avatar) : null,
                              onBackgroundImageError: avatar.startsWith('http') ? (_, __) {} : null,
                              child: !avatar.startsWith('http')
                                  ? Text(
                                      name.isNotEmpty ? name[0].toUpperCase() : 'U',
                                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                                    )
                                  : null,
                            ),
                            title: Text(
                              name,
                              style: TextStyle(
                                color: AppColors.textPrimaryCol(isDark),
                                fontWeight: FontWeight.w700,
                                fontSize: 13.5,
                              ),
                            ),
                            subtitle: Text(
                              email,
                              style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 11.5),
                            ),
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
    if (mounted) _onStoryShown();
  }

  void _nextStory() {
    if (_currentIndex + 1 < _stories.length) {
      setState(() => _currentIndex++);
      _onStoryShown();
    } else if (mounted) {
      Navigator.pop(context);
    }
  }

  void _prevStory() {
    if (_currentIndex > 0) {
      setState(() => _currentIndex--);
      _onStoryShown();
    }
  }

  Future<void> _toggleFollowAuthor() async {
    final story = _stories[_currentIndex];
    final authorEmail = (story['author_email'] ?? '').toString();
    if (authorEmail.isEmpty || _settings.userEmail.isEmpty) return;
    final prev = story['author_is_following'] == true;
    setState(() => story['author_is_following'] = !prev);
    final res = await MobileApiService().toggleFollow(
      followerEmail: _settings.userEmail,
      followingEmail: authorEmail,
    );
    if (!mounted) return;
    if (res['success'] == true) {
      setState(() => story['author_is_following'] = res['is_following'] == true);
      widget.onStoriesChanged();
    } else {
      setState(() => story['author_is_following'] = prev);
    }
  }

  Future<void> _deleteCurrentStory() async {
    final story = _stories[_currentIndex];
    final storyId = (story['id'] as num?)?.toInt();
    if (storyId == null) return;
    final ok = await MobileApiService().deleteStory(storyId);
    if (!mounted) return;
    if (ok) {
      widget.onStoriesChanged();
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final story = _stories[_currentIndex];
    final authorName = (story['author_name'] ?? 'Member').toString();
    final authorEmail = (story['author_email'] ?? '').toString();
    final authorAvatar = (story['author_avatar'] ?? '').toString();
    final isVerified = story['author_is_verified'] == true;
    final isCompany = story['author_is_company'] == true;
    final isFollowing = story['author_is_following'] == true;
    final mediaUrl = (story['media_url'] ?? '').toString();
    final isVideo = story['is_video'] == true && mediaUrl.isNotEmpty;
    final caption = (story['caption'] ?? '').toString();
    final views = (story['views_count'] as num?)?.toInt() ?? 0;
    final remainingHours = (story['remaining_hours'] as num?)?.toInt() ?? 24;
    final isMine = authorEmail.toLowerCase() == _settings.userEmail.toLowerCase();

    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Story Content (Video, Photo, or Gradient Text Status)
            if (isVideo)
              AppVideoPlayer(videoUrl: mediaUrl, autoPlay: true, looping: true, fullScreenCover: true)
            else if (mediaUrl.isNotEmpty)
              appImage(mediaUrl, fit: BoxFit.contain)
            else
              Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(0xFF3B1385), Color(0xFF1580D8), Color(0xFF1A0F35)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                padding: const EdgeInsets.all(28),
                alignment: Alignment.center,
                child: Text(
                  caption,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    height: 1.35,
                  ),
                ),
              ),

            // Tap left / right zones for prev/next story (when not tapping buttons)
            if (!isVideo)
              Row(
                children: [
                  Expanded(child: GestureDetector(behavior: HitTestBehavior.translucent, onTap: _prevStory)),
                  Expanded(child: GestureDetector(behavior: HitTestBehavior.translucent, onTap: _nextStory)),
                ],
              ),

            // Top Progress Bars + Author Header
            Positioned(
              top: 10,
              left: 12,
              right: 12,
              child: Column(
                children: [
                  Row(
                    children: List.generate(_stories.length, (i) {
                      return Expanded(
                        child: Container(
                          height: 3,
                          margin: const EdgeInsets.symmetric(horizontal: 2),
                          decoration: BoxDecoration(
                            color: i <= _currentIndex ? Colors.white : Colors.white30,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      );
                    }),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 18,
                        backgroundColor: AppColors.primary,
                        backgroundImage: authorAvatar.startsWith('http') ? appImageProvider(authorAvatar) : null,
                        onBackgroundImageError: authorAvatar.startsWith('http') ? (_, __) {} : null,
                        child: !authorAvatar.startsWith('http')
                            ? Text(
                                authorName.isNotEmpty ? authorName[0].toUpperCase() : 'U',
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
                                    authorName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                if (isVerified) ...[
                                  const SizedBox(width: 4),
                                  Icon(
                                    Icons.verified_rounded,
                                    color: isCompany ? const Color(0xFFF59E0B) : AppColors.primaryAccent,
                                    size: 15,
                                  ),
                                ],
                              ],
                            ),
                            GestureDetector(
                              onTap: () {
                                final sid = (story['id'] as num?)?.toInt();
                                if (sid != null) _showViewersSheet(sid);
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                decoration: BoxDecoration(
                                  color: Colors.black45,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.visibility_rounded, color: Colors.white, size: 13),
                                    const SizedBox(width: 4),
                                    Text(
                                      '$views views · ${remainingHours}h left',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (!isMine)
                        GestureDetector(
                          onTap: _toggleFollowAuthor,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: isFollowing ? Colors.white24 : AppColors.primary,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: Colors.white38),
                            ),
                            child: Text(
                              isFollowing ? 'Following' : '+ Follow',
                              style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w800),
                            ),
                          ),
                        ),
                      if (isMine)
                        IconButton(
                          icon: const Icon(Icons.delete_outline_rounded, color: Colors.white, size: 22),
                          onPressed: _deleteCurrentStory,
                        ),
                      IconButton(
                        icon: const Icon(Icons.close_rounded, color: Colors.white, size: 24),
                        onPressed: () => Navigator.pop(context),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Bottom Caption + Quick Message Button
            Positioned(
              left: 16,
              right: 16,
              bottom: 18,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (caption.isNotEmpty && mediaUrl.isNotEmpty)
                    Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.58),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Text(
                        caption,
                        style: const TextStyle(color: Colors.white, fontSize: 13.5, height: 1.35),
                      ),
                    ),
                  if (!isMine && authorEmail.isNotEmpty)
                    GestureDetector(
                      onTap: () {
                        Navigator.pop(context);
                        widget.onMessageAuthor(ChatUser(
                          id: authorEmail,
                          name: authorName,
                          email: authorEmail,
                          role: (story['author_role'] ?? 'Member').toString(),
                          avatar: authorAvatar.isNotEmpty ? authorAvatar : null,
                          isVerified: isVerified,
                          isCompanyVerified: isCompany,
                        ));
                      },
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        decoration: AppColors.clayButton(radius: 24),
                        alignment: Alignment.center,
                        child: Text(
                          'Message $authorName',
                          style: const TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w800),
                        ),
                      ),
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
