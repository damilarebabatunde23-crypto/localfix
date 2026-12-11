import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/localization/app_settings.dart';
import '../../../core/widgets/app_image.dart';
import '../../../core/widgets/legal_policies_sheet.dart';
import '../../../core/widgets/referral_and_kyc_sheets.dart';

class FacebookMenuScreen extends StatelessWidget {
  final VoidCallback onOpenProfile;
  final VoidCallback onOpenMap;
  final VoidCallback onOpenMessenger;
  final VoidCallback onOpenMarketplace;
  final VoidCallback onOpenEscrowVault;
  final VoidCallback onOpenVideoFeed;
  final VoidCallback onOpenAiConcierge;
  final VoidCallback onOpenGearLocker;
  final VoidCallback onOpenSupport;
  final VoidCallback onOpenLanguageCurrency;
  final VoidCallback onOpenScreenSwitcher;
  final VoidCallback onOpenAuth;

  const FacebookMenuScreen({
    super.key,
    required this.onOpenProfile,
    required this.onOpenMap,
    required this.onOpenMessenger,
    required this.onOpenMarketplace,
    required this.onOpenEscrowVault,
    required this.onOpenVideoFeed,
    required this.onOpenAiConcierge,
    required this.onOpenGearLocker,
    required this.onOpenSupport,
    required this.onOpenLanguageCurrency,
    required this.onOpenScreenSwitcher,
    required this.onOpenAuth,
  });

