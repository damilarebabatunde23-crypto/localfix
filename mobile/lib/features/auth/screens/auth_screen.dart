import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:video_player/video_player.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/localization/app_settings.dart';
import '../../../core/services/api_service.dart';
import '../../../core/widgets/localfix_logo.dart';
import '../../../core/widgets/legal_policies_sheet.dart';

class _FixerBgScene {
  final String assetPath;
  final String label;
  const _FixerBgScene(this.assetPath, this.label);
}

class AuthScreen extends StatefulWidget {
  final VoidCallback onAuthSuccess;
  final VoidCallback? onBack;

  const AuthScreen({
    super.key,
    required this.onAuthSuccess,
    this.onBack,
  });

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> with SingleTickerProviderStateMixin {
  final AppSettings _settings = AppSettings();
  final GoogleSignIn _googleSignIn = GoogleSignIn(
    scopes: const ['email', 'profile'],
    serverClientId: MobileApiService.googleClientId,
  );

  bool _isSignUp = true;
  bool _isGoogleLoading = false;
  String? _errorMessage;
  String _selectedRole = 'Customer';

  final TextEditingController _professionController = TextEditingController();

  // Animated Background Video + Cinematic Multi-Fixer Motion Showcase
  static const List<_FixerBgScene> _fixerScenes = [
    _FixerBgScene('assets/images/fixer_kitchen.jpg', 'Appliance & Kitchen Fixer'),
    _FixerBgScene('assets/images/electrician_work.jpg', 'Electrical & Wiring Pro'),
    _FixerBgScene('assets/images/plumber_work.jpg', 'Plumbing & Pipe Specialist'),
    _FixerBgScene('assets/images/solar_work.jpg', 'Solar & Inverter Engineer'),
    _FixerBgScene('assets/images/welder_work.jpg', 'Metal & Welding Craftsman'),
    _FixerBgScene('assets/images/tech_work.jpg', 'Electronics & Smart Tech'),
  ];

  static const List<String> _quickTrades = [
    'Plumber',
    'Electrician',
    'Solar Tech',
    'Mechanic',
    'Carpenter',
    'AC Tech',
  ];

  int _sceneIndex = 0;
  Timer? _sceneTimer;
  late final AnimationController _kenBurnsCtrl;
  VideoPlayerController? _bgVideoCtrl;
  bool _bgVideoReady = false;

  @override
  void initState() {
    super.initState();
    _kenBurnsCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
    )..repeat(reverse: true);

    _sceneTimer = Timer.periodic(const Duration(milliseconds: 4500), (_) {
      if (mounted) {
        setState(() => _sceneIndex = (_sceneIndex + 1) % _fixerScenes.length);
      }
    });

    _initBackgroundVideo();
  }

  Future<void> _initBackgroundVideo() async {
    try {
      final ctrl = VideoPlayerController.networkUrl(
        Uri.parse('https://assets.mixkit.co/videos/preview/mixkit-repairing-a-pipe-fitting-41584-large.mp4'),
      );
      _bgVideoCtrl = ctrl;
      await ctrl.initialize();
      await ctrl.setLooping(true);
      await ctrl.setVolume(0.0);
      await ctrl.play();
      if (mounted) setState(() => _bgVideoReady = true);
    } catch (_) {
      // Seamless fallback to the 60fps bundled multi-fixer cinematic motion reel
    }
  }

  @override
  void dispose() {
    _sceneTimer?.cancel();
    _kenBurnsCtrl.dispose();
    _bgVideoCtrl?.dispose();
    _professionController.dispose();
    super.dispose();
  }

