import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/localization/app_settings.dart';
import '../../../core/services/api_service.dart';
import '../../../core/widgets/app_image.dart';
import '../../../core/widgets/app_video_player.dart';

class VideoUploadScreen extends StatefulWidget {
  final VoidCallback onBack;
  final VoidCallback onPublish;

  const VideoUploadScreen({
    super.key,
    required this.onBack,
    required this.onPublish,
  });

  @override
  State<VideoUploadScreen> createState() => _VideoUploadScreenState();
}

class _VideoUploadScreenState extends State<VideoUploadScreen> {
  final AppSettings _settings = AppSettings();
  final ImagePicker _picker = ImagePicker();

  bool _isDirectBookingEnabled = true;
  bool _isEscrowProtected = true;
  bool _isCommentsEnabled = true;
  bool _isPublishing = false;

  String? _pickedMediaPath;
  bool _pickedIsVideo = false;
  String? _pickedFileName;

  final TextEditingController _captionCtrl = TextEditingController();
  final TextEditingController _professionCtrl = TextEditingController();
  final TextEditingController _priceCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    final savedTrade = _settings.userTrade.trim();
    if (savedTrade.isNotEmpty &&
        savedTrade.toLowerCase() != 'verified member' &&
        savedTrade.toLowerCase() != 'member') {
      _professionCtrl.text = savedTrade;
    }
  }

  @override
  void dispose() {
    _captionCtrl.dispose();
    _professionCtrl.dispose();
    _priceCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final XFile? file = await _picker.pickImage(source: source, imageQuality: 80);
      if (file != null && mounted) {
        setState(() {
          _pickedMediaPath = file.path;
          _pickedIsVideo = false;
          _pickedFileName = file.name;
        });
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not access ${source == ImageSource.camera ? "camera" : "gallery"}: $e'),
          backgroundColor: AppColors.fbLoveRed,
        ),
      );
    }
  }

  Future<void> _pickVideo(ImageSource source) async {
    try {
      final XFile? file = await _picker.pickVideo(
        source: source,
        maxDuration: const Duration(minutes: 3),
      );
      if (file != null && mounted) {
        setState(() {
          _pickedMediaPath = file.path;
          _pickedIsVideo = true;
          _pickedFileName = file.name;
        });
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not access ${source == ImageSource.camera ? "video camera" : "video gallery"}: $e'),
          backgroundColor: AppColors.fbLoveRed,
        ),
      );
    }
  }

  Future<void> _handlePublish() async {
    if (_isPublishing) return;
    final profession = _professionCtrl.text.trim();
    if (profession.length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter your profession before posting (e.g. Electrician, Plumber, Tailor, Watchmaker).'),
          backgroundColor: AppColors.fbLoveRed,
        ),
      );
      return;
    }

    final caption = _captionCtrl.text.trim();
    if (caption.length < 5) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please describe the fix, repair, or service in your caption before posting.'),
          backgroundColor: AppColors.fbLoveRed,
        ),
      );
      return;
    }

    setState(() => _isPublishing = true);

    final finalCaption = caption;
    final price = double.tryParse(_priceCtrl.text.trim()) ?? 0.0;

    // 1. Upload real selected media file (photo or video) to Render Django
    String uploadedUrl = '';
    if (_pickedMediaPath != null && File(_pickedMediaPath!).existsSync()) {
      final remote = await MobileApiService().uploadMediaFile(_pickedMediaPath!);
      if (remote != null && remote.isNotEmpty) {
        uploadedUrl = remote;
      } else {
        if (!mounted) return;
        setState(() => _isPublishing = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Media upload failed. Please check your internet or try a shorter video.'),
            backgroundColor: AppColors.fbLoveRed,
          ),
        );
        return;
      }
    }

    // 2. Save real FeedPost in Render Django DB (subject to strict Fixes-Only & Profession Moderation!)
    final feedRes = await MobileApiService().createFeedPost(
      authorName: _settings.userName,
      authorEmail: _settings.userEmail,
      authorAvatar: _settings.userAvatarUrl.startsWith('http') ? _settings.userAvatarUrl : '',
      badgeTitle: profession,
      profession: profession,
      location: _settings.userCity,
      text: finalCaption,
      imageUrl: _pickedIsVideo ? '' : uploadedUrl,
      videoUrl: _pickedIsVideo ? uploadedUrl : '',
      isVideo: _pickedIsVideo,
      escrowUsd: price,
    );

    if (feedRes['success'] != true) {
      if (!mounted) return;
      setState(() => _isPublishing = false);
      final modAction = (feedRes['moderation_action'] ?? '').toString();
      final errMsg = (feedRes['error'] ?? 'Failed to publish post. Please try again.').toString();
      if (modAction.isNotEmpty) {
        final isLocked = modAction.contains('locked');
        final isDark = _settings.isDarkMode;
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            backgroundColor: AppColors.cardBg(isDark),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
            title: Row(
              children: [
                Icon(
                  isLocked ? Icons.lock_rounded : Icons.warning_amber_rounded,
                  color: isLocked ? AppColors.fbLoveRed : const Color(0xFFF59E0B),
                  size: 26,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    isLocked ? 'Account Blocked' : 'Safety & Fixes-Only Warning',
                    style: TextStyle(
                      color: AppColors.textPrimaryCol(isDark),
                      fontSize: 16.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            content: Text(
              errMsg,
              style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 13.5, height: 1.4),
            ),
            actions: [
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: isLocked ? AppColors.fbLoveRed : AppColors.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                onPressed: () => Navigator.pop(ctx),
                child: const Text('I Understand', style: TextStyle(fontWeight: FontWeight.w800)),
              ),
            ],
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(errMsg), backgroundColor: AppColors.fbLoveRed),
        );
      }
      return;
    }

    // Save the validated profession on the user's local profile too
    _settings.updateProfile(trade: profession);

    // 3. Only if Fixes-Only check PASSED and it's a video, ALSO publish to Watch tab!
    if (_pickedIsVideo) {
      await MobileApiService().publishReel(
        creatorName: _settings.userName,
        creatorEmail: _settings.userEmail,
        creatorAvatar: _settings.userAvatarUrl.startsWith('http') ? _settings.userAvatarUrl : '',
        title: finalCaption.length > 60 ? '${finalCaption.substring(0, 60)}...' : finalCaption,
        caption: finalCaption,
        category: profession,
        profession: profession,
        priceUsd: price,
        videoUrl: uploadedUrl,
        location: _settings.userCity,
      );
    }

    if (!mounted) return;
    setState(() => _isPublishing = false);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(_pickedIsVideo ? 'Fix video published live to Feed & Watch!' : 'Fix post published live!'),
        backgroundColor: AppColors.primary,
      ),
    );
    widget.onPublish();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = _settings.isDarkMode;

    return Scaffold(
      backgroundColor: AppColors.scaffoldBg(isDark),
      appBar: AppBar(
        backgroundColor: AppColors.cardBg(isDark),
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.close_rounded, color: AppColors.iconCol(isDark), size: 24),
          onPressed: widget.onBack,
        ),
        title: Text(
          'Create Post',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimaryCol(isDark),
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Center(
              child: GestureDetector(
                onTap: _isPublishing ? null : _handlePublish,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
                  decoration: AppColors.clayButton(radius: 18),
                  child: _isPublishing
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                        )
                      : const Text(
                          'POST',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Colors.white),
                        ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
        children: [
          // Fixes-Only Policy Notice Banner
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xFFF59E0B).withValues(alpha: isDark ? 0.16 : 0.10),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFF59E0B).withValues(alpha: 0.45)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.shield_outlined, color: Color(0xFFF59E0B), size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Fixes Only: Enter your real profession and upload only repair, fix, or trade content. Bad, nude/naked, bad-profession, or non-fix posts are blocked (3 warnings → 7-day block → 1 month+ block).',
                    style: TextStyle(
                      color: AppColors.textPrimaryCol(isDark),
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // 0. Required Profession Input Before Posting (supports any good profession worldwide)
          Container(
            margin: const EdgeInsets.only(bottom: 14),
            decoration: AppColors.clayCard(isDark: isDark, radius: 22),
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.work_outline_rounded, color: AppColors.primaryAccent, size: 16),
                    const SizedBox(width: 6),
                    Text(
                      'YOUR PROFESSION (REQUIRED BEFORE POSTING) *',
                      style: TextStyle(
                        color: AppColors.primaryAccent,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.4,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _professionCtrl,
                  style: TextStyle(
                    color: AppColors.textPrimaryCol(isDark),
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                  decoration: InputDecoration(
                    hintText: 'Type your profession (e.g. Plumber, Solar Tech, Tailor, Watchmaker...)',
                    hintStyle: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 13),
                    filled: true,
                    fillColor: AppColors.inputBg(isDark),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: AppColors.borderCol(isDark)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: AppColors.borderCol(isDark)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // 1. Facebook-Style Author Header + Composer
          Container(
            decoration: AppColors.clayCard(isDark: isDark, radius: 22),
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 22,
                      backgroundColor: AppColors.primary,
                      backgroundImage: appImageProvider(_settings.userAvatarUrl),
                      onBackgroundImageError: (_, __) {},
                      child: Text(
                        _settings.userInitials,
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _settings.userName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: AppColors.textPrimaryCol(isDark),
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: AppColors.inputBg(isDark),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.public_rounded, size: 12, color: AppColors.textSecondaryCol(isDark)),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    'Public · ${_settings.userCity}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: AppColors.textSecondaryCol(isDark),
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 14),

                TextField(
                  controller: _captionCtrl,
                  maxLines: 4,
                  style: TextStyle(color: AppColors.textPrimaryCol(isDark), fontSize: 15, height: 1.4),
                  decoration: InputDecoration(
                    hintText: "What's on your mind? Share a repair photo, video, or job request...",
                    hintStyle: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 14),
                    border: InputBorder.none,
                  ),
                ),

                // Live Preview of Selected Real Photo or Video
                if (_pickedMediaPath != null) ...[
                  const SizedBox(height: 10),
                  Stack(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(18),
                        child: _pickedIsVideo
                            ? AppVideoPlayer(
                                videoUrl: _pickedMediaPath!,
                                height: 220,
                                autoPlay: false,
                                looping: true,
                              )
                            : Image.file(
                                File(_pickedMediaPath!),
                                height: 220,
                                width: double.infinity,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => Container(
                                  height: 180,
                                  color: AppColors.inputBg(isDark),
                                  child: const Center(child: Icon(Icons.image_rounded, size: 48)),
                                ),
                              ),
                      ),
                      Positioned(
                        top: 8,
                        right: 8,
                        child: GestureDetector(
                          onTap: () => setState(() {
                            _pickedMediaPath = null;
                            _pickedFileName = null;
                            _pickedIsVideo = false;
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
                ],
              ],
            ),
          ),

          const SizedBox(height: 14),

          // 2. Add Real Photo or Video Media Picker
          Container(
            decoration: AppColors.clayCard(isDark: isDark, radius: 22),
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'ADD PHOTO OR VIDEO TO YOUR POST',
                  style: TextStyle(
                    color: AppColors.textSecondaryCol(isDark),
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _buildMediaTile(
                        icon: Icons.photo_library_rounded,
                        color: const Color(0xFF10B981),
                        label: 'Upload Photo',
                        isDark: isDark,
                        onTap: () => _pickImage(ImageSource.gallery),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _buildMediaTile(
                        icon: Icons.video_library_rounded,
                        color: const Color(0xFFEF4444),
                        label: 'Upload Video',
                        isDark: isDark,
                        onTap: () => _pickVideo(ImageSource.gallery),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _buildMediaTile(
                        icon: Icons.camera_alt_rounded,
                        color: AppColors.primaryAccent,
                        label: 'Take Photo',
                        isDark: isDark,
                        onTap: () => _pickImage(ImageSource.camera),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _buildMediaTile(
                        icon: Icons.videocam_rounded,
                        color: const Color(0xFFF59E0B),
                        label: 'Record Video',
                        isDark: isDark,
                        onTap: () => _pickVideo(ImageSource.camera),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 14),

          // 3. Service Quote Card (No Trade Category — Profession alone is used)
          Container(
            decoration: AppColors.clayCard(isDark: isDark, radius: 22),
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_settings.userRole.toLowerCase() == 'artisan') ...[
                  Text(
                    'ARTISAN STARTING RATE (${_settings.currentCountry.currencyCode})',
                    style: TextStyle(
                      color: AppColors.textSecondaryCol(isDark),
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: AppColors.inputBg(isDark),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.borderCol(isDark)),
                    ),
                    child: TextField(
                      controller: _priceCtrl,
                      keyboardType: TextInputType.number,
                      style: TextStyle(color: AppColors.textPrimaryCol(isDark), fontSize: 14),
                      decoration: const InputDecoration(border: InputBorder.none, hintText: '45'),
                    ),
                  ),
                ] else
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.fbBlue.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.business_center_rounded, color: AppColors.fbBlue, size: 17),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Posting as Client / Employer: Artisans near you can view your repair issue and offer quotes.',
                            style: TextStyle(color: AppColors.textPrimaryCol(isDark), fontSize: 11.5),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),

          const SizedBox(height: 14),

          // 4. Artisan-Only Direct Booking & Showcase Toggles
          if (_settings.userRole.toLowerCase() == 'artisan')
          Container(
            decoration: AppColors.clayCard(isDark: isDark, radius: 22),
            child: Material(
              type: MaterialType.transparency,
              child: Column(
                children: [
                  SwitchListTile(
                    activeColor: AppColors.primary,
                    value: _isDirectBookingEnabled,
                    onChanged: (v) => setState(() => _isDirectBookingEnabled = v),
                    title: Text(
                      'Enable Direct Booking',
                      style: TextStyle(
                        color: AppColors.textPrimaryCol(isDark),
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Divider(color: AppColors.dividerCol(isDark), height: 1),
                  SwitchListTile(
                    activeColor: AppColors.primary,
                    value: _isEscrowProtected,
                    onChanged: (v) => setState(() => _isEscrowProtected = v),
                    title: Text(
                      'Escrow Verified Badge',
                      style: TextStyle(
                        color: AppColors.textPrimaryCol(isDark),
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Divider(color: AppColors.dividerCol(isDark), height: 1),
                  SwitchListTile(
                    activeColor: AppColors.primary,
                    value: _isCommentsEnabled,
                    onChanged: (v) => setState(() => _isCommentsEnabled = v),
                    title: Text(
                      'Allow Comments',
                      style: TextStyle(
                        color: AppColors.textPrimaryCol(isDark),
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
        decoration: BoxDecoration(
          color: AppColors.cardBg(isDark),
          border: Border(top: BorderSide(color: AppColors.dividerCol(isDark))),
        ),
        child: SafeArea(
          top: false,
          child: GestureDetector(
            onTap: _isPublishing ? null : _handlePublish,
            child: Container(
              height: 50,
              decoration: AppColors.clayButton(radius: 26),
              alignment: Alignment.center,
              child: _isPublishing
                  ? const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.2),
                        ),
                        SizedBox(width: 10),
                        Text(
                          'Uploading & Publishing...',
                          style: TextStyle(color: Colors.white, fontSize: 14.5, fontWeight: FontWeight.w800),
                        ),
                      ],
                    )
                  : const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.rocket_launch_rounded, color: Colors.white, size: 18),
                        SizedBox(width: 8),
                        Text(
                          'Publish Post Now',
                          style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w800),
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMediaTile({
    required IconData icon,
    required Color color,
    required String label,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.inputBg(isDark),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.borderCol(isDark)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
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
      ),
    );
  }
}
