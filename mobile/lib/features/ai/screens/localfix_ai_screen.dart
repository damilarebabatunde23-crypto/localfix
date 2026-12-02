import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/localization/app_settings.dart';
import '../../../core/services/api_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/localfix_logo.dart';

class _AiMessage {
  final String text;
  final bool isUser;
  final String time;
  final String? localImagePath;

  const _AiMessage({
    required this.text,
    required this.isUser,
    required this.time,
    this.localImagePath,
  });
}

/// Real LocalFix AI Assistant answering ALL Client & Artisan questions AND
/// analyzing uploaded fix photos (Camera or Gallery) via Gemini Vision + LocalFix backend.
class LocalFixAiScreen extends StatefulWidget {
  final VoidCallback onBack;

  const LocalFixAiScreen({super.key, required this.onBack});

  @override
  State<LocalFixAiScreen> createState() => _LocalFixAiScreenState();
}

class _LocalFixAiScreenState extends State<LocalFixAiScreen> {
  final AppSettings _settings = AppSettings();
  final TextEditingController _ctrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();
  final ImagePicker _picker = ImagePicker();

  final List<_AiMessage> _messages = [];
  bool _isThinking = false;
  XFile? _attachedImage;

  late final List<String> _quickPrompts;

  @override
  void initState() {
    super.initState();
    final isArtisan = _settings.userRole.toLowerCase() == 'artisan';
    _quickPrompts = isArtisan
        ? const [
            'How do I get the Verified Badge?',
            'How does Escrow protect my pay?',
            'Help me price an AC or electrical fix',
            'How do I attract more clients?',
          ]
        : const [
            'My pipe is leaking — how do I fix it?',
            'Estimate cost to fix AC or Solar',
            'How does Escrow (1% fee / 0% cancel) work?',
            'Show me available artisans right now',
          ];

    _messages.add(
      _AiMessage(
        text: isArtisan
            ? 'Hi ${_settings.userName}! I am LocalFix AI. Ask me ANY question or tap the camera icon to send a photo of any repair job — I will diagnose the fault, list materials, and help you price or fix it.'
            : 'Hi ${_settings.userName}! I am LocalFix AI. Ask me ANY question or tap the camera icon to send a photo of anything broken (pipe, AC, inverter, car, wall, appliance) and I will tell you what is wrong and how to fix it!',
        isUser: false,
        time: 'Now',
      ),
    );
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent + 180,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final picked = await _picker.pickImage(
        source: source,
        imageQuality: 78,
        maxWidth: 1280,
      );
      if (picked != null && mounted) {
        setState(() => _attachedImage = picked);
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open camera/gallery. Please allow photo permission.')),
      );
    }
  }

  void _showPhotoSourceSheet() {
    final isDark = _settings.isDarkMode;
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.cardBg(isDark),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Send a Fix Photo to LocalFix AI',
                style: TextStyle(
                  color: AppColors.textPrimaryCol(isDark),
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Take or pick a photo of the broken part, leak, wire, or appliance and ask anything about it.',
                style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 12),
              ),
              const SizedBox(height: 14),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: AppColors.primary,
                  child: Icon(Icons.camera_alt_rounded, color: Colors.white, size: 20),
                ),
                title: Text('Take Photo with Camera', style: TextStyle(color: AppColors.textPrimaryCol(isDark), fontWeight: FontWeight.w700)),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickImage(ImageSource.camera);
                },
              ),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Color(0xFF7C3AED),
                  child: Icon(Icons.photo_library_rounded, color: Colors.white, size: 20),
                ),
                title: Text('Choose from Gallery', style: TextStyle(color: AppColors.textPrimaryCol(isDark), fontWeight: FontWeight.w700)),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickImage(ImageSource.gallery);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  String? _tryLocalDateOnly(String q, bool hasPhoto) {
    if (hasPhoto) return null;
    final lower = q.toLowerCase().trim();
    if (lower == "today's date" ||
        lower == 'todays date' ||
        lower == 'what is the date' ||
        lower == "what's the date" ||
        lower == 'what day is it' ||
        lower == 'what time is it' ||
        lower == 'current time' ||
        lower == 'current date') {
      final now = DateTime.now();
      const weekdays = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
      const months = [
        'January', 'February', 'March', 'April', 'May', 'June',
        'July', 'August', 'September', 'October', 'November', 'December',
      ];
      final dateStr = '${weekdays[now.weekday - 1]}, ${months[now.month - 1]} ${now.day}, ${now.year}';
      final hour12 = now.hour % 12 == 0 ? 12 : now.hour % 12;
      final amPm = now.hour >= 12 ? 'PM' : 'AM';
      final timeStr = '$hour12:${now.minute.toString().padLeft(2, '0')} $amPm';
      return '📅 Current Date & Time\n\n• Today\'s Date: $dateStr\n• Local Time: $timeStr';
    }
    return null;
  }

  Future<void> _sendQuestion([String? preset]) async {
    final rawText = (preset ?? _ctrl.text).trim();
    final imageToSend = _attachedImage;
    if (rawText.isEmpty && imageToSend == null) return;
    if (_isThinking) return;

    final q = rawText.isNotEmpty
        ? rawText
        : 'Please inspect this photo and tell me what is wrong, how to fix it, and what materials I need.';

    if (preset == null) _ctrl.clear();

    final now = DateTime.now();
    final timeStr = '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

    setState(() {
      _messages.add(_AiMessage(
        text: q,
        isUser: true,
        time: timeStr,
        localImagePath: imageToSend?.path,
      ));
      _attachedImage = null;
      _isThinking = true;
    });
    _scrollToBottom();

    // Only shortcut exact standalone date/time queries when no photo is attached
    final localDateAnswer = _tryLocalDateOnly(q, imageToSend != null);
    if (localDateAnswer != null) {
      if (!mounted) return;
      setState(() {
        _messages.add(_AiMessage(text: localDateAnswer, isUser: false, time: timeStr));
        _isThinking = false;
      });
      _scrollToBottom();
      return;
    }

    String? imageBase64;
    String? imageMime;
    if (imageToSend != null) {
      try {
        final bytes = await File(imageToSend.path).readAsBytes();
        imageBase64 = base64Encode(bytes);
        final lowerPath = imageToSend.path.toLowerCase();
        imageMime = lowerPath.endsWith('.png')
            ? 'image/png'
            : lowerPath.endsWith('.webp')
                ? 'image/webp'
                : 'image/jpeg';
      } catch (_) {}
    }

    final res = await MobileApiService().askLocalFixAi(
      question: q,
      role: _settings.userRole,
      city: _settings.userCity,
      currency: _settings.currentCountry.currencyCode,
      userName: _settings.userName,
      imageBase64: imageBase64,
      imageMimeType: imageMime,
    );

    if (!mounted) return;
    final reply = (res['success'] == true && (res['answer'] ?? '').toString().trim().isNotEmpty)
        ? res['answer'].toString().trim()
        : 'I could not reach the LocalFix AI server right now. Please check your internet connection and tap send again!';

    setState(() {
      _messages.add(_AiMessage(text: reply, isUser: false, time: timeStr));
      _isThinking = false;
    });
    _scrollToBottom();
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
          icon: Icon(Icons.arrow_back_ios_new_rounded, color: AppColors.iconCol(isDark), size: 20),
          onPressed: widget.onBack,
        ),
        title: Row(
          children: [
            const LocalFixLogo(size: 36, showWordmark: false),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'LocalFix AI Assistant',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: AppColors.textPrimaryCol(isDark),
                      fontSize: 15.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    'Ask anything or send a fix photo',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: AppColors.fbGreen, fontSize: 11, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton.icon(
            onPressed: widget.onBack,
            icon: const Icon(Icons.close_rounded, color: AppColors.fbLoveRed, size: 18),
            label: const Text('Close', style: TextStyle(color: AppColors.fbLoveRed, fontWeight: FontWeight.w700, fontSize: 12)),
          ),
        ],
      ),
      body: Column(
        children: [
          // Quick Starter Question Chips
          Container(
            color: AppColors.cardBg(isDark),
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: _quickPrompts.map((prompt) {
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ActionChip(
                      backgroundColor: AppColors.primary.withValues(alpha: isDark ? 0.22 : 0.10),
                      side: BorderSide(color: AppColors.primaryAccent.withValues(alpha: 0.35)),
                      label: Text(
                        prompt,
                        style: const TextStyle(
                          color: AppColors.primaryAccent,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      onPressed: () => _sendQuestion(prompt),
                    ),
                  );
                }).toList(),
              ),
            ),
          ),

          // Chat Messages
          Expanded(
            child: ListView.builder(
              controller: _scrollCtrl,
              padding: const EdgeInsets.all(14),
              itemCount: _messages.length + (_isThinking ? 1 : 0),
              itemBuilder: (_, idx) {
                if (idx == _messages.length) {
                  return Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: AppColors.cardBg(isDark),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: AppColors.borderCol(isDark)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(color: AppColors.primary, strokeWidth: 2),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            'LocalFix AI is inspecting & thinking...',
                            style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 12.5),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                final msg = _messages[idx];
                return Align(
                  alignment: msg.isUser ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                    constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.84),
                    decoration: BoxDecoration(
                      color: msg.isUser ? AppColors.primary : AppColors.cardBg(isDark),
                      borderRadius: BorderRadius.only(
                        topLeft: const Radius.circular(18),
                        topRight: const Radius.circular(18),
                        bottomLeft: Radius.circular(msg.isUser ? 18 : 4),
                        bottomRight: Radius.circular(msg.isUser ? 4 : 18),
                      ),
                      border: msg.isUser ? null : Border.all(color: AppColors.borderCol(isDark)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (msg.localImagePath != null && msg.localImagePath!.isNotEmpty) ...[
                          ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Image.file(
                              File(msg.localImagePath!),
                              width: double.infinity,
                              height: 180,
                              fit: BoxFit.cover,
                            ),
                          ),
                          const SizedBox(height: 8),
                        ],
                        Text(
                          msg.text.replaceAll('**', ''),
                          style: TextStyle(
                            color: msg.isUser ? Colors.white : AppColors.textPrimaryCol(isDark),
                            fontSize: 13.5,
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          msg.time,
                          style: TextStyle(
                            color: msg.isUser ? Colors.white70 : AppColors.textSecondaryCol(isDark),
                            fontSize: 10,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),

          // Attached Photo Preview Bar
          if (_attachedImage != null)
            Container(
              color: AppColors.cardBg(isDark),
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              child: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.primary.withValues(alpha: 0.45)),
                ),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Image.file(
                        File(_attachedImage!.path),
                        width: 48,
                        height: 48,
                        fit: BoxFit.cover,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Fix Photo Attached',
                            style: TextStyle(
                              color: AppColors.textPrimaryCol(isDark),
                              fontWeight: FontWeight.w800,
                              fontSize: 12.5,
                            ),
                          ),
                          Text(
                            'Ask your question or tap Send to diagnose',
                            style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded, color: Colors.redAccent, size: 20),
                      onPressed: () => setState(() => _attachedImage = null),
                    ),
                  ],
                ),
              ),
            ),

          // Input Bar with Photo Picker + Text Field + Send Button
          Container(
            padding: const EdgeInsets.fromLTRB(10, 8, 12, 12),
            decoration: BoxDecoration(
              color: AppColors.cardBg(isDark),
              border: Border(top: BorderSide(color: AppColors.dividerCol(isDark), width: 0.7)),
            ),
            child: SafeArea(
              top: false,
              child: Row(
                children: [
                  GestureDetector(
                    onTap: _showPhotoSourceSheet,
                    child: Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: isDark ? 0.24 : 0.12),
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.primary.withValues(alpha: 0.45)),
                      ),
                      child: const Icon(Icons.camera_alt_rounded, color: AppColors.primaryAccent, size: 20),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(
                        color: AppColors.inputBg(isDark),
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: TextField(
                        controller: _ctrl,
                        style: TextStyle(color: AppColors.textPrimaryCol(isDark), fontSize: 14),
                        decoration: InputDecoration(
                          hintText: _attachedImage != null
                              ? 'Ask anything about this photo...'
                              : 'Ask AI anything or attach a fix photo...',
                          hintStyle: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 13),
                          border: InputBorder.none,
                        ),
                        onSubmitted: (_) => _sendQuestion(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: () => _sendQuestion(),
                    child: Container(
                      width: 42,
                      height: 42,
                      decoration: const BoxDecoration(gradient: AppColors.primaryGradient, shape: BoxShape.circle),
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
}
