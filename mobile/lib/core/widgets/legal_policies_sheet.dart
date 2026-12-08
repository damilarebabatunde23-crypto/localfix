import 'package:flutter/material.dart';
import '../localization/app_settings.dart';
import '../theme/app_colors.dart';

/// Play Store & Paystack compliant Terms of Service, Privacy Policy & Escrow Refund Policy sheet.
class LegalPoliciesSheet {
  static void show(BuildContext context) {
    final isDark = AppSettings().isDarkMode;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.cardBg(isDark),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.78,
        minChildSize: 0.5,
        maxChildSize: 0.94,
        expand: false,
        builder: (_, scrollCtrl) => ListView(
          controller: scrollCtrl,
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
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
            Row(
              children: [
                const Icon(Icons.gavel_rounded, color: AppColors.primaryAccent, size: 22),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'LocalFix Terms, Privacy & Escrow Policy',
                    style: TextStyle(
                      color: AppColors.textPrimaryCol(isDark),
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            _section(
              isDark,
              '1. Escrow Custody & Refund Policy',
              '• Client payments funded into LocalFix Escrow are held securely until the client inspects and approves completed work.\n'
                  '• Completed settlements carry a transparent 1% platform fee.\n'
                  '• Cancelled jobs prior to completion qualify for a 0% fee (100% refund) back to the client.\n'
                  '• Disputes are reviewed fairly using booking chat logs, photos, and work evidence.',
            ),
            _section(
              isDark,
              '2. Live Coins, Gifts & Withdrawals',
              '• LocalFix Coins purchased via Paystack are credited to your account wallet and deducted when sending Live Fix Gifts.\n'
                  '• Creators and 4-Player PK winners earn coins into their withdrawable wallet (100 coins = \$1.00 USD, minimum withdrawal 500 coins / \$5.00).\n'
                  '• All withdrawals require a verified bank/mobile money account and your 4-digit Withdrawal PIN.',
            ),
            _section(
              isDark,
              '3. Fixes-Only Community Policy',
              '• LocalFix is dedicated to real repairs, installations, trades, and tool rentals.\n'
                  '• Off-topic or abusive uploads trigger Strike 1 (Warning), Strike 2 (7-day lock), and Strike 3+ (30-day lock).',
            ),
            _section(
              isDark,
              '4. Privacy & GPS Data',
              '• Device GPS is used to match nearby fixers and show approximate area & ETA. Exact street addresses are hidden from public cards.\n'
                  '• Payment card details are processed exclusively by PCI-DSS certified payment providers (Paystack / Stripe) and never stored on LocalFix servers.',
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              height: 46,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                onPressed: () => Navigator.pop(ctx),
                child: const Text('I Understand & Agree', style: TextStyle(fontWeight: FontWeight.w900)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static Widget _section(bool isDark, String title, String body) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.inputBg(isDark),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.borderCol(isDark)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              color: AppColors.textPrimaryCol(isDark),
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            body,
            style: TextStyle(
              color: AppColors.textSecondaryCol(isDark),
              fontSize: 12,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }
}