  @override
  Widget build(BuildContext context) {
    final settings = AppSettings();
    final isDark = settings.isDarkMode;
    final country = settings.currentCountry;

    return Scaffold(
      backgroundColor: AppColors.scaffoldBg(isDark),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Top Bar
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Menu',
                  style: TextStyle(
                    color: AppColors.textPrimaryCol(isDark),
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: Icon(
                        isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
                        color: AppColors.primaryAccent,
                        size: 24,
                      ),
                      onPressed: () => settings.toggleDarkMode(),
                    ),
                    IconButton(
                      icon: Icon(Icons.settings_outlined, color: AppColors.iconCol(isDark), size: 24),
                      onPressed: onOpenLanguageCurrency,
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Profile Clay Card
            GestureDetector(
              onTap: onOpenLanguageCurrency,
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: AppColors.clayCard(isDark: isDark, radius: 20),
                child: Row(
                  children: [
                    Stack(
                      children: [
                        CircleAvatar(
                          radius: 24,
                          backgroundColor: AppColors.primary,
                          backgroundImage: settings.userAvatarUrl.startsWith('http')
                              ? appImageProvider(settings.userAvatarUrl)
                              : null,
                          onBackgroundImageError: settings.userAvatarUrl.startsWith('http') ? (_, __) {} : null,
                          child: !settings.userAvatarUrl.startsWith('http')
                              ? Text(
                                  settings.userInitials,
                                  style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                                )
                              : null,
                        ),
                        Positioned(
                          bottom: 0,
                          right: 0,
                          child: Container(
                            width: 12,
                            height: 12,
                            decoration: BoxDecoration(
                              color: AppColors.fbGreen,
                              shape: BoxShape.circle,
                              border: Border.all(color: AppColors.cardBg(isDark), width: 2),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  settings.userName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: AppColors.textPrimaryCol(isDark),
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 4),
                              const Icon(Icons.verified_rounded, color: AppColors.primaryAccent, size: 16),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${country.flag} ${settings.userCity} · ${country.currencyCode} (${country.symbol})',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.arrow_forward_ios_rounded, color: AppColors.textSecondaryCol(isDark), size: 16),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 20),

            // All Shortcuts Header
            Text(
              'All Shortcuts',
              style: TextStyle(
                color: AppColors.textPrimaryCol(isDark),
                fontSize: 15,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 10),

            // 2-Column Clay Shortcuts Grid
            GridView.count(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: 2,
              childAspectRatio: 1.75,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              children: [
                _buildShortcutTile(
                  icon: Icons.my_location_rounded,
                  iconColor: AppColors.fbLoveRed,
                  title: 'GPS Location Tracker',
                  subtitle: 'Artisans Near You',
                  isDark: isDark,
                  onTap: onOpenMap,
                ),
                _buildShortcutTile(
                  icon: Icons.chat_bubble_rounded,
                  iconColor: AppColors.primaryVivid,
                  title: 'Messenger',
                  subtitle: 'Active Chats & Calls',
                  isDark: isDark,
                  onTap: onOpenMessenger,
                ),
                _buildShortcutTile(
                  icon: Icons.storefront_rounded,
                  iconColor: AppColors.fbGreen,
                  title: 'Marketplace',
                  subtitle: 'Tools & Equipment',
                  isDark: isDark,
                  onTap: onOpenMarketplace,
                ),
                _buildShortcutTile(
                  icon: Icons.shield_rounded,
                  iconColor: const Color(0xFF10B981),
                  title: 'Escrow Vault',
                  subtitle: 'Protected Funds',
                  isDark: isDark,
                  onTap: onOpenEscrowVault,
                ),
                _buildShortcutTile(
                  icon: Icons.translate_rounded,
                  iconColor: AppColors.primaryAccent,
                  title: 'Language & Currency',
                  subtitle: '${country.currencyCode} · ${settings.selectedLanguage}',
                  isDark: isDark,
                  onTap: onOpenLanguageCurrency,
                ),
                _buildShortcutTile(
                  icon: Icons.ondemand_video_rounded,
                  iconColor: AppColors.fbLoveRed,
                  title: 'Video / Watch',
                  subtitle: 'Trade Reels',
                  isDark: isDark,
                  onTap: onOpenVideoFeed,
                ),
                _buildShortcutTile(
                  icon: Icons.auto_awesome,
                  iconColor: AppColors.primaryAccent,
                  title: 'AI Concierge',
                  subtitle: 'Visual Diagnosis',
                  isDark: isDark,
                  onTap: onOpenAiConcierge,
                ),
                _buildShortcutTile(
                  icon: Icons.inventory_2_rounded,
                  iconColor: AppColors.fbYellow,
                  title: 'Gear Locker',
                  subtitle: 'My Tools & Pass',
                  isDark: isDark,
                  onTap: onOpenGearLocker,
                ),
              ],
            ),

            const SizedBox(height: 24),

            // Help & Settings Section
            _buildSettingsTile(
              Icons.card_giftcard_rounded,
              'Invite Friends (Ambassador Code)',
              isDark,
              () => ReferralCoinsSheet.show(context),
            ),
            _buildSettingsTile(
              Icons.verified_user_rounded,
              'Verify ID (KYC Trust Badge)',
              isDark,
              () => KycVerificationSheet.show(context),
            ),
            _buildSettingsTile(
              Icons.language_rounded,
              'Edit Profile, Currency & Language',
              isDark,
              onOpenLanguageCurrency,
            ),
            _buildSettingsTile(
              Icons.support_agent_rounded,
              'Help & 24/7 Arbitration Support',
              isDark,
              onOpenSupport,
            ),
            _buildSettingsTile(
              Icons.gavel_rounded,
              'Terms, Privacy & Escrow Policy',
              isDark,
              () => LegalPoliciesSheet.show(context),
            ),
            _buildSettingsTile(
              Icons.dashboard_customize_rounded,
              'Developer Screen Switcher (All Screens)',
              isDark,
              onOpenScreenSwitcher,
            ),
            _buildSettingsTile(
              settings.isLoggedIn ? Icons.logout_rounded : Icons.login_rounded,
              settings.isLoggedIn ? 'Sign Out (${settings.userName})' : 'Log In / Sign Up',
              isDark,
              onOpenAuth,
              isDestructive: settings.isLoggedIn,
            ),

            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  Widget _buildShortcutTile({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: AppColors.clayCard(isDark: isDark, radius: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: iconColor, size: 22),
            const SizedBox(height: 5),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: AppColors.textPrimaryCol(isDark),
                fontSize: 12.5,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 10.5),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSettingsTile(
    IconData icon,
    String title,
    bool isDark,
    VoidCallback onTap, {
    bool isDestructive = false,
  }) {
    return ListTile(
      onTap: onTap,
      contentPadding: EdgeInsets.zero,
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: AppColors.inputBg(isDark),
          shape: BoxShape.circle,
        ),
        child: Icon(
          icon,
          color: isDestructive ? AppColors.fbLoveRed : AppColors.primaryAccent,
          size: 20,
        ),
      ),
      title: Text(
        title,
        style: TextStyle(
          color: isDestructive ? AppColors.fbLoveRed : AppColors.textPrimaryCol(isDark),
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
      ),
      trailing: Icon(Icons.chevron_right, color: AppColors.textSecondaryCol(isDark)),
    );
  }
}
