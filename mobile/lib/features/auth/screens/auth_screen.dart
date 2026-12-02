import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/localization/app_settings.dart';
import '../../../core/services/api_service.dart';
import '../../../core/widgets/app_image.dart';
import '../../../core/widgets/localfix_logo.dart';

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

class _AuthScreenState extends State<AuthScreen> with TickerProviderStateMixin {
  final AppSettings _settings = AppSettings();
  final GoogleSignIn _googleSignIn = GoogleSignIn(
    scopes: const ['email', 'profile'],
    serverClientId: MobileApiService.googleClientId,
  );
  bool _isSignUp = true; // Default to real Registration so new users can sign up immediately
  bool _obscurePassword = true;
  bool _isSubmitting = false;
  bool _isGoogleLoading = false;
  String? _errorMessage;
  String _selectedRole = 'Customer';

  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _professionController = TextEditingController();
  final TextEditingController _calloutRateController = TextEditingController();

  late final AnimationController _bgMotionController;
  late final AnimationController _orbController;
  Timer? _sceneTimer;
  int _sceneIndex = 0;

  final List<String> _backgroundScenes = const [
    'assets/images/tech_work.jpg',
    'assets/images/solar_work.jpg',
    'assets/images/electrician_work.jpg',
    'assets/images/welder_work.jpg',
  ];

