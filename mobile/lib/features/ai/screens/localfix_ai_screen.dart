import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/localization/app_settings.dart';
import '../../../core/services/api_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/localfix_logo.dart';
import '../../../core/widgets/user_profile_sheet.dart';

class _AiMessage {
  final String text;
  final bool isUser;
  final String time;
  final String? localImagePath;
  final List<Map<String, dynamic>> recommendedUsers;

  const _AiMessage({
    required this.text,
    required this.isUser,
    required this.time,
    this.localImagePath,
    this.recommendedUsers = const [],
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
            'Recommend a plumber or electrician near me',
            'My pipe is leaking — how do I fix it?',
            'How does 5% Escrow & Paystack PDF receipt work?',
            'Tell me everything about LocalFix App & Website',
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
                  backgroundColor: Color(0xFF2196F3),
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
    final serverAnswer = (res['success'] == true) ? (res['answer'] ?? '').toString().trim() : '';
    final rawRecs = (res['recommended_users'] is List)
        ? res['recommended_users'] as List
        : (res['recommended_workers'] is List ? res['recommended_workers'] as List : const []);
    final recs = rawRecs.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    final reply = serverAnswer.isNotEmpty
        ? serverAnswer
        : _answerFromBuiltInBrain(q, hasPhoto: imageToSend != null);

    setState(() {
      _messages.add(_AiMessage(
        text: reply,
        isUser: false,
        time: timeStr,
        recommendedUsers: recs,
      ));
      _isThinking = false;
    });
    _scrollToBottom();
  }

  /// Complete built-in LocalFix Expert Knowledge Base so LocalFix AI ALWAYS answers
  /// every question about the app, features, payments, bookings, live, map, and repairs
  /// even if the cloud server is waking up or offline.
  String _answerFromBuiltInBrain(String question, {bool hasPhoto = false}) {
    final q = question.toLowerCase();
    final country = _settings.currentCountry;
    final city = _settings.userCity;

    if (hasPhoto) {
      return '📸 Photo Received!\n\n'
          'To get the fastest diagnosis and local quote in $city (${country.currencyCode}):\n'
          '• Describe the symptom (e.g., leaking, sparking, not cooling, making noise).\n'
          '• Safety first: turn off power/water supply before touching damaged wiring or pipes.\n'
          '• Tap the **Nearby Map** tab or **Search (🔍)** to find a verified fixer near you and tap **Book** with Escrow Protection!';
    }
    if (q.contains('coin') || q.contains('buy coin') || q.contains('topup') || q.contains('top up') || q.contains('paystack') || q.contains('currency')) {
      return '🪙 **Buying LocalFix Coins & Multi-Currency Payments (${country.flag} ${country.currencyCode}):**\n'
          '• Open **Live** (via `+` → **Go Live / Live Hub**) and tap the **Coins / Wallet** pill or the **Buy Coins** button inside the Gift sheet.\n'
          '• Coin prices automatically match your current country currency (Nigeria ₦ NGN, UK £ GBP, Germany/EU € EUR, USA \$ USD, Ghana GH₵ GHS, Kenya KSh KES, South Africa R ZAR, etc.).\n'
          '• Tap the **${country.flag} ${country.currencyCode} ▾** country pill at the top of Buy Coins anytime to switch countries or tap **Auto GPS**.\n'
          '• Pay securely via Paystack checkout and tap **Verify Payment & Credit Coins** (or wait for automatic webhook credit).';
    }
    if (q.contains('withdraw') || q.contains('payout') || q.contains('pin') || q.contains('bank') || q.contains('wallet') || q.contains('earn') || q.contains('cash out')) {
      return '💸 **Live Wallet, Earnings & Bank Withdrawals:**\n'
          '• Every Fix Gift you receive on Live and every 4-player PK game win adds coins to your LocalFix Wallet (**100 coins = ${_settings.formatLocalAmount(1.0)}**).\n'
          '• Tap the **Coins / Wallet** pill in Live to open **Live Wallet & Payouts**.\n'
          '• Choose **Bank Transfer** (select your Paystack-verified bank & tap **Verify** to auto-fill your account name), **Mobile Money** (OPay/PalmPay/M-Pesa), or **PayPal**.\n'
          '• Enter your **4-Digit Withdrawal Security PIN** (created on your first payout) and withdraw (**min 500 coins = ${_settings.formatLocalAmount(5.0)}**).';
    }
    if (q.contains('book') || q.contains('hire') || q.contains('artisan') || q.contains('fixer') || q.contains('rate') || q.contains('review') || q.contains('star')) {
      return '📅 **How to Book an Artisan & Track Escrow Orders:**\n'
          '• Tap the orange **Book** button anywhere you see an artisan — on **Home posts**, **Watch videos**, **Search results**, **Nearby/Worldwide Map**, **Chat header**, or inside **their Profile**.\n'
          '• Enter what needs fixing, your address, preferred schedule, and budget — it creates a real tracked booking and sends a booking card in Messenger.\n'
          '• Open the **Alerts / Escrow Vault** tab to track status (`Requested → Accepted → Escrow Funded → Completed`), release funds safely, and leave a **5-Star Rating & Review**!';
    }
    if (q.contains('escrow') || q.contains('refund') || q.contains('dispute') || q.contains('safe') || q.contains('scam') || q.contains('fee') || q.contains('receipt') || q.contains('pdf')) {
      return '🔐 **LocalFix Escrow Protection, 5% Fee & Paystack PDF Receipts:**\n'
          '• **Step 1 (Negotiate Free):** Client & Artisan negotiate in Escrow Vault until both agree on the price. No PDF receipt is issued before payment.\n'
          '• **Step 2 (Pay & Fund Escrow via Paystack):** Client pays securely via Paystack in local currency — funds lock in Escrow custody and the **Paystack-Verified PDF Receipt** unlocks immediately.\n'
          '• **Step 3 (Release & Complete):** Only the Client can release funds when work is done — LocalFix retains **5% Escrow fee** and credits **95%** to the Artisan\'s Wallet!';
    }
    if (q.contains('live') || q.contains('stream') || q.contains('battle') || q.contains('voice') || q.contains('gift') || q.contains('4 player') || q.contains('cohost')) {
      return '🔴 **LocalFix LIVE, 4-Player Joint Video, Voice Rooms & Fix Gifts:**\n'
          '• Tap **`+`** in the top bar → **Go Live / Live Hub**.\n'
          '• Choose **Solo Live**, **Joint Video (up to 4 players + 4-way PK Battle)**, or **Voice Group Call** (audio stage where the host can invite, mute/unmute, or remove speakers).\n'
          '• Pick a **Fixer Group** (Electrical & Solar, Plumbing, Auto, Carpentry, AC, Building, Tech) and tap **Share** to invite online users.\n'
          '• Send **100% Fix-themed animated gifts** (Wrench, Hammer, Power Saw, Welding Torch, Solar Panel, Heavy Crane, Service Truck, Rescue Jet, etc.)!';
    }
    if (q.contains('map') || q.contains('nearby') || q.contains('worldwide') || q.contains('gps') || q.contains('location') || q.contains('car') || q.contains('bike') || q.contains('leg')) {
      return '📍 **Nearby & Worldwide Live GPS Map:**\n'
          '• Open the **Nearby** tab on the bottom bar.\n'
          '• Toggle between **📍 Nearby Map** (around your live GPS) and **🌍 Worldwide** (all LocalFix members globally), and switch ETA modes (**Car / Bike / Leg**).\n'
          '• Tap **⛶ Wide** on the map for an expanded full view, tap any user pin or pill to see their live online status & distance, view their full profile, or tap **Book**!';
    }
    if (q.contains('profile') || q.contains('grid') || q.contains('video') || q.contains('watch') || q.contains('delete') || q.contains('upload')) {
      return '👤 **Profiles, 4-Column Video Grid & Watch Reels:**\n'
          '• Tap **any user\'s photo or name anywhere in the app** to view their full Facebook-style profile (online status, trade, location, phone, email, bio, Book/Chat/Follow, and a **4-column grid** of all their videos & posts).\n'
          '• Upload repair clips via **`+` → Upload Video / Post**. Deleting your video on Home automatically deletes it on Watch too (and vice versa).';
    }
    if (q.contains('menu') || q.contains('hamburger') || q.contains('search') || q.contains('dark') || q.contains('light') || q.contains('theme') || q.contains('badge') || q.contains('verify')) {
      return '☰ **Navigation, Search, Theme & Verification:**\n'
          '• **☰ Hamburger Menu** (top-left before the LocalFix logo, or bottom-right **Menu** tab): opens all screens — Profile, Language & Currency, Dark/Light Mode, Escrow Vault, Marketplace, Gear Locker, AI, Support, and Terms/Privacy Policy.\n'
          '• **🔍 Search** (top-right): search any fixer, trade, city, or repair video and Book in 1 tap.\n'
          '• **Verified Badge**: Go to **☰ Menu → Profile → Get Verified Badge** (Weekly / Monthly / Yearly).';
    }
    if (q.contains('market') || q.contains('tool') || q.contains('rent') || q.contains('sell')) {
      return '🛠️ **LocalFix Marketplace (Buy, Sell & Rent Tools):**\n'
          '• Open the **Market** tab to browse tools and heavy equipment for Sale or Rent with Escrow deposit protection.\n'
          '• Tap any seller to view their profile, chat directly, or request a rental.';
    }
    if (q.contains('call') || q.contains('chat') || q.contains('message') || q.contains('story') || q.contains('stories')) {
      return '💬 **Messenger, Calls & 24h Stories:**\n'
          '• Tap **💬 Messenger** (top-right) to chat, send photos/videos/voice notes, long-press to delete messages, or start echo-cancelled **Voice & Video Calls**.\n'
          '• Tap **Add 24h Story** on Home to share repair updates that expire in 24 hours (tap the eye icon to see who viewed your story).';
    }
    if (q.contains('pipe') || q.contains('leak') || q.contains('plumb') || q.contains('water') || q.contains('toilet') || q.contains('sink')) {
      return '🔧 **Plumbing & Leak Fix Guide ($city):**\n'
          '1. Shut off the nearest isolation valve or main water supply immediately.\n'
          '2. Dry the joint to spot whether the leak is at a threaded union (needs PTFE tape/washer) or a cracked PVC/copper section (needs coupling replacement).\n'
          '3. Typical local callout: **${_settings.formatLocalAmount(20)} – ${_settings.formatLocalAmount(65)}** depending on parts.\n'
          '4. Open **Search (🔍)** or **Nearby Map** and search **Plumber** to book a verified pro with Escrow!';
    }
    if (q.contains('ac') || q.contains('air con') || q.contains('cool') || q.contains('fridge') || q.contains('freezer')) {
      return '❄️ **AC & Cooling Repair Guide ($city):**\n'
          '1. Clean the indoor air filters first — clogged filters cause weak cooling and ice buildup.\n'
          '2. Check if the outdoor compressor fan is spinning; if it hums without starting, the start capacitor likely needs replacement.\n'
          '3. Low refrigerant means there is a leak that should be pressure-tested before regassing.\n'
          '4. Typical service range: **${_settings.formatLocalAmount(25)} – ${_settings.formatLocalAmount(90)}**. Search **AC Tech** in **🔍 Search** to book a verified technician!';
    }
    if (q.contains('solar') || q.contains('inverter') || q.contains('electric') || q.contains('wire') || q.contains('socket') || q.contains('breaker') || q.contains('generator')) {
      return '⚡ **Electrical, Solar & Generator Fix Guide ($city):**\n'
          '1. **Safety First**: Always switch off the main breaker / inverter DC isolator before inspecting sockets or cables.\n'
          '2. Tripping breakers usually mean an overloaded circuit or short; low inverter backup often indicates loose battery lugs or weak cells.\n'
          '3. Typical diagnostic/repair range: **${_settings.formatLocalAmount(25)} – ${_settings.formatLocalAmount(85)}**.\n'
          '4. Open **Nearby Map** or **Search (🔍)** → **Electrician / Solar** to book a verified pro with Escrow!';
    }
    if (q.contains('car') || q.contains('engine') || q.contains('brake') || q.contains('mechanic') || q.contains('tyre') || q.contains('battery')) {
      return '🚗 **Auto & Mechanic Fix Guide ($city):**\n'
          '1. Check dashboard warning lights, battery terminals, coolant level, and engine oil before driving.\n'
          '2. Squealing brakes or overheating should be inspected immediately to avoid costly engine/rotor damage.\n'
          '3. Search **Mechanic** in **🔍 Search** or **Nearby Map** to call or book a verified mobile mechanic near you!';
    }

    return '🤖 **LocalFix AI — Everything About LocalFix (${country.flag} ${country.currencyCode}):**\n\n'
        'I can help you with **anything on LocalFix** or any repair question! Here is a quick overview:\n'
        '• **☰ Menu (top-left before Logo):** Access Profile, Currency & Country, Dark/Light Mode, Escrow Vault, Marketplace, Gear Locker, and Legal Policies.\n'
        '• **📅 Book Artisans Anywhere:** Tap the orange **Book** button on Home, Watch, Search, Nearby Map, Chat, or any Profile — then track & rate 5⭐ in **Escrow Vault**.\n'
        '• **🪙 Buy Coins & Withdraw:** Tap **`+` → Go Live** → **Coins/Wallet** to buy coins in your country\'s currency (${country.currencyCode}) or withdraw earnings with Paystack Bank Verify & 4-digit PIN.\n'
        '• **📍 Nearby & Worldwide Map:** Switch between local GPS & Worldwide view with Car/Bike/Leg ETAs and Wide Map mode.\n'
        '• **🔴 Live, 4-Player Video, Voice Rooms & Fix Gifts:** Broadcast, battle, or host voice rooms by Fixer Group.\n\n'
        'Ask me a specific question (like *"How do I buy coins?"*, *"How do I withdraw?"*, *"How do I book a plumber?"*, or describe any broken item to fix)!';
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
                        if (!msg.isUser && msg.recommendedUsers.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          ...msg.recommendedUsers.map((u) {
                            final name = (u['name'] ?? 'LocalFix User').toString();
                            final email = (u['email'] ?? '').toString();
                            final trade = (u['trade'] ?? u['profession'] ?? 'Verified Fixer').toString();
                            final userCity = (u['city'] ?? 'Global').toString();
                            final avatar = (u['avatar_url'] ?? u['avatar'] ?? '').toString();
                            final role = (u['role'] ?? 'Artisan').toString();
                            final isVer = u['is_verified'] == true;
                            final isComp = u['is_company_verified'] == true;
                            return Container(
                              margin: const EdgeInsets.only(bottom: 7),
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                              decoration: BoxDecoration(
                                color: AppColors.scaffoldBg(isDark),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: AppColors.primary.withValues(alpha: 0.35)),
                              ),
                              child: Row(
                                children: [
                                  CircleAvatar(
                                    radius: 18,
                                    backgroundColor: AppColors.primary,
                                    backgroundImage: avatar.isNotEmpty ? NetworkImage(avatar) : null,
                                    child: avatar.isEmpty
                                        ? Text(
                                            name.isNotEmpty ? name[0].toUpperCase() : 'L',
                                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900),
                                          )
                                        : null,
                                  ),
                                  const SizedBox(width: 9),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Flexible(
                                              child: Text(
                                                name,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  color: AppColors.textPrimaryCol(isDark),
                                                  fontWeight: FontWeight.w800,
                                                  fontSize: 12.5,
                                                ),
                                              ),
                                            ),
                                            if (isVer || isComp) ...[
                                              const SizedBox(width: 4),
                                              Icon(
                                                Icons.verified_rounded,
                                                size: 14,
                                                color: isComp ? AppColors.fbOrange : AppColors.primary,
                                              ),
                                            ],
                                          ],
                                        ),
                                        Text(
                                          '$trade · $userCity',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: AppColors.textSecondaryCol(isDark),
                                            fontSize: 11,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  ElevatedButton(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: AppColors.fbOrange,
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                      minimumSize: Size.zero,
                                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                    ),
                                    onPressed: () {
                                      UserProfileSheet.show(
                                        context,
                                        name: name,
                                        email: email,
                                        avatar: avatar,
                                        role: role,
                                        trade: trade,
                                        city: userCity,
                                        isVerified: isVer,
                                        isCompanyVerified: isComp,
                                      );
                                    },
                                    child: const Text(
                                      'Profile / Book',
                                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }),
                        ],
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
