import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/localization/app_settings.dart';
import '../../../core/widgets/app_image.dart';
import '../../../core/widgets/localfix_logo.dart';

class _OnboardingSlideData {
  final String topPhotoUrl;
  final String topTag;
  final IconData topFallbackIcon;
  final String bottomPhotoUrl;
  final String bottomTag;
  final IconData bottomFallbackIcon;
  final String titlePrefix;
  final String titleHighlight1;
  final String titleHighlight2;
  final String titleSuffix;
  final String subtitle;
  final String buttonText;

  const _OnboardingSlideData({
    required this.topPhotoUrl,
    required this.topTag,
    required this.topFallbackIcon,
    required this.bottomPhotoUrl,
    required this.bottomTag,
    required this.bottomFallbackIcon,
    required this.titlePrefix,
    required this.titleHighlight1,
    required this.titleHighlight2,
    required this.titleSuffix,
    required this.subtitle,
    required this.buttonText,
  });
}

class OnboardingSliderScreen extends StatefulWidget {
  final VoidCallback onFinishOnboarding;

  const OnboardingSliderScreen({
    super.key,
    required this.onFinishOnboarding,
  });

  @override
  State<OnboardingSliderScreen> createState() => _OnboardingSliderScreenState();
}

class _OnboardingSliderScreenState extends State<OnboardingSliderScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  static const Color _brandPurple = Color(0xFF1580D8);
  static const Color _brandOrange = Color(0xFFF58220);
  static const Color _softBlob = Color(0xFFEAF2FA);

  final List<_OnboardingSlideData> _slides = const [
    _OnboardingSlideData(
      topPhotoUrl: 'assets/images/fixer_kitchen.jpg',
      topTag: '#LocalFixPro',
      topFallbackIcon: Icons.handyman_rounded,
      bottomPhotoUrl: 'assets/images/avatar_chioma.jpg',
      bottomTag: '#HappyCustomer',
      bottomFallbackIcon: Icons.person_rounded,
      titlePrefix: 'Experience ',
      titleHighlight1: 'Effortless Local\n',
      titleHighlight2: 'Service',
      titleSuffix: ' Solutions',
      subtitle:
          'Connect with background-checked fixers — plumbers, solar engineers, electricians, and home repair pros — anywhere in the world.',
      buttonText: 'Next',
    ),
    _OnboardingSlideData(
      topPhotoUrl: 'assets/images/plumber_work.jpg',
      topTag: '#VerifiedFixer',
      topFallbackIcon: Icons.verified_user_rounded,
      bottomPhotoUrl: 'assets/images/avatar_babatunde.jpg',
      bottomTag: '#ProtectedClient',
      bottomFallbackIcon: Icons.shield_rounded,
      titlePrefix: 'Secure ',
      titleHighlight1: '100% Protected\n',
      titleHighlight2: 'Escrow',
      titleSuffix: ' Payments',
      subtitle:
          'Your funds stay locked safely in the LocalFix Escrow Vault and are released only after you inspect and approve the fixer’s work.',
      buttonText: 'Next',
    ),
    _OnboardingSlideData(
      topPhotoUrl: 'assets/images/electrician_work.jpg',
      topTag: '#NearbyFixer',
      topFallbackIcon: Icons.location_on_rounded,
      bottomPhotoUrl: 'assets/images/avatar_marcus.jpg',
      bottomTag: '#LiveConsult',
      bottomFallbackIcon: Icons.videocam_rounded,
      titlePrefix: 'Instant ',
      titleHighlight1: 'GPS Radar &\n',
      titleHighlight2: '2-Way Video',
      titleSuffix: ' Consult',
      subtitle:
          'Find top-rated fixers near your location in real time, diagnose issues over HD video calls, and hire in one tap.',
      buttonText: "Let's Get Started",
    ),
  ];

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _onNext() {
    if (_currentPage < _slides.length - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
      );
    } else {
      widget.onFinishOnboarding();
    }
  }

  @override
  Widget build(BuildContext context) {
    final slide = _slides[_currentPage];
    final isDark = AppSettings().isDarkMode;

    return Scaffold(
      backgroundColor: isDark ? AppColors.fbDarkBg : Colors.white,
      body: SafeArea(
        child: Column(
          children: [
            // Top Bar with Professional LocalFix Logo + Skip Button
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 12, 0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: LocalFixLogo(
                      size: 32,
                      showWordmark: true,
                      isDark: isDark,
                      fontSize: 21,
                    ),
                  ),
                  TextButton(
                    onPressed: widget.onFinishOnboarding,
                    child: Text(
                      'Skip',
                      style: TextStyle(
                        color: AppColors.textSecondaryCol(isDark),
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Main Swipeable Collage + Typography Area
            Expanded(
              child: PageView.builder(
                controller: _pageController,
                itemCount: _slides.length,
                onPageChanged: (index) => setState(() => _currentPage = index),
                itemBuilder: (context, index) {
                  return _buildSlidePage(_slides[index]);
                },
              ),
            ),

            // Bottom Fixed Section: Dots + Purple Pill CTA + Sign In Link
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 4, 24, 22),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // 3-Dot Indicator
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(
                      _slides.length,
                      (index) {
                        final isActive = _currentPage == index;
                        return GestureDetector(
                          onTap: () => _pageController.animateToPage(
                            index,
                            duration: const Duration(milliseconds: 300),
                            curve: Curves.easeOut,
                          ),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 250),
                            margin: const EdgeInsets.symmetric(horizontal: 4),
                            width: isActive ? 26 : 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: isActive ? _brandPurple : const Color(0xFFE5E7EB),
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        );
                      },
                    ),
                  ),

                  const SizedBox(height: 22),

                  // Full-Width Vibrant Purple Pill Button
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _brandPurple,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(30),
                        ),
                      ),
                      onPressed: _onNext,
                      child: Text(
                        slide.buttonText,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.2,
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 16),

                  // "Already have an account? Sign In"
                  Wrap(
                    alignment: WrapAlignment.center,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      const Text(
                        'Already have an account? ',
                        style: TextStyle(
                          color: Color(0xFF4B5563),
                          fontSize: 13.5,
                        ),
                      ),
                      GestureDetector(
                        onTap: widget.onFinishOnboarding,
                        child: const Text(
                          'Sign In',
                          style: TextStyle(
                            color: _brandPurple,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            decoration: TextDecoration.underline,
                            decorationColor: _brandPurple,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSlidePage(_OnboardingSlideData slide) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final collageHeight = (constraints.maxHeight * 0.62).clamp(260.0, 390.0);

        return SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Column(
            children: [
              // Upper Collage Canvas (Matches Reference Design Exactly)
              SizedBox(
                height: collageHeight,
                width: double.infinity,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    // Decorative Soft Grey Circle Top-Right
                    Positioned(
                      top: 8,
                      right: -25,
                      child: Container(
                        width: 155,
                        height: 155,
                        decoration: const BoxDecoration(
                          color: _softBlob,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),

                    // Decorative Soft Grey Circle Bottom-Left
                    Positioned(
                      bottom: 24,
                      left: -30,
                      child: Container(
                        width: 130,
                        height: 130,
                        decoration: const BoxDecoration(
                          color: _softBlob,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),

                    // Decorative Subtle Dotted Ring Accent
                    Positioned(
                      top: collageHeight * 0.44,
                      left: 26,
                      child: Container(
                        width: 14,
                        height: 14,
                        decoration: BoxDecoration(
                          color: _brandPurple.withValues(alpha: 0.14),
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                    Positioned(
                      top: 32,
                      right: 48,
                      child: Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: _brandOrange.withValues(alpha: 0.25),
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),

                    // 1. Top-Left Circular Portrait + Overlapping Purple Pill Tag
                    Positioned(
                      top: 18,
                      left: 26,
                      child: Stack(
                        clipBehavior: Clip.none,
                        alignment: Alignment.bottomCenter,
                        children: [
                          Container(
                            width: 136,
                            height: 136,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: const Color(0xFFE5E7EB),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.08),
                                  blurRadius: 16,
                                  offset: const Offset(0, 6),
                                ),
                              ],
                            ),
                            child: ClipOval(
                              child: appImage(
                                slide.topPhotoUrl,
                                fit: BoxFit.cover,
                              ),
                            ),
                          ),
                          Positioned(
                            bottom: -10,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
                              decoration: BoxDecoration(
                                color: _brandPurple,
                                borderRadius: BorderRadius.circular(24),
                                boxShadow: [
                                  BoxShadow(
                                    color: _brandPurple.withValues(alpha: 0.35),
                                    blurRadius: 10,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: Text(
                                slide.topTag,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.2,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // 2. Mid-Right Larger Rounded Capsule Portrait + Overlapping Orange Pill Tag
                    Positioned(
                      bottom: 24,
                      right: 26,
                      child: Stack(
                        clipBehavior: Clip.none,
                        alignment: Alignment.bottomCenter,
                        children: [
                          Container(
                            width: 168,
                            height: 218,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(84),
                              color: const Color(0xFFE5E7EB),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.10),
                                  blurRadius: 20,
                                  offset: const Offset(0, 8),
                                ),
                              ],
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(84),
                              child: appImage(
                                slide.bottomPhotoUrl,
                                fit: BoxFit.cover,
                              ),
                            ),
                          ),
                          Positioned(
                            bottom: -12,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                              decoration: BoxDecoration(
                                color: _brandOrange,
                                borderRadius: BorderRadius.circular(24),
                                boxShadow: [
                                  BoxShadow(
                                    color: _brandOrange.withValues(alpha: 0.35),
                                    blurRadius: 10,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: Text(
                                slide.bottomTag,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.2,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // Two-Tone Bold Centered Headline
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: RichText(
                  textAlign: TextAlign.center,
                  text: TextSpan(
                    style: TextStyle(
                      fontSize: 25,
                      fontWeight: FontWeight.w800,
                      height: 1.25,
                      letterSpacing: -0.4,
                      color: AppColors.textPrimaryCol(AppSettings().isDarkMode),
                    ),
                    children: [
                      TextSpan(text: slide.titlePrefix),
                      TextSpan(
                        text: slide.titleHighlight1,
                        style: const TextStyle(color: _brandPurple),
                      ),
                      TextSpan(
                        text: slide.titleHighlight2,
                        style: const TextStyle(color: _brandPurple),
                      ),
                      TextSpan(text: slide.titleSuffix),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 12),

              // Clean Centered Grey Subtitle
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 30),
                child: Text(
                  slide.subtitle,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Color(0xFF6B7280),
                    fontSize: 13.5,
                    height: 1.5,
                  ),
                ),
              ),

              const SizedBox(height: 12),
            ],
          ),
        );
      },
    );
  }
}
