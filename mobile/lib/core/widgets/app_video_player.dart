import 'dart:io';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import '../theme/app_colors.dart';

/// Real native Android/iOS video player supporting both remote HTTPS streams
/// (from Render Django `/media/uploads/...`) and local phone files (during preview).
class AppVideoPlayer extends StatefulWidget {
  final String videoUrl;
  final bool autoPlay;
  final bool looping;
  final bool fullScreenCover;
  final double? height;

  const AppVideoPlayer({
    super.key,
    required this.videoUrl,
    this.autoPlay = false,
    this.looping = true,
    this.fullScreenCover = false,
    this.height,
  });

  @override
  State<AppVideoPlayer> createState() => _AppVideoPlayerState();
}

class _AppVideoPlayerState extends State<AppVideoPlayer> {
  VideoPlayerController? _controller;
  bool _isInitialized = false;
  bool _isLoading = true;
  bool _hasError = false;
  bool _isMuted = false;

  @override
  void initState() {
    super.initState();
    _initPlayer();
  }

  @override
  void didUpdateWidget(covariant AppVideoPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.videoUrl != widget.videoUrl) {
      _disposeController();
      _initPlayer();
    }
  }

  void _disposeController() {
    _controller?.removeListener(_onVideoTick);
    _controller?.dispose();
    _controller = null;
  }

  void _onVideoTick() {
    if (mounted) setState(() {});
  }

  Future<void> _initPlayer() async {
    final url = widget.videoUrl.trim();
    if (url.isEmpty) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _hasError = true;
        });
      }
      return;
    }

    if (mounted) {
      setState(() {
        _isLoading = true;
        _hasError = false;
        _isInitialized = false;
      });
    }

    try {
      final VideoPlayerController ctrl;
      if (url.startsWith('http://') || url.startsWith('https://')) {
        ctrl = VideoPlayerController.networkUrl(Uri.parse(url));
      } else {
        ctrl = VideoPlayerController.file(File(url));
      }

      _controller = ctrl;
      await ctrl.initialize();
      await ctrl.setLooping(widget.looping);
      await ctrl.setVolume(_isMuted ? 0.0 : 1.0);
      ctrl.addListener(_onVideoTick);

      if (widget.autoPlay) {
        await ctrl.play();
      }

      if (mounted) {
        setState(() {
          _isInitialized = true;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _hasError = true;
        });
      }
    }
  }

  @override
  void dispose() {
    _disposeController();
    super.dispose();
  }

  void _togglePlayPause() {
    final ctrl = _controller;
    if (ctrl == null || !_isInitialized) return;
    if (ctrl.value.isPlaying) {
      ctrl.pause();
    } else {
      ctrl.play();
    }
    setState(() {});
  }

  void _toggleMute() {
    final ctrl = _controller;
    if (ctrl == null || !_isInitialized) return;
    setState(() {
      _isMuted = !_isMuted;
    });
    ctrl.setVolume(_isMuted ? 0.0 : 1.0);
  }

  String _fmtDuration(Duration d) {
    final mins = d.inMinutes.remainder(60).toString();
    final secs = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = _controller;
    final bool isPlaying = ctrl?.value.isPlaying ?? false;
    final bool isBuffering = ctrl?.value.isBuffering ?? false;

    Widget content;

    if (_isLoading) {
      content = Container(
        color: const Color(0xFF12161F),
        child: const Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(color: AppColors.primaryAccent, strokeWidth: 2.5),
              SizedBox(height: 10),
              Text(
                'Loading video...',
                style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
      );
    } else if (_hasError || !_isInitialized || ctrl == null) {
      content = Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF162438), Color(0xFF1580D8), Color(0xFF12161F)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.play_circle_outline_rounded, color: Colors.white70, size: 52),
              const SizedBox(height: 8),
              const Text(
                'Tap to retry video playback',
                style: TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              GestureDetector(
                onTap: _initPlayer,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: Colors.white38),
                  ),
                  child: const Text(
                    'Retry Video',
                    style: TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    } else {
      final aspect = ctrl.value.aspectRatio > 0 ? ctrl.value.aspectRatio : (16 / 9);
      final videoWidget = widget.fullScreenCover
          ? SizedBox.expand(
              child: FittedBox(
                fit: BoxFit.cover,
                child: SizedBox(
                  width: ctrl.value.size.width > 0 ? ctrl.value.size.width : 1080,
                  height: ctrl.value.size.height > 0 ? ctrl.value.size.height : 1920,
                  child: VideoPlayer(ctrl),
                ),
              ),
            )
          : Center(
              child: AspectRatio(
                aspectRatio: aspect,
                child: VideoPlayer(ctrl),
              ),
            );

      content = GestureDetector(
        onTap: _togglePlayPause,
        child: Container(
          color: Colors.black,
          child: Stack(
            alignment: Alignment.center,
            children: [
              videoWidget,

              // Center Play button when paused
              if (!isPlaying && !isBuffering)
                Container(
                  width: 60,
                  height: 60,
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.55),
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white70, width: 1.8),
                  ),
                  child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 38),
                ),

              // Buffering spinner
              if (isBuffering)
                const CircularProgressIndicator(color: AppColors.primaryAccent, strokeWidth: 2.5),

              // Top-right Mute/Unmute toggle
              Positioned(
                top: widget.fullScreenCover ? 68 : 10,
                right: 10,
                child: GestureDetector(
                  onTap: _toggleMute,
                  child: Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.55),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      _isMuted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
                      color: Colors.white,
                      size: 18,
                    ),
                  ),
                ),
              ),

              // Bottom progress bar + timer (for feed cards)
              if (!widget.fullScreenCover)
                Positioned(
                  left: 10,
                  right: 10,
                  bottom: 8,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          GestureDetector(
                            onTap: _togglePlayPause,
                            child: Icon(
                              isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                              color: Colors.white,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '${_fmtDuration(ctrl.value.position)} / ${_fmtDuration(ctrl.value.duration)}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              shadows: [Shadow(color: Colors.black87, blurRadius: 4)],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      VideoProgressIndicator(
                        ctrl,
                        allowScrubbing: true,
                        padding: EdgeInsets.zero,
                        colors: const VideoProgressColors(
                          playedColor: AppColors.primaryAccent,
                          bufferedColor: Colors.white38,
                          backgroundColor: Colors.white24,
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

    if (widget.height != null) {
      return SizedBox(
        height: widget.height,
        width: double.infinity,
        child: ClipRect(child: content),
      );
    }
    return ClipRect(child: content);
  }
}
