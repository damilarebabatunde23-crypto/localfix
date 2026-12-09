import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../../core/localization/app_settings.dart';
import '../../../core/services/api_service.dart';
import '../../../core/services/call_ringtone_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_image.dart';
import '../models/chat_model.dart';

enum CallLayoutMode { pictureInPicture, splitScreen }

/// Real 2-Way Live WebRTC Audio & Video Call Screen.
/// Works between any two phones worldwide using real Camera, Microphone, Speakerphone,
/// STUN/TURN NAT traversal, and live Render Django signaling.
class ActiveVideoCallScreen extends StatefulWidget {
  final ChatUser counterpart;
  final bool isVideo;
  final Map<String, dynamic>? incomingCall; // non-null when answering an incoming call
  final VoidCallback onEndCall;

  const ActiveVideoCallScreen({
    super.key,
    required this.counterpart,
    this.isVideo = true,
    this.incomingCall,
    required this.onEndCall,
  });

  @override
  State<ActiveVideoCallScreen> createState() => _ActiveVideoCallScreenState();
}

class _ActiveVideoCallScreenState extends State<ActiveVideoCallScreen> {
  final AppSettings _settings = AppSettings();
  final RTCVideoRenderer _localRenderer = RTCVideoRenderer();
  final RTCVideoRenderer _remoteRenderer = RTCVideoRenderer();

  RTCPeerConnection? _peerConnection;
  MediaStream? _localStream;

  int? _callId;
  bool _isCaller = true;
  bool _remoteDescriptionSet = false;
  bool _remoteStreamReady = false;
  bool _isConnected = false;
  bool _isEnding = false;

  bool _isMuted = false;
  bool _isVideoEnabled = true;
  bool _isFrontCamera = true;
  bool _isSpeakerOn = true;
  CallLayoutMode _layoutMode = CallLayoutMode.pictureInPicture;
  bool _swappedPip = false;

  String _callStatusText = 'Connecting...';
  String? _errorMessage;
  int _callSeconds = 0;

  Timer? _durationTimer;
  Timer? _signalingPollTimer;
  int _processedRemoteIceCount = 0;
  final List<RTCIceCandidate> _pendingRemoteIce = [];
  final List<Map<String, dynamic>> _pendingLocalIce = [];

