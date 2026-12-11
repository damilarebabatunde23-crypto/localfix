import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/localization/app_settings.dart';
import '../../../core/services/api_service.dart';
import '../../../core/services/gift_sound_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_image.dart';
import '../../../core/widgets/user_profile_sheet.dart';
import '../../chat/models/chat_model.dart';

class _LiveGiftOption {
  final String name;
  final String emoji;
  final int coins;
  final String tier; // 'standard' | 'epic' | 'mega'
  final String subtitle;
  final List<Color> gradient;

  const _LiveGiftOption({
    required this.name,
    required this.emoji,
    required this.coins,
    required this.tier,
    required this.subtitle,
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

class _HostViewerConnection {
  final RTCPeerConnection pc;
  int processedViewerIceCount = 0;

  _HostViewerConnection(this.pc);
}

/// Full TikTok-Style LocalFix Live Stream Screen:
/// - Real 1-to-many WebRTC Live Video & Audio Broadcast (viewers see the streamer's live face!)
/// - 16 Gifts including Mega Full-Screen Cinematic Gifts (Roaring Lion, LocalFix Universe, Royal Castle, Diamond Galaxy)
/// - Real-time synced Gift animations, Floating Likes, and Share banners on BOTH streamer & viewer screens
class LiveStreamScreen extends StatefulWidget {
  final VoidCallback onBack;
  final Map<String, dynamic>? watchingStream;

  const LiveStreamScreen({
    super.key,
    required this.onBack,
    this.watchingStream,
  });

  @override
  State<LiveStreamScreen> createState() => _LiveStreamScreenState();
}

class _LiveStreamScreenState extends State<LiveStreamScreen> with TickerProviderStateMixin {
  final AppSettings _settings = AppSettings();
  final ChatRepository _chatRepo = ChatRepository();
  final RTCVideoRenderer _localRenderer = RTCVideoRenderer();
  final RTCVideoRenderer _remoteRenderer = RTCVideoRenderer();
  final RTCVideoRenderer _guestRenderer = RTCVideoRenderer();
  final TextEditingController _commentCtrl = TextEditingController();
  final TextEditingController _titleCtrl = TextEditingController();
  final math.Random _rng = math.Random();

  MediaStream? _localStream;
  MediaStream? _cohostCameraStream;
  RTCPeerConnection? _viewerPc;
  final Map<String, _HostViewerConnection> _hostPeers = {};
  final List<RTCIceCandidate> _pendingHostIceForViewer = [];
  int _processedHostIceForViewer = 0;
  bool _viewerRemoteDescSet = false;
  bool _remoteVideoReady = false;
  bool _guestVideoReady = false;
  String? _viewerPeerId;

  bool _isLive = false;
  bool _isStarting = false;
  bool _streamEndedByHost = false;
  bool _micMuted = false;
  bool _camOff = false;
  String _streamTitle = 'Live Fix & Q&A';
  String _fixerGroup = 'All Fixers';
  String _hostName = '';
  String _hostAvatar = '';
  int? _streamId;
  int _viewerCount = 1;
  int _likesCount = 0;
  int _sharesCount = 0;
  int _totalGiftCoins = 0;
  int _lastSeenEventId = 0;
  bool _initialEventsSynced = false;

  // Co-Host Talk, 4-Player Multiplayer & Voice Group Call Stage state
  String _roomMode = 'video'; // 'video' | 'multiplayer' | 'voice_stage'
  String _cohostMode = 'none'; // 'none' | 'talk' | 'battle'
  String _cohostEmail = '';
  String _cohostName = '';
  String _cohostAvatar = '';
  List<Map<String, dynamic>> _cohosts = []; // Up to 3 co-players (4 total) or 7 voice speakers
  bool _mutedByHost = false;
  int _battleHostPoints = 0;
  int _battleGuestPoints = 0;
  DateTime? _battleEndsAt;
  List<Map<String, dynamic>> _guestRequests = [];
  String _giftTarget = 'host'; // 'host' | guest email during 4-player battle
  bool _myRequestSent = false;
  bool _cohostCameraStarted = false;
  Timer? _battleTickTimer;

  bool get _amIActiveCohost {
    if (!_isViewerMode || _settings.userEmail.isEmpty) return false;
    final me = _settings.userEmail.toLowerCase();
    if (_cohosts.any((c) => (c['email'] ?? '').toString().toLowerCase() == me)) {
      return true;
    }
    return _cohostMode != 'none' && _cohostEmail.isNotEmpty && _cohostEmail.toLowerCase() == me;
  }

  Timer? _syncTimer;
  Timer? _heartbeatTimer;
  Timer? _webrtcPollTimer;

  // TikTok-Style Active Gift Animation state (synced for streamer & all viewers!)
  _LiveGiftOption? _activeGift;
  String _activeGiftSender = '';
  int _activeGiftCombo = 1;
  Timer? _giftClearTimer;
  late final AnimationController _giftAnimCtrl;
  late final AnimationController _megaSpinCtrl;

  // Live Share Banner (shown on streamer's screen when someone shares!)
  String? _shareBannerText;
  Timer? _shareBannerTimer;

  // Double-tap big center heart pop
  bool _showCenterHeart = false;
  Timer? _centerHeartTimer;

  // Floating Likes Particles
  final List<_FloatingLike> _floatingLikes = [];
  int _likeIdSeq = 0;

  final List<_LiveChatEntry> _comments = [];

  bool get _isViewerMode => widget.watchingStream != null;

  static const Map<String, dynamic> _iceConfig = {
    'iceServers': [
      {'urls': 'stun:stun.l.google.com:19302'},
      {'urls': 'stun:stun1.l.google.com:19302'},
      {'urls': 'stun:stun2.l.google.com:19302'},
      {'urls': 'stun:stun.relay.metered.ca:80'},
      {
        'urls': 'turn:global.relay.metered.ca:80',
        'username': 'e8dd65c92ae9b9b6a4e93c4b',
        'credential': 'uWdWNmkhvyqTWQq1',
      },
      {
        'urls': 'turn:global.relay.metered.ca:80?transport=tcp',
        'username': 'e8dd65c92ae9b9b6a4e93c4b',
        'credential': 'uWdWNmkhvyqTWQq1',
      },
      {
        'urls': 'turn:global.relay.metered.ca:443',
        'username': 'e8dd65c92ae9b9b6a4e93c4b',
        'credential': 'uWdWNmkhvyqTWQq1',
      },
      {
        'urls': 'turns:global.relay.metered.ca:443?transport=tcp',
        'username': 'e8dd65c92ae9b9b6a4e93c4b',
        'credential': 'uWdWNmkhvyqTWQq1',
      },
    ],
    'iceTransportPolicy': 'all',
    'bundlePolicy': 'max-bundle',
    'rtcpMuxPolicy': 'require',
    'sdpSemantics': 'unified-plan',
  };

  static const List<String> _likeEmojis = ['❤️', '💖', '💜', '🔥', '👍', '✨'];

  static const List<String> _fixerGroups = [
    'All Fixers',
    'Electrical & Solar ⚡',
    'Plumbing & Pipe 🔧',
    'Auto & Mechanics 🚗',
    'Carpentry & Wood 🪚',
    'AC & Cooling ❄️',
    'Building & Masonry 🏗️',
    'Tech & Gadgets 📱',
  ];

  // 100% Fix & Trade Gifts — NO Lion! Every single gift has its own custom animation & energetic sound!
  // 24 Unique Fix & Trade Gifts — EVERY gift has its own price (starting at 10 coins) + unique music & animation!
  static const List<_LiveGiftOption> _gifts = [
    _LiveGiftOption(name: 'Tape Measure', emoji: '📏', coins: 10, tier: 'standard', subtitle: 'Exact spec', gradient: [Color(0xFFF59E0B), Color(0xFFD97706)]),
    _LiveGiftOption(name: 'Hex Nut', emoji: '🔩', coins: 15, tier: 'standard', subtitle: 'Tight lock', gradient: [Color(0xFF64748B), Color(0xFF334155)]),
    _LiveGiftOption(name: 'Wrench', emoji: '🔧', coins: 20, tier: 'standard', subtitle: 'Pro ratchet', gradient: [Color(0xFF1580D8), Color(0xFF0D47A1)]),
    _LiveGiftOption(name: 'Screwdriver', emoji: '🪛', coins: 30, tier: 'standard', subtitle: 'Precision turn', gradient: [Color(0xFF0EA5E9), Color(0xFF2563EB)]),
    _LiveGiftOption(name: 'Hammer', emoji: '🔨', coins: 40, tier: 'standard', subtitle: 'Heavy strike', gradient: [Color(0xFFF59E0B), Color(0xFFEA580C)]),
    _LiveGiftOption(name: 'Power Plug', emoji: '🔌', coins: 50, tier: 'standard', subtitle: 'Live spark', gradient: [Color(0xFF22C55E), Color(0xFF15803D)]),
    _LiveGiftOption(name: 'Smart Bulb', emoji: '💡', coins: 65, tier: 'standard', subtitle: 'Bright idea', gradient: [Color(0xFFFACC15), Color(0xFFF59E0B)]),
    _LiveGiftOption(name: 'Power Saw', emoji: '🪚', coins: 80, tier: 'standard', subtitle: 'Wood cutter', gradient: [Color(0xFFF43F5E), Color(0xFFBE123C)]),
    _LiveGiftOption(name: 'Welding Torch', emoji: '🔥', coins: 100, tier: 'standard', subtitle: 'Hot weld!', gradient: [Color(0xFFF97316), Color(0xFFDC2626)]),
    _LiveGiftOption(name: 'Paint Roller', emoji: '🖌️', coins: 125, tier: 'standard', subtitle: 'Fresh coat', gradient: [Color(0xFFEC4899), Color(0xFF1580D8)]),
    _LiveGiftOption(name: 'Brick Wall', emoji: '🧱', coins: 150, tier: 'standard', subtitle: 'Solid build', gradient: [Color(0xFFDC2626), Color(0xFF9A3412)]),
    _LiveGiftOption(name: 'Pro Toolbox', emoji: '🧰', coins: 200, tier: 'standard', subtitle: 'Full fix kit', gradient: [Color(0xFF10B981), Color(0xFF0D9488)]),
    _LiveGiftOption(name: 'Turbo Gear', emoji: '⚙️', coins: 250, tier: 'standard', subtitle: 'Max torque', gradient: [Color(0xFF38BDF8), Color(0xFF0284C7)]),
    _LiveGiftOption(name: 'Power Drill', emoji: '⚡', coins: 350, tier: 'standard', subtitle: 'High speed', gradient: [Color(0xFFFACC15), Color(0xFFD97706)]),
    _LiveGiftOption(name: 'AC Cooling', emoji: '❄️', coins: 500, tier: 'standard', subtitle: 'Ice cold!', gradient: [Color(0xFF06B6D4), Color(0xFF0284C7)]),
    _LiveGiftOption(name: 'Solar Panel', emoji: '☀️', coins: 750, tier: 'standard', subtitle: 'Clean energy', gradient: [Color(0xFFFBBF24), Color(0xFF0284C7)]),
    _LiveGiftOption(name: 'Mega Inverter', emoji: '🔋', coins: 1000, tier: 'epic', subtitle: 'EPIC POWER', gradient: [Color(0xFF10B981), Color(0xFF1580D8)]),
    _LiveGiftOption(name: 'Heavy Crane', emoji: '🏗️', coins: 1500, tier: 'epic', subtitle: 'EPIC BUILDER', gradient: [Color(0xFF1580D8), Color(0xFFF58220)]),
    _LiveGiftOption(name: 'Service Truck', emoji: '🚚', coins: 2500, tier: 'epic', subtitle: 'EPIC DISPATCH', gradient: [Color(0xFFEF4444), Color(0xFFF97316)]),
    _LiveGiftOption(name: 'Fire Rescue Rig', emoji: '🚒', coins: 4000, tier: 'epic', subtitle: 'EPIC SIREN', gradient: [Color(0xFFDC2626), Color(0xFFF59E0B)]),
    _LiveGiftOption(name: 'Rescue Jet', emoji: '✈️', coins: 6500, tier: 'mega', subtitle: 'MEGA FLYBY', gradient: [Color(0xFF38BDF8), Color(0xFF1580D8)]),
    _LiveGiftOption(name: 'Master Workshop', emoji: '🏭', coins: 12000, tier: 'mega', subtitle: 'MEGA GARAGE', gradient: [Color(0xFF1580D8), Color(0xFFF58220)]),
    _LiveGiftOption(name: 'Mega Excavator', emoji: '🚜', coins: 25000, tier: 'mega', subtitle: 'MEGA MACHINE', gradient: [Color(0xFFF59E0B), Color(0xFFB45309)]),
    _LiveGiftOption(name: 'Smart City Grid', emoji: '🏙️', coins: 50000, tier: 'mega', subtitle: 'ULTIMATE FIX', gradient: [Color(0xFF22D3EE), Color(0xFF1580D8)]),
  ];

  @override
  void initState() {
    super.initState();
    _localRenderer.initialize();
    _remoteRenderer.initialize();
    _guestRenderer.initialize();
    _titleCtrl.text = 'Live Fix with ${_settings.userName}';
    _giftAnimCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 850),
    );
    _megaSpinCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
    );
    _battleTickTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && _cohostMode == 'battle' && _battleEndsAt != null) {
        setState(() {});
      }
    });
    if (_isViewerMode) {
      _initViewerMode(widget.watchingStream!);
    }
  }

  Future<void> _initViewerMode(Map<String, dynamic> stream) async {
    _streamId = (stream['id'] as num?)?.toInt();
    _streamTitle = (stream['title'] ?? 'Live Fix & Q&A').toString();
    _hostName = (stream['host_name'] ?? 'LocalFix Host').toString();
    _hostAvatar = (stream['host_avatar'] ?? '').toString();
    _viewerCount = (stream['viewer_count'] as num?)?.toInt() ?? 1;
    _likesCount = (stream['likes_count'] as num?)?.toInt() ?? 0;
    _sharesCount = (stream['shares_count'] as num?)?.toInt() ?? 0;
    _totalGiftCoins = (stream['gift_coins'] as num?)?.toInt() ?? 0;
    _isLive = true;
    _applyServerComments(stream['comments']);
    _seedInitialEventCursor(stream['events']);

    if (_streamId != null) {
      final joined = await MobileApiService().joinLiveStream(
        _streamId!,
        viewerName: _settings.userName.isNotEmpty ? _settings.userName : 'Viewer',
      );
      if (mounted && joined != null) {
        _applyStreamSnapshot(joined);
      }
      _startSyncLoop();
      _startViewerWebRtc(_streamId!);
    }
  }

  void _seedInitialEventCursor(dynamic rawEvents) {
    if (rawEvents is List && rawEvents.isNotEmpty) {
      for (final e in rawEvents) {
        if (e is Map) {
          final eid = (e['id'] as num?)?.toInt() ?? 0;
          if (eid > _lastSeenEventId) _lastSeenEventId = eid;
        }
      }
    }
    _initialEventsSynced = true;
  }

  // ---- REAL 1-TO-MANY WEBRTC VIDEO & AUDIO (VIEWER RECEIVES HOST'S LIVE CAMERA) ----

  Future<void> _startViewerWebRtc(int streamId) async {
    try {
      await _remoteRenderer.initialize();
      await _configureAntiEchoAudio(speakerOn: true);

      final viewerId = 'v_${DateTime.now().millisecondsSinceEpoch}_${_rng.nextInt(9999)}';
      _viewerPeerId = viewerId;

      final pc = await createPeerConnection(_iceConfig);
      _viewerPc = pc;

      await pc.addTransceiver(
        kind: RTCRtpMediaType.RTCRtpMediaTypeVideo,
        init: RTCRtpTransceiverInit(direction: TransceiverDirection.RecvOnly),
      );
      await pc.addTransceiver(
        kind: RTCRtpMediaType.RTCRtpMediaTypeAudio,
        init: RTCRtpTransceiverInit(direction: TransceiverDirection.RecvOnly),
      );

      pc.onTrack = (RTCTrackEvent event) {
        if (event.streams.isNotEmpty) {
          _remoteRenderer.srcObject = event.streams.first;
          if (mounted) setState(() => _remoteVideoReady = true);
        }
      };

      pc.onAddStream = (MediaStream stream) {
        _remoteRenderer.srcObject = stream;
        if (mounted) setState(() => _remoteVideoReady = true);
      };

      pc.onIceCandidate = (RTCIceCandidate cand) {
        if (cand.candidate != null && _viewerPeerId != null) {
          MobileApiService().sendLiveWebRtcIce(
            streamId: streamId,
            viewerId: _viewerPeerId!,
            role: 'viewer',
            candidate: {
              'candidate': cand.candidate,
              'sdpMid': cand.sdpMid,
              'sdpMLineIndex': cand.sdpMLineIndex,
            },
          );
        }
      };

      final offer = await pc.createOffer({
        'offerToReceiveAudio': true,
        'offerToReceiveVideo': true,
      });
      await pc.setLocalDescription(offer);

      await MobileApiService().sendLiveWebRtcOffer(
        streamId: streamId,
        viewerId: viewerId,
        viewerEmail: _settings.userEmail,
        viewerName: _settings.userName.isNotEmpty ? _settings.userName : 'Viewer',
        offer: {'sdp': offer.sdp, 'type': offer.type},
      );

      _webrtcPollTimer?.cancel();
      _webrtcPollTimer = Timer.periodic(const Duration(milliseconds: 1500), (_) async {
        if (!mounted || _viewerPc == null || _viewerPeerId == null) return;
        final peer = await MobileApiService().fetchLiveWebRtcPeerDetail(streamId, _viewerPeerId!);
        if (peer == null || !mounted) return;

        final answer = peer['answer'];
        if (!_viewerRemoteDescSet && answer is Map && answer['sdp'] != null) {
          try {
            await _viewerPc!.setRemoteDescription(
              RTCSessionDescription(answer['sdp'].toString(), (answer['type'] ?? 'answer').toString()),
            );
            _viewerRemoteDescSet = true;
            for (final c in _pendingHostIceForViewer) {
              await _viewerPc!.addCandidate(c);
            }
            _pendingHostIceForViewer.clear();
          } catch (_) {}
        }

        final hostCands = peer['host_candidates'];
        if (hostCands is List && hostCands.length > _processedHostIceForViewer) {
          for (int i = _processedHostIceForViewer; i < hostCands.length; i++) {
            final raw = hostCands[i];
            if (raw is Map && raw['candidate'] != null) {
              final cand = RTCIceCandidate(
                raw['candidate'].toString(),
                raw['sdpMid']?.toString(),
                (raw['sdpMLineIndex'] as num?)?.toInt(),
              );
              if (_viewerRemoteDescSet) {
                try {
                  await _viewerPc!.addCandidate(cand);
                } catch (_) {}
              } else {
                _pendingHostIceForViewer.add(cand);
              }
            }
          }
          _processedHostIceForViewer = hostCands.length;
        }
      });
    } catch (_) {}
  }

  // ---- HOST WEBRTC LOOP: ANSWERS EVERY VIEWER OFFER WITH LIVE CAMERA + MIC TRACKS ----

  void _startHostWebRtcLoop(int streamId) {
    _webrtcPollTimer?.cancel();
    _webrtcPollTimer = Timer.periodic(const Duration(seconds: 2), (_) async {
      if (!mounted || !_isLive || _localStream == null) return;
      final peers = await MobileApiService().fetchLiveWebRtcPeers(streamId);
      for (final p in peers) {
        final viewerId = (p['viewer_id'] ?? '').toString();
        final offer = p['offer'];
        if (viewerId.isEmpty || offer is! Map || offer['sdp'] == null) continue;

        if (!_hostPeers.containsKey(viewerId)) {
          await _acceptViewerWebRtcOffer(streamId, viewerId, offer);
        }

        final conn = _hostPeers[viewerId];
        final viewerCands = p['viewer_candidates'];
        if (conn != null && viewerCands is List && viewerCands.length > conn.processedViewerIceCount) {
          for (int i = conn.processedViewerIceCount; i < viewerCands.length; i++) {
            final raw = viewerCands[i];
            if (raw is Map && raw['candidate'] != null) {
              try {
                await conn.pc.addCandidate(RTCIceCandidate(
                  raw['candidate'].toString(),
                  raw['sdpMid']?.toString(),
                  (raw['sdpMLineIndex'] as num?)?.toInt(),
                ));
              } catch (_) {}
            }
          }
          conn.processedViewerIceCount = viewerCands.length;
        }
      }
    });
  }

  Future<void> _acceptViewerWebRtcOffer(int streamId, String viewerId, Map offer) async {
    try {
      final pc = await createPeerConnection(_iceConfig);
      _hostPeers[viewerId] = _HostViewerConnection(pc);

      if (_localStream != null) {
        for (final track in _localStream!.getTracks()) {
          await pc.addTrack(track, _localStream!);
        }
      }

      pc.onTrack = (RTCTrackEvent event) {
        if (event.streams.isNotEmpty) {
          _guestRenderer.srcObject = event.streams.first;
          if (mounted) setState(() => _guestVideoReady = true);
        }
      };

      pc.onAddStream = (MediaStream stream) {
        _guestRenderer.srcObject = stream;
        if (mounted) setState(() => _guestVideoReady = true);
      };

      pc.onIceCandidate = (RTCIceCandidate cand) {
        if (cand.candidate != null) {
          MobileApiService().sendLiveWebRtcIce(
            streamId: streamId,
            viewerId: viewerId,
            role: 'host',
            candidate: {
              'candidate': cand.candidate,
              'sdpMid': cand.sdpMid,
              'sdpMLineIndex': cand.sdpMLineIndex,
            },
          );
        }
      };

      await pc.setRemoteDescription(
        RTCSessionDescription(offer['sdp'].toString(), (offer['type'] ?? 'offer').toString()),
      );
      final answer = await pc.createAnswer();
      await pc.setLocalDescription(answer);

      await MobileApiService().sendLiveWebRtcAnswer(
        streamId: streamId,
        viewerId: viewerId,
        answer: {'sdp': answer.sdp, 'type': answer.type},
      );
    } catch (_) {
      _hostPeers.remove(viewerId);
    }
  }

  // ---- REAL-TIME STREAM SNAPSHOT & EVENT DISPATCH (GIFTS, LIKES, SHARES) ----

  void _applyServerComments(dynamic rawComments) {
    if (rawComments is! List) return;
    _comments
      ..clear()
      ..addAll(rawComments.whereType<Map>().map((c) => _LiveChatEntry(
            user: (c['user'] ?? 'Viewer').toString(),
            text: (c['text'] ?? '').toString(),
            isGift: c['is_gift'] == true,
          )));
  }

  void _applyStreamSnapshot(Map<String, dynamic> data) {
    if (!mounted) return;
    setState(() {
      _viewerCount = (data['viewer_count'] as num?)?.toInt() ?? _viewerCount;
      _likesCount = math.max(_likesCount, (data['likes_count'] as num?)?.toInt() ?? _likesCount);
      _sharesCount = math.max(_sharesCount, (data['shares_count'] as num?)?.toInt() ?? _sharesCount);
      _totalGiftCoins = math.max(_totalGiftCoins, (data['gift_coins'] as num?)?.toInt() ?? _totalGiftCoins);
      _roomMode = (data['room_mode'] ?? _roomMode).toString();
      _cohostMode = (data['cohost_mode'] ?? 'none').toString();
      _cohostEmail = (data['cohost_email'] ?? '').toString();
      _cohostName = (data['cohost_name'] ?? '').toString();
      _cohostAvatar = (data['cohost_avatar'] ?? '').toString();
      final rawCohosts = data['cohosts'];
      if (rawCohosts is List) {
        _cohosts = rawCohosts.whereType<Map>().map((m) => Map<String, dynamic>.from(m)).toList();
      } else if (_cohostEmail.isNotEmpty) {
        _cohosts = [
          {
            'email': _cohostEmail,
            'name': _cohostName,
            'avatar': _cohostAvatar,
            'points': (data['battle_guest_points'] as num?)?.toInt() ?? 0,
            'is_muted': false,
          }
        ];
      } else {
        _cohosts = [];
      }
      _battleHostPoints = (data['battle_host_points'] as num?)?.toInt() ?? 0;
      _battleGuestPoints = (data['battle_guest_points'] as num?)?.toInt() ?? 0;
      final endsIso = data['battle_ends_at']?.toString();
      _battleEndsAt = (endsIso != null && endsIso.isNotEmpty) ? DateTime.tryParse(endsIso)?.toLocal() : null;
      final rawReqs = data['guest_requests'];
      if (rawReqs is List) {
        _guestRequests = rawReqs.whereType<Map>().map((m) => Map<String, dynamic>.from(m)).toList();
      }
      if (_cohostMode == 'none' && _cohosts.isEmpty) {
        _guestVideoReady = false;
      }
      // Enforce host mute if I am on stage
      final myEmail = _settings.userEmail.toLowerCase();
      final mySeat = _cohosts.where((c) => (c['email'] ?? '').toString().toLowerCase() == myEmail).toList();
      final hostMutedMe = mySeat.isNotEmpty && mySeat.first['is_muted'] == true;
      if (hostMutedMe != _mutedByHost) {
        _mutedByHost = hostMutedMe;
        for (final t in _cohostCameraStream?.getAudioTracks() ?? const <MediaStreamTrack>[]) {
          t.enabled = !_mutedByHost && !_micMuted;
        }
      }
      _applyServerComments(data['comments']);
      if (data['is_active'] == false && _isViewerMode) {
        _streamEndedByHost = true;
      }
    });

    // If this viewer was just accepted onto the stage (Talk or Battle), open their camera & mic!
    if (_amIActiveCohost && !_cohostCameraStarted) {
      _startCohostCamera();
    } else if (!_amIActiveCohost && _cohostCameraStarted) {
      _stopCohostCamera();
    }

    final events = data['events'];
    if (events is List) {
      if (!_initialEventsSynced) {
        _seedInitialEventCursor(events);
        return;
      }
      for (final raw in events) {
        if (raw is! Map) continue;
        final eid = (raw['id'] as num?)?.toInt() ?? 0;
        if (eid <= _lastSeenEventId) continue;
        _lastSeenEventId = eid;

        final type = (raw['type'] ?? '').toString();
        final sender = (raw['user'] ?? 'Viewer').toString();
        final isOwnEvent = sender.toLowerCase() == _settings.userName.toLowerCase();

        if (type == 'gift') {
          if (!isOwnEvent) {
            final giftName = (raw['gift_name'] ?? 'Gift').toString();
            final giftEmoji = (raw['gift_emoji'] ?? '🎁').toString();
            final coins = (raw['coins'] as num?)?.toInt() ?? 10;
            final tier = (raw['tier'] ?? (coins >= 10000 ? 'mega' : (coins >= 1000 ? 'epic' : 'standard'))).toString();
            final matched = _gifts.where((g) => g.name.toLowerCase() == giftName.toLowerCase());
            final option = matched.isNotEmpty
                ? matched.first
                : _LiveGiftOption(
                    name: giftName,
                    emoji: giftEmoji,
                    coins: coins,
                    tier: tier,
                    subtitle: tier == 'mega' ? 'MEGA GIFT' : 'LIVE GIFT',
                    gradient: const [Color(0xFFA855F7), Color(0xFFEC4899)],
                  );
            _playGiftShowcase(option, sender);
          }
        } else if (type == 'like') {
          if (!isOwnEvent) {
            final cnt = ((raw['count'] as num?)?.toInt() ?? 1).clamp(1, 6);
            _spawnLikeParticles(burstCount: math.max(2, cnt));
          }
        } else if (type == 'share') {
          _showShareBanner('🚀 $sender shared the LIVE stream!');
        } else if (type == 'leave') {
          if (!isOwnEvent) {
            _showShareBanner('👋 $sender left the live');
          }
        }
      }
    }
  }

  void _showShareBanner(String text) {
    _shareBannerTimer?.cancel();
    if (!mounted) return;
    setState(() => _shareBannerText = text);
    _shareBannerTimer = Timer(const Duration(seconds: 4), () {
      if (mounted) setState(() => _shareBannerText = null);
    });
  }

  void _startSyncLoop() {
    _syncTimer?.cancel();
    _syncTimer = Timer.periodic(const Duration(seconds: 2), (_) async {
      final id = _streamId;
      if (id == null) return;
      final data = await MobileApiService().fetchLiveStreamDetail(id);
      if (data != null) _applyStreamSnapshot(data);
    });
    if (!_isViewerMode) {
      _heartbeatTimer?.cancel();
      _heartbeatTimer = Timer.periodic(const Duration(seconds: 15), (_) async {
        final id = _streamId;
        if (id == null) return;
        await MobileApiService().heartbeatLiveStream(id);
      });
    }
  }

  @override
  void dispose() {
    _syncTimer?.cancel();
    _heartbeatTimer?.cancel();
    _webrtcPollTimer?.cancel();
    _battleTickTimer?.cancel();
    _giftClearTimer?.cancel();
    _shareBannerTimer?.cancel();
    _centerHeartTimer?.cancel();
    _giftAnimCtrl.dispose();
    _megaSpinCtrl.dispose();
    for (final l in _floatingLikes) {
      l.controller.dispose();
    }
    if (_streamId != null) {
      if (_isViewerMode) {
        MobileApiService().leaveLiveStream(
          _streamId!,
          viewerName: _settings.userName,
          viewerEmail: _settings.userEmail,
        );
      } else if (_isLive) {
        MobileApiService().endLiveStream(_streamId!);
      }
    }
    _stopCohostCamera();
    _disposeWebRtc();
    _localRenderer.dispose();
    _remoteRenderer.dispose();
    _guestRenderer.dispose();
    _commentCtrl.dispose();
    _titleCtrl.dispose();
    super.dispose();
  }

  static const Map<String, dynamic> _aecAudioConstraints = {
    'echoCancellation': true,
    'noiseSuppression': true,
    'autoGainControl': true,
    'googEchoCancellation': true,
    'googEchoCancellation2': true,
    'googDAEchoCancellation': true,
    'googNoiseSuppression': true,
    'googNoiseSuppression2': true,
    'googAutoGainControl': true,
    'googAutoGainControl2': true,
    'googHighpassFilter': true,
    'googTypingNoiseDetection': true,
  };

  Future<void> _configureAntiEchoAudio({bool speakerOn = true}) async {
    try {
      await Helper.setAndroidAudioConfiguration(
        AndroidAudioConfiguration(
          androidAudioMode: AndroidAudioMode.inCommunication,
          androidAudioFocusMode: AndroidAudioFocusMode.gainTransient,
          androidAudioStreamType: AndroidAudioStreamType.voiceCall,
          androidAudioAttributesUsageType: AndroidAudioAttributesUsageType.voiceCommunication,
          androidAudioAttributesContentType: AndroidAudioAttributesContentType.speech,
        ),
      );
      await Helper.setSpeakerphoneOn(speakerOn);
    } catch (_) {}
  }

  Future<void> _startCohostCamera() async {
    _cohostCameraStarted = true;
    try {
      await [Permission.camera, Permission.microphone].request();
      await _configureAntiEchoAudio(speakerOn: true);
      final stream = await navigator.mediaDevices.getUserMedia({
        'audio': _aecAudioConstraints,
        'video': _roomMode == 'voice_stage'
            ? false
            : {'facingMode': 'user', 'width': {'ideal': 480}, 'height': {'ideal': 640}},
      });
      _cohostCameraStream = stream;
      _localRenderer.srcObject = stream;
      // Re-negotiate viewer PeerConnection with sendrecv so Host receives co-host's camera + voice!
      if (_streamId != null) {
        await _reconnectViewerAsBidirectional(_streamId!, stream);
      }
      if (mounted) setState(() {});
    } catch (_) {}
  }

  Future<void> _reconnectViewerAsBidirectional(int streamId, MediaStream camStream) async {
    try {
      _webrtcPollTimer?.cancel();
      await _viewerPc?.close();
      _viewerPc = null;
      _viewerRemoteDescSet = false;
      _processedHostIceForViewer = 0;
      _pendingHostIceForViewer.clear();

      final viewerId = 'cohost_${DateTime.now().millisecondsSinceEpoch}_${_rng.nextInt(9999)}';
      _viewerPeerId = viewerId;
      final pc = await createPeerConnection(_iceConfig);
      _viewerPc = pc;

      for (final track in camStream.getTracks()) {
        await pc.addTrack(track, camStream);
      }

      pc.onTrack = (RTCTrackEvent event) {
        if (event.streams.isNotEmpty) {
          _remoteRenderer.srcObject = event.streams.first;
          if (mounted) setState(() => _remoteVideoReady = true);
        }
      };
      pc.onAddStream = (MediaStream stream) {
        _remoteRenderer.srcObject = stream;
        if (mounted) setState(() => _remoteVideoReady = true);
      };
      pc.onIceCandidate = (RTCIceCandidate cand) {
        if (cand.candidate != null && _viewerPeerId != null) {
          MobileApiService().sendLiveWebRtcIce(
            streamId: streamId,
            viewerId: _viewerPeerId!,
            role: 'viewer',
            candidate: {
              'candidate': cand.candidate,
              'sdpMid': cand.sdpMid,
              'sdpMLineIndex': cand.sdpMLineIndex,
            },
          );
        }
      };

      final offer = await pc.createOffer({
        'offerToReceiveAudio': true,
        'offerToReceiveVideo': true,
      });
      await pc.setLocalDescription(offer);

      await MobileApiService().sendLiveWebRtcOffer(
        streamId: streamId,
        viewerId: viewerId,
        viewerEmail: _settings.userEmail,
        viewerName: _settings.userName.isNotEmpty ? _settings.userName : 'Co-Host',
        offer: {'sdp': offer.sdp, 'type': offer.type},
      );

      _webrtcPollTimer = Timer.periodic(const Duration(milliseconds: 1500), (_) async {
        if (!mounted || _viewerPc == null || _viewerPeerId == null) return;
        final peer = await MobileApiService().fetchLiveWebRtcPeerDetail(streamId, _viewerPeerId!);
        if (peer == null || !mounted) return;
        final answer = peer['answer'];
        if (!_viewerRemoteDescSet && answer is Map && answer['sdp'] != null) {
          try {
            await _viewerPc!.setRemoteDescription(
              RTCSessionDescription(answer['sdp'].toString(), (answer['type'] ?? 'answer').toString()),
            );
            _viewerRemoteDescSet = true;
            for (final c in _pendingHostIceForViewer) {
              await _viewerPc!.addCandidate(c);
            }
            _pendingHostIceForViewer.clear();
          } catch (_) {}
        }
        final hostCands = peer['host_candidates'];
        if (hostCands is List && hostCands.length > _processedHostIceForViewer) {
          for (int i = _processedHostIceForViewer; i < hostCands.length; i++) {
            final raw = hostCands[i];
            if (raw is Map && raw['candidate'] != null) {
              final cand = RTCIceCandidate(
                raw['candidate'].toString(),
                raw['sdpMid']?.toString(),
                (raw['sdpMLineIndex'] as num?)?.toInt(),
              );
              if (_viewerRemoteDescSet) {
                try {
                  await _viewerPc!.addCandidate(cand);
                } catch (_) {}
              } else {
                _pendingHostIceForViewer.add(cand);
              }
            }
          }
          _processedHostIceForViewer = hostCands.length;
        }
      });
    } catch (_) {}
  }

  Future<void> _stopCohostCamera() async {
    _cohostCameraStarted = false;
    try {
      for (final t in _cohostCameraStream?.getTracks() ?? const <MediaStreamTrack>[]) {
        await t.stop();
      }
      await _cohostCameraStream?.dispose();
    } catch (_) {}
    _cohostCameraStream = null;
  }

  Future<void> _requestStage(String mode) async {
    if (_streamId == null || _settings.userEmail.isEmpty) return;
    setState(() => _myRequestSent = true);
    final updated = await MobileApiService().requestLiveGuest(
      streamId: _streamId!,
      email: _settings.userEmail,
      name: _settings.userName,
      avatar: _settings.userAvatarUrl,
      mode: mode,
    );
    if (mounted) {
      if (updated != null) _applyStreamSnapshot(updated);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            mode == 'battle'
                ? '⚔️ PK Battle request sent to $_hostName!'
                : '🎙️ Request to come up and talk sent to $_hostName!',
          ),
          backgroundColor: mode == 'battle' ? Colors.redAccent : AppColors.primary,
        ),
      );
    }
  }

  Future<void> _respondGuest({
    required String action,
    String guestEmail = '',
    String guestName = '',
    String guestAvatar = '',
    String mode = 'talk',
    bool? muted,
    String? roomMode,
  }) async {
    if (_streamId == null) return;
    final updated = await MobileApiService().respondLiveGuest(
      streamId: _streamId!,
      action: action,
      guestEmail: guestEmail,
      guestName: guestName,
      guestAvatar: guestAvatar,
      mode: mode,
      muted: muted,
      roomMode: roomMode,
    );
    if (mounted && updated != null) {
      _applyStreamSnapshot(updated);
    }
  }

  void _openManageGuestsSheet() {
    final allUsers = _chatRepo.activeArtisans;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1B212E),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => SafeArea(
        child: SizedBox(
          height: MediaQuery.of(ctx).size.height * 0.72,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(4)),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Icon(Icons.groups_rounded, color: Color(0xFF38BDF8), size: 22),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _roomMode == 'voice_stage'
                            ? 'Voice Group Stage (${1 + _cohosts.length}/8)'
                            : '4-Player Live & PK (${1 + _cohosts.length}/4)',
                        style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w900),
                      ),
                    ),
                    if (_cohosts.isNotEmpty && _roomMode != 'voice_stage' && _cohostMode != 'battle')
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.redAccent,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          minimumSize: Size.zero,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: () {
                          Navigator.pop(ctx);
                          _respondGuest(action: 'start_battle');
                        },
                        child: const Text('Start PK ⚔️', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900)),
                      ),
                    if (_cohosts.isNotEmpty)
                      TextButton(
                        onPressed: () {
                          Navigator.pop(ctx);
                          _respondGuest(action: 'remove');
                        },
                        child: const Text(
                          'Clear All',
                          style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.w900, fontSize: 11.5),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                // Live Room Mode Switcher
                Row(
                  children: [
                    _buildModeTogglePill(ctx, '📹 Video', 'video'),
                    const SizedBox(width: 6),
                    _buildModeTogglePill(ctx, '🎮 4-Player', 'multiplayer'),
                    const SizedBox(width: 6),
                    _buildModeTogglePill(ctx, '🎙️ Voice Call', 'voice_stage'),
                  ],
                ),
                const SizedBox(height: 12),
                if (_cohosts.isNotEmpty) ...[
                  Text(
                    'ON STAGE NOW (${_cohosts.length}) · TAP MIC TO MUTE/UNMUTE',
                    style: const TextStyle(color: Color(0xFF34D399), fontSize: 10.5, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 6),
                  ..._cohosts.map((g) {
                    final gEmail = (g['email'] ?? '').toString();
                    final gName = (g['name'] ?? 'Guest').toString();
                    final gAvatar = (g['avatar'] ?? '').toString();
                    final gMuted = g['is_muted'] == true;
                    return Container(
                      margin: const EdgeInsets.only(bottom: 6),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      decoration: BoxDecoration(
                        color: const Color(0xFF232B3B),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: gMuted ? Colors.redAccent.withValues(alpha: 0.6) : AppColors.fbGreen.withValues(alpha: 0.5),
                        ),
                      ),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 16,
                            backgroundColor: AppColors.primary,
                            backgroundImage: gAvatar.startsWith('http') ? appImageProvider(gAvatar) : null,
                            child: !gAvatar.startsWith('http')
                                ? Text(gName.isNotEmpty ? gName[0].toUpperCase() : 'G', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12))
                                : null,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(gName, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12.5)),
                                Text(
                                  gMuted ? '🔇 Muted by Host' : '🎙️ Live on Stage',
                                  style: TextStyle(color: gMuted ? Colors.redAccent : const Color(0xFF34D399), fontSize: 10.5, fontWeight: FontWeight.w700),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: gMuted ? 'Unmute Speaker' : 'Mute Speaker',
                            icon: Icon(
                              gMuted ? Icons.mic_off_rounded : Icons.mic_rounded,
                              color: gMuted ? Colors.redAccent : const Color(0xFF34D399),
                              size: 20,
                            ),
                            onPressed: () {
                              Navigator.pop(ctx);
                              _respondGuest(action: 'mute', guestEmail: gEmail, muted: !gMuted);
                            },
                          ),
                          IconButton(
                            tooltip: 'Remove from Stage',
                            icon: const Icon(Icons.person_remove_rounded, color: Colors.white60, size: 19),
                            onPressed: () {
                              Navigator.pop(ctx);
                              _respondGuest(action: 'remove', guestEmail: gEmail);
                            },
                          ),
                        ],
                      ),
                    );
                  }),
                  const SizedBox(height: 10),
                ],
                if (_guestRequests.isNotEmpty) ...[
                  Text(
                    'PENDING REQUESTS (${_guestRequests.length})',
                    style: const TextStyle(color: Colors.white60, fontSize: 11, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 8),
                  ..._guestRequests.map((req) {
                    final rEmail = (req['email'] ?? '').toString();
                    final rName = (req['name'] ?? 'Viewer').toString();
                    final rAvatar = (req['avatar'] ?? '').toString();
                    final rMode = (req['mode'] ?? 'talk').toString();
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: const Color(0xFF232B3B),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: rMode == 'battle' ? Colors.redAccent.withValues(alpha: 0.6) : AppColors.primaryAccent.withValues(alpha: 0.5),
                        ),
                      ),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 18,
                            backgroundColor: AppColors.primary,
                            backgroundImage: rAvatar.startsWith('http') ? appImageProvider(rAvatar) : null,
                            child: !rAvatar.startsWith('http')
                                ? Text(rName.isNotEmpty ? rName[0].toUpperCase() : 'V', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold))
                                : null,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(rName, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13)),
                                Text(
                                  rMode == 'battle' ? '⚔️ Wants PK Battle' : '🎙️ Wants to Talk (No Battle)',
                                  style: TextStyle(
                                    color: rMode == 'battle' ? Colors.redAccent : const Color(0xFF34D399),
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          TextButton(
                            onPressed: () {
                              Navigator.pop(ctx);
                              _respondGuest(action: 'decline', guestEmail: rEmail);
                            },
                            child: const Text('Decline', style: TextStyle(color: Colors.white54, fontSize: 11.5)),
                          ),
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: rMode == 'battle' ? Colors.redAccent : AppColors.fbGreen,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              minimumSize: Size.zero,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                            onPressed: () {
                              Navigator.pop(ctx);
                              _respondGuest(
                                action: 'accept',
                                guestEmail: rEmail,
                                guestName: rName,
                                guestAvatar: rAvatar,
                                mode: rMode,
                              );
                            },
                            child: Text(rMode == 'battle' ? 'Battle ⚔️' : 'Bring Up', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w900)),
                          ),
                        ],
                      ),
                    );
                  }),
                  const SizedBox(height: 12),
                ],
                const Text(
                  'BRING UP A USER (TALK OR PK BATTLE)',
                  style: TextStyle(color: Colors.white60, fontSize: 11, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: allUsers.isEmpty
                      ? const Center(
                          child: Text(
                            'Viewers can tap "Talk 🎙️" or "Battle ⚔️" on your stream to request joining!',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.white54, fontSize: 12.5),
                          ),
                        )
                      : ListView.builder(
                          itemCount: allUsers.length,
                          itemBuilder: (_, idx) {
                            final u = allUsers[idx];
                            return Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.06),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Row(
                                children: [
                                  CircleAvatar(
                                    radius: 17,
                                    backgroundColor: AppColors.primary,
                                    backgroundImage: (u.avatar != null && u.avatar!.startsWith('http')) ? appImageProvider(u.avatar!) : null,
                                    child: (u.avatar == null || !u.avatar!.startsWith('http'))
                                        ? Text(u.name.isNotEmpty ? u.name[0].toUpperCase() : 'U', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold))
                                        : null,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(u.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w800)),
                                        Text(u.presenceLabel, style: TextStyle(color: u.isTrulyOnline ? AppColors.fbGreen : Colors.white54, fontSize: 10.5)),
                                      ],
                                    ),
                                  ),
                                  ElevatedButton(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: AppColors.primary,
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                                      minimumSize: Size.zero,
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                    ),
                                    onPressed: () {
                                      Navigator.pop(ctx);
                                      _respondGuest(
                                        action: 'invite',
                                        guestEmail: u.email,
                                        guestName: u.name,
                                        guestAvatar: u.avatar ?? '',
                                        mode: 'talk',
                                      );
                                    },
                                    child: const Text('🎙️ Talk', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
                                  ),
                                  const SizedBox(width: 6),
                                  ElevatedButton(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.redAccent,
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                                      minimumSize: Size.zero,
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                    ),
                                    onPressed: () {
                                      Navigator.pop(ctx);
                                      _respondGuest(
                                        action: 'invite',
                                        guestEmail: u.email,
                                        guestName: u.name,
                                        guestAvatar: u.avatar ?? '',
                                        mode: 'battle',
                                      );
                                    },
                                    child: const Text('⚔️ Battle', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
                                  ),
                                ],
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
    );
  }

  String _formatBattleCountdown() {
    if (_battleEndsAt == null) return '03:00';
    final rem = _battleEndsAt!.difference(DateTime.now());
    if (rem.isNegative || rem.inSeconds <= 0) return 'TIME UP';
    final m = (rem.inSeconds ~/ 60).toString().padLeft(2, '0');
    final s = (rem.inSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  Future<void> _disposeWebRtc() async {
    try {
      await _viewerPc?.close();
    } catch (_) {}
    _viewerPc = null;
    for (final conn in _hostPeers.values) {
      try {
        await conn.pc.close();
      } catch (_) {}
    }
    _hostPeers.clear();
    await _stopMedia();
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
    if (_isStarting) return;
    setState(() => _isStarting = true);
    final title = _titleCtrl.text.trim().isNotEmpty ? _titleCtrl.text.trim() : 'Live Fix & Q&A';

    try {
      if (_roomMode == 'voice_stage') {
        await [Permission.microphone].request();
        await _configureAntiEchoAudio(speakerOn: true);
        final stream = await navigator.mediaDevices.getUserMedia({
          'audio': _aecAudioConstraints,
          'video': false,
        });
        _localStream = stream;
        _camOff = true;
      } else {
        await [Permission.camera, Permission.microphone].request();
        await _configureAntiEchoAudio(speakerOn: true);
        final stream = await navigator.mediaDevices.getUserMedia({
          'audio': _aecAudioConstraints,
          'video': {
            'facingMode': 'user',
            'width': {'ideal': 720},
            'height': {'ideal': 1280},
            'frameRate': {'ideal': 24},
          },
        });
        _localStream = stream;
        _localRenderer.srcObject = stream;
      }
    } catch (_) {
      // Allow live studio even if camera permission is declined
    }

    int notifiedCount = 0;
    if (_settings.userEmail.isNotEmpty) {
      final res = await MobileApiService().startLiveStream(
        hostEmail: _settings.userEmail,
        hostName: _settings.userName,
        hostAvatar: _settings.userAvatarUrl,
        hostRole: _settings.userRole,
        hostTrade: _settings.userTrade,
        hostCity: _settings.userCity,
        title: title,
        fixerGroup: _fixerGroup,
        roomMode: _roomMode,
      );
      if (res['success'] == true && res['stream'] is Map<String, dynamic>) {
        final s = res['stream'] as Map<String, dynamic>;
        _streamId = (s['id'] as num?)?.toInt();
        notifiedCount = (res['notified_count'] as num?)?.toInt() ?? 0;
        _initialEventsSynced = true;
      }
    }

    if (!mounted) return;
    setState(() {
      _isStarting = false;
      _streamTitle = title;
      _hostName = _settings.userName;
      _hostAvatar = _settings.userAvatarUrl;
      _isLive = true;
      _viewerCount = 1;
      _comments.add(_LiveChatEntry(
        user: 'LocalFix Live',
        text: notifiedCount > 0
            ? 'You are LIVE! Notified $notifiedCount user(s), followers & team!'
            : 'Broadcast started! Viewers can see your camera, send likes, shares & Mega Gifts!',
      ));
    });
    if (_streamId != null) {
      _startSyncLoop();
      _startHostWebRtcLoop(_streamId!);
    }
  }

  Future<void> _switchCamera() async {
    final videoTracks = _localStream?.getVideoTracks() ?? const <MediaStreamTrack>[];
    if (videoTracks.isNotEmpty) {
      try {
        await Helper.switchCamera(videoTracks.first);
      } catch (_) {}
    }
  }

  Future<void> _endLive() async {
    _syncTimer?.cancel();
    _heartbeatTimer?.cancel();
    _webrtcPollTimer?.cancel();
    final id = _streamId;
    _streamId = null;
    if (id != null) {
      if (_isViewerMode) {
        await MobileApiService().leaveLiveStream(
          id,
          viewerName: _settings.userName,
          viewerEmail: _settings.userEmail,
        );
      } else {
        await MobileApiService().endLiveStream(id);
      }
    }
    await _disposeWebRtc();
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
    if (_streamId != null) {
      MobileApiService().interactLiveStream(
        _streamId!,
        action: 'comment',
        userName: _settings.userName,
        text: text,
      );
    }
  }

  Future<void> _shareStream() async {
    HapticFeedback.lightImpact();
    final hostLabel = _hostName.isNotEmpty ? _hostName : _settings.userName;
    final users = await _chatRepo.refreshRealUsers();
    if (!mounted) return;
    final myEmail = _settings.userEmail.toLowerCase();
    final hostEmail = (_isViewerMode ? (widget.watchingStream?['host_email'] ?? '') : _settings.userEmail).toString().toLowerCase();
    final onStageEmails = _cohosts.map((c) => (c['email'] ?? '').toString().toLowerCase()).toSet()
      ..add(hostEmail)
      ..add(myEmail);

    // Online users on the app who are NOT already hosting/on stage in this live!
    final onlineNotHere = users
        .where((u) => u.isTrulyOnline && !onStageEmails.contains(u.email.toLowerCase()))
        .toList();
    final otherUsers = users
        .where((u) => !u.isTrulyOnline && !onStageEmails.contains(u.email.toLowerCase()))
        .take(10)
        .toList();
    final invitedEmails = <String>{};

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1B212E),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => SafeArea(
          child: SizedBox(
            height: MediaQuery.of(ctx).size.height * 0.62,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(4)),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      const Icon(Icons.share_rounded, color: Color(0xFF34D399), size: 22),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'Share Live to Online Users',
                          style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w900),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: 'Watch $hostLabel LIVE on LocalFix: "$_streamTitle"'));
                          setState(() => _sharesCount += 1);
                          if (_streamId != null) {
                            MobileApiService().interactLiveStream(
                              _streamId!,
                              action: 'share',
                              userName: _settings.userName,
                            );
                          }
                          Navigator.pop(ctx);
                          _showShareBanner('🚀 Live link copied & shared!');
                        },
                        icon: const Icon(Icons.copy_rounded, size: 15, color: Color(0xFF38BDF8)),
                        label: const Text('Copy Link', style: TextStyle(color: Color(0xFF38BDF8), fontSize: 11.5, fontWeight: FontWeight.w800)),
                      ),
                    ],
                  ),
                  Text(
                    onlineNotHere.isNotEmpty
                        ? '${onlineNotHere.length} online user(s) on LocalFix right now (not in this live)'
                        : 'Invite LocalFix users directly — they get an instant Live alert & chat invite!',
                    style: const TextStyle(color: Colors.white60, fontSize: 11.5),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: (onlineNotHere.isEmpty && otherUsers.isEmpty)
                        ? const Center(
                            child: Text(
                              'No other online users found right now. Tap Copy Link above to share anywhere!',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: Colors.white54, fontSize: 12.5),
                            ),
                          )
                        : ListView(
                            children: [
                              for (final u in [...onlineNotHere, ...otherUsers])
                                Container(
                                  margin: const EdgeInsets.only(bottom: 8),
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.06),
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: u.isTrulyOnline
                                          ? AppColors.fbGreen.withValues(alpha: 0.4)
                                          : Colors.white12,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Stack(
                                        children: [
                                          CircleAvatar(
                                            radius: 18,
                                            backgroundColor: AppColors.primary,
                                            backgroundImage: (u.avatar != null && u.avatar!.startsWith('http'))
                                                ? appImageProvider(u.avatar!)
                                                : null,
                                            child: (u.avatar == null || !u.avatar!.startsWith('http'))
                                                ? Text(u.name.isNotEmpty ? u.name[0].toUpperCase() : 'U', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold))
                                                : null,
                                          ),
                                          if (u.isTrulyOnline)
                                            Positioned(
                                              right: 0,
                                              bottom: 0,
                                              child: Container(
                                                width: 10,
                                                height: 10,
                                                decoration: BoxDecoration(
                                                  color: AppColors.fbGreen,
                                                  shape: BoxShape.circle,
                                                  border: Border.all(color: const Color(0xFF1B212E), width: 1.5),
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
                                            Text(u.name, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w800)),
                                            Text(
                                              u.isTrulyOnline ? '● Online now · ${u.role}' : u.role,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                color: u.isTrulyOnline ? const Color(0xFF34D399) : Colors.white54,
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      ElevatedButton(
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: invitedEmails.contains(u.email.toLowerCase())
                                              ? Colors.white12
                                              : AppColors.primary,
                                          foregroundColor: Colors.white,
                                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                          minimumSize: Size.zero,
                                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                        ),
                                        onPressed: invitedEmails.contains(u.email.toLowerCase())
                                            ? null
                                            : () async {
                                                setSheetState(() => invitedEmails.add(u.email.toLowerCase()));
                                                setState(() => _sharesCount += 1);
                                                if (_streamId != null) {
                                                  await MobileApiService().inviteOnlineToLive(
                                                    streamId: _streamId!,
                                                    senderEmail: _settings.userEmail,
                                                    senderName: _settings.userName,
                                                    targetEmail: u.email,
                                                    targetName: u.name,
                                                  );
                                                }
                                                if (mounted) {
                                                  _showShareBanner('🚀 Invited ${u.name} to join LIVE!');
                                                }
                                              },
                                        child: Text(
                                          invitedEmails.contains(u.email.toLowerCase()) ? 'Sent ✓' : 'Invite',
                                          style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w900),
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
            ),
          ),
        ),
      ),
    );
  }

  void _triggerLike({bool fromDoubleTap = false}) {
    HapticFeedback.selectionClick();
    setState(() {
      _likesCount += 1;
      if (fromDoubleTap) {
        _showCenterHeart = true;
      }
    });
    if (_streamId != null) {
      MobileApiService().interactLiveStream(
        _streamId!,
        action: 'like',
        userName: _settings.userName,
        count: 1,
      );
    }

    if (fromDoubleTap) {
      _centerHeartTimer?.cancel();
      _centerHeartTimer = Timer(const Duration(milliseconds: 650), () {
        if (mounted) setState(() => _showCenterHeart = false);
      });
    }

    _spawnLikeParticles(burstCount: fromDoubleTap ? 5 : 3);
  }

  void _spawnLikeParticles({int burstCount = 3}) {
    for (int i = 0; i < burstCount; i++) {
      Future.delayed(Duration(milliseconds: i * 90), () {
        if (!mounted) return;
        final ctrl = AnimationController(
          vsync: this,
          duration: Duration(milliseconds: 1400 + _rng.nextInt(450)),
        );
        final particle = _FloatingLike(
          id: ++_likeIdSeq,
          emoji: _likeEmojis[_rng.nextInt(_likeEmojis.length)],
          horizontalSeed: (_rng.nextDouble() - 0.5) * 75,
          scale: 0.9 + _rng.nextDouble() * 0.6,
          controller: ctrl,
        );
        setState(() {
          if (_floatingLikes.length > 26) {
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

  void _playGiftShowcase(_LiveGiftOption gift, String senderName) {
    _giftClearTimer?.cancel();
    HapticFeedback.heavyImpact();
    // Play energetic synthesized sound effect matched to the gift!
    GiftSoundService().playForGift(gift.name, tier: gift.tier);

    final nextCombo = (_activeGift != null && _activeGift!.name == gift.name && _activeGiftSender == senderName)
        ? _activeGiftCombo + 1
        : 1;

    setState(() {
      _activeGift = gift;
      _activeGiftSender = senderName;
      _activeGiftCombo = nextCombo;
    });

    _giftAnimCtrl.repeat(reverse: true);
    _megaSpinCtrl.repeat();

    final durationMs = gift.tier == 'mega' ? 5400 : (gift.tier == 'epic' ? 4600 : 3800);
    _giftClearTimer = Timer(Duration(milliseconds: durationMs), () {
      if (!mounted) return;
      _giftAnimCtrl.stop();
      _megaSpinCtrl.stop();
      setState(() => _activeGift = null);
    });
  }

  bool get _isStreamerHost {
    if (widget.watchingStream == null) return true;
    final hostEmail = (widget.watchingStream?['host_email'] ?? '').toString().trim().toLowerCase();
    final myEmail = _settings.userEmail.trim().toLowerCase();
    return hostEmail.isNotEmpty && myEmail.isNotEmpty && hostEmail == myEmail;
  }

  Future<void> _sendGift(_LiveGiftOption gift) async {
    if (_isStreamerHost) {
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Streamers cannot send gifts to themselves.'),
          backgroundColor: AppColors.fbLoveRed,
        ),
      );
      return;
    }
    Navigator.pop(context);

    if (_streamId == null || _settings.userEmail.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please log in and join an active Live stream to send gifts.'),
          backgroundColor: AppColors.fbLoveRed,
        ),
      );
      return;
    }

    final res = await MobileApiService().interactLiveStream(
      _streamId!,
      action: 'gift',
      userName: _settings.userName,
      userEmail: _settings.userEmail,
      giftName: gift.name,
      giftEmoji: gift.emoji,
      coins: gift.coins,
      tier: gift.tier,
      target: (_cohostMode == 'battle' || _cohosts.isNotEmpty) ? _giftTarget : 'host',
    );
    if (!mounted) return;
    if (res == null || res['insufficient_coins'] == true || res['success'] == false) {
      final bal = (res?['wallet_coins'] as num?)?.toInt() ?? 0;
      final errMsg = (res?['error'] ?? 'Not enough coins ($bal available, need ${gift.coins}). Buy Coins to send gifts!').toString();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(errMsg),
          backgroundColor: AppColors.fbOrange,
        ),
      );
      _openBuyCoinsSheet();
      return;
    }

    setState(() {
      _totalGiftCoins += gift.coins;
      _comments.add(_LiveChatEntry(
        user: _settings.userName,
        text: 'sent ${gift.emoji} ${gift.name} (${gift.coins} coins)!',
        isGift: true,
      ));
    });

    _playGiftShowcase(gift, _settings.userName);
  }

  Future<void> _openGiftSheet() async {
    if (_isStreamerHost) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Streamers cannot send gifts to themselves. Viewers can send you gifts!'),
          backgroundColor: AppColors.fbLoveRed,
        ),
      );
      return;
    }
    int myWalletCoins = 0;
    if (_settings.userEmail.isNotEmpty) {
      final w = await MobileApiService().fetchWallet(email: _settings.userEmail);
      myWalletCoins = (w['wallet_coins'] as num?)?.toInt() ?? 0;
    }
    if (!mounted) return;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1B212E),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => SafeArea(
          child: SizedBox(
            height: MediaQuery.of(ctx).size.height * 0.68,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(4)),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      const Icon(Icons.card_giftcard_rounded, color: Color(0xFFF59E0B), size: 22),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Send a Live Gift',
                              style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w900),
                            ),
                            Text(
                              'My Balance: 🪙 $myWalletCoins coins',
                              style: TextStyle(
                                color: myWalletCoins > 0 ? const Color(0xFF6EE7B7) : const Color(0xFFFCA5A5),
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                      GestureDetector(
                        onTap: () {
                          Navigator.pop(ctx);
                          _openBuyCoinsSheet();
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: AppColors.fbOrange,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Text(
                            '🪙 Buy Coins',
                            style: TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w900),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (_cohosts.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          GestureDetector(
                            onTap: () {
                              setState(() => _giftTarget = 'host');
                              setSheetState(() {});
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              decoration: BoxDecoration(
                                color: _giftTarget == 'host' ? AppColors.primary : Colors.white10,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                '👑 ${_hostName.isNotEmpty ? _hostName : "Host"}',
                                style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w800),
                              ),
                            ),
                          ),
                          ..._cohosts.map((g) {
                            final gEmail = (g['email'] ?? '').toString().toLowerCase();
                            final gName = (g['name'] ?? 'Player').toString();
                            final selected = _giftTarget == gEmail || (_giftTarget == 'guest' && _cohosts.first == g);
                            return Padding(
                              padding: const EdgeInsets.only(left: 8),
                              child: GestureDetector(
                                onTap: () {
                                  setState(() => _giftTarget = gEmail);
                                  setSheetState(() {});
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                  decoration: BoxDecoration(
                                    color: selected ? Colors.redAccent : Colors.white10,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    '🎮 $gName',
                                    style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w800),
                                  ),
                                ),
                              ),
                            );
                          }),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  Expanded(
                    child: GridView.builder(
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 4,
                        mainAxisSpacing: 10,
                        crossAxisSpacing: 8,
                        childAspectRatio: 0.78,
                      ),
                      itemCount: _gifts.length,
                      itemBuilder: (_, idx) {
                        final g = _gifts[idx];
                        final isMega = g.tier == 'mega';
                        final isEpic = g.tier == 'epic';
                        return GestureDetector(
                          onTap: () {
                            if (myWalletCoins < g.coins) {
                              Navigator.pop(ctx);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('You have $myWalletCoins coins (need ${g.coins} for ${g.name}). Buy Coins to send!'),
                                  backgroundColor: AppColors.fbOrange,
                                ),
                              );
                              _openBuyCoinsSheet();
                              return;
                            }
                            _sendGift(g);
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  g.gradient.first.withValues(alpha: isMega ? 0.42 : 0.24),
                                  g.gradient.last.withValues(alpha: isMega ? 0.25 : 0.12),
                                ],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: isMega
                                    ? const Color(0xFFFDE047)
                                    : (isEpic ? g.gradient.first : g.gradient.first.withValues(alpha: 0.5)),
                                width: isMega ? 1.5 : 1,
                              ),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                if (isMega || isEpic)
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                    decoration: BoxDecoration(
                                      color: isMega ? const Color(0xFFF59E0B) : AppColors.primary,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      isMega ? 'MEGA' : 'EPIC',
                                      style: const TextStyle(color: Colors.white, fontSize: 7.5, fontWeight: FontWeight.w900),
                                    ),
                                  ),
                                Text(g.emoji, style: TextStyle(fontSize: isMega ? 28 : 24)),
                                const SizedBox(height: 3),
                                Text(
                                  g.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800),
                                ),
                                Text(
                                  '🪙 ${g.coins}',
                                  style: const TextStyle(color: Color(0xFFFBBF24), fontSize: 9.5, fontWeight: FontWeight.w800),
                                ),
                                Text(
                                  _settings.formatLocalAmount(g.coins * 0.01),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(color: Colors.white70, fontSize: 8.5, fontWeight: FontWeight.w700),
                                ),
                              ],
                            ),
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

  @override
  Widget build(BuildContext context) {
    if (!_isLive) {
      return Scaffold(
        backgroundColor: const Color(0xFF12161F),
        appBar: AppBar(
          backgroundColor: const Color(0xFF1B212E),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 19),
            onPressed: widget.onBack,
          ),
          title: const Row(
            children: [
              Icon(Icons.sensors_rounded, color: Colors.redAccent, size: 22),
              SizedBox(width: 8),
              Text('LocalFix Live Studio', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 17)),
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
                'Stream your live camera & voice worldwide like TikTok! Followers, team members, and LocalFix users will be notified instantly.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white70, fontSize: 13, height: 1.4),
              ),
              const SizedBox(height: 14),
              // Live Room Mode Selector: Solo Live | Joint Video Call (4P) | Voice Group Call
              Row(
                children: [
                  _buildPreLiveModeCard('📹', 'Solo Live', '1-on-1 / Video', 'video'),
                  const SizedBox(width: 8),
                  _buildPreLiveModeCard('🎥', 'Joint Video', 'Up to 4 Players', 'multiplayer'),
                  const SizedBox(width: 8),
                  _buildPreLiveModeCard('🎙️', 'Voice Call', 'Group Audio Stage', 'voice_stage'),
                ],
              ),
              const SizedBox(height: 12),
              // Different Groups of Fixers selector
              SizedBox(
                height: 36,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _fixerGroups.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 6),
                  itemBuilder: (_, idx) {
                    final grp = _fixerGroups[idx];
                    final selected = _fixerGroup == grp;
                    return GestureDetector(
                      onTap: () => setState(() => _fixerGroup = grp),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                        decoration: BoxDecoration(
                          color: selected ? AppColors.primary : const Color(0xFF1B212E),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: selected ? const Color(0xFF38BDF8) : Colors.white12,
                          ),
                        ),
                        child: Text(
                          grp,
                          style: TextStyle(
                            color: selected ? Colors.white : Colors.white70,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _titleCtrl,
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                decoration: InputDecoration(
                  labelText: _roomMode == 'voice_stage'
                      ? 'Voice Group Call Topic'
                      : (_roomMode == 'multiplayer' ? '4-Player Live Title' : 'Live Stream Title'),
                  labelStyle: const TextStyle(color: Colors.white70),
                  filled: true,
                  fillColor: const Color(0xFF1B212E),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _roomMode == 'voice_stage' ? AppColors.primary : Colors.redAccent,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                  icon: _isStarting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                        )
                      : Icon(_roomMode == 'voice_stage' ? Icons.mic_rounded : Icons.sensors_rounded, color: Colors.white),
                  label: Text(
                    _isStarting
                        ? 'Starting Live Room...'
                        : (_roomMode == 'voice_stage'
                            ? 'Start Voice Group Call'
                            : (_roomMode == 'multiplayer' ? 'Start 4-Player Live' : 'Start Live Broadcast')),
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
                  ),
                  onPressed: _isStarting ? null : _startLive,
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
            // 1. LIVE VIDEO / MULTIPLAYER / VOICE STAGE LAYER
            if (_roomMode == 'voice_stage' && !_streamEndedByHost)
              _buildVoiceGroupCallStage()
            else if ((_roomMode == 'multiplayer' || _cohosts.length >= 2) && !_streamEndedByHost)
              _build4PlayerGridStage()
            else if (_cohostMode == 'battle' && !_streamEndedByHost)
              _buildPkBattleSplitScreen()
            else if (!_isViewerMode && _localStream != null && !_camOff)
              RTCVideoView(
                _localRenderer,
                objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
                mirror: true,
              )
            else if (_isViewerMode && _remoteVideoReady && !_streamEndedByHost)
              RTCVideoView(
                _remoteRenderer,
                objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
              )
            else
              Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(0xFF162438), Color(0xFF1B212E), Colors.black],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                ),
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_isViewerMode && _hostAvatar.startsWith('http'))
                          Container(
                            padding: const EdgeInsets.all(3),
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(colors: [Colors.redAccent, Color(0xFF38BDF8)]),
                            ),
                            child: CircleAvatar(
                              radius: 46,
                              backgroundColor: AppColors.primary,
                              backgroundImage: appImageProvider(_hostAvatar),
                              onBackgroundImageError: (_, __) {},
                            ),
                          )
                        else
                          const Icon(Icons.sensors_rounded, color: Colors.redAccent, size: 60),
                        const SizedBox(height: 12),
                        Text(
                          _streamEndedByHost ? 'Live Broadcast Ended' : _streamTitle,
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w800),
                        ),
                        if (_isViewerMode) ...[
                          const SizedBox(height: 8),
                          if (!_streamEndedByHost)
                            const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(color: Colors.redAccent, strokeWidth: 2),
                                ),
                                SizedBox(width: 8),
                                Text(
                                  'Connecting to live camera...',
                                  style: TextStyle(color: Colors.white70, fontSize: 12.5),
                                ),
                              ],
                            )
                          else
                            Text(
                              '$_hostName ended this live stream.',
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: Colors.white70, fontSize: 12.5),
                            ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),

            // 1B. Co-Host TALK Window (Only in 1-on-1 video talk mode)
            if (_roomMode == 'video' && _cohostMode == 'talk' && _cohosts.length <= 1 && !_streamEndedByHost)
              Positioned(
                top: 112,
                left: 12,
                child: Container(
                  width: 124,
                  height: 164,
                  decoration: BoxDecoration(
                    color: const Color(0xFF1B212E),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppColors.fbGreen, width: 2),
                    boxShadow: [BoxShadow(color: AppColors.fbGreen.withValues(alpha: 0.4), blurRadius: 14)],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (_amIActiveCohost && _cohostCameraStream != null)
                          RTCVideoView(_localRenderer, objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover, mirror: true)
                        else if (!_isViewerMode && _guestVideoReady)
                          RTCVideoView(_guestRenderer, objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover)
                        else
                          Container(
                            decoration: const BoxDecoration(
                              gradient: LinearGradient(colors: [Color(0xFF065F46), Color(0xFF1B212E)]),
                            ),
                            child: Center(
                              child: CircleAvatar(
                                radius: 28,
                                backgroundColor: AppColors.fbGreen,
                                backgroundImage: _cohostAvatar.startsWith('http') ? appImageProvider(_cohostAvatar) : null,
                                child: !_cohostAvatar.startsWith('http')
                                    ? Text(_cohostName.isNotEmpty ? _cohostName[0].toUpperCase() : 'G', style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w900))
                                    : null,
                              ),
                            ),
                          ),
                        Positioned(
                          top: 6,
                          left: 6,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(color: AppColors.fbGreen, borderRadius: BorderRadius.circular(8)),
                            child: const Text('🎥 JOINT', style: TextStyle(color: Colors.white, fontSize: 8.5, fontWeight: FontWeight.w900)),
                          ),
                        ),
                        if (!_isViewerMode && _cohostEmail.isNotEmpty)
                          Positioned(
                            top: 4,
                            right: 4,
                            child: GestureDetector(
                              onTap: () {
                                final isCurrentlyMuted = _cohosts.isNotEmpty && _cohosts.first['is_muted'] == true;
                                _respondGuest(
                                  action: 'mute',
                                  guestEmail: _cohostEmail,
                                  muted: !isCurrentlyMuted,
                                );
                              },
                              child: CircleAvatar(
                                radius: 12,
                                backgroundColor: (_cohosts.isNotEmpty && _cohosts.first['is_muted'] == true)
                                    ? Colors.redAccent
                                    : Colors.black54,
                                child: Icon(
                                  (_cohosts.isNotEmpty && _cohosts.first['is_muted'] == true)
                                      ? Icons.mic_off_rounded
                                      : Icons.mic_rounded,
                                  color: Colors.white,
                                  size: 13,
                                ),
                              ),
                            ),
                          ),
                        Positioned(
                          left: 6,
                          right: 6,
                          bottom: 6,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                            decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(8)),
                            child: Text(
                              _cohostName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w800),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

            // 2. Top Bar Overlay (Host Pill, Viewer Count, End/Leave)
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        GestureDetector(
                          onTap: () => UserProfileSheet.show(
                            context,
                            name: _hostName.isNotEmpty ? _hostName : _settings.userName,
                            email: (_isViewerMode ? (widget.watchingStream?['host_email'] ?? '') : _settings.userEmail).toString(),
                            avatar: _hostAvatar,
                            role: (_isViewerMode ? (widget.watchingStream?['host_role'] ?? 'Artisan') : _settings.userRole).toString(),
                            trade: (_isViewerMode ? (widget.watchingStream?['host_trade'] ?? _fixerGroup) : _settings.userTrade).toString(),
                            city: (_isViewerMode ? (widget.watchingStream?['host_city'] ?? 'Global') : _settings.userCity).toString(),
                          ),
                          child: Container(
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
                                  decoration: BoxDecoration(
                                    color: _streamEndedByHost ? Colors.grey : Colors.redAccent,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  _hostName.isNotEmpty ? _hostName : _settings.userName,
                                  style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w800),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        GestureDetector(
                          onTap: _openWalletWithdrawSheet,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                            decoration: BoxDecoration(
                              color: Colors.black54,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: const Color(0xFFFBBF24).withValues(alpha: 0.6)),
                            ),
                            child: Text(
                              '🪙 $_totalGiftCoins',
                              style: const TextStyle(color: Color(0xFFFDE047), fontSize: 11, fontWeight: FontWeight.w900),
                            ),
                          ),
                        ),
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                          decoration: BoxDecoration(
                            color: _streamEndedByHost ? Colors.grey.shade700 : Colors.redAccent,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Text(
                            _streamEndedByHost ? 'ENDED' : 'LIVE · $_viewerCount',
                            style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w900),
                          ),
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
                          child: Text(
                            _isViewerMode ? 'Leave' : 'End',
                            style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w900),
                          ),
                        ),
                      ],
                    ),
                    // Live Share Notification Pill
                    if (_shareBannerText != null)
                      Container(
                        margin: const EdgeInsets.only(top: 8),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(colors: [Color(0xFF10B981), Color(0xFF059669)]),
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: [BoxShadow(color: const Color(0xFF10B981).withValues(alpha: 0.5), blurRadius: 12)],
                        ),
                        child: Text(
                          _shareBannerText!,
                          style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w900),
                        ),
                      ),
                  ],
                ),
              ),
            ),

            // 3. Right Side Controls: Host (Guests/Battle, Flip, Mic, Cam) OR Viewer (Join Talk, Request Battle)
            Positioned(
              top: _cohostMode == 'battle' ? 168 : 105,
              right: 12,
              child: Column(
                children: [
                  if (!_isViewerMode) ...[
                    Stack(
                      clipBehavior: Clip.none,
                      children: [
                        CircleAvatar(
                          backgroundColor: _cohostMode == 'battle' ? Colors.redAccent : AppColors.primary,
                          child: IconButton(
                            tooltip: 'Guests & PK Battle',
                            icon: Icon(
                              _cohostMode == 'battle' ? Icons.flash_on_rounded : Icons.groups_rounded,
                              color: Colors.white,
                              size: 20,
                            ),
                            onPressed: _openManageGuestsSheet,
                          ),
                        ),
                        if (_guestRequests.isNotEmpty)
                          Positioned(
                            top: -4,
                            right: -4,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                              decoration: BoxDecoration(
                                color: Colors.redAccent,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: Colors.black, width: 1.5),
                              ),
                              child: Text(
                                '${_guestRequests.length}',
                                style: const TextStyle(color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.w900),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    CircleAvatar(
                      backgroundColor: Colors.black54,
                      child: IconButton(
                        icon: const Icon(Icons.cameraswitch_rounded, color: Colors.white, size: 20),
                        onPressed: _switchCamera,
                      ),
                    ),
                    const SizedBox(height: 10),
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
                  ] else if (!_streamEndedByHost) ...[
                    if (_amIActiveCohost)
                      GestureDetector(
                        onTap: () => _respondGuest(action: 'remove', guestEmail: _settings.userEmail),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                          decoration: BoxDecoration(
                            color: Colors.redAccent,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Text(
                            _mutedByHost ? '🔇 Muted · Leave' : 'Leave Stage',
                            style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w900),
                          ),
                        ),
                      )
                    else ...[
                      GestureDetector(
                        onTap: () => _requestStage('talk'),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.65),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: AppColors.fbGreen),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.mic_rounded, color: AppColors.fbGreen, size: 15),
                              const SizedBox(width: 4),
                              Text(
                                _myRequestSent ? 'Sent' : 'Talk',
                                style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      GestureDetector(
                        onTap: () => _requestStage('battle'),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(colors: [Color(0xFFDC2626), Color(0xFF9333EA)]),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.flash_on_rounded, color: Color(0xFFFDE047), size: 15),
                              SizedBox(width: 3),
                              Text('Battle', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w900)),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ],
              ),
            ),

            // 4. TIKTOK-STYLE FULL-SCREEN CINEMATIC GIFT OVERLAY (Synced on Streamer + All Viewers!)
            if (_activeGift != null) ..._buildGiftAnimationLayers(_activeGift!),

            // 5. Double-Tap Center Heart Pop
            if (_showCenterHeart)
              const IgnorePointer(
                child: Center(
                  child: Text('❤️', style: TextStyle(fontSize: 92)),
                ),
              ),

            // 6. Floating Likes Particles Stream (Visible on Streamer's Screen & Viewers' Screens!)
            IgnorePointer(
              child: Stack(
                children: _floatingLikes.map((p) {
                  return AnimatedBuilder(
                    animation: p.controller,
                    builder: (_, __) {
                      final t = p.controller.value;
                      final bottom = 110 + (t * 360);
                      final sway = math.sin(t * math.pi * 3) * 20;
                      final right = 24 + p.horizontalSeed + sway;
                      final opacity = t < 0.15 ? (t / 0.15) : (1.0 - ((t - 0.15) / 0.85)).clamp(0.0, 1.0);
                      return Positioned(
                        bottom: bottom,
                        right: right.clamp(8.0, 180.0),
                        child: Opacity(
                          opacity: opacity,
                          child: Transform.scale(
                            scale: p.scale * (0.8 + t * 0.45),
                            child: Text(p.emoji, style: const TextStyle(fontSize: 30)),
                          ),
                        ),
                      );
                    },
                  );
                }).toList(),
              ),
            ),

            // 7. Bottom Live Comments + Comment Input + Like, Share & Gift Actions
            Positioned(
              left: 12,
              right: 12,
              bottom: 12,
              child: SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Live Chat Feed
                    SizedBox(
                      height: 155,
                      width: MediaQuery.of(context).size.width * 0.72,
                      child: ListView.builder(
                        reverse: true,
                        itemCount: _comments.length,
                        itemBuilder: (_, idx) {
                          final entry = _comments[_comments.length - 1 - idx];
                          return Container(
                            margin: const EdgeInsets.only(bottom: 5),
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              color: entry.isGift
                                  ? AppColors.primary.withValues(alpha: 0.75)
                                  : Colors.black.withValues(alpha: 0.48),
                              borderRadius: BorderRadius.circular(14),
                              border: entry.isGift ? Border.all(color: const Color(0xFFFBBF24), width: 1) : null,
                            ),
                            child: RichText(
                              text: TextSpan(
                                children: [
                                  TextSpan(
                                    text: '${entry.user}: ',
                                    style: TextStyle(
                                      color: entry.isGift ? const Color(0xFFFDE047) : const Color(0xFF38BDF8),
                                      fontSize: 12,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                  TextSpan(
                                    text: entry.text,
                                    style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
                                  ),
                                ],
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
                            height: 44,
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            decoration: BoxDecoration(
                              color: Colors.black54,
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(color: Colors.white24),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: _commentCtrl,
                                    style: const TextStyle(color: Colors.white, fontSize: 13),
                                    decoration: const InputDecoration(
                                      hintText: 'Say something...',
                                      hintStyle: TextStyle(color: Colors.white60, fontSize: 12.5),
                                      border: InputBorder.none,
                                    ),
                                    onSubmitted: (_) => _sendComment(),
                                  ),
                                ),
                                GestureDetector(
                                  onTap: _sendComment,
                                  child: const Icon(Icons.send_rounded, color: Color(0xFF38BDF8), size: 20),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        // Gift Button
                        GestureDetector(
                          onTap: _openGiftSheet,
                          child: Container(
                            height: 44,
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(colors: [Color(0xFFF59E0B), Color(0xFFEC4899)]),
                              borderRadius: BorderRadius.circular(22),
                            ),
                            child: const Row(
                              children: [
                                Icon(Icons.card_giftcard_rounded, color: Colors.white, size: 18),
                                SizedBox(width: 4),
                                Text('Gift', style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w900)),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        // Share Button
                        GestureDetector(
                          onTap: _shareStream,
                          child: Container(
                            height: 44,
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            decoration: BoxDecoration(
                              color: Colors.black54,
                              borderRadius: BorderRadius.circular(22),
                              border: Border.all(color: Colors.white24),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.share_rounded, color: Colors.white, size: 17),
                                if (_sharesCount > 0) ...[
                                  const SizedBox(width: 3),
                                  Text(
                                    '$_sharesCount',
                                    style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        // Like Button
                        GestureDetector(
                          onTap: () => _triggerLike(),
                          child: Container(
                            height: 44,
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            decoration: BoxDecoration(
                              color: Colors.redAccent.withValues(alpha: 0.85),
                              borderRadius: BorderRadius.circular(22),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.favorite_rounded, color: Colors.white, size: 18),
                                if (_likesCount > 0) ...[
                                  const SizedBox(width: 3),
                                  Text(
                                    '$_likesCount',
                                    style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w900),
                                  ),
                                ],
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
          ],
        ),
      ),
    );
  }

  Widget _buildPkBattleSplitScreen() {
    final total = _battleHostPoints + _battleGuestPoints;
    final hostFlex = total == 0 ? 50 : ((_battleHostPoints / total) * 100).round().clamp(12, 88);
    final guestFlex = 100 - hostFlex;

    return Column(
      children: [
        SizedBox(height: MediaQuery.of(context).padding.top + 54),
        // PK Battle Score Bar + Countdown Timer
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(colors: [Color(0xFF1580D8), Color(0xFFDC2626)]),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFFDE047)),
                    ),
                    child: Text(
                      '⚔️ PK BATTLE · ${_formatBattleCountdown()}',
                      style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w900),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: SizedBox(
                  height: 22,
                  child: Row(
                    children: [
                      Expanded(
                        flex: hostFlex,
                        child: Container(
                          color: const Color(0xFF6D28D9),
                          padding: const EdgeInsets.only(left: 8),
                          alignment: Alignment.centerLeft,
                          child: Text(
                            '$_battleHostPoints',
                            style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w900),
                          ),
                        ),
                      ),
                      Expanded(
                        flex: guestFlex,
                        child: Container(
                          color: const Color(0xFFE11D48),
                          padding: const EdgeInsets.only(right: 8),
                          alignment: Alignment.centerRight,
                          child: Text(
                            '$_battleGuestPoints',
                            style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w900),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        // 50/50 Split-Screen Cameras (Host Left vs Challenger Right)
        Expanded(
          child: Row(
            children: [
              Expanded(
                child: Container(
                  decoration: BoxDecoration(border: Border.all(color: const Color(0xFF2196F3), width: 1.5)),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (!_isViewerMode && _localStream != null && !_camOff)
                        RTCVideoView(_localRenderer, objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover, mirror: true)
                      else if (_isViewerMode && _remoteVideoReady)
                        RTCVideoView(_remoteRenderer, objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover)
                      else
                        Container(
                          color: const Color(0xFF162438),
                          child: Center(
                            child: CircleAvatar(
                              radius: 32,
                              backgroundColor: AppColors.primary,
                              backgroundImage: _hostAvatar.startsWith('http') ? appImageProvider(_hostAvatar) : null,
                              child: !_hostAvatar.startsWith('http')
                                  ? Text(_hostName.isNotEmpty ? _hostName[0].toUpperCase() : 'H', style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w900))
                                  : null,
                            ),
                          ),
                        ),
                      Positioned(
                        left: 6,
                        top: 6,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                          decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(8)),
                          child: Text(_hostName.isNotEmpty ? _hostName : _settings.userName, style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w800)),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: Container(
                  decoration: BoxDecoration(border: Border.all(color: const Color(0xFFE11D48), width: 1.5)),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (_amIActiveCohost && _cohostCameraStream != null)
                        RTCVideoView(_localRenderer, objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover, mirror: true)
                      else if (!_isViewerMode && _guestVideoReady)
                        RTCVideoView(_guestRenderer, objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover)
                      else
                        Container(
                          color: const Color(0xFF4C0519),
                          child: Center(
                            child: CircleAvatar(
                              radius: 32,
                              backgroundColor: Colors.redAccent,
                              backgroundImage: _cohostAvatar.startsWith('http') ? appImageProvider(_cohostAvatar) : null,
                              child: !_cohostAvatar.startsWith('http')
                                  ? Text(_cohostName.isNotEmpty ? _cohostName[0].toUpperCase() : 'C', style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w900))
                                  : null,
                            ),
                          ),
                        ),
                      Positioned(
                        left: 6,
                        top: 6,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                          decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(8)),
                          child: Text(_cohostName, style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w800)),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 170),
      ],
    );
  }

  Widget _buildPreLiveModeCard(String emoji, String title, String subtitle, String modeKey) {
    final selected = _roomMode == modeKey;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _roomMode = modeKey),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
          decoration: BoxDecoration(
            color: selected ? AppColors.primary.withValues(alpha: 0.35) : const Color(0xFF1B212E),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? const Color(0xFF38BDF8) : Colors.white12,
              width: selected ? 1.8 : 1,
            ),
          ),
          child: Column(
            children: [
              Text(emoji, style: const TextStyle(fontSize: 22)),
              const SizedBox(height: 4),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w900),
              ),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white60, fontSize: 9.5),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildModeTogglePill(BuildContext sheetCtx, String label, String modeKey) {
    final selected = _roomMode == modeKey;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          Navigator.pop(sheetCtx);
          setState(() => _roomMode = modeKey);
          _respondGuest(action: 'set_room_mode', roomMode: modeKey);
        },
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: selected ? AppColors.primary : Colors.white10,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: selected ? const Color(0xFF38BDF8) : Colors.white12),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800),
          ),
        ),
      ),
    );
  }

  /// 4-Player Live Arena (Host + up to 3 Co-Players in a 2x2 interactive grid with live scores & host mute controls)
  Widget _build4PlayerGridStage() {
    final List<Map<String, dynamic>> seats = [
      {
        'isHost': true,
        'email': _isViewerMode ? (widget.watchingStream?['host_email'] ?? '') : _settings.userEmail,
        'name': _hostName.isNotEmpty ? _hostName : _settings.userName,
        'avatar': _hostAvatar,
        'points': _battleHostPoints,
        'is_muted': _micMuted,
      },
      ..._cohosts.take(3).map((c) => {
            'isHost': false,
            'email': (c['email'] ?? '').toString(),
            'name': (c['name'] ?? 'Player').toString(),
            'avatar': (c['avatar'] ?? '').toString(),
            'points': (c['points'] as num?)?.toInt() ?? 0,
            'is_muted': c['is_muted'] == true,
          }),
    ];
    while (seats.length < 4) {
      seats.add({'empty': true, 'seatNum': seats.length + 1});
    }

    const seatColors = [
      Color(0xFF2196F3),
      Color(0xFFE11D48),
      Color(0xFF0EA5E9),
      Color(0xFF10B981),
    ];

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF140B29), Color(0xFF090612)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
      child: Column(
        children: [
          SizedBox(height: MediaQuery.of(context).padding.top + 54),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: [Color(0xFF1580D8), Color(0xFFE11D48)]),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFFDE047)),
                  ),
                  child: Text(
                    _cohostMode == 'battle'
                        ? '🎮 4-PLAYER PK BATTLE · ${_formatBattleCountdown()}'
                        : '🎮 4-PLAYER LIVE ARENA (${1 + _cohosts.length}/4)',
                    style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w900),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: GridView.builder(
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 6,
                  crossAxisSpacing: 6,
                  childAspectRatio: 0.92,
                ),
                itemCount: 4,
                itemBuilder: (_, idx) {
                  final seat = seats[idx];
                  final accent = seatColors[idx % seatColors.length];
                  if (seat['empty'] == true) {
                    return GestureDetector(
                      onTap: () {
                        if (!_isViewerMode) {
                          _openManageGuestsSheet();
                        } else if (!_amIActiveCohost) {
                          _requestStage(_cohostMode == 'battle' ? 'battle' : 'talk');
                        }
                      },
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.05),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: accent.withValues(alpha: 0.45), width: 1.5),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.person_add_alt_1_rounded, color: accent, size: 32),
                            const SizedBox(height: 6),
                            Text(
                              'Player ${seat['seatNum']} Seat',
                              style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w800),
                            ),
                            Text(
                              _isViewerMode ? 'Tap to Request Seat' : 'Tap to Invite Player',
                              style: const TextStyle(color: Colors.white60, fontSize: 10),
                            ),
                          ],
                        ),
                      ),
                    );
                  }

                  final isHost = seat['isHost'] == true;
                  final name = (seat['name'] ?? 'Player').toString();
                  final email = (seat['email'] ?? '').toString();
                  final avatar = (seat['avatar'] ?? '').toString();
                  final pts = (seat['points'] as num?)?.toInt() ?? 0;
                  final muted = seat['is_muted'] == true;
                  final isMe = email.toLowerCase() == _settings.userEmail.toLowerCase();

                  return Container(
                    decoration: BoxDecoration(
                      color: const Color(0xFF1B212E),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: accent, width: 1.8),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          if (isHost && !_isViewerMode && _localStream != null && !_camOff)
                            RTCVideoView(_localRenderer, objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover, mirror: true)
                          else if (isHost && _isViewerMode && _remoteVideoReady)
                            RTCVideoView(_remoteRenderer, objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover)
                          else if (!isHost && isMe && _cohostCameraStream != null)
                            RTCVideoView(_localRenderer, objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover, mirror: true)
                          else if (!isHost && idx == 1 && !_isViewerMode && _guestVideoReady)
                            RTCVideoView(_guestRenderer, objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover)
                          else
                            Container(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [accent.withValues(alpha: 0.4), const Color(0xFF120C24)],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ),
                              ),
                              child: Center(
                                child: CircleAvatar(
                                  radius: 30,
                                  backgroundColor: accent,
                                  backgroundImage: avatar.startsWith('http') ? appImageProvider(avatar) : null,
                                  child: !avatar.startsWith('http')
                                      ? Text(name.isNotEmpty ? name[0].toUpperCase() : 'P', style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w900))
                                      : null,
                                ),
                              ),
                            ),
                          Positioned(
                            top: 6,
                            left: 6,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                              decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(8)),
                              child: Text(
                                '${isHost ? "👑" : "P${idx + 1}"} $name',
                                style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800),
                              ),
                            ),
                          ),
                          Positioned(
                            top: 6,
                            right: 6,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: Colors.black54,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: const Color(0xFFFBBF24)),
                              ),
                              child: Text(
                                '🪙 $pts',
                                style: const TextStyle(color: Color(0xFFFDE047), fontSize: 10, fontWeight: FontWeight.w900),
                              ),
                            ),
                          ),
                          if (muted)
                            const Positioned(
                              bottom: 8,
                              left: 8,
                              child: CircleAvatar(
                                radius: 12,
                                backgroundColor: Colors.redAccent,
                                child: Icon(Icons.mic_off_rounded, color: Colors.white, size: 13),
                              ),
                            ),
                          if (!_isViewerMode && !isHost)
                            Positioned(
                              bottom: 6,
                              right: 6,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  GestureDetector(
                                    onTap: () => _respondGuest(action: 'mute', guestEmail: email, muted: !muted),
                                    child: CircleAvatar(
                                      radius: 13,
                                      backgroundColor: muted ? Colors.redAccent : Colors.black54,
                                      child: Icon(muted ? Icons.mic_off_rounded : Icons.mic_rounded, color: Colors.white, size: 14),
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  GestureDetector(
                                    onTap: () => _respondGuest(action: 'remove', guestEmail: email),
                                    child: const CircleAvatar(
                                      radius: 13,
                                      backgroundColor: Colors.black54,
                                      child: Icon(Icons.close_rounded, color: Colors.redAccent, size: 14),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: 175),
        ],
      ),
    );
  }

  /// Voice Group Call Audio Stage: Host brings people up to speak and can mute/unmute or remove them!
  Widget _buildVoiceGroupCallStage() {
    final List<Map<String, dynamic>> speakers = [
      {
        'isHost': true,
        'email': _isViewerMode ? (widget.watchingStream?['host_email'] ?? '') : _settings.userEmail,
        'name': _hostName.isNotEmpty ? _hostName : _settings.userName,
        'avatar': _hostAvatar,
        'is_muted': _micMuted,
      },
      ..._cohosts.take(7).map((c) => {
            'isHost': false,
            'email': (c['email'] ?? '').toString(),
            'name': (c['name'] ?? 'Speaker').toString(),
            'avatar': (c['avatar'] ?? '').toString(),
            'is_muted': c['is_muted'] == true,
          }),
    ];

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF1F1042), Color(0xFF110A24), Color(0xFF07050F)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
      child: Column(
        children: [
          SizedBox(height: MediaQuery.of(context).padding.top + 56),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFF2196F3), Color(0xFF06B6D4)]),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Text(
              '🎙️ VOICE GROUP CALL · ${speakers.length} ON STAGE · $_viewerCount LISTENING',
              style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w900),
            ),
          ),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Text(
              _streamTitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w800),
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: GridView.builder(
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 4,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 10,
                  childAspectRatio: 0.78,
                ),
                itemCount: 8,
                itemBuilder: (_, idx) {
                  if (idx >= speakers.length) {
                    return GestureDetector(
                      onTap: () {
                        if (!_isViewerMode) {
                          _openManageGuestsSheet();
                        } else if (!_amIActiveCohost) {
                          _requestStage('voice');
                        }
                      },
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 54,
                            height: 54,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.white.withValues(alpha: 0.06),
                              border: Border.all(color: Colors.white24),
                            ),
                            child: const Icon(Icons.mic_none_rounded, color: Colors.white54, size: 24),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            _isViewerMode ? 'Request Mic' : 'Open Seat',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Colors.white54, fontSize: 10, fontWeight: FontWeight.w700),
                          ),
                        ],
                      ),
                    );
                  }

                  final sp = speakers[idx];
                  final isHost = sp['isHost'] == true;
                  final name = (sp['name'] ?? 'Speaker').toString();
                  final email = (sp['email'] ?? '').toString();
                  final avatar = (sp['avatar'] ?? '').toString();
                  final muted = sp['is_muted'] == true;

                  return GestureDetector(
                    onTap: (!_isViewerMode && !isHost)
                        ? () => _respondGuest(action: 'mute', guestEmail: email, muted: !muted)
                        : null,
                    onLongPress: (!_isViewerMode && !isHost)
                        ? () => _respondGuest(action: 'remove', guestEmail: email)
                        : null,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(2.5),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: muted
                                    ? const LinearGradient(colors: [Colors.grey, Colors.blueGrey])
                                    : (isHost
                                        ? const LinearGradient(colors: [Color(0xFFF59E0B), Color(0xFFEC4899)])
                                        : const LinearGradient(colors: [Color(0xFF10B981), Color(0xFF06B6D4)])),
                              ),
                              child: CircleAvatar(
                                radius: 26,
                                backgroundColor: AppColors.primary,
                                backgroundImage: avatar.startsWith('http') ? appImageProvider(avatar) : null,
                                child: !avatar.startsWith('http')
                                    ? Text(name.isNotEmpty ? name[0].toUpperCase() : 'S', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 18))
                                    : null,
                              ),
                            ),
                            Positioned(
                              bottom: -2,
                              right: -2,
                              child: CircleAvatar(
                                radius: 10,
                                backgroundColor: muted ? Colors.redAccent : AppColors.fbGreen,
                                child: Icon(
                                  muted ? Icons.mic_off_rounded : (isHost ? Icons.star_rounded : Icons.mic_rounded),
                                  color: Colors.white,
                                  size: 11,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          isHost ? '👑 $name' : name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w800),
                        ),
                        if (!_isViewerMode && !isHost)
                          Text(
                            muted ? 'Tap Unmute' : 'Tap Mute',
                            style: TextStyle(color: muted ? Colors.redAccent : Colors.white54, fontSize: 8.5),
                          ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
          if (_isViewerMode && !_amIActiveCohost)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                ),
                onPressed: () => _requestStage('voice'),
                icon: const Icon(Icons.pan_tool_rounded, size: 16),
                label: Text(
                  _myRequestSent ? 'Hand Raised · Waiting for Host...' : 'Raise Hand to Talk 🎙️',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w900),
                ),
              ),
            ),
          const SizedBox(height: 175),
        ],
      ),
    );
  }

  /// Coin Top-Up ("Buy Coins") Sheet — powered by Paystack Checkout + Verify
  Future<void> _openBuyCoinsSheet() async {
    if (_settings.userEmail.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please log in to buy LocalFix coins.'), backgroundColor: AppColors.fbLoveRed),
      );
      return;
    }
    const packs = [
      (100, 1.0, 'Starter Pack', '🪙'),
      (300, 3.0, 'Popular Pack', '⚡'),
      (1000, 10.0, 'Pro Pack', '🔥'),
      (5000, 50.0, 'Mega Sponsor', '👑'),
    ];
    int selectedCoins = 100;
    double selectedUsd = 1.0;
    final customCoinsCtrl = TextEditingController();
    String pendingRef = '';
    bool busy = false;
    String statusMsg = '';

    Future<void> pickCountryCurrency(StateSetter setParentState) async {
      await showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: const Color(0xFF1B212E),
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
        builder: (pCtx) => SafeArea(
          child: SizedBox(
            height: MediaQuery.of(pCtx).size.height * 0.65,
            child: Column(
              children: [
                const SizedBox(height: 10),
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(4)),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: Row(
                    children: [
                      const Icon(Icons.public_rounded, color: AppColors.primary, size: 20),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'Change Location & Currency',
                          style: TextStyle(color: Colors.white, fontSize: 15.5, fontWeight: FontWeight.w900),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () async {
                          Navigator.pop(pCtx);
                          await _settings.detectLocationFromIp();
                          if (mounted) setParentState(() {});
                        },
                        icon: const Icon(Icons.my_location_rounded, color: AppColors.fbOrange, size: 15),
                        label: const Text('Auto GPS', style: TextStyle(color: AppColors.fbOrange, fontSize: 11.5, fontWeight: FontWeight.w800)),
                      ),
                    ],
                  ),
                ),
                const Divider(color: Colors.white12, height: 1),
                Expanded(
                  child: ListView.builder(
                    itemCount: _settings.supportedCountries.length,
                    itemBuilder: (_, idx) {
                      final c = _settings.supportedCountries[idx];
                      final isCur = c.code == _settings.currentCountry.code;
                      return ListTile(
                        leading: Text(c.flag, style: const TextStyle(fontSize: 22)),
                        title: Text(
                          c.name,
                          style: const TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          '${c.currencyCode} (${c.symbol.trim()})',
                          style: const TextStyle(color: Colors.white60, fontSize: 11.5),
                        ),
                        trailing: isCur
                            ? const Icon(Icons.check_circle_rounded, color: AppColors.fbGreen, size: 20)
                            : const Icon(Icons.chevron_right_rounded, color: Colors.white38, size: 18),
                        onTap: () {
                          _settings.setCountry(idx);
                          Navigator.pop(pCtx);
                          setParentState(() {});
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1B212E),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final country = _settings.currentCountry;
          return Padding(
          padding: EdgeInsets.fromLTRB(16, 14, 16, MediaQuery.of(ctx).viewInsets.bottom + 20),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(4)),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Icon(Icons.monetization_on_rounded, color: Color(0xFFF58220), size: 22),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Buy LocalFix Live Coins',
                        style: TextStyle(color: Colors.white, fontSize: 16.5, fontWeight: FontWeight.w900),
                      ),
                    ),
                    GestureDetector(
                      onTap: () => pickCountryCurrency(setSheetState),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.22),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.primary.withValues(alpha: 0.65)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '${country.flag} ${country.currencyCode}',
                              style: const TextStyle(color: Color(0xFFFDE68A), fontSize: 11.5, fontWeight: FontWeight.w900),
                            ),
                            const SizedBox(width: 2),
                            const Icon(Icons.keyboard_arrow_down_rounded, color: Colors.white70, size: 15),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'Paying in ${country.name} (${country.currencyCode}) · Tap ${country.flag} above to change country anytime',
                  style: const TextStyle(color: Colors.white70, fontSize: 11.5),
                ),
                const SizedBox(height: 12),
                GridView.count(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisCount: 2,
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                  childAspectRatio: 1.75,
                  children: packs.map((p) {
                    final isSel = selectedCoins == p.$1;
                    final localPriceLabel = _settings.formatLocalAmount(p.$2);
                    return GestureDetector(
                      onTap: () => setSheetState(() {
                        selectedCoins = p.$1;
                        selectedUsd = p.$2;
                      }),
                      child: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: isSel ? AppColors.primary.withValues(alpha: 0.25) : Colors.white10,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: isSel ? AppColors.fbOrange : Colors.white24,
                            width: isSel ? 2 : 1,
                          ),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              '${p.$4} ${p.$1} Coins',
                              style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w900),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              '$localPriceLabel · ${p.$3}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: Color(0xFFFDE68A), fontSize: 11, fontWeight: FontWeight.w700),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: customCoinsCtrl,
                  keyboardType: TextInputType.number,
                  style: const TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w800),
                  onChanged: (val) {
                    final parsed = int.tryParse(val.trim());
                    if (parsed != null && parsed >= 50) {
                      setSheetState(() {
                        selectedCoins = parsed;
                        selectedUsd = parsed * 0.01;
                      });
                    }
                  },
                  decoration: InputDecoration(
                    labelText: 'Or enter custom coins (min 50 coins)',
                    labelStyle: const TextStyle(color: Colors.white60, fontSize: 12),
                    prefixIcon: const Icon(Icons.edit_rounded, color: AppColors.fbOrange, size: 18),
                    suffixText: _settings.formatLocalAmount(selectedUsd),
                    suffixStyle: const TextStyle(color: Color(0xFFFDE68A), fontSize: 12, fontWeight: FontWeight.w900),
                    filled: true,
                    fillColor: Colors.white10,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
                if (statusMsg.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(statusMsg, style: const TextStyle(color: Color(0xFFFDE68A), fontSize: 12)),
                ],
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: ElevatedButton.icon(
                    icon: const Icon(Icons.lock_rounded, size: 18),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    onPressed: busy
                        ? null
                        : () async {
                            setSheetState(() {
                              busy = true;
                              statusMsg = 'Initializing Paystack checkout in ${country.currencyCode}...';
                            });
                            final res = await MobileApiService().initCoinTopUp(
                              email: _settings.userEmail,
                              coins: selectedCoins,
                              currency: country.currencyCode,
                              amountLocal: selectedUsd * country.exchangeRateFromUsd,
                            );
                            if (!ctx.mounted) return;
                            if (res['success'] == true) {
                              final ref = (res['reference'] ?? '').toString();
                              final checkoutUrl = (res['checkout_url'] ?? '').toString();
                              setSheetState(() {
                                pendingRef = ref;
                                busy = false;
                                statusMsg = checkoutUrl.isNotEmpty
                                    ? 'Paystack checkout opened! Return here and tap "Verify Payment" once paid.'
                                    : (res['message'] ?? 'Top-up initialized (Ref: $ref). Tap Verify Payment.').toString();
                              });
                              if (checkoutUrl.isNotEmpty) {
                                final uri = Uri.tryParse(checkoutUrl);
                                if (uri != null) {
                                  await launchUrl(uri, mode: LaunchMode.externalApplication);
                                }
                              }
                            } else {
                              setSheetState(() {
                                busy = false;
                                statusMsg = (res['error'] ?? 'Could not start coin top-up.').toString();
                              });
                            }
                          },
                    label: Text(
                      busy
                          ? 'Starting Checkout...'
                          : 'Pay ${_settings.formatLocalAmount(selectedUsd)} ($selectedCoins Coins)',
                      style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13.5),
                    ),
                  ),
                ),
                if (pendingRef.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    height: 44,
                    child: ElevatedButton.icon(
                      icon: const Icon(Icons.verified_rounded, size: 18),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.fbGreen,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      onPressed: busy
                          ? null
                          : () async {
                              setSheetState(() {
                                busy = true;
                                statusMsg = 'Verifying payment with Paystack...';
                              });
                              final vRes = await MobileApiService().verifyCoinTopUp(reference: pendingRef);
                              if (!ctx.mounted) return;
                              setSheetState(() => busy = false);
                              if (vRes['success'] == true) {
                                Navigator.pop(ctx);
                                if (!mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('🪙 Coins credited! New balance: ${vRes['wallet_coins'] ?? selectedCoins} coins'),
                                    backgroundColor: AppColors.fbGreen,
                                  ),
                                );
                              } else {
                                setSheetState(() {
                                  statusMsg = (vRes['error'] ?? 'Payment not confirmed yet. Complete checkout and try again.').toString();
                                });
                              }
                            },
                      label: const Text('Verify Payment & Credit Coins', style: TextStyle(fontWeight: FontWeight.w900)),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
        },
      ),
    );
  }

  /// Live Coins & Game Winnings Wallet + Bank/Mobile Money Withdrawal Sheet
  Future<void> _openWalletWithdrawSheet() async {
    if (_settings.userEmail.isEmpty) return;
    final results = await Future.wait([
      MobileApiService().fetchWallet(email: _settings.userEmail),
      MobileApiService().fetchPaystackBanks(),
    ]);
    if (!mounted) return;
    final wallet = results[0] as Map<String, dynamic>;
    final banks = results[1] as List<Map<String, dynamic>>;
    int coins = (wallet['wallet_coins'] as num?)?.toInt() ?? 0;
    double balanceUsd = (wallet['wallet_balance_usd'] as num?)?.toDouble() ?? 0.0;
    final withdrawals = (wallet['withdrawals'] is List)
        ? (wallet['withdrawals'] as List).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
        : <Map<String, dynamic>>[];

    final bankCtrl = TextEditingController(text: banks.isNotEmpty ? (banks.first['name'] ?? '').toString() : '');
    final acctNumCtrl = TextEditingController();
    final acctNameCtrl = TextEditingController(text: _settings.userName);
    final coinsCtrl = TextEditingController(text: coins >= 500 ? '$coins' : '500');
    final pinCtrl = TextEditingController();
    String selectedBankCode = banks.isNotEmpty ? (banks.first['code'] ?? '').toString() : '';
    String method = 'bank_transfer';
    bool submitting = false;
    bool resolvingName = false;
    String resolveNote = '';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1B212E),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(16, 14, 16, MediaQuery.of(ctx).viewInsets.bottom + 18),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(4)),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Icon(Icons.account_balance_wallet_rounded, color: Color(0xFFFBBF24), size: 22),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Live Wallet & Payouts',
                        style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w900),
                      ),
                    ),
                    GestureDetector(
                      onTap: () {
                        Navigator.pop(ctx);
                        _openBuyCoinsSheet();
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: AppColors.fbOrange,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Text(
                          '🪙 Buy Coins',
                          style: TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w900),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: [Color(0xFF1580D8), Color(0xFF0D47A1)]),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('AVAILABLE GAME & GIFT EARNINGS', style: TextStyle(color: Colors.white70, fontSize: 10.5, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 4),
                      Text(
                        '${_settings.formatLocalAmount(balanceUsd)}  (🪙 $coins coins)',
                        style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w900),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '100 Coins = ${_settings.formatLocalAmount(1.0)} · Min withdrawal: 500 coins (${_settings.formatLocalAmount(5.0)})',
                        style: const TextStyle(color: Color(0xFFFDE68A), fontSize: 11, fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    for (final m in [
                      ('bank_transfer', '🏦 Bank'),
                      ('mobile_money', '📱 Mobile Money'),
                      ('paypal', '💳 PayPal'),
                    ])
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 3),
                          child: GestureDetector(
                            onTap: () => setSheetState(() => method = m.$1),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              decoration: BoxDecoration(
                                color: method == m.$1 ? AppColors.primary : Colors.white10,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              alignment: Alignment.center,
                              child: Text(m.$2, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800)),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                if (method == 'bank_transfer' && banks.isNotEmpty)
                  DropdownButtonFormField<String>(
                    value: banks.any((b) => (b['code'] ?? '').toString() == selectedBankCode)
                        ? selectedBankCode
                        : (banks.first['code'] ?? '').toString(),
                    dropdownColor: const Color(0xFF1B212E),
                    style: const TextStyle(color: Colors.white, fontSize: 13),
                    decoration: InputDecoration(
                      labelText: 'Select Bank (Paystack Verified)',
                      labelStyle: const TextStyle(color: Colors.white60, fontSize: 12),
                      filled: true,
                      fillColor: Colors.white10,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    items: banks
                        .map((b) => DropdownMenuItem<String>(
                              value: (b['code'] ?? '').toString(),
                              child: Text((b['name'] ?? '').toString(), overflow: TextOverflow.ellipsis),
                            ))
                        .toList(),
                    onChanged: (code) {
                      if (code == null) return;
                      final match = banks.firstWhere(
                        (b) => (b['code'] ?? '').toString() == code,
                        orElse: () => {},
                      );
                      setSheetState(() {
                        selectedBankCode = code;
                        bankCtrl.text = (match['name'] ?? '').toString();
                      });
                    },
                  )
                else
                  TextField(
                    controller: bankCtrl,
                    style: const TextStyle(color: Colors.white, fontSize: 13),
                    decoration: InputDecoration(
                      labelText: method == 'paypal' ? 'PayPal Email' : (method == 'mobile_money' ? 'Provider (OPay / PalmPay / M-Pesa)' : 'Bank Name'),
                      labelStyle: const TextStyle(color: Colors.white60, fontSize: 12),
                      filled: true,
                      fillColor: Colors.white10,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: acctNumCtrl,
                        keyboardType: method == 'paypal' ? TextInputType.emailAddress : TextInputType.number,
                        style: const TextStyle(color: Colors.white, fontSize: 13),
                        decoration: InputDecoration(
                          labelText: method == 'paypal' ? 'Confirm PayPal Handle' : 'Account / Wallet Number',
                          labelStyle: const TextStyle(color: Colors.white60, fontSize: 12),
                          filled: true,
                          fillColor: Colors.white10,
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                    ),
                    if (method == 'bank_transfer' && selectedBankCode.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      SizedBox(
                        height: 48,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          onPressed: resolvingName
                              ? null
                              : () async {
                                  final acct = acctNumCtrl.text.trim();
                                  if (acct.length < 10) {
                                    setSheetState(() => resolveNote = 'Enter a 10-digit account number first.');
                                    return;
                                  }
                                  setSheetState(() {
                                    resolvingName = true;
                                    resolveNote = 'Verifying account name...';
                                  });
                                  final r = await MobileApiService().resolveBankAccount(
                                    accountNumber: acct,
                                    bankCode: selectedBankCode,
                                  );
                                  if (!ctx.mounted) return;
                                  setSheetState(() {
                                    resolvingName = false;
                                    if (r['success'] == true && (r['account_name'] ?? '').toString().isNotEmpty) {
                                      acctNameCtrl.text = r['account_name'].toString();
                                      resolveNote = '✅ Verified: ${r['account_name']}';
                                    } else {
                                      resolveNote = (r['error'] ?? 'Could not auto-verify name; you can type it below.').toString();
                                    }
                                  });
                                },
                          child: Text(resolvingName ? '...' : 'Verify', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                        ),
                      ),
                    ],
                  ],
                ),
                if (resolveNote.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(resolveNote, style: const TextStyle(color: Color(0xFFFDE68A), fontSize: 11)),
                ],
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: acctNameCtrl,
                        style: const TextStyle(color: Colors.white, fontSize: 13),
                        decoration: InputDecoration(
                          labelText: 'Account Name',
                          labelStyle: const TextStyle(color: Colors.white60, fontSize: 12),
                          filled: true,
                          fillColor: Colors.white10,
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 110,
                      child: TextField(
                        controller: coinsCtrl,
                        keyboardType: TextInputType.number,
                        style: const TextStyle(color: Colors.white, fontSize: 13),
                        decoration: InputDecoration(
                          labelText: 'Coins',
                          labelStyle: const TextStyle(color: Colors.white60, fontSize: 12),
                          filled: true,
                          fillColor: Colors.white10,
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: pinCtrl,
                  keyboardType: TextInputType.number,
                  obscureText: true,
                  maxLength: 4,
                  style: const TextStyle(color: Colors.white, fontSize: 14, letterSpacing: 6),
                  decoration: InputDecoration(
                    labelText: '4-Digit Withdrawal Security PIN (set on first payout)',
                    labelStyle: const TextStyle(color: Colors.white60, fontSize: 11.5, letterSpacing: 0),
                    counterText: '',
                    prefixIcon: const Icon(Icons.pin_rounded, color: AppColors.fbOrange, size: 18),
                    filled: true,
                    fillColor: Colors.white10,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.fbGreen,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    onPressed: submitting
                        ? null
                        : () async {
                            final reqCoins = int.tryParse(coinsCtrl.text.trim()) ?? 0;
                            final pin = pinCtrl.text.trim();
                            if (pin.length != 4 || int.tryParse(pin) == null) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Please enter a 4-digit numeric Withdrawal PIN.'),
                                  backgroundColor: AppColors.fbLoveRed,
                                ),
                              );
                              return;
                            }
                            setSheetState(() => submitting = true);
                            final res = await MobileApiService().requestWithdrawal(
                              email: _settings.userEmail,
                              amountCoins: reqCoins,
                              payoutMethod: method,
                              bankName: bankCtrl.text.trim(),
                              bankCode: method == 'bank_transfer' ? selectedBankCode : '',
                              accountNumber: acctNumCtrl.text.trim(),
                              accountName: acctNameCtrl.text.trim(),
                              pin: pin,
                            );
                            if (!ctx.mounted) return;
                            setSheetState(() => submitting = false);
                            if (res['success'] == true) {
                              Navigator.pop(ctx);
                              if (!mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('💸 Withdrawal of \$${(res['amount_usd'] ?? 0).toString()} submitted!'),
                                  backgroundColor: AppColors.fbGreen,
                                ),
                              );
                            } else {
                              if (!mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text((res['error'] ?? 'Withdrawal failed.').toString()),
                                  backgroundColor: AppColors.fbLoveRed,
                                ),
                              );
                            }
                          },
                    child: Text(
                      submitting ? 'Submitting Payout...' : 'Withdraw to Bank / Mobile Money',
                      style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13.5),
                    ),
                  ),
                ),
                if (withdrawals.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  const Text('RECENT WITHDRAWALS', style: TextStyle(color: Colors.white60, fontSize: 10.5, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 6),
                  ...withdrawals.take(3).map((w) => Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text(
                          '• \$${(w['amount_usd'] ?? 0)} to ${w['bank_name']} (${w['account_number']}) · ${(w['status'] ?? 'pending').toString().toUpperCase()}',
                          style: const TextStyle(color: Colors.white70, fontSize: 11),
                        ),
                      )),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _buildGiftAnimationLayers(_LiveGiftOption gift) {
    final isMega = gift.tier == 'mega';
    final isEpic = gift.tier == 'epic';
    final gName = gift.name.toLowerCase();
    final isPlane = gName.contains('jet') || gName.contains('plane');
    final isSaw = gName.contains('saw');
    final isTruck = gName.contains('truck') || gName.contains('van') || gName.contains('car');
    final isHammer = gName.contains('hammer');
    final isWrench = gName.contains('wrench');
    final isScrewdriver = gName.contains('screwdriver') || gName.contains('screw');
    final isTorch = gName.contains('torch') || gName.contains('weld') || gName.contains('fire');
    final isPaint = gName.contains('paint') || gName.contains('roller');
    final isToolbox = gName.contains('toolbox') || gName.contains('box');
    final isSolar = gName.contains('solar');
    final isCrane = gName.contains('crane');
    final isTape = gName.contains('tape');
    final isDrill = gName.contains('drill') || gName.contains('bolt');
    final screenW = MediaQuery.of(context).size.width;
    final screenH = MediaQuery.of(context).size.height;

    return [
      // Energetic radial stage glow + expanding shockwave ring & sparkle shower for ALL 24 gifts!
      IgnorePointer(
        child: AnimatedBuilder(
          animation: _giftAnimCtrl,
          builder: (_, __) {
            final t = _giftAnimCtrl.value;
            return Stack(
              fit: StackFit.expand,
              children: [
                Container(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      radius: isMega ? 1.2 : 0.95,
                      colors: [
                        gift.gradient.first.withValues(alpha: isMega ? 0.58 : (isEpic ? 0.42 : 0.28)),
                        gift.gradient.last.withValues(alpha: isMega ? 0.36 : 0.16),
                        Colors.black.withValues(alpha: isMega ? 0.65 : 0.18),
                      ],
                    ),
                  ),
                ),
                // Expanding golden shockwave ring
                Center(
                  child: Opacity(
                    opacity: (1.0 - t).clamp(0.0, 1.0),
                    child: Container(
                      width: 90 + t * (isMega ? 360 : 250),
                      height: 90 + t * (isMega ? 360 : 250),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: const Color(0xFFFDE047).withValues(alpha: 0.75),
                          width: isMega ? 4.5 : 2.8,
                        ),
                      ),
                    ),
                  ),
                ),
                // Orbiting sparkle & emoji celebration burst
                for (int i = 0; i < (isMega ? 14 : (isEpic ? 10 : 7)); i++)
                  Positioned(
                    left: (screenW * 0.5) + math.cos((i * 0.9) + t * 4.5) * (55 + t * 145) - 14,
                    top: (screenH * 0.44) + math.sin((i * 0.9) + t * 4.5) * (55 + t * 165) - (t * 50),
                    child: Opacity(
                      opacity: (1.0 - (t * 0.85)).clamp(0.0, 1.0),
                      child: Text(
                        i % 2 == 0 ? gift.emoji : '✨',
                        style: TextStyle(fontSize: i % 2 == 0 ? (isMega ? 26 : 20) : 18),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),

      // Top-Left Sender Ribbon + Combo xN
      Positioned(
        top: 106,
        left: 14,
        right: 72,
        child: AnimatedBuilder(
          animation: _giftAnimCtrl,
          builder: (_, __) {
            final pulse = 1.0 + (_giftAnimCtrl.value * 0.14);
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: gift.gradient),
                borderRadius: BorderRadius.circular(30),
                border: Border.all(color: isMega ? const Color(0xFFFDE047) : Colors.white54, width: isMega ? 2 : 1),
                boxShadow: [
                  BoxShadow(
                    color: gift.gradient.first.withValues(alpha: 0.75),
                    blurRadius: isMega ? 28 : 18,
                  ),
                ],
              ),
              child: Row(
                children: [
                  Transform.scale(
                    scale: pulse,
                    child: Text(gift.emoji, style: const TextStyle(fontSize: 32)),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '$_activeGiftSender sent ${gift.name}!',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w900),
                        ),
                        Text(
                          '${gift.subtitle} · +${gift.coins} coins',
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
                        fontSize: 16,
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

      // 1. RESCUE JET FLYING IN FIGURE-8 WITH SPARKLE CONTRAILS
      if (isPlane)
        IgnorePointer(
          child: AnimatedBuilder(
            animation: Listenable.merge([_giftAnimCtrl, _megaSpinCtrl]),
            builder: (_, __) {
              final angle = _megaSpinCtrl.value * math.pi * 2;
              final dx = math.cos(angle) * (screenW * 0.34);
              final dy = math.sin(angle * 2) * (screenH * 0.16);
              final bankAngle = math.atan2(math.cos(angle * 2) * 0.6, -math.sin(angle)) * 0.35;
              return Stack(
                alignment: Alignment.center,
                children: [
                  for (int i = 1; i <= 5; i++)
                    Transform.translate(
                      offset: Offset(
                        math.cos(angle - i * 0.18) * (screenW * 0.34),
                        math.sin((angle - i * 0.18) * 2) * (screenH * 0.16),
                      ),
                      child: Opacity(
                        opacity: (1.0 - i * 0.16).clamp(0.1, 0.9),
                        child: Text(i.isEven ? '✨' : '💨', style: TextStyle(fontSize: 34.0 - i * 3)),
                      ),
                    ),
                  Transform.translate(
                    offset: Offset(dx, dy),
                    child: Transform.rotate(
                      angle: bankAngle,
                      child: Transform.scale(
                        scale: 1.05 + _giftAnimCtrl.value * 0.25,
                        child: const Text('✈️', style: TextStyle(fontSize: 108)),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        )
      // 2. POWER SAW CUTTING WOOD WITH FLYING SAWDUST & SPARKS
      else if (isSaw)
        IgnorePointer(
          child: Center(
            child: AnimatedBuilder(
              animation: _giftAnimCtrl,
              builder: (_, __) {
                final v = _giftAnimCtrl.value;
                final sawStrokeX = math.sin(v * math.pi * 4) * 44;
                final sawCutY = -18 + (v * 14);
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 260,
                      height: 190,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          const Positioned(bottom: 24, child: Text('🪵', style: TextStyle(fontSize: 96))),
                          for (int i = 0; i < 6; i++)
                            Transform.translate(
                              offset: Offset((i - 2.5) * 32 * (0.4 + v), -10 - (v * 55) - (i % 2) * 18),
                              child: Opacity(
                                opacity: (1.0 - v * 0.7).clamp(0.2, 1.0),
                                child: Text(i.isEven ? '💥' : '✨', style: const TextStyle(fontSize: 26)),
                              ),
                            ),
                          Transform.translate(
                            offset: Offset(sawStrokeX, sawCutY),
                            child: Transform.rotate(
                              angle: -0.25 + math.sin(v * math.pi * 4) * 0.14,
                              child: const Text('🪚', style: TextStyle(fontSize: 94)),
                            ),
                          ),
                        ],
                      ),
                    ),
                    _buildGiftLabelPill(gift, isMega),
                  ],
                );
              },
            ),
          ),
        )
      // 3. SERVICE TRUCK RACING ACROSS SCREEN WITH TURBO FLAMES
      else if (isTruck)
        IgnorePointer(
          child: AnimatedBuilder(
            animation: _giftAnimCtrl,
            builder: (_, __) {
              final v = _giftAnimCtrl.value;
              final raceX = (screenW * 0.55) - (v * screenW * 1.1);
              return Stack(
                alignment: Alignment.center,
                children: [
                  Transform.translate(
                    offset: Offset(raceX + 68, 8),
                    child: const Text('🔥💨', style: TextStyle(fontSize: 48)),
                  ),
                  Transform.translate(
                    offset: Offset(raceX, 0),
                    child: Transform.scale(
                      scale: 1.15 + math.sin(v * math.pi) * 0.25,
                      child: const Text('🚚', style: TextStyle(fontSize: 108)),
                    ),
                  ),
                  Positioned(bottom: screenH * 0.34, child: _buildGiftLabelPill(gift, isMega)),
                ],
              );
            },
          ),
        )
      // 4. HAMMER STRIKING WITH SHOCKWAVE IMPACT
      else if (isHammer)
        IgnorePointer(
          child: Center(
            child: AnimatedBuilder(
              animation: _giftAnimCtrl,
              builder: (_, __) {
                final v = _giftAnimCtrl.value;
                final swing = -0.9 + (math.sin(v * math.pi * 2).abs() * 1.35);
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Stack(
                      alignment: Alignment.center,
                      children: [
                        Transform.scale(
                          scale: 0.7 + v * 1.2,
                          child: Opacity(
                            opacity: (1.0 - v).clamp(0.0, 0.9),
                            child: Container(
                              width: 170,
                              height: 170,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(color: const Color(0xFFFDE047), width: 4),
                              ),
                            ),
                          ),
                        ),
                        const Positioned(bottom: 18, child: Text('💥', style: TextStyle(fontSize: 52))),
                        Transform.rotate(angle: swing, child: const Text('🔨', style: TextStyle(fontSize: 104))),
                      ],
                    ),
                    const SizedBox(height: 8),
                    _buildGiftLabelPill(gift, isMega),
                  ],
                );
              },
            ),
          ),
        )
      // 5. WRENCH TIGHTENING A GLOWING BOLT WITH SPARKS
      else if (isWrench)
        IgnorePointer(
          child: Center(
            child: AnimatedBuilder(
              animation: _giftAnimCtrl,
              builder: (_, __) {
                final v = _giftAnimCtrl.value;
                final turn = math.sin(v * math.pi * 4) * 0.85;
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 220,
                      height: 180,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Transform.rotate(angle: v * math.pi * 2, child: const Text('🔩', style: TextStyle(fontSize: 72))),
                          Transform.translate(
                            offset: const Offset(24, -18),
                            child: Transform.rotate(angle: turn, child: const Text('🔧', style: TextStyle(fontSize: 94))),
                          ),
                          for (int i = 0; i < 4; i++)
                            Transform.translate(
                              offset: Offset(math.cos(i * 1.57 + v * 4) * 70, math.sin(i * 1.57 + v * 4) * 60),
                              child: const Text('✨', style: TextStyle(fontSize: 26)),
                            ),
                        ],
                      ),
                    ),
                    _buildGiftLabelPill(gift, isMega),
                  ],
                );
              },
            ),
          ),
        )
      // 6. SCREWDRIVER SPINNING & DRIVING IN A SCREW
      else if (isScrewdriver)
        IgnorePointer(
          child: Center(
            child: AnimatedBuilder(
              animation: _giftAnimCtrl,
              builder: (_, __) {
                final v = _giftAnimCtrl.value;
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 220,
                      height: 180,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Positioned(bottom: 18 + (1 - v) * 20, child: const Text('🔩', style: TextStyle(fontSize: 64))),
                          Transform.translate(
                            offset: Offset(math.sin(v * math.pi * 10) * 6, -30 + v * 28),
                            child: Transform.rotate(
                              angle: -0.6 + math.sin(v * math.pi * 8) * 0.25,
                              child: const Text('🪛', style: TextStyle(fontSize: 92)),
                            ),
                          ),
                        ],
                      ),
                    ),
                    _buildGiftLabelPill(gift, isMega),
                  ],
                );
              },
            ),
          ),
        )
      // 7. WELDING TORCH WITH RISING FLAMES & FLYING WELDING SPARKS
      else if (isTorch)
        IgnorePointer(
          child: Center(
            child: AnimatedBuilder(
              animation: _giftAnimCtrl,
              builder: (_, __) {
                final v = _giftAnimCtrl.value;
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 240,
                      height: 190,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          for (int i = 0; i < 6; i++)
                            Transform.translate(
                              offset: Offset((i - 2.5) * 34, 20 - (v * 95) - (i % 2) * 18),
                              child: Opacity(
                                opacity: (1.0 - v * 0.65).clamp(0.2, 1.0),
                                child: Text(i.isEven ? '💥' : '⚡', style: const TextStyle(fontSize: 28)),
                              ),
                            ),
                          Transform.scale(
                            scale: 1.0 + math.sin(v * math.pi * 6).abs() * 0.3,
                            child: const Text('🔥', style: TextStyle(fontSize: 108)),
                          ),
                        ],
                      ),
                    ),
                    _buildGiftLabelPill(gift, isMega),
                  ],
                );
              },
            ),
          ),
        )
      // 8. PAINT ROLLER SWEEPING COLORFUL RAINBOW STROKES
      else if (isPaint)
        IgnorePointer(
          child: Center(
            child: AnimatedBuilder(
              animation: _giftAnimCtrl,
              builder: (_, __) {
                final v = _giftAnimCtrl.value;
                final sweepX = math.sin(v * math.pi * 2) * 75;
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 260,
                      height: 170,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Container(
                            width: 110 + v * 120,
                            height: 44,
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(colors: [Color(0xFFEC4899), Color(0xFF8B5CF6), Color(0xFF06B6D4)]),
                              borderRadius: BorderRadius.circular(22),
                            ),
                          ),
                          Transform.translate(
                            offset: Offset(sweepX, -14),
                            child: Transform.rotate(
                              angle: math.sin(v * math.pi * 2) * 0.25,
                              child: const Text('🖌️', style: TextStyle(fontSize: 94)),
                            ),
                          ),
                        ],
                      ),
                    ),
                    _buildGiftLabelPill(gift, isMega),
                  ],
                );
              },
            ),
          ),
        )
      // 9. PRO TOOLBOX POPPING OPEN WITH FLYING TOOLS
      else if (isToolbox)
        IgnorePointer(
          child: Center(
            child: AnimatedBuilder(
              animation: _giftAnimCtrl,
              builder: (_, __) {
                final v = _giftAnimCtrl.value;
                const tools = ['🔧', '🔨', '🪛', '⚡', '🪚'];
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 260,
                      height: 200,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          for (int i = 0; i < tools.length; i++)
                            Transform.translate(
                              offset: Offset((i - 2) * 44 * v, -25 - (v * 70) - (i % 2) * 16),
                              child: Transform.rotate(
                                angle: v * (i.isEven ? 2.5 : -2.5),
                                child: Text(tools[i], style: const TextStyle(fontSize: 34)),
                              ),
                            ),
                          Positioned(
                            bottom: 10,
                            child: Transform.scale(
                              scale: 1.0 + math.sin(v * math.pi * 2) * 0.16,
                              child: const Text('🧰', style: TextStyle(fontSize: 98)),
                            ),
                          ),
                        ],
                      ),
                    ),
                    _buildGiftLabelPill(gift, isMega),
                  ],
                );
              },
            ),
          ),
        )
      // 10. SOLAR PANEL RADIATING GOLDEN SUNBEAMS & CHARGING POWER
      else if (isSolar)
        IgnorePointer(
          child: Center(
            child: AnimatedBuilder(
              animation: Listenable.merge([_giftAnimCtrl, _megaSpinCtrl]),
              builder: (_, __) {
                final v = _giftAnimCtrl.value;
                final spin = _megaSpinCtrl.value * math.pi * 2;
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 240,
                      height: 190,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Transform.rotate(angle: spin, child: const Text('☀️', style: TextStyle(fontSize: 112))),
                          for (int i = 0; i < 4; i++)
                            Transform.translate(
                              offset: Offset(math.cos(spin + i * 1.57) * 85, math.sin(spin + i * 1.57) * 75),
                              child: Transform.scale(
                                scale: 0.9 + v * 0.35,
                                child: Text(i.isEven ? '⚡' : '🔋', style: const TextStyle(fontSize: 30)),
                              ),
                            ),
                        ],
                      ),
                    ),
                    _buildGiftLabelPill(gift, isMega),
                  ],
                );
              },
            ),
          ),
        )
      // 11. HEAVY CRANE LIFTING & SWINGING A BEAM
      else if (isCrane)
        IgnorePointer(
          child: Center(
            child: AnimatedBuilder(
              animation: _giftAnimCtrl,
              builder: (_, __) {
                final v = _giftAnimCtrl.value;
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 240,
                      height: 190,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Transform.translate(
                            offset: Offset(0, 20 - v * 35),
                            child: Transform.scale(
                              scale: 1.05 + v * 0.2,
                              child: const Text('🏗️', style: TextStyle(fontSize: 108)),
                            ),
                          ),
                          Positioned(
                            top: 10,
                            right: 28,
                            child: Transform.translate(
                              offset: Offset(0, v * 40),
                              child: const Text('🧱', style: TextStyle(fontSize: 40)),
                            ),
                          ),
                        ],
                      ),
                    ),
                    _buildGiftLabelPill(gift, isMega),
                  ],
                );
              },
            ),
          ),
        )
      // 12. TAPE MEASURE SNAPPING OUT & ZIPPING BACK
      else if (isTape)
        IgnorePointer(
          child: Center(
            child: AnimatedBuilder(
              animation: _giftAnimCtrl,
              builder: (_, __) {
                final v = _giftAnimCtrl.value;
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Transform.scale(
                      scaleX: 0.9 + math.sin(v * math.pi) * 0.55,
                      scaleY: 1.0 + math.sin(v * math.pi) * 0.15,
                      child: const Text('📏', style: TextStyle(fontSize: 104)),
                    ),
                    const SizedBox(height: 8),
                    _buildGiftLabelPill(gift, isMega),
                  ],
                );
              },
            ),
          ),
        )
      // 13. POWER DRILL & MEGA FIX GIFTS (WORKSHOP / EXCAVATOR / SMART CITY GRID)
      else
        IgnorePointer(
          child: Center(
            child: AnimatedBuilder(
              animation: Listenable.merge([_giftAnimCtrl, _megaSpinCtrl]),
              builder: (_, __) {
                final bounce = (isMega ? 1.05 : 0.95) + (_giftAnimCtrl.value * (isMega ? 0.38 : 0.3));
                final vibrateX = isDrill ? math.sin(_giftAnimCtrl.value * math.pi * 16) * 8 : 0.0;
                final tilt = math.sin(_giftAnimCtrl.value * math.pi * 2) * (isMega ? 0.18 : 0.25);
                final spin = _megaSpinCtrl.value * math.pi * 2;
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Stack(
                      alignment: Alignment.center,
                      children: [
                        Transform.rotate(
                          angle: spin,
                          child: Container(
                            width: isMega ? 250 : 195,
                            height: isMega ? 250 : 195,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: const Color(0xFFFDE047).withValues(alpha: 0.75),
                                width: isMega ? 4 : 2.5,
                              ),
                              gradient: SweepGradient(
                                colors: [
                                  gift.gradient.first.withValues(alpha: 0.7),
                                  Colors.transparent,
                                  const Color(0xFFFDE047).withValues(alpha: 0.75),
                                  Colors.transparent,
                                  gift.gradient.last.withValues(alpha: 0.7),
                                ],
                              ),
                            ),
                          ),
                        ),
                        for (int i = 0; i < 6; i++)
                          Transform.translate(
                            offset: Offset(
                              math.cos(spin + i * (math.pi / 3)) * (isMega ? 118 : 84),
                              math.sin(spin + i * (math.pi / 3)) * (isMega ? 118 : 84),
                            ),
                            child: Text(
                              isDrill ? '⚡' : (i.isEven ? '🔧' : '✨'),
                              style: const TextStyle(fontSize: 24),
                            ),
                          ),
                        Transform.translate(
                          offset: Offset(vibrateX, 0),
                          child: Transform.scale(
                            scale: bounce,
                            child: Transform.rotate(
                              angle: tilt,
                              child: Container(
                                padding: EdgeInsets.all(isMega ? 32 : 22),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: RadialGradient(
                                    colors: [
                                      gift.gradient.first.withValues(alpha: 0.85),
                                      gift.gradient.last.withValues(alpha: 0.0),
                                    ],
                                  ),
                                ),
                                child: Text(
                                  gift.emoji,
                                  style: TextStyle(fontSize: isMega ? 128 : (isEpic ? 108 : 88)),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    _buildGiftLabelPill(gift, isMega),
                  ],
                );
              },
            ),
          ),
        ),
    ];
  }

  Widget _buildGiftLabelPill(_LiveGiftOption gift, bool isMega) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: isMega ? 22 : 16, vertical: isMega ? 9 : 6),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: gift.gradient),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFFDE047), width: isMega ? 2 : 1.2),
        boxShadow: [
          BoxShadow(
            color: gift.gradient.first.withValues(alpha: 0.7),
            blurRadius: 20,
          ),
        ],
      ),
      child: Text(
        isMega
            ? '✨ ${gift.name.toUpperCase()} · $_activeGiftSender ✨'
            : '✨ ${gift.name} Gift ✨',
        style: TextStyle(
          color: Colors.white,
          fontSize: isMega ? 15 : 13,
          fontWeight: FontWeight.w900,
          letterSpacing: isMega ? 0.8 : 0.2,
        ),
      ),
    );
  }
}
