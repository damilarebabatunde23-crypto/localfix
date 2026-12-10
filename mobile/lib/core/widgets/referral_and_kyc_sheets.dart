import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../localization/app_settings.dart';
import '../services/api_service.dart';
import '../theme/app_colors.dart';

/// 🎁 Invite & Earn Coins Referral Modal
class ReferralCoinsSheet {
  static Future<void> show(BuildContext context) async {
    final settings = AppSettings();
    final isDark = settings.isDarkMode;
    if (settings.userEmail.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please log in to view your Referral Code.'), backgroundColor: AppColors.fbLoveRed),
      );
      return;
    }

    final codeCtrl = TextEditingController();
    bool loading = true;
    bool applying = false;
    String myCode = '';
    String referredBy = '';
    int invitedCount = 0;
    int bonusCoins = 0;
    String statusMsg = '';
    bool initialized = false;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.cardBg(isDark),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          if (!initialized) {
            initialized = true;
            MobileApiService().fetchReferralInfo(email: settings.userEmail).then((res) {
              if (!ctx.mounted) return;
              setSheetState(() {
                loading = false;
                if (res['success'] == true) {
                  myCode = (res['referral_code'] ?? '').toString();
                  referredBy = (res['referred_by'] ?? '').toString();
                  invitedCount = (res['invited_count'] as num?)?.toInt() ?? 0;
                  bonusCoins = (res['referral_bonus_coins'] as num?)?.toInt() ?? 0;
                }
              });
            });
          }

          return Padding(
            padding: EdgeInsets.fromLTRB(18, 14, 18, MediaQuery.of(ctx).viewInsets.bottom + 20),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(color: AppColors.dividerCol(isDark), borderRadius: BorderRadius.circular(4)),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      const Icon(Icons.card_giftcard_rounded, color: AppColors.fbOrange, size: 24),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Invite Friends & Earn +200 Coins',
                          style: TextStyle(color: AppColors.textPrimaryCol(isDark), fontSize: 16.5, fontWeight: FontWeight.w900),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Share your personal code below. When a friend enters it, BOTH of you instantly receive +200 LocalFix Coins!',
                    style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 12.5, height: 1.4),
                  ),
                  const SizedBox(height: 14),
                  if (loading)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 24),
                      child: Center(child: CircularProgressIndicator(color: AppColors.primary)),
                    )
                  else ...[
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        gradient: AppColors.primaryGradient,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Column(
                        children: [
                          const Text('YOUR PERSONAL REFERRAL CODE', style: TextStyle(color: Colors.white70, fontSize: 10.5, fontWeight: FontWeight.w800)),
                          const SizedBox(height: 6),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                myCode.isNotEmpty ? myCode : 'LF-READY',
                                style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w900, letterSpacing: 2),
                              ),
                              const SizedBox(width: 10),
                              IconButton(
                                icon: const Icon(Icons.copy_rounded, color: Colors.white, size: 20),
                                onPressed: () {
                                  Clipboard.setData(ClipboardData(
                                    text: 'Join me on LocalFix! Use my referral code $myCode to get +200 bonus coins.',
                                  ));
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text('Copied referral code $myCode!'), backgroundColor: AppColors.fbGreen),
                                  );
                                },
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Friends Invited: $invitedCount  ·  Coins Earned: 🪙 $bonusCoins',
                            style: const TextStyle(color: Color(0xFFFDE68A), fontSize: 12, fontWeight: FontWeight.w800),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (referredBy.isEmpty) ...[
                      Text(
                        'Have a friend\'s referral code?',
                        style: TextStyle(color: AppColors.textPrimaryCol(isDark), fontSize: 13, fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: codeCtrl,
                              textCapitalization: TextCapitalization.characters,
                              style: TextStyle(color: AppColors.textPrimaryCol(isDark), fontWeight: FontWeight.w800),
                              decoration: InputDecoration(
                                hintText: 'e.g. LF-A1B2C3',
                                hintStyle: TextStyle(color: AppColors.textSecondaryCol(isDark)),
                                filled: true,
                                fillColor: AppColors.inputBg(isDark),
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          SizedBox(
                            height: 48,
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.fbOrange,
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                              ),
                              onPressed: applying
                                  ? null
                                  : () async {
                                      final c = codeCtrl.text.trim().toUpperCase();
                                      if (c.isEmpty) return;
                                      setSheetState(() {
                                        applying = true;
                                        statusMsg = '';
                                      });
                                      final res = await MobileApiService().applyReferralCode(
                                        email: settings.userEmail,
                                        code: c,
                                      );
                                      if (!ctx.mounted) return;
                                      setSheetState(() {
                                        applying = false;
                                        if (res['success'] == true) {
                                          referredBy = c;
                                          bonusCoins += 200;
                                          statusMsg = (res['message'] ?? '+200 Coins credited!').toString();
                                        } else {
                                          statusMsg = (res['error'] ?? 'Could not apply code.').toString();
                                        }
                                      });
                                    },
                              child: Text(applying ? '...' : 'Claim', style: const TextStyle(fontWeight: FontWeight.w900)),
                            ),
                          ),
                        ],
                      ),
                    ] else
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppColors.fbGreen.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Text(
                          '✅ Referral welcome bonus already claimed!',
                          style: TextStyle(color: AppColors.fbGreen, fontSize: 12, fontWeight: FontWeight.w800),
                        ),
                      ),
                    if (statusMsg.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Text(statusMsg, style: TextStyle(color: AppColors.primary, fontSize: 12.5, fontWeight: FontWeight.w700)),
                    ],
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// 🪪 Artisan / User KYC ID Verification Sheet (connects to 1-Click Admin Review Queue)
class KycVerificationSheet {
  static Future<void> show(BuildContext context) async {
    final settings = AppSettings();
    final isDark = settings.isDarkMode;
    if (settings.userEmail.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please log in to submit KYC verification.'), backgroundColor: AppColors.fbLoveRed),
      );
      return;
    }