  static const Map<String, dynamic> _iceConfig = {
    'iceServers': [
      {'urls': 'stun:stun.l.google.com:19302'},
      {'urls': 'stun:stun1.l.google.com:19302'},
      {'urls': 'stun:stun2.l.google.com:19302'},
      {'urls': 'stun:stun3.l.google.com:19302'},
      {'urls': 'stun:stun4.l.google.com:19302'},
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

  @override
  void initState() {
    super.initState();
    _isVideoEnabled = widget.isVideo;
    _isSpeakerOn = widget.isVideo;
    _isCaller = widget.incomingCall == null;
    _callStatusText = _isCaller ? 'Calling ${widget.counterpart.name}...' : 'Answering call...';
    _startRealWebRtcCall();
  }

  Future<void> _startRealWebRtcCall() async {
    try {
      // 1. Request native Android Microphone + Camera permissions
      final permissions = <Permission>[Permission.microphone];
      if (widget.isVideo) permissions.add(Permission.camera);
      final statuses = await permissions.request();
      final micGranted = statuses[Permission.microphone]?.isGranted ?? false;
      final camGranted = !widget.isVideo || (statuses[Permission.camera]?.isGranted ?? false);

      if (!micGranted || !camGranted) {
        if (!mounted) return;
        setState(() {
          _errorMessage = !micGranted
              ? 'Microphone permission is required for audio/video calls.'
              : 'Camera permission is required for video calls.';
          _callStatusText = 'Permission Needed';
        });
        return;
      }

      // 2. Configure Android native voice communication audio mode BEFORE opening mic (enables hardware AEC!)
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
      } catch (_) {}

      // 3. Initialize WebRTC video renderers
      await _localRenderer.initialize();
      await _remoteRenderer.initialize();

      // 4. Open REAL local microphone (+ front camera if video call) with full Android AEC3 + noise suppression
      final mediaConstraints = <String, dynamic>{
        'audio': {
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
        },
        'video': widget.isVideo
            ? {
                'facingMode': 'user',
                'width': {'ideal': 640},
                'height': {'ideal': 480},
                'frameRate': {'ideal': 24},
              }
            : false,
      };

      _localStream = await navigator.mediaDevices.getUserMedia(mediaConstraints);
      for (final track in _localStream!.getAudioTracks()) {
        track.enabled = true;
      }
      _localRenderer.srcObject = _localStream;

      try {
        await Helper.setSpeakerphoneOn(_isSpeakerOn);
      } catch (_) {}

      if (mounted) setState(() {});

      // 5. Create PeerConnection
      _peerConnection = await createPeerConnection(_iceConfig);

      // Attach local audio & video tracks to PeerConnection
      for (final track in _localStream!.getTracks()) {
        await _peerConnection!.addTrack(track, _localStream!);
      }

      // Listen for remote audio/video stream from the other phone
      _peerConnection!.onTrack = (RTCTrackEvent event) async {
        event.track.enabled = true;
        if (event.streams.isNotEmpty) {
          final remoteStream = event.streams.first;
          for (final a in remoteStream.getAudioTracks()) {
            a.enabled = true;
            try {
              await Helper.setVolume(0.72, a);
            } catch (_) {}
          }
          _remoteRenderer.srcObject = remoteStream;
        } else {
          final fallbackStream = _remoteRenderer.srcObject ?? await createLocalMediaStream('remote_media');
          await fallbackStream.addTrack(event.track);
          if (event.track.kind == 'audio') {
            try {
              await Helper.setVolume(0.72, event.track);
            } catch (_) {}
          }
          _remoteRenderer.srcObject = fallbackStream;
        }
        if (mounted) {
          setState(() {
            _remoteStreamReady = true;
            _markConnected();
          });
        }
      };

      _peerConnection!.onIceConnectionState = (RTCIceConnectionState state) async {
        if (!mounted) return;
        if (state == RTCIceConnectionState.RTCIceConnectionStateConnected ||
            state == RTCIceConnectionState.RTCIceConnectionStateCompleted) {
          if (mounted) setState(() => _markConnected());
        } else if (state == RTCIceConnectionState.RTCIceConnectionStateChecking) {
          setState(() => _callStatusText = 'Connecting audio...');
        } else if (state == RTCIceConnectionState.RTCIceConnectionStateFailed) {
          setState(() => _callStatusText = 'Reconnecting network...');
        }
      };

      _peerConnection!.onConnectionState = (RTCPeerConnectionState state) async {
        if (!mounted) return;
        if (state == RTCPeerConnectionState.RTCPeerConnectionStateConnected) {
          if (mounted) setState(() => _markConnected());
        } else if (state == RTCPeerConnectionState.RTCPeerConnectionStateDisconnected ||
            state == RTCPeerConnectionState.RTCPeerConnectionStateFailed) {
          setState(() => _callStatusText = 'Reconnecting...');
        }
      };

      // Buffer local ICE candidates until _callId is ready, then send ALL of them!
      _peerConnection!.onIceCandidate = (RTCIceCandidate cand) {
        if (cand.candidate == null || cand.candidate!.isEmpty) return;
        final payload = <String, dynamic>{
          'candidate': cand.candidate,
          'sdpMid': cand.sdpMid,
          'sdpMLineIndex': cand.sdpMLineIndex,
        };
        if (_callId == null) {
          _pendingLocalIce.add(payload);
        } else {
          MobileApiService().sendIceCandidate(
            callId: _callId!,
            role: _isCaller ? 'caller' : 'callee',
            candidate: payload,
          );
        }
      };

      // 5. Caller vs Callee Signaling Flow
      if (_isCaller) {
        await _runCallerFlow();
      } else {
        await _runCalleeFlow();
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Could not start call: $e';
        _callStatusText = 'Call Failed';
      });
    }
  }

