import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import '../../../core/localization/app_settings.dart';
import '../../../core/theme/app_colors.dart';

class _LiveGiftOption {
  final String name;
  final String emoji;
  final int coins;
  final List<Color> gradient;

  const _LiveGiftOption({
    required this.name,
    required this.emoji,
    required this.coins,
    required this.gradient,
  });
}

class _LiveChatEntry {
  final String user;
  final String text;
  final bool isGift;

  const _LiveChatEntry({required this.user, required this.text, this.isGift = false});
}

class _FloatingLike {
  final int id;
  final String emoji;
  final double horizontalSeed;
  final double scale;
  final AnimationController controller;

  _FloatingLike({
    required this.id,
    required this.emoji,
    required this.horizontalSeed,
    required this.scale,
    required this.controller,
  });
}

/// TikTok-Style LocalFix Live Stream Screen:
/// - Go Live with real device Camera & Mic (WebRTC media stream)
/// - Worker Tool Gifts (Wrench, Hammer, Screwdriver, Power Saw, Pro Toolbox, Power Drill, Heavy Crane)
/// - Full TikTok-style Animated Gift Showcase (center glowing bounce + side combo xN ribbon)
/// - TikTok-style Floating Likes Stream (tap Heart OR double-tap screen)
class LiveStreamScreen extends StatefulWidget {
  final VoidCallback onBack;

  const LiveStreamScreen({super.key, required this.onBack});

  @override
  State<LiveStreamScreen> createState() => _LiveStreamScreenState();
}

class _LiveStreamScreenState extends State<LiveStreamScreen> with TickerProviderStateMixin {
  final AppSettings _settings = AppSettings();
  final RTCVideoRenderer _localRenderer = RTCVideoRenderer();
  final TextEditingController _commentCtrl = TextEditingController();
  final TextEditingController _titleCtrl = TextEditingController();
  final math.Random _rng = math.Random();

  MediaStream? _localStream;
  bool _isLive = false;
  bool _micMuted = false;
  bool _camOff = false;
  String _streamTitle = 'Live Fix & Q&A';
  int _viewerCount = 1;
  int _likesCount = 0;
  int _totalGiftCoins = 0;

  // TikTok-Style Active Worker Tool Gift Animation state
  _LiveGiftOption? _activeGift;
  String _activeGiftSender = '';
  int _activeGiftCombo = 1;
  Timer? _giftClearTimer;
  late final AnimationController _giftAnimCtrl;

  // Double-tap big center heart pop
  bool _showCenterHeart = false;
  Timer? _centerHeartTimer;

  // TikTok-Style Floating Likes Particles
  final List<_FloatingLike> _floatingLikes = [];
  int _likeIdSeq = 0;

  final List<_LiveChatEntry> _comments = [];

  static const List<String> _likeEmojis = ['❤️', '💖', '💜', '🔥', '👍'];

  static const List<_LiveGiftOption> _gifts = [
    _LiveGiftOption(name: 'Wrench', emoji: '🔧', coins: 10, gradient: [Color(0xFF5B13EC), Color(0xFF9333EA)]),
    _LiveGiftOption(name: 'Hammer', emoji: '🔨', coins: 25, gradient: [Color(0xFFF59E0B), Color(0xFFEA580C)]),
    _LiveGiftOption(name: 'Screwdriver', emoji: '🪛', coins: 40, gradient: [Color(0xFF0EA5E9), Color(0xFF2563EB)]),
    _LiveGiftOption(name: 'Power Saw', emoji: '🪚', coins: 75, gradient: [Color(0xFFF43F5E), Color(0xFFDC2626)]),
    _LiveGiftOption(name: 'Pro Toolbox', emoji: '🧰', coins: 150, gradient: [Color(0xFF10B981), Color(0xFF0D9488)]),
    _LiveGiftOption(name: 'Power Drill', emoji: '⚡', coins: 300, gradient: [Color(0xFFFACC15), Color(0xFFD97706)]),
    _LiveGiftOption(name: 'Heavy Crane', emoji: '🏗️', coins: 500, gradient: [Color(0xFFC026D3), Color(0xFFEC4899)]),
  ];