    String idType = 'National ID / NIN';
    final idNumCtrl = TextEditingController();
    bool submitting = false;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.cardBg(isDark),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(18, 14, 18, MediaQuery.of(ctx).viewInsets.bottom + 20),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(color: AppColors.dividerCol(isDark), borderRadius: BorderRadius.circular(4)),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    const Icon(Icons.verified_user_rounded, color: AppColors.primary, size: 24),
                    const SizedBox(width: 8),
                    Text(
                      'ID Verification (KYC Badge)',
                      style: TextStyle(color: AppColors.textPrimaryCol(isDark), fontSize: 16.5, fontWeight: FontWeight.w900),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Submit your government ID details for LocalFix Admin review. Approved artisans receive a Verified Trust Badge.',
                  style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 12.5, height: 1.4),
                ),
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: AppColors.fbOrange.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.fbOrange.withValues(alpha: 0.45)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.payments_rounded, color: AppColors.fbOrange, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'One-time ID Verification Fee: ${settings.formatLocalAmount(5.0)} (${settings.currentCountry.flag} ${settings.currentCountry.currencyCode}) · AI + Admin Checked',
                          style: TextStyle(color: AppColors.textPrimaryCol(isDark), fontSize: 12, fontWeight: FontWeight.w800),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: idType,
                  dropdownColor: AppColors.cardBg(isDark),
                  style: TextStyle(color: AppColors.textPrimaryCol(isDark), fontSize: 13.5),
                  decoration: InputDecoration(
                    labelText: 'ID Document Type',
                    filled: true,
                    fillColor: AppColors.inputBg(isDark),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'National ID / NIN', child: Text('National ID / NIN')),
                    DropdownMenuItem(value: 'International Passport', child: Text('International Passport')),
                    DropdownMenuItem(value: 'Driver\'s License', child: Text('Driver\'s License')),
                    DropdownMenuItem(value: 'Voter\'s Card / Residence Permit', child: Text('Voter\'s Card / Residence Permit')),
                  ],
                  onChanged: (v) {
                    if (v != null) setSheetState(() => idType = v);
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: idNumCtrl,
                  style: TextStyle(color: AppColors.textPrimaryCol(isDark), fontSize: 13.5),
                  decoration: InputDecoration(
                    labelText: 'Government ID Number',
                    hintText: 'Enter your official ID number',
                    filled: true,
                    fillColor: AppColors.inputBg(isDark),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                  ),
                ),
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
                    onPressed: submitting
                        ? null
                        : () async {
                            final idNum = idNumCtrl.text.trim();
                            if (idNum.length < 4) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Please enter a valid ID number.'), backgroundColor: AppColors.fbLoveRed),
                              );
                              return;
                            }
                            setSheetState(() => submitting = true);
                            final country = settings.currentCountry;
                            final res = await MobileApiService().submitKycVerification(
                              email: settings.userEmail,
                              idType: idType,
                              idNumber: idNum,
                              currency: country.currencyCode,
                              amountLocal: 5.0 * country.exchangeRateFromUsd,
                            );
                            if (!ctx.mounted) return;
                            setSheetState(() => submitting = false);
                            final checkoutUrl = (res['checkout_url'] ?? '').toString();
                            Navigator.pop(ctx);
                            if (checkoutUrl.isNotEmpty) {
                              final uri = Uri.tryParse(checkoutUrl);
                              if (uri != null) {
                                await launchUrl(uri, mode: LaunchMode.externalApplication);
                              }
                            }
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  res['success'] == true
                                      ? (res['message'] ?? '✅ KYC submitted for LocalFix Admin review!').toString()
                                      : (res['error'] ?? 'Could not submit KYC.').toString(),
                                ),
                                backgroundColor: res['success'] == true ? AppColors.fbGreen : AppColors.fbLoveRed,
                              ),
                            );
                          },
                    label: Text(
                      submitting ? 'Submitting...' : 'Pay ${settings.formatLocalAmount(5.0)} & Submit KYC',
                      style: const TextStyle(fontWeight: FontWeight.w900),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
