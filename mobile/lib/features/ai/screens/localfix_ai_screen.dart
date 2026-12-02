import 'package:flutter/material.dart';
import '../../../core/localization/app_settings.dart';
import '../../../core/services/api_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/localfix_logo.dart';

class _AiMessage {
  final String text;
  final bool isUser;
  final String time;

  const _AiMessage({required this.text, required this.isUser, required this.time});
}

/// Real LocalFix AI Assistant answering all Client & Artisan questions about
/// repairs, cost estimates, Escrow, Worldwide GPS / My Team, Verification, Calls, and Fixes-Only Policy.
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

  final List<_AiMessage> _messages = [];
  bool _isThinking = false;

  late final List<String> _quickPrompts;

  @override
  void initState() {
    super.initState();
    final isArtisan = _settings.userRole.toLowerCase() == 'artisan';
    _quickPrompts = isArtisan
        ? const [
            'How do I get the Verified Badge?',
            'How does Escrow protect my pay?',
            'Why are non-fix posts locked?',
            'How do I attract more clients?',
          ]
        : const [
            'How does Escrow protect my money?',
            'How do I track my team GPS?',
            'Estimate cost to fix AC or Solar',
            'How do 24h Stories & Calls work?',
          ];

    _messages.add(
      _AiMessage(
        text: isArtisan
            ? 'Hi ${_settings.userName}! I am **LocalFix AI**. Ask me anything about winning jobs, Escrow payments, pricing repairs, Verification Badges, or fixing electrical/plumbing/HVAC/auto issues.'
            : 'Hi ${_settings.userName}! I am **LocalFix AI**. Ask me anything about hiring verified artisans, repair cost estimates, Escrow protection, tracking your Team GPS worldwide, or troubleshooting any home/auto fix.',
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
          _scrollCtrl.position.maxScrollExtent + 140,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  String? _tryLocalSmartAnswer(String q) {
    final lower = q.toLowerCase().trim();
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

    if (lower.contains("today's date") ||
        lower.contains('todays date') ||
        lower.contains('date today') ||
        lower.contains('what is the date') ||
        lower.contains("what's the date") ||
        lower.contains('current date') ||
        lower.contains('what day is it') ||
        lower.contains('what time is it') ||
        lower.contains('current time')) {
      return '📅 Current Date & Time\n\n• Today\'s Date: $dateStr\n• Local Time: $timeStr\n\nNeed to book an artisan or negotiate a fix in ${_settings.userCity} today?';
    }

    if (lower.contains('cancel') || lower.contains('fee') || lower.contains('1%') || lower.contains('escrow')) {
      return '🔒 LocalFix Escrow & Fee Policy\n\n• Every payment goes securely through LocalFix.\n• Only the agreed Callout Amount (+ Materials if needed) is charged.\n• LocalFix deducts 1% only when the job completes (99% to artisan).\n• If a job is cancelled, LocalFix takes 0% and refunds 100% back to the client.';
    }

    if (lower.contains('verify') || lower.contains('verification') || lower.contains('country id')) {
      return '🛡️ Identity Verification (7-Day AI Review)\n\n1. Open your Profile → Tap "Verify Account (Submit Country ID)".\n2. Enter your Country, ID Type, and ID Number.\n3. Upload a clear photo of your ID card and a Selfie.\n4. Our backend AI checks your details and verifies your account within 7 days.';
    }
    return null;
  }

  Future<void> _sendQuestion([String? preset]) async {
    final q = (preset ?? _ctrl.text).trim();
    if (q.isEmpty || _isThinking) return;
    if (preset == null) _ctrl.clear();

    final now = DateTime.now();
    final timeStr = '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

    setState(() {
      _messages.add(_AiMessage(text: q, isUser: true, time: timeStr));
      _isThinking = true;
    });
    _scrollToBottom();

    // Instant accurate local handling for real-time date/time & core LocalFix policies
    final localAnswer = _tryLocalSmartAnswer(q);
    if (localAnswer != null) {
      if (!mounted) return;
      setState(() {
        _messages.add(_AiMessage(text: localAnswer, isUser: false, time: timeStr));
        _isThinking = false;
      });
      _scrollToBottom();
      return;
    }

    final res = await MobileApiService().askLocalFixAi(
      question: q,
      role: _settings.userRole,
      city: _settings.userCity,
      currency: _settings.currentCountry.currencyCode,
      userName: _settings.userName,
    );

    if (!mounted) return;
    final reply = (res['success'] == true && (res['answer'] ?? '').toString().isNotEmpty)
        ? res['answer'].toString()
        : 'I could not reach LocalFix AI right now. Please check your internet connection and ask again!';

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
                    'Instant help for Clients & Artisans',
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
            label: const Text('Cancel', style: TextStyle(color: AppColors.fbLoveRed, fontWeight: FontWeight.w700, fontSize: 12)),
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
                            'LocalFix AI is thinking...',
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
                    constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.82),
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

          // Input Bar
          Container(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
            decoration: BoxDecoration(
              color: AppColors.cardBg(isDark),
              border: Border(top: BorderSide(color: AppColors.dividerCol(isDark), width: 0.7)),
            ),
            child: SafeArea(
              top: false,
              child: Row(
                children: [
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
                          hintText: 'Ask LocalFix AI any repair or app question...',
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