  @override
  void initState() {
    super.initState();
    _localRenderer.initialize();
    _titleCtrl.text = 'Live Fix with ${_settings.userName}';
    _giftAnimCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
  }

  @override
  void dispose() {
    _giftClearTimer?.cancel();
    _centerHeartTimer?.cancel();
    _giftAnimCtrl.dispose();
    for (final l in _floatingLikes) {
      l.controller.dispose();
    }
    _stopMedia();
    _localRenderer.dispose();
    _commentCtrl.dispose();
    _titleCtrl.dispose();
    super.dispose();
  }

  Future<void> _stopMedia() async {
    try {
      for (final t in _localStream?.getTracks() ?? const <MediaStreamTrack>[]) {
        await t.stop();
      }
      await _localStream?.dispose();
    } catch (_) {}
    _localStream = null;
  }

  Future<void> _startLive() async {
    final title = _titleCtrl.text.trim().isNotEmpty ? _titleCtrl.text.trim() : 'Live Fix & Q&A';
    try {
      final stream = await navigator.mediaDevices.getUserMedia({
        'audio': true,
        'video': {'facingMode': 'user'},
      });
      _localStream = stream;
      _localRenderer.srcObject = stream;
    } catch (_) {
      // Allow live studio even if camera permission is declined
    }
    if (!mounted) return;
    setState(() {
      _streamTitle = title;
      _isLive = true;
      _viewerCount = 1;
      _comments.add(const _LiveChatEntry(
        user: 'LocalFix Live',
        text: 'Broadcast started! Double-tap to send likes & tap Gift to send Worker Tools!',
      ));
    });
  }

  Future<void> _endLive() async {
    await _stopMedia();
    if (!mounted) return;
    setState(() => _isLive = false);
    widget.onBack();
  }

  void _sendComment() {
    final text = _commentCtrl.text.trim();
    if (text.isEmpty) return;
    _commentCtrl.clear();
    setState(() {
      _comments.add(_LiveChatEntry(user: _settings.userName, text: text));
    });
  }

  void _triggerLike({bool fromDoubleTap = false}) {
    setState(() {
      _likesCount += 1;
      if (fromDoubleTap) {
        _showCenterHeart = true;
      }
    });

    if (fromDoubleTap) {
      _centerHeartTimer?.cancel();
      _centerHeartTimer = Timer(const Duration(milliseconds: 650), () {
        if (mounted) setState(() => _showCenterHeart = false);
      });
    }

    final burstCount = fromDoubleTap ? 4 : 2;
    for (int i = 0; i < burstCount; i++) {
      Future.delayed(Duration(milliseconds: i * 95), () {
        if (!mounted) return;
        final ctrl = AnimationController(
          vsync: this,
          duration: Duration(milliseconds: 1400 + _rng.nextInt(450)),
        );
        final particle = _FloatingLike(
          id: ++_likeIdSeq,
          emoji: _likeEmojis[_rng.nextInt(_likeEmojis.length)],
          horizontalSeed: (_rng.nextDouble() - 0.5) * 65,
          scale: 0.85 + _rng.nextDouble() * 0.55,
          controller: ctrl,
        );
        setState(() {
          if (_floatingLikes.length > 22) {
            final removed = _floatingLikes.removeAt(0);
            removed.controller.dispose();
          }
          _floatingLikes.add(particle);
        });
        ctrl.forward().whenComplete(() {
          if (!mounted) return;
          setState(() {
            _floatingLikes.removeWhere((p) => p.id == particle.id);
          });
          ctrl.dispose();
        });
      });
    }
  }

