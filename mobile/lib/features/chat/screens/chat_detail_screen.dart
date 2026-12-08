import 'dart:async';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/localization/app_settings.dart';
import '../../../core/services/api_service.dart';
import '../../../core/widgets/app_image.dart';
import '../../../core/widgets/app_video_player.dart';
import '../../../core/widgets/user_profile_sheet.dart';
import '../models/chat_model.dart';

class ChatDetailScreen extends StatefulWidget {
  final ChatConversation conversation;
  final VoidCallback onBack;
  final VoidCallback onStartVoiceCall;
  final VoidCallback onStartVideoCall;

  const ChatDetailScreen({
    super.key,
    required this.conversation,
    required this.onBack,
    required this.onStartVoiceCall,
    required this.onStartVideoCall,
  });

  @override
  State<ChatDetailScreen> createState() => _ChatDetailScreenState();
}

class _ChatDetailScreenState extends State<ChatDetailScreen> {
  final ChatRepository _chatRepo = ChatRepository();
  final AppSettings _settings = AppSettings();
  final TextEditingController _textController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final ImagePicker _imagePicker = ImagePicker();
  final AudioRecorder _audioRecorder = AudioRecorder();
  final AudioPlayer _audioPlayer = AudioPlayer();

  bool _isLoading = true;
  bool _isSending = false;
  bool _isUploadingMedia = false;
  bool _isRecordingVoice = false;
  int _recordSeconds = 0;
  String? _playingMessageId;
  bool _isAudioPlaying = false;
  late ChatUser _peer;

  Timer? _pollTimer;
  Timer? _recordTimer;
  int _pollTick = 0;

  @override
  void initState() {
    super.initState();
    _peer = widget.conversation.counterpart;
    _fetchMessages(scroll: true);
    _pollTimer = Timer.periodic(const Duration(seconds: 4), (_) {
      _pollTick++;
      _fetchMessages(scroll: false);
      if (_pollTick % 3 == 0) _refreshPeerPresence();
    });
    _audioPlayer.onPlayerComplete.listen((_) {
      if (mounted) {
        setState(() {
          _isAudioPlaying = false;
          _playingMessageId = null;
        });
      }
    });
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _recordTimer?.cancel();
    _textController.dispose();
    _scrollController.dispose();
    _audioRecorder.dispose();
    _audioPlayer.dispose();
    super.dispose();
  }

  Future<void> _fetchMessages({bool scroll = false}) async {
    await _chatRepo.loadMessages(widget.conversation);
    if (!mounted) return;
    setState(() => _isLoading = false);
    if (scroll) _scrollToBottom();
  }