  Future<void> _runCallerFlow() async {
    final offer = await _peerConnection!.createOffer({
      'offerToReceiveAudio': 1,
      'offerToReceiveVideo': widget.isVideo ? 1 : 0,
    });
    await _peerConnection!.setLocalDescription(offer);

    final res = await MobileApiService().startCall(
      callerEmail: _settings.userEmail,
      callerName: _settings.userName,
      callerAvatar: _settings.userAvatarUrl.startsWith('http') ? _settings.userAvatarUrl : '',
      calleeEmail: widget.counterpart.email,
      calleeName: widget.counterpart.name,
      calleeAvatar: widget.counterpart.avatar ?? '',
      isVideo: widget.isVideo,
      offer: {'sdp': offer.sdp, 'type': offer.type},
    );

    if (!mounted) return;
    if (res['success'] != true || res['call'] == null) {
      setState(() {
        _errorMessage = (res['error'] ?? 'Unable to reach ${widget.counterpart.name}.').toString();
        _callStatusText = 'Unavailable';
      });
      return;
    }

    final callData = res['call'] as Map<String, dynamic>;
    _callId = (callData['id'] as num?)?.toInt();

    // Flush EVERY local ICE candidate buffered during SDP creation!
    if (_callId != null && _pendingLocalIce.isNotEmpty) {
      final buffered = List<Map<String, dynamic>>.from(_pendingLocalIce);
      _pendingLocalIce.clear();
      for (final cand in buffered) {
        unawaited(MobileApiService().sendIceCandidate(
          callId: _callId!,
          role: 'caller',
          candidate: cand,
        ));
      }
    }

    setState(() => _callStatusText = 'Ringing ${widget.counterpart.name}...');
    CallRingtoneService().playOutgoingRingback();

    _startSignalingPoll();
  }

  Future<void> _runCalleeFlow() async {
    final call = widget.incomingCall!;
    _callId = (call['id'] as num?)?.toInt();
    final offerMap = call['offer'] as Map<String, dynamic>?;
    if (_callId == null || offerMap == null) {
      setState(() {
        _errorMessage = 'Invalid incoming call data.';
        _callStatusText = 'Call Ended';
      });
      return;
    }

    await _peerConnection!.setRemoteDescription(
      RTCSessionDescription(offerMap['sdp']?.toString(), offerMap['type']?.toString()),
    );
    _remoteDescriptionSet = true;

    // Add any ICE candidates caller already sent
    final initialCands = (call['caller_candidates'] as List?) ?? [];
    await _consumeRemoteCandidates(initialCands);

    final answer = await _peerConnection!.createAnswer({
      'offerToReceiveAudio': 1,
      'offerToReceiveVideo': widget.isVideo ? 1 : 0,
    });
    await _peerConnection!.setLocalDescription(answer);

    await MobileApiService().answerCall(
      callId: _callId!,
      answer: {'sdp': answer.sdp, 'type': answer.type},
    );

    if (_callId != null && _pendingLocalIce.isNotEmpty) {
      final buffered = List<Map<String, dynamic>>.from(_pendingLocalIce);
      _pendingLocalIce.clear();
      for (final cand in buffered) {
        unawaited(MobileApiService().sendIceCandidate(
          callId: _callId!,
          role: 'callee',
          candidate: cand,
        ));
      }
    }

    if (mounted) {
      setState(() => _callStatusText = 'Connecting audio & video...');
    }
    _startSignalingPoll();
  }

  void _startSignalingPoll() {
    _signalingPollTimer?.cancel();
    _signalingPollTimer = Timer.periodic(const Duration(milliseconds: 1400), (_) async {
      if (_callId == null || _isEnding || !mounted) return;
      final call = await MobileApiService().fetchCallDetail(_callId!);
      if (call == null || !mounted) return;

      final callStatus = (call['status'] ?? '').toString();
      if (callStatus == 'rejected' || callStatus == 'ended') {
        _signalingPollTimer?.cancel();
        if (mounted) {
          setState(() => _callStatusText = callStatus == 'rejected' ? 'Call Declined' : 'Call Ended');
          Future.delayed(const Duration(milliseconds: 900), () {
            if (mounted) _hangUp(notifyServer: false);
          });
        }
        return;
      }

      // Caller receives Callee's SDP answer
      if (_isCaller && !_remoteDescriptionSet && call['answer'] is Map<String, dynamic>) {
        final ans = call['answer'] as Map<String, dynamic>;
        await _peerConnection!.setRemoteDescription(
          RTCSessionDescription(ans['sdp']?.toString(), ans['type']?.toString()),
        );
        _remoteDescriptionSet = true;
        if (mounted) {
          setState(() => _callStatusText = 'Connecting...');
        }
        for (final c in _pendingRemoteIce) {
          await _peerConnection?.addCandidate(c);
        }
        _pendingRemoteIce.clear();
      }

      // Consume any new ICE candidates from the remote peer
      final remoteList = _isCaller
          ? ((call['callee_candidates'] as List?) ?? [])
          : ((call['caller_candidates'] as List?) ?? []);
      await _consumeRemoteCandidates(remoteList);
    });
  }