  void _sendGift(_LiveGiftOption gift) {
    Navigator.pop(context);
    _giftClearTimer?.cancel();

    final nextCombo = (_activeGift != null && _activeGift!.name == gift.name) ? _activeGiftCombo + 1 : 1;

    setState(() {
      _totalGiftCoins += gift.coins;
      _activeGift = gift;
      _activeGiftSender = _settings.userName;
      _activeGiftCombo = nextCombo;
      _comments.add(_LiveChatEntry(
        user: _settings.userName,
        text: 'sent ${gift.emoji} ${gift.name} (${gift.coins} coins)!',
        isGift: true,
      ));
    });

    _giftAnimCtrl.repeat(reverse: true);
    _giftClearTimer = Timer(const Duration(milliseconds: 3500), () {
      if (!mounted) return;
      _giftAnimCtrl.stop();
      setState(() => _activeGift = null);
    });
  }

  void _openGiftSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1A1330),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.handyman_rounded, color: Color(0xFFF59E0B), size: 20),
                  SizedBox(width: 8),
                  Text(
                    'Send a Worker Tool Gift',
                    style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              GridView.count(
                crossAxisCount: 3,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 1.05,
                children: _gifts.map((g) {
                  return GestureDetector(
                    onTap: () => _sendGift(g),
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            g.gradient.first.withValues(alpha: 0.25),
                            g.gradient.last.withValues(alpha: 0.14),
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: g.gradient.first.withValues(alpha: 0.65)),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(g.emoji, style: const TextStyle(fontSize: 30)),
                          const SizedBox(height: 4),
                          Text(
                            g.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w800),
                          ),
                          Text(
                            '${g.coins} coins',
                            style: const TextStyle(color: Color(0xFFFBBF24), fontSize: 10, fontWeight: FontWeight.w700),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_isLive) {
      return Scaffold(
        backgroundColor: const Color(0xFF0E0A1A),
        appBar: AppBar(
          backgroundColor: const Color(0xFF1A1330),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 19),
            onPressed: widget.onBack,
          ),
          title: const Row(
            children: [
              Icon(Icons.sensors_rounded, color: Colors.redAccent, size: 22),
              SizedBox(width: 8),
              Text('LocalFix Live', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 17)),
            ],
          ),
        ),
        body: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 88,
                height: 88,
                decoration: BoxDecoration(
                  gradient: AppColors.primaryGradient,
                  shape: BoxShape.circle,
                  boxShadow: [BoxShadow(color: AppColors.primary.withValues(alpha: 0.45), blurRadius: 24)],
                ),
                child: const Icon(Icons.videocam_rounded, color: Colors.white, size: 42),
              ),
              const SizedBox(height: 18),
              const Text(
                'Go Live on LocalFix',
                style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 8),
              const Text(
                'Showcase your craft live like TikTok, get floating likes, and receive animated Worker Tool Gifts from viewers!',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white70, fontSize: 13, height: 1.4),
              ),
              const SizedBox(height: 22),
              TextField(
                controller: _titleCtrl,
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                decoration: InputDecoration(
                  labelText: 'Live Stream Title',
                  labelStyle: const TextStyle(color: Colors.white70),
                  filled: true,
                  fillColor: const Color(0xFF1A1330),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                  icon: const Icon(Icons.sensors_rounded, color: Colors.redAccent),
                  label: const Text('Start Live Broadcast', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900)),
                  onPressed: _startLive,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        onDoubleTap: () => _triggerLike(fromDoubleTap: true),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Live Camera Feed
            if (_localStream != null && !_camOff)
              RTCVideoView(_localRenderer, objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover, mirror: true)
            else
              Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(0xFF2E1065), Color(0xFF1A1330), Colors.black],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                ),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.sensors_rounded, color: Colors.redAccent, size: 60),
                      const SizedBox(height: 10),
                      Text(_streamTitle, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
                    ],
                  ),
                ),
              ),

            // Top Bar Overlay
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: Colors.white24),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: const BoxDecoration(color: Colors.redAccent, shape: BoxShape.circle),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '${_settings.userName} · 🧰 $_totalGiftCoins',
                            style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w800),
                          ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                      decoration: BoxDecoration(color: Colors.redAccent, borderRadius: BorderRadius.circular(16)),
                      child: Text('LIVE · $_viewerCount', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w900)),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.red.shade700,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        minimumSize: Size.zero,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      ),
                      onPressed: _endLive,
                      child: const Text('End', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w900)),
                    ),
                  ],
                ),
              ),
            ),

            // Right Side Mic / Cam Controls
            Positioned(
              top: 105,
              right: 12,
              child: Column(
                children: [
                  CircleAvatar(
                    backgroundColor: Colors.black54,
                    child: IconButton(
                      icon: Icon(_micMuted ? Icons.mic_off_rounded : Icons.mic_rounded, color: _micMuted ? Colors.redAccent : Colors.white, size: 20),
                      onPressed: () {
                        setState(() => _micMuted = !_micMuted);
                        for (final t in _localStream?.getAudioTracks() ?? const <MediaStreamTrack>[]) {
                          t.enabled = !_micMuted;
                        }
                      },
                    ),
                  ),
                  const SizedBox(height: 10),
                  CircleAvatar(
                    backgroundColor: Colors.black54,
                    child: IconButton(
                      icon: Icon(_camOff ? Icons.videocam_off_rounded : Icons.videocam_rounded, color: _camOff ? Colors.redAccent : Colors.white, size: 20),
                      onPressed: () {
                        setState(() => _camOff = !_camOff);
                        for (final t in _localStream?.getVideoTracks() ?? const <MediaStreamTrack>[]) {
                          t.enabled = !_camOff;
                        }
                      },
                    ),
                  ),
                ],
              ),
            ),

            // TikTok-Style Animated Worker Tool Gift Overlay (Side Ribbon + Center Glowing Animated Tool)
            if (_activeGift != null) ...[
              Positioned(
                top: 108,
                left: 14,
                right: 72,
                child: AnimatedBuilder(
                  animation: _giftAnimCtrl,
                  builder: (_, __) {
                    final pulse = 1.0 + (_giftAnimCtrl.value * 0.08);
                    return Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(colors: _activeGift!.gradient),
                        borderRadius: BorderRadius.circular(30),
                        border: Border.all(color: Colors.white54),
                        boxShadow: [
                          BoxShadow(
                            color: _activeGift!.gradient.first.withValues(alpha: 0.65),
                            blurRadius: 18,
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          Transform.scale(
                            scale: pulse,
                            child: Text(_activeGift!.emoji, style: const TextStyle(fontSize: 30)),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  '$_activeGiftSender sent ${_activeGift!.name}!',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w900),
                                ),
                                Text(
                                  '+${_activeGift!.coins} Tool Coins',
                                  style: const TextStyle(color: Color(0xFFFDE68A), fontSize: 10.5, fontWeight: FontWeight.w800),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.black38,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(color: const Color(0xFFFBBF24)),
                            ),
                            child: Text(
                              'x$_activeGiftCombo',
                              style: const TextStyle(
                                color: Color(0xFFFDE047),
                                fontSize: 15,
                                fontWeight: FontWeight.w900,
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              IgnorePointer(
                child: Center(
                  child: AnimatedBuilder(
                    animation: _giftAnimCtrl,
                    builder: (_, __) {
                      final bounce = 0.92 + (_giftAnimCtrl.value * 0.28);
                      final tilt = math.sin(_giftAnimCtrl.value * math.pi * 2) * 0.22;
                      return Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Transform.scale(
                            scale: bounce,
                            child: Transform.rotate(
                              angle: tilt,
                              child: Container(
                                padding: const EdgeInsets.all(22),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: RadialGradient(
                                    colors: [
                                      _activeGift!.gradient.first.withValues(alpha: 0.72),
                                      _activeGift!.gradient.last.withValues(alpha: 0.0),
                                    ],
                                  ),
                                ),
                                child: Text(_activeGift!.emoji, style: const TextStyle(fontSize: 82)),
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.72),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: const Color(0xFFFBBF24)),
                            ),
                            child: Text(
                              '✨ ${_activeGift!.name} Tool Gift ✨',
                              style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w900),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ],

            // Double-Tap Center Heart Pop
            if (_showCenterHeart)
              const IgnorePointer(
                child: Center(
                  child: Text('❤️', style: TextStyle(fontSize: 86)),
                ),
              ),

            // TikTok-Style Floating Likes Stream (Right Side Rising & Swaying)
            IgnorePointer(
              child: Stack(
                children: _floatingLikes.map((particle) {
                  return AnimatedBuilder(
                    animation: particle.controller,
                    builder: (_, __) {
                      final t = particle.controller.value;
                      final rise = t * 290;
                      final sway = math.sin(t * math.pi * 3) * 18 + (particle.horizontalSeed * t);
                      final opacity = (t < 0.2 ? t / 0.2 : (1.0 - t) / 0.8).clamp(0.0, 1.0);
                      final scale = particle.scale * (0.65 + (t < 0.25 ? t * 2.2 : 0.55));
                      return Positioned(
                        right: 22 - sway,
                        bottom: 92 + rise,
                        child: Opacity(
                          opacity: opacity,
                          child: Transform.scale(
                            scale: scale,
                            child: Text(particle.emoji, style: const TextStyle(fontSize: 28)),
                          ),
                        ),
                      );
                    },
                  );
                }).toList(),
              ),
            ),

            // Bottom Live Chat + Tool Gift + Heart Bar
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Container(
                padding: const EdgeInsets.fromLTRB(12, 24, 12, 14),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Colors.transparent, Colors.black87, Colors.black],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                ),
                child: SafeArea(
                  top: false,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        height: 130,
                        child: ListView.builder(
                          reverse: true,
                          itemCount: _comments.length,
                          itemBuilder: (_, i) {
                            final c = _comments[_comments.length - 1 - i];
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                decoration: BoxDecoration(
                                  color: c.isGift ? AppColors.primary.withValues(alpha: 0.78) : Colors.black54,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: RichText(
                                  text: TextSpan(
                                    children: [
                                      TextSpan(
                                        text: '${c.user}: ',
                                        style: const TextStyle(color: Color(0xFFC4B5FD), fontWeight: FontWeight.w800, fontSize: 12),
                                      ),
                                      TextSpan(
                                        text: c.text,
                                        style: const TextStyle(color: Colors.white, fontSize: 12),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 14),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(24),
                              ),
                              child: TextField(
                                controller: _commentCtrl,
                                style: const TextStyle(color: Colors.white, fontSize: 13),
                                decoration: const InputDecoration(
                                  hintText: 'Say something live...',
                                  hintStyle: TextStyle(color: Colors.white60, fontSize: 12.5),
                                  border: InputBorder.none,
                                ),
                                onSubmitted: (_) => _sendComment(),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          CircleAvatar(
                            backgroundColor: AppColors.primary,
                            child: IconButton(
                              icon: const Icon(Icons.send_rounded, color: Colors.white, size: 18),
                              onPressed: _sendComment,
                            ),
                          ),
                          const SizedBox(width: 6),
                          CircleAvatar(
                            backgroundColor: const Color(0xFFF59E0B),
                            child: IconButton(
                              icon: const Icon(Icons.handyman_rounded, color: Colors.white, size: 20),
                              onPressed: _openGiftSheet,
                            ),
                          ),
                          const SizedBox(width: 6),
                          GestureDetector(
                            onTap: () => _triggerLike(fromDoubleTap: false),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                              decoration: BoxDecoration(color: Colors.pinkAccent, borderRadius: BorderRadius.circular(20)),
                              child: Row(
                                children: [
                                  const Icon(Icons.favorite_rounded, color: Colors.white, size: 16),
                                  const SizedBox(width: 4),
                                  Text('$_likesCount', style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w800)),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