  Future<void> _handleRealGoogleSignIn() async {
    if (_isGoogleLoading) return;

    final chosenProfession = _professionController.text.trim();
    if (_isSignUp && chosenProfession.length < 2) {
      setState(() {
        _errorMessage = 'Please enter your profession before signing up (e.g. Plumber, Electrician, Tailor, Mechanic).';
      });
      return;
    }

    setState(() {
      _isGoogleLoading = true;
      _errorMessage = null;
    });

    try {
      await _googleSignIn.signOut();
      final account = await _googleSignIn.signIn();
      if (account == null) {
        if (mounted) setState(() => _isGoogleLoading = false);
        return;
      }

      final auth = await account.authentication;
      final idToken = auth.idToken;

      if (idToken != null && idToken.isNotEmpty) {
        final res = await MobileApiService().googleAuth(
          idToken: idToken,
          role: _selectedRole,
          trade: chosenProfession.isNotEmpty ? chosenProfession : null,
          currencyCode: _settings.currentCountry.currencyCode,
          city: _settings.userCity,
          countryCode: _settings.currentCountry.code,
        );

        if (!mounted) return;
        setState(() => _isGoogleLoading = false);

        if (res['success'] == true && res['user'] is Map<String, dynamic>) {
          _settings.applyServerUser(
            res['user'] as Map<String, dynamic>,
            token: res['token']?.toString(),
          );
          if (chosenProfession.isNotEmpty) {
            _settings.updateProfile(trade: chosenProfession);
          }
          unawaited(_settings.captureDeviceGpsLocation(openSettingsIfOff: false));
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Signed in with Google as ${_settings.userEmail}'),
              backgroundColor: AppColors.primary,
            ),
          );
          widget.onAuthSuccess();
          return;
        } else {
          setState(() {
            _errorMessage = (res['error'] ?? 'Google verification failed on server.').toString();
          });
          return;
        }
      } else {
        if (!mounted) return;
        setState(() => _isGoogleLoading = false);
        _settings.login(
          email: account.email,
          name: account.displayName ?? account.email.split('@').first,
          role: _selectedRole,
        );
        if (chosenProfession.isNotEmpty) {
          _settings.updateProfile(trade: chosenProfession);
        }
        if (account.photoUrl != null && account.photoUrl!.isNotEmpty) {
          _settings.updateProfile(avatarUrl: account.photoUrl!);
        }
        unawaited(_settings.captureDeviceGpsLocation(openSettingsIfOff: false));
        widget.onAuthSuccess();
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isGoogleLoading = false;
        if (e.toString().contains('sign_in_failed') || e.toString().contains('10')) {
          _errorMessage =
              'Google Sign-In configuration error (code 10). Verify SHA-1 & package com.localfix.mobile in Google Cloud OAuth.';
        } else {
          _errorMessage = 'Google Sign-In cancelled or failed. Please try again.';
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentScene = _fixerScenes[_sceneIndex];

    return Scaffold(
      backgroundColor: const Color(0xFF090612),
      body: Stack(
        fit: StackFit.expand,
        children: [
          // 1. LIVE FULL-SCREEN BACKGROUND VIDEO / MULTI-FIXER MOTION REEL
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 1100),
            switchInCurve: Curves.easeInOut,
            switchOutCurve: Curves.easeInOut,
            child: AnimatedBuilder(
              key: ValueKey(_sceneIndex),
              animation: _kenBurnsCtrl,
              builder: (_, child) {
                final scale = 1.04 + (_kenBurnsCtrl.value * 0.10);
                final dx = (_kenBurnsCtrl.value - 0.5) * 16;
                return Transform.translate(
                  offset: Offset(dx, 0),
                  child: Transform.scale(scale: scale, child: child),
                );
              },
              child: SizedBox.expand(
                child: Image.asset(
                  currentScene.assetPath,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(color: const Color(0xFF140B29)),
                ),
              ),
            ),
          ),

          // Live looping background repair video overlay (blends softly when buffered)
          if (_bgVideoReady && _bgVideoCtrl != null && _sceneIndex % 2 == 1)
            Opacity(
              opacity: 0.45,
              child: FittedBox(
                fit: BoxFit.cover,
                child: SizedBox(
                  width: _bgVideoCtrl!.value.size.width,
                  height: _bgVideoCtrl!.value.size.height,
                  child: VideoPlayer(_bgVideoCtrl!),
                ),
              ),
            ),

          // 2. EXECUTIVE DARK CHARCOAL & TRADE BLUE CINEMATIC SCRIM
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  const Color(0xFF0D1420).withValues(alpha: 0.74),
                  const Color(0xFF132238).withValues(alpha: 0.62),
                  const Color(0xFF0A0F17).withValues(alpha: 0.90),
                ],
              ),
            ),
          ),

          // 3. FOREGROUND PROFESSIONAL GLASSMORPHIC AUTH UI
          SafeArea(
            child: Column(
              children: [
                // Top Bar: Back + Live Fixer Showcase Pill
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      if (widget.onBack != null)
                        InkWell(
                          onTap: widget.onBack,
                          borderRadius: BorderRadius.circular(14),
                          child: Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.40),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: Colors.white24),
                            ),
                            child: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 17),
                          ),
                        )
                      else
                        const SizedBox(width: 40),
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 450),
                        child: Container(
                          key: ValueKey(currentScene.label),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.45),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: Colors.white24),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 7,
                                height: 7,
                                decoration: const BoxDecoration(
                                  color: Color(0xFF34D399),
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 7),
                              Text(
                                currentScene.label,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11.5,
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

                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(20, 6, 20, 24),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 440),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            // Glowing New Purple LocalFix Brand Logo
                            Container(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(20),
                                boxShadow: [
                                  BoxShadow(
                                    color: AppColors.primary.withValues(alpha: 0.55),
                                    blurRadius: 28,
                                    offset: const Offset(0, 8),
                                  ),
                                ],
                              ),
                              child: const LocalFixLogo(size: 68, isDark: true),
                            ),
                            const SizedBox(height: 14),
                            Text(
                              _isSignUp ? 'Join LocalFix Pro' : 'Welcome Back',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 26,
                                fontWeight: FontWeight.w900,
                                letterSpacing: -0.6,
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              _isSignUp
                                  ? 'Hire verified fixers or grow your trade with escrow-protected jobs.'
                                  : 'Sign in securely with Google to access your LocalFix workspace.',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Color(0xFFD8D0F0),
                                fontSize: 13,
                                height: 1.4,
                              ),
                            ),
                            const SizedBox(height: 20),

                            // Frosted Glassmorphic Auth Card
                            ClipRRect(
                              borderRadius: BorderRadius.circular(24),
                              child: BackdropFilter(
                                filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                                child: Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(20),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF141B29).withValues(alpha: 0.84),
                                    borderRadius: BorderRadius.circular(24),
                                    border: Border.all(
                                      color: Colors.white.withValues(alpha: 0.16),
                                      width: 1.2,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withValues(alpha: 0.45),
                                        blurRadius: 30,
                                        offset: const Offset(0, 14),
                                      ),
                                    ],
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      // Executive Segmented Switcher
                                      Container(
                                        height: 44,
                                        padding: const EdgeInsets.all(4),
                                        decoration: BoxDecoration(
                                          color: Colors.black.withValues(alpha: 0.35),
                                          borderRadius: BorderRadius.circular(14),
                                          border: Border.all(color: Colors.white12),
                                        ),
                                        child: Row(
                                          children: [
                                            Expanded(
                                              child: GestureDetector(
                                                onTap: () => setState(() {
                                                  _isSignUp = false;
                                                  _errorMessage = null;
                                                }),
                                                child: AnimatedContainer(
                                                  duration: const Duration(milliseconds: 200),
                                                  decoration: BoxDecoration(
                                                    gradient: !_isSignUp ? AppColors.primaryGradient : null,
                                                    borderRadius: BorderRadius.circular(10),
                                                  ),
                                                  alignment: Alignment.center,
                                                  child: Text(
                                                    'Log In',
                                                    style: TextStyle(
                                                      color: !_isSignUp ? Colors.white : Colors.white60,
                                                      fontWeight: FontWeight.w800,
                                                      fontSize: 13.5,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                            Expanded(
                                              child: GestureDetector(
                                                onTap: () => setState(() {
                                                  _isSignUp = true;
                                                  _errorMessage = null;
                                                }),
                                                child: AnimatedContainer(
                                                  duration: const Duration(milliseconds: 200),
                                                  decoration: BoxDecoration(
                                                    gradient: _isSignUp ? AppColors.primaryGradient : null,
                                                    borderRadius: BorderRadius.circular(10),
                                                  ),
                                                  alignment: Alignment.center,
                                                  child: Text(
                                                    'Sign Up',
                                                    style: TextStyle(
                                                      color: _isSignUp ? Colors.white : Colors.white60,
                                                      fontWeight: FontWeight.w800,
                                                      fontSize: 13.5,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),

                                      if (_isSignUp) ...[
                                        const SizedBox(height: 18),
                                        const Text(
                                          'SELECT YOUR ROLE',
                                          style: TextStyle(
                                            color: Color(0xFF7DD3FC),
                                            fontSize: 11,
                                            fontWeight: FontWeight.w800,
                                            letterSpacing: 0.7,
                                          ),
                                        ),
                                        const SizedBox(height: 8),
                                        Row(
                                          children: [
                                            _buildRoleCard(
                                              role: 'Customer',
                                              subtitle: 'Hire & track fixers',
                                              icon: Icons.person_outline_rounded,
                                            ),
                                            const SizedBox(width: 10),
                                            _buildRoleCard(
                                              role: 'Artisan',
                                              subtitle: 'Fixer / Technician',
                                              icon: Icons.handyman_rounded,
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 16),
                                        const Text(
                                          'YOUR PROFESSION *',
                                          style: TextStyle(
                                            color: Color(0xFF7DD3FC),
                                            fontSize: 11,
                                            fontWeight: FontWeight.w800,
                                            letterSpacing: 0.7,
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                        TextField(
                                          controller: _professionController,
                                          style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600),
                                          decoration: InputDecoration(
                                            hintText: 'e.g. Plumber, Electrician, Mechanic...',
                                            hintStyle: const TextStyle(color: Colors.white38, fontSize: 13),
                                            prefixIcon: const Icon(Icons.work_outline_rounded, color: Color(0xFFF58220), size: 19),
                                            filled: true,
                                            fillColor: Colors.black.withValues(alpha: 0.35),
                                            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                                            border: OutlineInputBorder(
                                              borderRadius: BorderRadius.circular(14),
                                              borderSide: const BorderSide(color: Colors.white24),
                                            ),
                                            enabledBorder: OutlineInputBorder(
                                              borderRadius: BorderRadius.circular(14),
                                              borderSide: const BorderSide(color: Colors.white24),
                                            ),
                                            focusedBorder: OutlineInputBorder(
                                              borderRadius: BorderRadius.circular(14),
                                              borderSide: const BorderSide(color: Color(0xFF2196F3), width: 1.6),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 8),
                                        Wrap(
                                          spacing: 6,
                                          runSpacing: 6,
                                          children: _quickTrades.map((t) {
                                            return GestureDetector(
                                              onTap: () => setState(() => _professionController.text = t),
                                              child: Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                                decoration: BoxDecoration(
                                                  color: Colors.white.withValues(alpha: 0.08),
                                                  borderRadius: BorderRadius.circular(12),
                                                  border: Border.all(color: Colors.white12),
                                                ),
                                                child: Text(
                                                  t,
                                                  style: const TextStyle(color: Colors.white70, fontSize: 10.5, fontWeight: FontWeight.w700),
                                                ),
                                              ),
                                            );
                                          }).toList(),
                                        ),
                                      ],

                                      if (_errorMessage != null) ...[
                                        const SizedBox(height: 14),
                                        Container(
                                          width: double.infinity,
                                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                          decoration: BoxDecoration(
                                            color: AppColors.fbLoveRed.withValues(alpha: 0.16),
                                            borderRadius: BorderRadius.circular(12),
                                            border: Border.all(color: AppColors.fbLoveRed.withValues(alpha: 0.5)),
                                          ),
                                          child: Row(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              const Icon(Icons.error_outline_rounded, color: Color(0xFFFCA5A5), size: 16),
                                              const SizedBox(width: 8),
                                              Expanded(
                                                child: Text(
                                                  _errorMessage!,
                                                  style: const TextStyle(
                                                    color: Color(0xFFFECACA),
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w600,
                                                    height: 1.35,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],

                                      const SizedBox(height: 20),

                                      // High-Contrast Official Google Button
                                      SizedBox(
                                        width: double.infinity,
                                        height: 52,
                                        child: ElevatedButton(
                                          onPressed: _isGoogleLoading ? null : _handleRealGoogleSignIn,
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: Colors.white,
                                            foregroundColor: const Color(0xFF0F172A),
                                            elevation: 0,
                                            shape: RoundedRectangleBorder(
                                              borderRadius: BorderRadius.circular(14),
                                            ),
                                          ),
                                          child: _isGoogleLoading
                                              ? const SizedBox(
                                                  width: 20,
                                                  height: 20,
                                                  child: CircularProgressIndicator(
                                                    color: Color(0xFF1580D8),
                                                    strokeWidth: 2.4,
                                                  ),
                                                )
                                              : Row(
                                                  mainAxisAlignment: MainAxisAlignment.center,
                                                  children: [
                                                    const _GoogleLogoMark(size: 20),
                                                    const SizedBox(width: 12),
                                                    Text(
                                                      _isSignUp ? 'Sign up with Google' : 'Continue with Google',
                                                      style: const TextStyle(
                                                        fontSize: 14.5,
                                                        fontWeight: FontWeight.w800,
                                                        letterSpacing: -0.1,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                        ),
                                      ),

                                      const SizedBox(height: 12),
                                      const Row(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          Icon(Icons.lock_outline_rounded, size: 13, color: Colors.white54),
                                          SizedBox(width: 5),
                                          Text(
                                            'Instant & secure Google authentication',
                                            style: TextStyle(color: Colors.white60, fontSize: 11.5, fontWeight: FontWeight.w500),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),

                            const SizedBox(height: 18),

                            // Trust Badges Strip
                            Wrap(
                              alignment: WrapAlignment.center,
                              spacing: 14,
                              runSpacing: 8,
                              children: [
                                _buildTrustBadge(Icons.verified_user_outlined, 'Verified Fixers'),
                                _buildTrustBadge(Icons.shield_outlined, 'Escrow Protected'),
                                _buildTrustBadge(Icons.public_rounded, 'Global GPS'),
                              ],
                            ),
                            const SizedBox(height: 12),
                            GestureDetector(
                              onTap: () => LegalPoliciesSheet.show(context),
                              child: const Text(
                                'Terms of Service · Privacy Policy · Escrow Refund Policy',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: Colors.white60,
                                  fontSize: 11,
                                  decoration: TextDecoration.underline,
                                  decorationColor: Colors.white38,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRoleCard({
    required String role,
    required String subtitle,
    required IconData icon,
  }) {
    final isSelected = _selectedRole == role;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _selectedRole = role),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(
            color: isSelected
                ? AppColors.primary.withValues(alpha: 0.32)
                : Colors.black.withValues(alpha: 0.30),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isSelected ? const Color(0xFF38BDF8) : Colors.white12,
              width: isSelected ? 1.6 : 1,
            ),
          ),
          child: Row(
            children: [
              Icon(icon, size: 20, color: isSelected ? const Color(0xFF7DD3FC) : Colors.white60),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      role == 'Artisan' ? 'Fixer' : role,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white60,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTrustBadge(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12.5, color: const Color(0xFFF58220)),
          const SizedBox(width: 5),
          Text(label, style: const TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}

class _GoogleLogoMark extends StatelessWidget {
  final double size;
  const _GoogleLogoMark({this.size = 20});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _GoogleLogoPainter()),
    );
  }
}

class _GoogleLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;
    final double stroke = w * 0.21;
    final rect = Rect.fromLTWH(stroke / 2, stroke / 2, w - stroke, h - stroke);

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.butt;

    paint.color = const Color(0xFFEA4335);
    canvas.drawArc(rect, -2.45, 1.85, false, paint);
    paint.color = const Color(0xFFFBBC05);
    canvas.drawArc(rect, 2.35, 1.50, false, paint);
    paint.color = const Color(0xFF34A853);
    canvas.drawArc(rect, 0.72, 1.65, false, paint);
    paint.color = const Color(0xFF4285F4);
    canvas.drawArc(rect, -0.05, 0.80, false, paint);

    final barPaint = Paint()
      ..color = const Color(0xFF4285F4)
      ..style = PaintingStyle.fill;
    canvas.drawRect(
      Rect.fromLTWH(w * 0.50, h * 0.41, w * 0.46, stroke * 0.92),
      barPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