  Future<void> _refreshPeerPresence() async {
    final targetEmail = _peer.email.toLowerCase();
    if (targetEmail.isEmpty || targetEmail == _settings.userEmail.toLowerCase()) return;
    final users = await _chatRepo.refreshRealUsers();
    if (!mounted) return;
    final match = users.where((u) => u.email.toLowerCase() == targetEmail);
    if (match.isNotEmpty) {
      setState(() => _peer = match.first);
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent + 120,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _sendMessage() async {
    final text = _textController.text.trim();
    if (text.isEmpty || _isSending) return;

    _textController.clear();
    setState(() => _isSending = true);

    final ok = await _chatRepo.sendRealMessage(conv: widget.conversation, text: text);
    if (!mounted) return;
    setState(() => _isSending = false);
    _scrollToBottom();

    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Message could not sync. Check your internet connection.'),
          backgroundColor: AppColors.fbYellow,
        ),
      );
    }
  }

  Future<void> _pickAndSendImage(ImageSource source) async {
    try {
      final XFile? file = await _imagePicker.pickImage(
        source: source,
        imageQuality: 80,
        maxWidth: 1280,
      );
      if (file == null) return;
      setState(() => _isUploadingMedia = true);

      final uploadedUrl = await MobileApiService().uploadMediaFile(file.path);
      if (!mounted) return;
      if (uploadedUrl == null || uploadedUrl.isEmpty) {
        setState(() => _isUploadingMedia = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Image upload failed. Check your connection.'),
            backgroundColor: AppColors.fbLoveRed,
          ),
        );
        return;
      }

      await _chatRepo.sendRealMessage(
        conv: widget.conversation,
        text: '',
        type: ChatMessageType.image,
        mediaUrl: uploadedUrl,
      );
      if (!mounted) return;
      setState(() => _isUploadingMedia = false);
      _scrollToBottom();
    } catch (e) {
      if (!mounted) return;
      setState(() => _isUploadingMedia = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not pick image: $e'), backgroundColor: AppColors.fbLoveRed),
      );
    }
  }

  Future<void> _pickAndSendVideo(ImageSource source) async {
    try {
      final XFile? file = await _imagePicker.pickVideo(
        source: source,
        maxDuration: const Duration(minutes: 2),
      );
      if (file == null) return;
      setState(() => _isUploadingMedia = true);

      final uploadedUrl = await MobileApiService().uploadMediaFile(file.path);
      if (!mounted) return;
      if (uploadedUrl == null || uploadedUrl.isEmpty) {
        setState(() => _isUploadingMedia = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Video upload failed. Check your connection.'),
            backgroundColor: AppColors.fbLoveRed,
          ),
        );
        return;
      }

      await _chatRepo.sendRealMessage(
        conv: widget.conversation,
        text: 'Video',
        type: ChatMessageType.video,
        mediaUrl: uploadedUrl,
      );
      if (!mounted) return;
      setState(() => _isUploadingMedia = false);
      _scrollToBottom();
    } catch (e) {
      if (!mounted) return;
      setState(() => _isUploadingMedia = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not pick video: $e'), backgroundColor: AppColors.fbLoveRed),
      );
    }
  }

  void _showVideoSourceSheet() {
    final isDark = _settings.isDarkMode;
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.cardBg(isDark),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: AppColors.primary,
                  child: Icon(Icons.video_library_rounded, color: Colors.white, size: 20),
                ),
                title: Text('Choose Video from Gallery', style: TextStyle(color: AppColors.textPrimaryCol(isDark), fontWeight: FontWeight.w700)),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickAndSendVideo(ImageSource.gallery);
                },
              ),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: AppColors.primaryAccent,
                  child: Icon(Icons.videocam_rounded, color: Colors.white, size: 20),
                ),
                title: Text('Record Video with Camera', style: TextStyle(color: AppColors.textPrimaryCol(isDark), fontWeight: FontWeight.w700)),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickAndSendVideo(ImageSource.camera);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showImageSourceSheet() {
    final isDark = _settings.isDarkMode;
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.cardBg(isDark),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: AppColors.primary,
                  child: Icon(Icons.photo_library_rounded, color: Colors.white),
                ),
                title: Text('Send Photo from Gallery', style: TextStyle(color: AppColors.textPrimaryCol(isDark), fontWeight: FontWeight.w700)),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickAndSendImage(ImageSource.gallery);
                },
              ),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: AppColors.primaryAccent,
                  child: Icon(Icons.camera_alt_rounded, color: Colors.white),
                ),
                title: Text('Take Photo with Camera', style: TextStyle(color: AppColors.textPrimaryCol(isDark), fontWeight: FontWeight.w700)),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickAndSendImage(ImageSource.camera);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _startVoiceRecording() async {
    try {
      final status = await Permission.microphone.request();
      if (!status.isGranted) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Microphone permission is required for voice notes.'),
            backgroundColor: AppColors.fbLoveRed,
          ),
        );
        return;
      }

      final dir = await getTemporaryDirectory();
      final path = '${dir.path}/lf_voice_${DateTime.now().millisecondsSinceEpoch}.m4a';
      await _audioRecorder.start(
        const RecordConfig(encoder: AudioEncoder.aacLc, bitRate: 64000, sampleRate: 32000),
        path: path,
      );

      setState(() {
        _isRecordingVoice = true;
        _recordSeconds = 0;
      });
      _recordTimer?.cancel();
      _recordTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() => _recordSeconds++);
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Voice recorder unavailable: $e'), backgroundColor: AppColors.fbLoveRed),
      );
    }
  }

  Future<void> _cancelVoiceRecording() async {
    _recordTimer?.cancel();
    try {
      await _audioRecorder.stop();
    } catch (_) {}
    if (mounted) {
      setState(() {
        _isRecordingVoice = false;
        _recordSeconds = 0;
      });
    }
  }

  Future<void> _stopAndSendVoiceNote() async {
    _recordTimer?.cancel();
    final duration = _recordSeconds < 1 ? 1 : _recordSeconds;
    setState(() {
      _isRecordingVoice = false;
      _isUploadingMedia = true;
    });

    try {
      final path = await _audioRecorder.stop();
      if (path == null || path.isEmpty) {
        if (mounted) setState(() => _isUploadingMedia = false);
        return;
      }
      final uploadedUrl = await MobileApiService().uploadMediaFile(path);
      if (!mounted) return;
      if (uploadedUrl == null || uploadedUrl.isEmpty) {
        setState(() => _isUploadingMedia = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Voice note upload failed. Check internet connection.'),
            backgroundColor: AppColors.fbLoveRed,
          ),
        );
        return;
      }

      await _chatRepo.sendRealMessage(
        conv: widget.conversation,
        text: '',
        type: ChatMessageType.voice,
        mediaUrl: uploadedUrl,
        audioDurationSec: duration,
      );
      if (!mounted) return;
      setState(() => _isUploadingMedia = false);
      _scrollToBottom();
    } catch (e) {
      if (!mounted) return;
      setState(() => _isUploadingMedia = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not send voice note: $e'), backgroundColor: AppColors.fbLoveRed),
      );
    }
  }

  Future<void> _togglePlayVoiceNote(ChatMessage msg) async {
    final url = msg.mediaUrl ?? '';
    if (url.isEmpty) return;

    try {
      if (_playingMessageId == msg.id && _isAudioPlaying) {
        await _audioPlayer.pause();
        setState(() => _isAudioPlaying = false);
      } else {
        await _audioPlayer.stop();
        await _audioPlayer.play(UrlSource(url));
        setState(() {
          _playingMessageId = msg.id;
          _isAudioPlaying = true;
        });
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not play voice note: $e'), backgroundColor: AppColors.fbLoveRed),
      );
    }
  }

  String _fmtSec(int sec) {
    final m = (sec ~/ 60).toString();
    final s = (sec % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  void _openFullImageViewer(String url) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.black,
        insetPadding: const EdgeInsets.all(12),
        child: Stack(
          children: [
            InteractiveViewer(child: Center(child: appImage(url, fit: BoxFit.contain))),
            Positioned(
              top: 8,
              right: 8,
              child: IconButton(
                icon: const Icon(Icons.close_rounded, color: Colors.white, size: 28),
                onPressed: () => Navigator.pop(ctx),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = _settings.isDarkMode;
    final peer = _peer;
    final isSelfChat = peer.email.toLowerCase() == _settings.userEmail.toLowerCase() && _settings.userEmail.isNotEmpty;
    final messages = widget.conversation.messages;

    return Scaffold(
      backgroundColor: AppColors.scaffoldBg(isDark),
      appBar: AppBar(
        backgroundColor: AppColors.cardBg(isDark),
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new_rounded, color: AppColors.iconCol(isDark), size: 20),
          onPressed: widget.onBack,
        ),
        title: GestureDetector(
          onTap: isSelfChat
              ? null
              : () => UserProfileSheet.show(
                    context,
                    name: peer.name,
                    email: peer.email,
                    avatar: peer.avatar ?? '',
                    role: peer.accountRole,
                    trade: peer.role,
                    city: peer.city,
                    isVerified: peer.isVerified,
                    isCompanyVerified: peer.isCompanyVerified,
                    followersCount: peer.followersCount,
                    isFollowing: peer.isFollowing,
                  ),
          child: Row(
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: AppColors.primary,
                  backgroundImage: (peer.avatar != null && peer.avatar!.startsWith('http'))
                      ? appImageProvider(peer.avatar!)
                      : null,
                  onBackgroundImageError: (peer.avatar != null && peer.avatar!.startsWith('http')) ? (_, __) {} : null,
                  child: (peer.avatar == null || !peer.avatar!.startsWith('http'))
                      ? Text(
                          peer.name.isNotEmpty ? peer.name[0].toUpperCase() : 'U',
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                        )
                      : null,
                ),
                if (!isSelfChat)
                  Positioned(
                    right: -1,
                    bottom: -1,
                    child: Container(
                      width: 11,
                      height: 11,
                      decoration: BoxDecoration(
                        color: peer.isTrulyOnline ? AppColors.fbGreen : const Color(0xFF9CA3AF),
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.cardBg(isDark), width: 1.8),
                      ),
                    ),
                  ),
              ],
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
                          peer.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: AppColors.textPrimaryCol(isDark),
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      if (peer.isVerified) ...[
                        const SizedBox(width: 4),
                        Icon(
                          Icons.verified_rounded,
                          color: peer.isCompanyVerified ? const Color(0xFFF59E0B) : AppColors.primaryAccent,
                          size: 15,
                        ),
                      ],
                    ],
                  ),
                  Text(
                    isSelfChat ? 'Saved notes, images & voice notes' : peer.presenceLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: isSelfChat
                          ? AppColors.textSecondaryCol(isDark)
                          : (peer.isTrulyOnline ? AppColors.fbGreen : AppColors.textSecondaryCol(isDark)),
                      fontSize: 11.5,
                      fontWeight: peer.isTrulyOnline ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        ),
        actions: [
          if (!isSelfChat) ...[
            IconButton(
              tooltip: 'Book Artisan',
              icon: const Icon(Icons.calendar_month_rounded, color: AppColors.brandOrange, size: 21),
              onPressed: () => UserProfileSheet.showBookArtisanDialog(
                context,
                artisanName: peer.name,
                artisanEmail: peer.email,
                artisanTrade: peer.role,
                artisanCity: peer.city,
              ),
            ),
            IconButton(
              icon: const Icon(Icons.call_rounded, color: AppColors.primaryAccent, size: 21),
              onPressed: widget.onStartVoiceCall,
            ),
            IconButton(
              icon: const Icon(Icons.videocam_rounded, color: AppColors.primaryAccent, size: 23),
              onPressed: widget.onStartVideoCall,
            ),
          ],
        ],
      ),
      body: Column(
        children: [
          if (_isUploadingMedia)
            const LinearProgressIndicator(color: AppColors.primary, minHeight: 3),

          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
                : messages.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            isSelfChat
                                ? 'Send images, voice notes, or reminders to yourself here!'
                                : 'Say hello to ${peer.name}! Send text, photos, or voice notes.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 13.5),
                          ),
                        ),
                      )
                    : ListView.builder(
                        controller: _scrollController,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                        itemCount: messages.length,
                        itemBuilder: (_, idx) => _buildMessageBubble(messages[idx], isDark),
                      ),
          ),

          // Bottom Input Bar: Photo, Text, Voice Note Recording, Send
          Container(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 12),
            decoration: BoxDecoration(
              color: AppColors.cardBg(isDark),
              border: Border(top: BorderSide(color: AppColors.dividerCol(isDark), width: 0.7)),
            ),
            child: SafeArea(
              top: false,
              child: _isRecordingVoice
                  ? _buildRecordingBar(isDark)
                  : Row(
                      children: [
                        IconButton(
                          tooltip: 'Send Picture',
                          icon: const Icon(Icons.photo_camera_rounded, color: AppColors.fbGreen, size: 22),
                          onPressed: _isUploadingMedia ? null : _showImageSourceSheet,
                        ),
                        IconButton(
                          tooltip: 'Send Video',
                          icon: const Icon(Icons.videocam_rounded, color: AppColors.primaryAccent, size: 23),
                          onPressed: _isUploadingMedia ? null : _showVideoSourceSheet,
                        ),
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            decoration: BoxDecoration(
                              color: AppColors.inputBg(isDark),
                              borderRadius: BorderRadius.circular(24),
                            ),
                            child: TextField(
                              controller: _textController,
                              onChanged: (_) => setState(() {}),
                              style: TextStyle(color: AppColors.textPrimaryCol(isDark), fontSize: 14),
                              decoration: InputDecoration(
                                hintText: 'Message, photo, or voice note...',
                                hintStyle: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 13),
                                border: InputBorder.none,
                              ),
                              onSubmitted: (_) => _sendMessage(),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        if (_textController.text.trim().isEmpty)
                          GestureDetector(
                            onTap: _isUploadingMedia ? null : _startVoiceRecording,
                            child: Container(
                              width: 42,
                              height: 42,
                              decoration: const BoxDecoration(
                                gradient: AppColors.primaryGradient,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.mic_rounded, color: Colors.white, size: 21),
                            ),
                          )
                        else
                          GestureDetector(
                            onTap: _sendMessage,
                            child: Container(
                              width: 42,
                              height: 42,
                              decoration: const BoxDecoration(
                                gradient: AppColors.primaryGradient,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.send_rounded, color: Colors.white, size: 20),
                            ),
                          ),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRecordingBar(bool isDark) {
    return Row(
      children: [
        IconButton(
          icon: const Icon(Icons.delete_outline_rounded, color: AppColors.fbLoveRed, size: 24),
          onPressed: _cancelVoiceRecording,
        ),
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.fbLoveRed.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: AppColors.fbLoveRed.withValues(alpha: 0.4)),
            ),
            child: Row(
              children: [
                const Icon(Icons.fiber_manual_record_rounded, color: AppColors.fbLoveRed, size: 16),
                const SizedBox(width: 8),
                Text(
                  'Recording Voice Note · ${_fmtSec(_recordSeconds)}',
                  style: const TextStyle(color: AppColors.fbLoveRed, fontWeight: FontWeight.w800, fontSize: 13),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 8),
        GestureDetector(
          onTap: _stopAndSendVoiceNote,
          child: Container(
            width: 44,
            height: 44,
            decoration: const BoxDecoration(color: AppColors.fbGreen, shape: BoxShape.circle),
            child: const Icon(Icons.send_rounded, color: Colors.white, size: 20),
          ),
        ),
      ],
    );
  }

  Future<void> _confirmDeleteMessage(ChatMessage msg) async {
    if (!msg.isMe) return;
    final isDark = _settings.isDarkMode;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.cardBg(isDark),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Delete Message?',
          style: TextStyle(color: AppColors.textPrimaryCol(isDark), fontWeight: FontWeight.w800),
        ),
        content: Text(
          'This will permanently delete this message for everyone in the chat.',
          style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 13.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Cancel', style: TextStyle(color: AppColors.textSecondaryCol(isDark))),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.fbLoveRed, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete', style: TextStyle(fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      await _chatRepo.deleteMessage(conv: widget.conversation, message: msg);
      if (mounted) {
        setState(() {});
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Message deleted.'), backgroundColor: AppColors.primary),
        );
      }
    }
  }

  Widget _buildMessageBubble(ChatMessage msg, bool isDark) {
    final isMe = msg.isMe;
    final playingThis = _playingMessageId == msg.id && _isAudioPlaying;

    // WhatsApp-style Missed / Received Call Event Card inside Chat
    if (msg.type == ChatMessageType.call || msg.text.startsWith('[CALL:')) {
      final raw = msg.text;
      final isMissed = raw.contains('[CALL:MISSED') ||
          raw.toLowerCase().contains('missed') ||
          raw.toLowerCase().contains('declined');
      final isVideoCall = raw.contains(':video]') || raw.toLowerCase().contains('video');
      final label = raw.replaceFirst(RegExp(r'^\[CALL:[^\]]+\]\s*'), '').trim();
      final displayText = label.isNotEmpty ? label : (isMissed ? 'Missed Call' : 'Received Call');

      return Align(
        alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.80),
          decoration: BoxDecoration(
            color: isMissed
                ? AppColors.fbLoveRed.withValues(alpha: isDark ? 0.18 : 0.10)
                : AppColors.fbGreen.withValues(alpha: isDark ? 0.18 : 0.10),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: isMissed
                  ? AppColors.fbLoveRed.withValues(alpha: 0.45)
                  : AppColors.fbGreen.withValues(alpha: 0.45),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: isMissed ? AppColors.fbLoveRed : AppColors.fbGreen,
                child: Icon(
                  isVideoCall ? Icons.videocam_rounded : (isMissed ? Icons.phone_missed_rounded : Icons.call_received_rounded),
                  color: Colors.white,
                  size: 18,
                ),
              ),
              const SizedBox(width: 10),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      displayText,
                      style: TextStyle(
                        color: AppColors.textPrimaryCol(isDark),
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      '${isMe ? "Outgoing" : "Incoming"} · ${msg.timestamp}',
                      style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 10.5),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              TextButton(
                onPressed: isVideoCall ? widget.onStartVideoCall : widget.onStartVoiceCall,
                style: TextButton.styleFrom(
                  backgroundColor: AppColors.primary.withValues(alpha: 0.15),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  minimumSize: Size.zero,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: const Text(
                  'Call Back',
                  style: TextStyle(color: AppColors.primaryAccent, fontSize: 11, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: GestureDetector(
        onLongPress: isMe ? () => _confirmDeleteMessage(msg) : null,
        child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: (msg.type == ChatMessageType.image || msg.type == ChatMessageType.video)
            ? const EdgeInsets.all(6)
            : const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
        decoration: BoxDecoration(
          color: isMe ? AppColors.primary : AppColors.cardBg(isDark),
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(18),
            topRight: const Radius.circular(18),
            bottomLeft: Radius.circular(isMe ? 18 : 4),
            bottomRight: Radius.circular(isMe ? 4 : 18),
          ),
          border: isMe ? null : Border.all(color: AppColors.borderCol(isDark)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (msg.type == ChatMessageType.video && msg.mediaUrl != null)
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: SizedBox(
                  height: 210,
                  width: 240,
                  child: AppVideoPlayer(
                    videoUrl: msg.mediaUrl!,
                    autoPlay: false,
                  ),
                ),
              )
            else if (msg.type == ChatMessageType.image && msg.mediaUrl != null)
              GestureDetector(
                onTap: () => _openFullImageViewer(msg.mediaUrl!),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: SizedBox(
                    height: 200,
                    width: 220,
                    child: appImage(msg.mediaUrl!, fit: BoxFit.cover),
                  ),
                ),
              )
            else if (msg.type == ChatMessageType.voice && msg.mediaUrl != null)
              GestureDetector(
                onTap: () => _togglePlayVoiceNote(msg),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: isMe ? Colors.white.withValues(alpha: 0.22) : AppColors.primary.withValues(alpha: 0.14),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        playingThis ? Icons.pause_rounded : Icons.play_arrow_rounded,
                        color: isMe ? Colors.white : AppColors.primaryAccent,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: List.generate(12, (i) {
                            final heights = [8.0, 14.0, 18.0, 11.0, 20.0, 13.0, 17.0, 9.0, 15.0, 19.0, 12.0, 10.0];
                            return Container(
                              width: 3,
                              height: heights[i],
                              margin: const EdgeInsets.only(right: 2.5),
                              decoration: BoxDecoration(
                                color: isMe ? Colors.white70 : AppColors.primaryAccent.withValues(alpha: 0.75),
                                borderRadius: BorderRadius.circular(2),
                              ),
                            );
                          }),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          playingThis ? 'Playing voice note...' : 'Voice note · ${_fmtSec(msg.audioDurationSec)}',
                          style: TextStyle(
                            color: isMe ? Colors.white : AppColors.textPrimaryCol(isDark),
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              )
            else
              Text(
                msg.text,
                style: TextStyle(
                  color: isMe ? Colors.white : AppColors.textPrimaryCol(isDark),
                  fontSize: 14,
                  height: 1.35,
                ),
              ),
            const SizedBox(height: 4),
            Padding(
              padding: msg.type == ChatMessageType.image ? const EdgeInsets.symmetric(horizontal: 6) : EdgeInsets.zero,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    msg.timestamp,
                    style: TextStyle(
                      color: isMe ? Colors.white70 : AppColors.textSecondaryCol(isDark),
                      fontSize: 10,
                    ),
                  ),
                  if (isMe) ...[
                    const SizedBox(width: 6),
                    GestureDetector(
                      onTap: () => _confirmDeleteMessage(msg),
                      child: const Icon(Icons.delete_outline_rounded, color: Colors.white60, size: 13),
                    ),
                  ],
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