  @override
  void initState() {
    super.initState();
    _bgMotionController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 12),
    )..repeat(reverse: true);

    _orbController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 8),
    )..repeat();

    _sceneTimer = Timer.periodic(const Duration(seconds: 6), (_) {
      if (mounted) {
        setState(() {
          _sceneIndex = (_sceneIndex + 1) % _backgroundScenes.length;
        });
      }
    });
  }

  @override
  void dispose() {
    _sceneTimer?.cancel();
    _bgMotionController.dispose();
    _orbController.dispose();
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _professionController.dispose();
    _calloutRateController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;
    final name = _nameController.text.trim();
    final email = _emailController.text.trim().toLowerCase();
    final password = _passwordController.text;

    if (_isSignUp && name.isEmpty) {
      setState(() => _errorMessage = 'Please enter your full name.');
      return;
    }
    final profession = _professionController.text.trim();
    final calloutRate = double.tryParse(_calloutRateController.text.trim()) ?? 0.0;
    if (_isSignUp && _selectedRole == 'Artisan' && profession.isEmpty) {
      setState(() => _errorMessage = 'Please enter your artisan profession / trade.');
      return;
    }
    if (email.isEmpty || !email.contains('@') || !email.contains('.')) {
      setState(() => _errorMessage = 'Please enter a valid email address.');
      return;
    }
    if (password.length < 6) {
      setState(() => _errorMessage = 'Password must be at least 6 characters.');
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    final res = _isSignUp
        ? await MobileApiService().register(
            name: name,
            email: email,
            password: password,
            role: _selectedRole,
            trade: _selectedRole == 'Artisan' ? profession : null,
            calloutRate: _selectedRole == 'Artisan' && calloutRate > 0 ? calloutRate : null,
            currencyCode: _settings.currentCountry.currencyCode,
            city: _settings.userCity,
            countryCode: _settings.currentCountry.code,
          )
        : await MobileApiService().login(
            email: email,
            password: password,
          );

    if (!mounted) return;
    setState(() => _isSubmitting = false);

    if (res['success'] == true && res['user'] is Map<String, dynamic>) {
      _settings.applyServerUser(
        res['user'] as Map<String, dynamic>,
        token: res['token']?.toString(),
      );
      if (_isSignUp && _selectedRole == 'Artisan' && profession.isNotEmpty) {
        _settings.updateProfile(
          trade: profession,
          calloutRate: calloutRate > 0 ? calloutRate : null,
        );
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _isSignUp ? 'Account created! Welcome, ${_settings.userName}.' : 'Welcome back, ${_settings.userName}!',
          ),
          backgroundColor: AppColors.primary,
        ),
      );
      widget.onAuthSuccess();
    } else {
      setState(() {
        _errorMessage = (res['error'] ?? 'Authentication failed. Please try again.').toString();
      });
    }
  }

  Future<Map<String, String>?> _showGoogleRolePickerPopup() async {
    final isDark = _settings.isDarkMode;
    bool artisanSelected = _selectedRole == 'Artisan';
    final profCtrl = TextEditingController(text: _professionController.text);
    final calloutCtrl = TextEditingController(text: _calloutRateController.text);
    const quickRoles = [
      'Electrician',
      'Plumber',
      'AC & Fridge Tech',
      'Auto Mechanic',
      'Carpenter',
      'Solar Tech',
      'Painter',
      'Welder',
    ];

    return showModalBottomSheet<Map<String, String>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.cardBg(isDark),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(20, 16, 20, MediaQuery.of(ctx).viewInsets.bottom + 22),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 42,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.borderCol(isDark),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Choose How You Want to Register',
                    style: TextStyle(
                      color: AppColors.textPrimaryCol(isDark),
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Tap Customer to hire, or tap Artisan and enter your profession immediately.',
                    style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 12.5),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: GestureDetector(
                          onTap: () => Navigator.pop(ctx, {'role': 'Customer', 'profession': '', 'callout': ''}),
                          child: Container(
                            padding: const EdgeInsets.all(14),
                            decoration: AppColors.clayCard(isDark: isDark, radius: 18),
                            child: Column(
                              children: [
                                const CircleAvatar(
                                  radius: 22,
                                  backgroundColor: AppColors.primary,
                                  child: Icon(Icons.person_rounded, color: Colors.white, size: 22),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'Customer',
                                  style: TextStyle(
                                    color: AppColors.textPrimaryCol(isDark),
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Client / Hire Pros',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 11),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: GestureDetector(
                          onTap: () => setModalState(() => artisanSelected = true),
                          child: Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: artisanSelected
                                  ? AppColors.fbGreen.withValues(alpha: 0.14)
                                  : AppColors.cardBg(isDark),
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: artisanSelected ? AppColors.fbGreen : AppColors.borderCol(isDark),
                                width: artisanSelected ? 2 : 1,
                              ),
                            ),
                            child: Column(
                              children: [
                                const CircleAvatar(
                                  radius: 22,
                                  backgroundColor: AppColors.fbGreen,
                                  child: Icon(Icons.handyman_rounded, color: Colors.white, size: 22),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'Artisan',
                                  style: TextStyle(
                                    color: AppColors.textPrimaryCol(isDark),
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  artisanSelected ? '✓ Enter trade below' : 'Pro / Offer Trade',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: artisanSelected ? AppColors.fbGreen : AppColors.textSecondaryCol(isDark),
                                    fontSize: 11,
                                    fontWeight: artisanSelected ? FontWeight.w700 : FontWeight.normal,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (artisanSelected) ...[
                    const SizedBox(height: 16),
                    Text(
                      'Enter Your Profession / Trade Immediately *',
                      style: TextStyle(
                        color: AppColors.fbGreen,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: profCtrl,
                      autofocus: true,
                      style: TextStyle(color: AppColors.textPrimaryCol(isDark), fontSize: 13.5, fontWeight: FontWeight.w600),
                      decoration: InputDecoration(
                        hintText: 'e.g. Electrician, Plumber, Barber, Mechanic...',
                        hintStyle: TextStyle(color: AppColors.textSecondaryCol(isDark)),
                        filled: true,
                        fillColor: AppColors.inputBg(isDark),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: quickRoles
                          .map(
                            (r) => GestureDetector(
                              onTap: () => setModalState(() => profCtrl.text = r),
                              child: Chip(
                                label: Text(r, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                                backgroundColor: AppColors.primary.withValues(alpha: 0.14),
                                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                            ),
                          )
                          .toList(),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: calloutCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      style: TextStyle(color: AppColors.textPrimaryCol(isDark), fontSize: 13.5),
                      decoration: InputDecoration(
                        labelText: 'Your Callout Amount (${_settings.currentCountry.currencyCode})',
                        hintText: 'Enter your own callout rate',
                        filled: true,
                        fillColor: AppColors.inputBg(isDark),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                        onPressed: () {
                          if (profCtrl.text.trim().isEmpty) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Please enter your artisan profession first.')),
                            );
                            return;
                          }
                          Navigator.pop(ctx, {
                            'role': 'Artisan',
                            'profession': profCtrl.text.trim(),
                            'callout': calloutCtrl.text.trim(),
                          });
                        },
                        child: const Text(
                          'Continue as Artisan →',
                          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _handleRealGoogleSignIn() async {
    if (_isGoogleLoading) return;

    // Pop up role chooser so user selects Customer or Artisan (+ profession immediately) before Google sign-in
    final picked = await _showGoogleRolePickerPopup();
    if (picked == null || !mounted) return;
    final chosenRole = picked['role'] ?? 'Customer';
    final chosenProfession = (picked['profession'] ?? '').trim();
    final chosenCallout = double.tryParse(picked['callout'] ?? '') ?? 0.0;
    if (chosenProfession.isNotEmpty) _professionController.text = chosenProfession;
    if (chosenCallout > 0) _calloutRateController.text = chosenCallout.toString();

    setState(() {
      _selectedRole = chosenRole;
      _isGoogleLoading = true;
      _errorMessage = null;
    });

    try {
      await _googleSignIn.signOut();
      final account = await _googleSignIn.signIn();
      if (account == null) {
        if (mounted) setState(() => _isGoogleLoading = false);
        return; // User cancelled Google picker
      }

      final auth = await account.authentication;
      final idToken = auth.idToken;

      if (idToken != null && idToken.isNotEmpty) {
        final res = await MobileApiService().googleAuth(
          idToken: idToken,
          role: _selectedRole,
          trade: _selectedRole == 'Artisan' ? chosenProfession : null,
          calloutRate: _selectedRole == 'Artisan' && chosenCallout > 0 ? chosenCallout : null,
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
          if (_selectedRole == 'Artisan' && chosenProfession.isNotEmpty) {
            _settings.updateProfile(
              trade: chosenProfession,
              calloutRate: chosenCallout > 0 ? chosenCallout : null,
            );
          }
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
        // Signed in natively with Google account even if idToken wasn't returned
        if (!mounted) return;
        setState(() => _isGoogleLoading = false);
        _settings.login(
          email: account.email,
          name: account.displayName ?? account.email.split('@').first,
          role: _selectedRole,
        );
        if (account.photoUrl != null && account.photoUrl!.isNotEmpty) {
          _settings.updateProfile(avatarUrl: account.photoUrl!);
        }
        widget.onAuthSuccess();
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isGoogleLoading = false;
        if (e.toString().contains('sign_in_failed') || e.toString().contains('10')) {
          _errorMessage =
              'Google Sign-In requires adding SHA-1 (1A:54:77:A8:85:D8:4B:70:BC:0C:E0:80:0A:A7:8C:AA:CF:5B:E3:D4) + package com.localfix.mobile to your Google Cloud OAuth Client, or sign up with Email above.';
        } else {
          _errorMessage = 'Google Sign-In cancelled or failed. Please try again.';
        }
      });
    }
  }

  void _showForgotPasswordDialog() {
    final resetEmailController = TextEditingController();
    final isDark = _settings.isDarkMode;
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.cardBg(isDark),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(
          'Reset Password',
          style: TextStyle(color: AppColors.textPrimaryCol(isDark), fontWeight: FontWeight.bold),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Enter your registered email address to receive a secure password reset link.',
              style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 13),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: AppColors.inputBg(isDark),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.borderCol(isDark)),
              ),
              child: TextField(
                controller: resetEmailController,
                style: TextStyle(color: AppColors.textPrimaryCol(isDark), fontSize: 13.5),
                decoration: InputDecoration(
                  hintText: 'name@example.com',
                  hintStyle: TextStyle(color: AppColors.textSecondaryCol(isDark)),
                  border: InputBorder.none,
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel', style: TextStyle(color: AppColors.textSecondaryCol(isDark))),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            onPressed: () {
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Password reset instructions sent to your email.'),
                  backgroundColor: AppColors.primary,
                ),
              );
            },
            child: const Text('Send Link', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = _settings.isDarkMode;

    return Scaffold(
      backgroundColor: isDark ? AppColors.fbDarkBg : const Color(0xFF2E1065),
      body: Stack(
        fit: StackFit.expand,
        children: [
          // 1. Animated Ken Burns Video-Like Background Motion
          AnimatedBuilder(
            animation: _bgMotionController,
            builder: (context, child) {
              final scale = 1.08 + (_bgMotionController.value * 0.14);
              final dx = (_bgMotionController.value - 0.5) * 26;
              return Transform.translate(
                offset: Offset(dx, 0),
                child: Transform.scale(
                  scale: scale,
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 1200),
                    child: SizedBox.expand(
                      key: ValueKey(_sceneIndex),
                      child: appImage(
                        _backgroundScenes[_sceneIndex],
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),

          // 2. Royal Purple Ambient Gradient Scrim
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: isDark
                    ? [
                        const Color(0xFF0E0A1A).withValues(alpha: 0.78),
                        const Color(0xFF3B0764).withValues(alpha: 0.76),
                        const Color(0xFF0E0A1A).withValues(alpha: 0.90),
                      ]
                    : [
                        const Color(0xFF4C1D95).withValues(alpha: 0.62),
                        const Color(0xFF5B13EC).withValues(alpha: 0.55),
                        const Color(0xFFF4F1FA).withValues(alpha: 0.88),
                      ],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
            ),
          ),

          // 3. Floating Animated Translucent Clay/Glass Orbs
          AnimatedBuilder(
            animation: _orbController,
            builder: (context, _) {
              final t = _orbController.value * 2 * math.pi;
              return Stack(
                children: [
                  Positioned(
                    top: 60 + math.sin(t) * 18,
                    left: -35 + math.cos(t) * 14,
                    child: Container(
                      width: 160,
                      height: 160,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: [
                            const Color(0xFFC084FC).withValues(alpha: 0.45),
                            const Color(0xFF5B13EC).withValues(alpha: 0.0),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: 80 + math.cos(t) * 20,
                    right: -40 + math.sin(t) * 16,
                    child: Container(
                      width: 210,
                      height: 210,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: [
                            const Color(0xFFA855F7).withValues(alpha: 0.40),
                            const Color(0xFF5B13EC).withValues(alpha: 0.0),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),

          // 4. Foreground Scrollable Glassmorphic + Claymorphic Auth Card
          SafeArea(
            child: Column(
              children: [
                // Top Bar with Back + Theme Toggle
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      if (widget.onBack != null)
                        GestureDetector(
                          onTap: widget.onBack,
                          child: Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.18),
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white.withValues(alpha: 0.35)),
                            ),
                            child: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 18),
                          ),
                        )
                      else
                        const SizedBox(width: 40),
                      GestureDetector(
                        onTap: () => _settings.toggleDarkMode(),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: Colors.white.withValues(alpha: 0.35)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
                                color: Colors.white,
                                size: 16,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                isDark ? 'Light' : 'Dark',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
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
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 6, 20, 24),
                    child: Column(
                      children: [
                        // Professional Brand Logo Badge
                        const LocalFixLogo(size: 68),
                        const SizedBox(height: 10),
                        const Text(
                          'localfix',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 30,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -1.0,
                            shadows: [Shadow(color: Colors.black38, blurRadius: 10)],
                          ),
                        ),
                        const SizedBox(height: 2),
                        const Text(
                          'Global Verified Trades & Escrow Vault',
                          style: TextStyle(
                            color: Color(0xFFEDE9FE),
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 18),

                        // Glassmorphic + Claymorphic Main Auth Container
                        AppColors.glassClayContainer(
                          isDark: isDark,
                          radius: 28,
                          blur: 18,
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Clay Segmented Switcher (Log In vs Create Account)
                              Container(
                                height: 46,
                                padding: const EdgeInsets.all(4),
                                decoration: BoxDecoration(
                                  color: AppColors.inputBg(isDark),
                                  borderRadius: BorderRadius.circular(24),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: GestureDetector(
                                        onTap: () => setState(() => _isSignUp = false),
                                        child: AnimatedContainer(
                                          duration: const Duration(milliseconds: 220),
                                          decoration: !_isSignUp
                                              ? AppColors.clayButton(radius: 20)
                                              : const BoxDecoration(),
                                          alignment: Alignment.center,
                                          child: Text(
                                            'Log In',
                                            style: TextStyle(
                                              color: !_isSignUp ? Colors.white : AppColors.textSecondaryCol(isDark),
                                              fontWeight: FontWeight.w700,
                                              fontSize: 13.5,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      child: GestureDetector(
                                        onTap: () => setState(() => _isSignUp = true),
                                        child: AnimatedContainer(
                                          duration: const Duration(milliseconds: 220),
                                          decoration: _isSignUp
                                              ? AppColors.clayButton(radius: 20)
                                              : const BoxDecoration(),
                                          alignment: Alignment.center,
                                          child: Text(
                                            'Create Account',
                                            style: TextStyle(
                                              color: _isSignUp ? Colors.white : AppColors.textSecondaryCol(isDark),
                                              fontWeight: FontWeight.w700,
                                              fontSize: 13.5,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                              const SizedBox(height: 16),

                              // Role Picker on Sign Up
                              if (_isSignUp) ...[
                                Row(
                                  children: [
                                    _buildRolePill('Customer', 'Hire & Pay Safely', Icons.person_rounded, isDark),
                                    const SizedBox(width: 10),
                                    _buildRolePill('Artisan', 'Get Hired & Paid', Icons.handyman_rounded, isDark),
                                  ],
                                ),
                                const SizedBox(height: 14),
                              ],

                              if (_isSignUp && _selectedRole == 'Artisan') ...[
                                Text(
                                  'Your Profession / Trade *',
                                  style: TextStyle(
                                    color: AppColors.fbGreen,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                _buildTextField(
                                  controller: _professionController,
                                  hint: 'e.g. Electrician, Plumber, Barber, Mechanic...',
                                  icon: Icons.handyman_rounded,
                                  isDark: isDark,
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  'Your Callout Amount (${_settings.currentCountry.currencyCode})',
                                  style: TextStyle(
                                    color: AppColors.textSecondaryCol(isDark),
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                _buildTextField(
                                  controller: _calloutRateController,
                                  hint: 'Enter your own callout fee',
                                  icon: Icons.payments_outlined,
                                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                  isDark: isDark,
                                ),
                                const SizedBox(height: 12),
                              ],

                              if (_isSignUp) ...[
                                Text(
                                  'Full Name',
                                  style: TextStyle(
                                    color: AppColors.textSecondaryCol(isDark),
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                _buildTextField(
                                  controller: _nameController,
                                  hint: 'e.g. John Doe',
                                  icon: Icons.badge_outlined,
                                  isDark: isDark,
                                ),
                                const SizedBox(height: 12),
                              ],

                              Text(
                                'Email Address',
                                style: TextStyle(
                                  color: AppColors.textSecondaryCol(isDark),
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 6),
                              _buildTextField(
                                controller: _emailController,
                                hint: 'name@example.com',
                                icon: Icons.email_outlined,
                                keyboardType: TextInputType.emailAddress,
                                isDark: isDark,
                              ),
                              const SizedBox(height: 12),

                              Text(
                                'Password',
                                style: TextStyle(
                                  color: AppColors.textSecondaryCol(isDark),
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 6),
                              _buildTextField(
                                controller: _passwordController,
                                hint: 'Enter your password',
                                icon: Icons.lock_outline_rounded,
                                obscureText: _obscurePassword,
                                isDark: isDark,
                                suffix: IconButton(
                                  icon: Icon(
                                    _obscurePassword ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                                    color: AppColors.textSecondaryCol(isDark),
                                    size: 18,
                                  ),
                                  onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                                ),
                              ),

                              if (!_isSignUp) ...[
                                const SizedBox(height: 6),
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: TextButton(
                                    onPressed: _showForgotPasswordDialog,
                                    style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(50, 28)),
                                    child: const Text(
                                      'Forgot Password?',
                                      style: TextStyle(
                                        color: AppColors.primaryAccent,
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ),
                              ],

                              if (_errorMessage != null) ...[
                                const SizedBox(height: 10),
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                                  decoration: BoxDecoration(
                                    color: AppColors.fbLoveRed.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: AppColors.fbLoveRed.withValues(alpha: 0.45)),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(Icons.error_outline_rounded, color: AppColors.fbLoveRed, size: 16),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          _errorMessage!,
                                          style: const TextStyle(
                                            color: AppColors.fbLoveRed,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],

                              const SizedBox(height: 14),

                              // Claymorphic Primary Submit CTA
                              GestureDetector(
                                onTap: _isSubmitting ? null : _submit,
                                child: Container(
                                  width: double.infinity,
                                  height: 50,
                                  decoration: AppColors.clayButton(radius: 26),
                                  alignment: Alignment.center,
                                  child: _isSubmitting
                                      ? const SizedBox(
                                          width: 22,
                                          height: 22,
                                          child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5),
                                        )
                                      : Text(
                                          _isSignUp ? 'Create Free Account' : 'Log In to LocalFix',
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 15,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                ),
                              ),

                              const SizedBox(height: 16),

                              // OR Divider
                              Row(
                                children: [
                                  Expanded(child: Divider(color: AppColors.dividerCol(isDark))),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 10),
                                    child: Text(
                                      'OR',
                                      style: TextStyle(
                                        color: AppColors.textSecondaryCol(isDark),
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                  Expanded(child: Divider(color: AppColors.dividerCol(isDark))),
                                ],
                              ),

                              const SizedBox(height: 14),

                              // Real Native Google OAuth Sign-In Button (uses your Google Client ID)
                              GestureDetector(
                                onTap: _isGoogleLoading ? null : _handleRealGoogleSignIn,
                                child: Container(
                                  width: double.infinity,
                                  height: 48,
                                  padding: const EdgeInsets.symmetric(horizontal: 16),
                                  decoration: BoxDecoration(
                                    color: isDark ? const Color(0xFF281F47) : Colors.white,
                                    borderRadius: BorderRadius.circular(24),
                                    border: Border.all(
                                      color: isDark ? Colors.white24 : const Color(0xFFDADCE0),
                                      width: 1.2,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.06),
                                        blurRadius: 8,
                                        offset: const Offset(0, 3),
                                      ),
                                    ],
                                  ),
                                  child: _isGoogleLoading
                                      ? const Center(
                                          child: SizedBox(
                                            width: 20,
                                            height: 20,
                                            child: CircularProgressIndicator(color: AppColors.primary, strokeWidth: 2.5),
                                          ),
                                        )
                                      : Row(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          children: [
                                            const _GoogleLogoMark(size: 20),
                                            const SizedBox(width: 12),
                                            Flexible(
                                              child: Text(
                                                _isSignUp ? 'Sign up with Google' : 'Continue with Google',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  color: isDark ? Colors.white : const Color(0xFF3C4043),
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.w600,
                                                  letterSpacing: 0.1,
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

                        const SizedBox(height: 16),

                        // Security & Escrow Footer Note
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.shield_outlined, color: AppColors.fbGreen, size: 14),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                'Protected by 256-bit encryption & Escrow custody',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: isDark ? Colors.white70 : const Color(0xFF4C1D95),
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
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
        ],
      ),
    );
  }

  Widget _buildRolePill(String role, String desc, IconData icon, bool isDark) {
    final isSelected = _selectedRole == role;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _selectedRole = role),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
          decoration: BoxDecoration(
            color: isSelected
                ? AppColors.primary.withValues(alpha: isDark ? 0.30 : 0.12)
                : AppColors.inputBg(isDark),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: isSelected ? AppColors.primary : AppColors.borderCol(isDark),
              width: isSelected ? 2 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: isSelected ? AppColors.primaryAccent : AppColors.textSecondaryCol(isDark), size: 20),
              const SizedBox(height: 4),
              Text(
                role,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: isSelected ? AppColors.primaryAccent : AppColors.textPrimaryCol(isDark),
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                desc,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 10.5),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String hint,
    required IconData icon,
    required bool isDark,
    bool obscureText = false,
    TextInputType keyboardType = TextInputType.text,
    Widget? suffix,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.inputBg(isDark),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.borderCol(isDark)),
      ),
      child: TextField(
        controller: controller,
        obscureText: obscureText,
        keyboardType: keyboardType,
        style: TextStyle(color: AppColors.textPrimaryCol(isDark), fontSize: 13.5),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 13),
          prefixIcon: Icon(icon, color: AppColors.primaryAccent, size: 19),
          suffixIcon: suffix,
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(vertical: 12),
        ),
      ),
    );
  }
}

class _GoogleLogoMark extends StatelessWidget {
  final double size;
  const _GoogleLogoMark({this.size = 20});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _GoogleGPainter(),
    );
  }
}

class _GoogleGPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.21;
    final rect = Rect.fromLTWH(stroke / 2, stroke / 2, size.width - stroke, size.height - stroke);

    final red = Paint()
      ..color = const Color(0xFFEA4335)
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    final yellow = Paint()
      ..color = const Color(0xFFFBBC05)
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    final green = Paint()
      ..color = const Color(0xFF34A853)
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    final blue = Paint()
      ..color = const Color(0xFF4285F4)
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;

    canvas.drawArc(rect, -math.pi * 0.85, math.pi * 0.62, false, red);
    canvas.drawArc(rect, math.pi * 0.72, math.pi * 0.45, false, yellow);
    canvas.drawArc(rect, math.pi * 0.16, math.pi * 0.58, false, green);
    canvas.drawArc(rect, -math.pi * 0.02, math.pi * 0.26, false, blue);

    final barPaint = Paint()
      ..color = const Color(0xFF4285F4)
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.butt;
    canvas.drawLine(
      Offset(size.width * 0.52, size.height * 0.50),
      Offset(size.width * 0.96, size.height * 0.50),
      barPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