  Future<void> _consumeRemoteCandidates(List<dynamic> list) async {
    if (list.length <= _processedRemoteIceCount) return;
    for (int i = _processedRemoteIceCount; i < list.length; i++) {
      final item = list[i];
      if (item is Map<String, dynamic>) {
        final cand = RTCIceCandidate(
          item['candidate']?.toString(),
          item['sdpMid']?.toString(),
          (item['sdpMLineIndex'] as num?)?.toInt(),
        );
        if (_remoteDescriptionSet) {
          try {
            await _peerConnection?.addCandidate(cand);
          } catch (_) {}
        } else {
          _pendingRemoteIce.add(cand);
        }
      }
    }
    _processedRemoteIceCount = list.length;
  }

  void _markConnected() {
    if (_isConnected) return;
    _isConnected = true;
    CallRingtoneService().stop();
    _callStatusText = 'Connected';
    _durationTimer?.cancel();
    _durationTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _callSeconds++);
    });
  }

  void _toggleMute() {
    setState(() => _isMuted = !_isMuted);
    for (final t in _localStream?.getAudioTracks() ?? const <MediaStreamTrack>[]) {
      t.enabled = !_isMuted;
    }
  }

  void _toggleCamera() {
    if (!widget.isVideo) return;
    setState(() => _isVideoEnabled = !_isVideoEnabled);
    for (final t in _localStream?.getVideoTracks() ?? const <MediaStreamTrack>[]) {
      t.enabled = _isVideoEnabled;
    }
  }

  Future<void> _flipCamera() async {
    final videoTracks = _localStream?.getVideoTracks() ?? const <MediaStreamTrack>[];
    if (videoTracks.isEmpty) return;
    try {
      await Helper.switchCamera(videoTracks.first);
      if (mounted) setState(() => _isFrontCamera = !_isFrontCamera);
    } catch (_) {}
  }

  Future<void> _toggleSpeaker() async {
    setState(() => _isSpeakerOn = !_isSpeakerOn);
    try {
      await Helper.setSpeakerphoneOn(_isSpeakerOn);
    } catch (_) {}
  }

  Future<void> _hangUp({bool notifyServer = true}) async {
    if (_isEnding) return;
    _isEnding = true;
    _durationTimer?.cancel();
    _signalingPollTimer?.cancel();

    if (notifyServer && _callId != null) {
      unawaited(MobileApiService().endCall(_callId!, status: 'ended'));
    }

    // Log call outcome (Received with duration OR Missed) directly into the Chat thread
    if (_isCaller && widget.counterpart.email.isNotEmpty && _settings.userEmail.isNotEmpty) {
      final kind = widget.isVideo ? 'video' : 'voice';
      final kindLabel = widget.isVideo ? 'Video Call' : 'Voice Call';
      String callLogText;
      if (_callSeconds > 0) {
        final m = _callSeconds ~/ 60;
        final s = _callSeconds % 60;
        final dur = m > 0 ? '${m}m ${s}s' : '${s}s';
        callLogText = '[CALL:RECEIVED:$kind] Received $kindLabel · $dur';
      } else {
        callLogText = '[CALL:MISSED:$kind] Missed $kindLabel';
      }
      unawaited(MobileApiService().sendChatMessage(
        senderEmail: _settings.userEmail,
        senderName: _settings.userName,
        receiverEmail: widget.counterpart.email,
        receiverName: widget.counterpart.name,
        text: callLogText,
        messageType: 'call',
      ));
    }

    await _cleanupMedia();
    if (mounted) {
      widget.onEndCall();
    }
  }

  Future<void> _cleanupMedia() async {
    try {
      for (final t in _localStream?.getTracks() ?? const <MediaStreamTrack>[]) {
        await t.stop();
      }
      await _localStream?.dispose();
    } catch (_) {}
    try {
      await _peerConnection?.close();
      await _peerConnection?.dispose();
    } catch (_) {}
    try {
      _localRenderer.srcObject = null;
      _remoteRenderer.srcObject = null;
      await _localRenderer.dispose();
      await _remoteRenderer.dispose();
    } catch (_) {}
  }

  @override
  void dispose() {
    CallRingtoneService().stop();
    _durationTimer?.cancel();
    _signalingPollTimer?.cancel();
    if (!_isEnding) {
      _isEnding = true;
      if (_callId != null) {
        MobileApiService().endCall(_callId!, status: 'ended');
      }
      _cleanupMedia();
    }
    super.dispose();
  }

  String _formatDuration(int seconds) {
    final m = (seconds ~/ 60).toString().padLeft(2, '0');
    final s = (seconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0713),
      body: SafeArea(
        child: Stack(
          children: [
            // Main Stage: Live WebRTC Video or Audio Call View
            Positioned.fill(
              child: widget.isVideo ? _buildLiveVideoStage() : _buildAudioCallStage(),
            ),

            // Keep remote WebRTC renderer mounted during voice-only calls so Android audio sink stays active
            if (!widget.isVideo)
              Positioned(
                width: 1,
                height: 1,
                child: Opacity(opacity: 0.0, child: RTCVideoView(_remoteRenderer)),
              ),

            // Top Status Bar
            Positioned(
              top: 12,
              left: 14,
              right: 14,
              child: _buildTopBar(),
            ),

            // Error / Permission Banner
            if (_errorMessage != null)
              Positioned(
                top: 72,
                left: 16,
                right: 16,
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.fbLoveRed.withValues(alpha: 0.9),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.error_outline_rounded, color: Colors.white, size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _errorMessage!,
                          style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

            // Bottom Call Controls
            Positioned(
              bottom: 24,
              left: 16,
              right: 16,
              child: _buildControlsBar(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.58),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: _isConnected ? const Color(0xFF10B981) : const Color(0xFFF59E0B),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    _isConnected ? _formatDuration(_callSeconds) : _callStatusText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 12.5,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0x33A78BFA),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.lock_rounded, color: Color(0xFF34D399), size: 10),
                      SizedBox(width: 3),
                      Text(
                        'WebRTC',
                        style: TextStyle(color: Color(0xFF34D399), fontSize: 9.5, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (widget.isVideo)
            InkWell(
              onTap: () {
                setState(() {
                  _layoutMode = _layoutMode == CallLayoutMode.pictureInPicture
                      ? CallLayoutMode.splitScreen
                      : CallLayoutMode.pictureInPicture;
                });
              },
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      _layoutMode == CallLayoutMode.pictureInPicture
                          ? Icons.splitscreen_rounded
                          : Icons.picture_in_picture_alt_rounded,
                      color: Colors.white,
                      size: 14,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      _layoutMode == CallLayoutMode.pictureInPicture ? 'Split' : 'PIP',
                      style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildLiveVideoStage() {
    final remoteWidget = _remoteStreamReady
        ? RTCVideoView(
            _remoteRenderer,
            objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
          )
        : _buildWaitingPeerBackdrop();

    final localWidget = _localStream != null && _isVideoEnabled
        ? RTCVideoView(
            _localRenderer,
            mirror: _isFrontCamera,
            objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
          )
        : Container(
            color: const Color(0xFF1B212E),
            child: const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.videocam_off_rounded, color: Colors.white54, size: 32),
                  SizedBox(height: 4),
                  Text('Camera Off', style: TextStyle(color: Colors.white54, fontSize: 11)),
                ],
              ),
            ),
          );

    if (_layoutMode == CallLayoutMode.splitScreen) {
      return Column(
        children: [
          Expanded(child: remoteWidget),
          Container(height: 2, color: AppColors.primary),
          Expanded(child: localWidget),
        ],
      );
    }

    return Stack(
      children: [
        Positioned.fill(child: _swappedPip ? localWidget : remoteWidget),
        Positioned(
          top: 70,
          right: 14,
          child: GestureDetector(
            onTap: () => setState(() => _swappedPip = !_swappedPip),
            child: Container(
              width: 112,
              height: 162,
              decoration: BoxDecoration(
                color: const Color(0xFF1E1736),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.primaryAccent, width: 2),
                boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 12)],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: _swappedPip ? remoteWidget : localWidget,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildWaitingPeerBackdrop() {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF1F123D), Color(0xFF12161F)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildPeerAvatar(radius: 52),
            const SizedBox(height: 16),
            Text(
              widget.counterpart.name,
              style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            Text(
              _callStatusText,
              style: const TextStyle(color: Color(0xFFC4B5FD), fontSize: 14, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAudioCallStage() {
    return Container(
      decoration: const BoxDecoration(
        gradient: RadialGradient(
          colors: [Color(0xFF3B1385), Color(0xFF0A0713)],
          radius: 0.9,
        ),
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.primaryAccent.withValues(alpha: 0.5), width: 2),
              ),
              child: _buildPeerAvatar(radius: 58),
            ),
            const SizedBox(height: 20),
            Text(
              widget.counterpart.name,
              style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            Text(
              widget.counterpart.role,
              style: const TextStyle(color: Colors.white70, fontSize: 13.5),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                _isConnected ? 'HD Voice · ${_formatDuration(_callSeconds)}' : _callStatusText,
                style: const TextStyle(color: Color(0xFF6EE7B7), fontSize: 13, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPeerAvatar({required double radius}) {
    final avatar = widget.counterpart.avatar ?? '';
    final hasHttp = avatar.startsWith('http');
    return CircleAvatar(
      radius: radius,
      backgroundColor: AppColors.primary,
      backgroundImage: hasHttp ? appImageProvider(avatar) : null,
      onBackgroundImageError: hasHttp ? (_, __) {} : null,
      child: !hasHttp
          ? Text(
              widget.counterpart.name.isNotEmpty ? widget.counterpart.name[0].toUpperCase() : 'U',
              style: TextStyle(color: Colors.white, fontSize: radius * 0.65, fontWeight: FontWeight.bold),
            )
          : null,
    );
  }

  Widget _buildControlsBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(32),
        border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _buildControlButton(
            icon: _isMuted ? Icons.mic_off_rounded : Icons.mic_rounded,
            label: _isMuted ? 'Unmute' : 'Mute',
            isActive: _isMuted,
            onTap: _toggleMute,
          ),
          if (widget.isVideo)
            _buildControlButton(
              icon: _isVideoEnabled ? Icons.videocam_rounded : Icons.videocam_off_rounded,
              label: _isVideoEnabled ? 'Cam On' : 'Cam Off',
              isActive: !_isVideoEnabled,
              onTap: _toggleCamera,
            ),
          if (widget.isVideo)
            _buildControlButton(
              icon: Icons.cameraswitch_rounded,
              label: 'Flip',
              onTap: _flipCamera,
            ),
          _buildControlButton(
            icon: _isSpeakerOn ? Icons.volume_up_rounded : Icons.hearing_rounded,
            label: _isSpeakerOn ? 'Speaker' : 'Earpiece',
            isActive: _isSpeakerOn,
            onTap: _toggleSpeaker,
          ),
          GestureDetector(
            onTap: () => _hangUp(notifyServer: true),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 54,
                  height: 54,
                  decoration: const BoxDecoration(
                    color: Color(0xFFEF4444),
                    shape: BoxShape.circle,
                    boxShadow: [BoxShadow(color: Color(0x66EF4444), blurRadius: 14)],
                  ),
                  child: const Icon(Icons.call_end_rounded, color: Colors.white, size: 26),
                ),
                const SizedBox(height: 4),
                const Text('End', style: TextStyle(color: Colors.white70, fontSize: 10.5)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildControlButton({
    required IconData icon,
    required String label,
    bool isActive = false,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: isActive ? Colors.white : Colors.white.withValues(alpha: 0.16),
              shape: BoxShape.circle,
            ),
            child: Icon(
              icon,
              color: isActive ? const Color(0xFF0A0713) : Colors.white,
              size: 22,
            ),
          ),
          const SizedBox(height: 4),
          Text(label, style: const TextStyle(color: Colors.white70, fontSize: 10.5)),
        ],
      ),
    );
  }
}
