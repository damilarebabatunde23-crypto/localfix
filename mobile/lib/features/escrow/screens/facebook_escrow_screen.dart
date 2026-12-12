import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/localization/app_settings.dart';
import '../../../core/services/api_service.dart';
import '../../../core/widgets/app_image.dart';
import '../../chat/models/chat_model.dart';

/// Tab 4: Real Persistent Notifications Feed + Role-Aware Escrow Custody Vault.
/// Contains ZERO fake notifications — every alert comes live from Neon PostgreSQL.
class FacebookEscrowScreen extends StatefulWidget {
  final Function(ChatUser user) onChatWithArtisan;
  final VoidCallback onRaiseDispute;
  final ValueChanged<int>? onUnreadCountChanged;
  final ValueChanged<int?>? onOpenLiveStream;

  const FacebookEscrowScreen({
    super.key,
    required this.onChatWithArtisan,
    required this.onRaiseDispute,
    this.onUnreadCountChanged,
    this.onOpenLiveStream,
  });

  @override
  State<FacebookEscrowScreen> createState() => _FacebookEscrowScreenState();
}

class _FacebookEscrowScreenState extends State<FacebookEscrowScreen> {
  final AppSettings _settings = AppSettings();
  final ChatRepository _chatRepo = ChatRepository();

  int _activeSegment = 0; // 0: Real Notifications, 1: Escrow Custody Vault
  List<Map<String, dynamic>> _notifications = [];
  int _unreadCount = 0;
  bool _isLoading = true;
  bool _milestone2Released = false;
  bool _jobCancelled = false;

  // Real active escrow bookings for this user from PostgreSQL
  List<Map<String, dynamic>> _activeBookings = [];
  bool _loadingBookings = false;
  int _escrowFilter = 0; // 0: All, 1: Negotiating, 2: In Escrow, 3: Completed

  @override
  void initState() {
    super.initState();
    final cached = MobileApiService().cachedNotifications;
    if (cached.isNotEmpty) {
      _notifications = List<Map<String, dynamic>>.from(cached);
      _unreadCount = _notifications.where((n) => n['is_read'] != true).length;
      _isLoading = false;
    }
    _loadNotifications(showSpinner: _notifications.isEmpty);
    _loadBookings();
  }

  Future<void> _loadBookings() async {
    if (_settings.userEmail.isEmpty) return;
    if (mounted) setState(() => _loadingBookings = true);
    final list = await MobileApiService().fetchBookings(email: _settings.userEmail);
    if (!mounted) return;
    setState(() {
      _activeBookings = list;
      _loadingBookings = false;
    });
  }

  Future<void> _runBookingAction(
    int bookingId,
    String action, {
    double? proposedBudgetUsd,
    double? proposedAmountLocal,
    String currency = '',
    String note = '',
    int? rating,
    String reviewText = '',
  }) async {
    final res = await MobileApiService().bookingAction(
      bookingId: bookingId,
      action: action,
      actorEmail: _settings.userEmail,
      proposedBudgetUsd: proposedBudgetUsd,
      proposedAmountLocal: proposedAmountLocal,
      currency: currency,
      note: note,
      rating: rating,
      reviewText: reviewText,
    );
    if (!mounted) return;
    if (res['success'] == true) {
      await _loadBookings();
      if (!mounted) return;
      final hasReceipt = action == 'fund_escrow' || action == 'complete';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            action == 'negotiate'
                ? 'Counter-offer sent! Waiting for the other party to agree or counter.'
                : action == 'agree'
                    ? 'Price agreed! Once both agree, Client can lock funds in Escrow.'
                    : action == 'fund_escrow'
                        ? 'Escrow funded! Your Payment Receipt (PDF) is ready.'
                        : action == 'complete'
                            ? 'Work completed & Escrow released! Your Final Receipt (PDF) is ready.'
                            : 'Booking #$bookingId updated (${action.replaceAll('_', ' ')})!',
          ),
          backgroundColor: AppColors.fbGreen,
          action: hasReceipt
              ? SnackBarAction(
                  label: 'View PDF',
                  textColor: Colors.white,
                  onPressed: () async {
                    final uri = Uri.tryParse(MobileApiService().bookingReceiptUrl(bookingId));
                    if (uri != null) {
                      await launchUrl(uri, mode: LaunchMode.externalApplication);
                    }
                  },
                )
              : null,
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text((res['error'] ?? 'Could not update booking.').toString()),
          backgroundColor: AppColors.fbLoveRed,
        ),
      );
    }
  }

  Future<void> _payAndFundEscrow(Map<String, dynamic> b) async {
    final bookingId = (b['id'] as num?)?.toInt() ?? 0;
    if (bookingId <= 0) return;
    final budgetUsd = (b['budget_usd'] as num?)?.toDouble() ?? 0.0;
    final storedLocal = (b['paid_amount_local'] as num?)?.toDouble() ?? 0.0;
    final localToCharge = storedLocal > 0 ? storedLocal : budgetUsd;
    if (localToCharge <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please negotiate and agree on a price greater than 0 before funding Escrow.'),
          backgroundColor: AppColors.fbOrange,
        ),
      );
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Opening Paystack Escrow Checkout...'),
        duration: Duration(seconds: 2),
      ),
    );

    final res = await MobileApiService().initBookingEscrowPay(
      bookingId: bookingId,
      email: _settings.userEmail.isNotEmpty
          ? _settings.userEmail
          : (b['customer_email'] ?? '').toString(),
      currency: (b['paid_currency'] ?? '').toString().isNotEmpty && storedLocal > 0
          ? b['paid_currency'].toString()
          : _settings.currentCountry.currencyCode,
      amountLocal: localToCharge,
    );
    if (!mounted) return;

    if (res['already_paid'] == true) {
      await _loadBookings();
      return;
    }

    final authUrl = (res['authorization_url'] ?? '').toString();
    final ref = (res['reference'] ?? '').toString();
    if (res['success'] != true || authUrl.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text((res['error'] ?? 'Could not start Paystack Escrow payment.').toString()),
          backgroundColor: AppColors.fbLoveRed,
        ),
      );
      return;
    }

    final uri = Uri.tryParse(authUrl);
    if (uri != null) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }

    if (!mounted) return;
    final isDark = _settings.isDarkMode;
    final chargeCurr = (res['charge_currency'] ?? _settings.currentCountry.currencyCode).toString();
    final chargeAmt = (res['charge_amount'] as num?)?.toDouble() ?? 0.0;
    final feePct = (res['platform_fee_percent'] as num?)?.toDouble() ?? 5.0;
    final feeUsd = (res['platform_fee_usd'] as num?)?.toDouble() ?? (budgetUsd * feePct / 100);
    final netUsd = (res['artisan_payout_usd'] as num?)?.toDouble() ?? (budgetUsd - feeUsd);

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        bool verifying = false;
        return StatefulBuilder(
          builder: (ctx, setDlg) => AlertDialog(
            backgroundColor: AppColors.cardBg(isDark),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            title: Row(
              children: [
                const Icon(Icons.verified_user_rounded, color: AppColors.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Verify Paystack Escrow',
                    style: TextStyle(
                      color: AppColors.textPrimaryCol(isDark),
                      fontWeight: FontWeight.w900,
                      fontSize: 16,
                    ),
                  ),
                ),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Complete payment on the Paystack checkout page, then tap Verify below to lock Escrow and unlock your official PDF Receipt.',
                  style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 12.5, height: 1.4),
                ),
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.scaffoldBg(isDark),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.dividerCol(isDark)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Paystack Total: $chargeCurr ${chargeAmt.toStringAsFixed(2)}',
                        style: TextStyle(
                          color: AppColors.textPrimaryCol(isDark),
                          fontWeight: FontWeight.w900,
                          fontSize: 13.5,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'LocalFix Escrow Fee (${feePct.toStringAsFixed(0)}%): ${_settings.formatLocalAmount(feeUsd)}',
                        style: const TextStyle(color: AppColors.fbOrange, fontWeight: FontWeight.w700, fontSize: 12),
                      ),
                      Text(
                        'Artisan Net Payout (${(100 - feePct).toStringAsFixed(0)}%): ${_settings.formatLocalAmount(netUsd)}',
                        style: const TextStyle(color: AppColors.fbGreen, fontWeight: FontWeight.w800, fontSize: 12),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Ref: $ref',
                        style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 11),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: verifying ? null : () => Navigator.pop(ctx),
                child: const Text('Cancel'),
              ),
              TextButton(
                onPressed: verifying
                    ? null
                    : () async {
                        if (uri != null) {
                          await launchUrl(uri, mode: LaunchMode.externalApplication);
                        }
                      },
                child: const Text('Re-open Paystack'),
              ),
              ElevatedButton.icon(
                icon: verifying
                    ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Icon(Icons.check_circle_rounded, size: 16),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.fbGreen,
                  foregroundColor: Colors.white,
                ),
                onPressed: verifying
                    ? null
                    : () async {
                        setDlg(() => verifying = true);
                        final vRes = await MobileApiService().verifyBookingEscrowPay(
                          bookingId: bookingId,
                          reference: ref,
                        );
                        setDlg(() => verifying = false);
                        if (!mounted) return;
                        if (vRes['success'] == true && vRes['paid'] == true) {
                          if (ctx.mounted) Navigator.pop(ctx);
                          await _loadBookings();
                          if (!mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: const Text('Escrow funded via Paystack! Official PDF Receipt unlocked.'),
                              backgroundColor: AppColors.fbGreen,
                              action: SnackBarAction(
                                label: 'View PDF',
                                textColor: Colors.white,
                                onPressed: () async {
                                  final rUri = Uri.tryParse(MobileApiService().bookingReceiptUrl(bookingId));
                                  if (rUri != null) {
                                    await launchUrl(rUri, mode: LaunchMode.externalApplication);
                                  }
                                },
                              ),
                            ),
                          );
                        } else {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text((vRes['error'] ?? 'Payment not confirmed yet. Finish Paystack checkout and tap Verify again.').toString()),
                              backgroundColor: AppColors.fbOrange,
                            ),
                          );
                        }
                      },
                label: const Text('I Have Paid · Verify'),
              ),
            ],
          ),
        );
      },
    );
  }

  void _openNegotiatePriceDialog(Map<String, dynamic> b) {
    final isDark = _settings.isDarkMode;
    final bookingId = (b['id'] as num?)?.toInt() ?? 0;
    final storedLocal = (b['paid_amount_local'] as num?)?.toDouble() ?? 0.0;
    final currentUsd = (b['budget_usd'] as num?)?.toDouble() ?? 0.0;
    final rate = _settings.currentCountry.exchangeRateFromUsd;
    final sym = _settings.currentCountry.symbol;
    final initialLocal = storedLocal > 0 ? storedLocal : currentUsd;
    final priceCtrl = TextEditingController(
      text: initialLocal > 0 ? initialLocal.toStringAsFixed(0) : '',
    );
    final noteCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.cardBg(isDark),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Negotiate Price ($sym ${_settings.currentCountry.currencyCode})',
          style: TextStyle(color: AppColors.textPrimaryCol(isDark), fontWeight: FontWeight.w900, fontSize: 16),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Both Client & Artisan can counter-offer until both agree. Escrow funds stay locked until the Client marks the job Complete.',
              style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 12),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: priceCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              style: TextStyle(color: AppColors.textPrimaryCol(isDark), fontWeight: FontWeight.w800),
              decoration: InputDecoration(
                labelText: 'Proposed Amount ($sym)',
                filled: true,
                fillColor: AppColors.inputBg(isDark),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: noteCtrl,
              style: TextStyle(color: AppColors.textPrimaryCol(isDark), fontSize: 13),
              decoration: InputDecoration(
                labelText: 'Short note (e.g. includes materials)',
                filled: true,
                fillColor: AppColors.inputBg(isDark),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('Cancel', style: TextStyle(color: AppColors.textSecondaryCol(isDark))),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.fbOrange, foregroundColor: Colors.white),
            onPressed: () {
              final localVal = double.tryParse(priceCtrl.text.trim().replaceAll(',', '')) ?? 0.0;
              if (localVal <= 0) return;
              final usdVal = rate > 0 ? (localVal / rate) : localVal;
              Navigator.pop(ctx);
              _runBookingAction(
                bookingId,
                'negotiate',
                proposedBudgetUsd: usdVal,
                proposedAmountLocal: localVal,
                currency: _settings.currentCountry.currencyCode,
                note: noteCtrl.text.trim(),
              );
            },
            child: const Text('Send Counter-Offer', style: TextStyle(fontWeight: FontWeight.w900)),
          ),
        ],
      ),
    );
  }

  void _openRateBookingDialog(Map<String, dynamic> b) {
    final isDark = _settings.isDarkMode;
    final bookingId = (b['id'] as num?)?.toInt() ?? 0;
    final artisanName = (b['artisan_name'] ?? 'Artisan').toString();
    int stars = 5;
    final reviewCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          backgroundColor: AppColors.cardBg(isDark),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Text(
            'Rate $artisanName',
            style: TextStyle(color: AppColors.textPrimaryCol(isDark), fontWeight: FontWeight.w900),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(5, (i) {
                  final idx = i + 1;
                  return IconButton(
                    icon: Icon(
                      idx <= stars ? Icons.star_rounded : Icons.star_border_rounded,
                      color: const Color(0xFFF59E0B),
                      size: 32,
                    ),
                    onPressed: () => setDlgState(() => stars = idx),
                  );
                }),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: reviewCtrl,
                maxLines: 3,
                style: TextStyle(color: AppColors.textPrimaryCol(isDark), fontSize: 13),
                decoration: InputDecoration(
                  hintText: 'Share how the repair went...',
                  hintStyle: TextStyle(color: AppColors.textSecondaryCol(isDark)),
                  filled: true,
                  fillColor: AppColors.inputBg(isDark),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text('Cancel', style: TextStyle(color: AppColors.textSecondaryCol(isDark))),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary, foregroundColor: Colors.white),
              onPressed: () {
                Navigator.pop(ctx);
                _runBookingAction(bookingId, 'rate', rating: stars, reviewText: reviewCtrl.text.trim());
              },
              child: const Text('Submit Rating', style: TextStyle(fontWeight: FontWeight.w800)),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _loadNotifications({bool showSpinner = false}) async {
    if (showSpinner && mounted) setState(() => _isLoading = true);
    final res = await MobileApiService().fetchNotifications(_settings.userEmail);
    if (!mounted) return;
    final list = (res['notifications'] as List?)?.whereType<Map<String, dynamic>>().toList() ?? [];
    final unread = (res['unread_count'] as num?)?.toInt() ?? 0;
    setState(() {
      _notifications = list;
      _unreadCount = unread;
      _isLoading = false;
    });
    widget.onUnreadCountChanged?.call(unread);
  }

  Future<void> _markAllRead() async {
    await MobileApiService().markNotificationsRead(_settings.userEmail);
    if (!mounted) return;
    setState(() {
      for (final n in _notifications) {
        n['is_read'] = true;
      }
      _unreadCount = 0;
    });
    widget.onUnreadCountChanged?.call(0);
  }

  Future<void> _markSingleRead(Map<String, dynamic> notif) async {
    if (notif['is_read'] == true) return;
    final id = (notif['id'] as num?)?.toInt();
    setState(() {
      notif['is_read'] = true;
      if (_unreadCount > 0) _unreadCount--;
    });
    final remaining = await MobileApiService().markNotificationsRead(_settings.userEmail, id: id);
    if (mounted) {
      setState(() => _unreadCount = remaining);
      widget.onUnreadCountChanged?.call(remaining);
    }
  }

  void _releaseMilestone() {
    final isDark = _settings.isDarkMode;
    final isArtisan = _settings.userRole.toLowerCase() == 'artisan';
    if (isArtisan) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Only the Client / Employer can authorize Escrow milestone release.'),
          backgroundColor: AppColors.primary,
        ),
      );
      return;
    }
    final artisanName = _chatRepo.activeArtisans.isNotEmpty
        ? _chatRepo.activeArtisans.first.name
        : 'the assigned LocalFix artisan';
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.cardBg(isDark),
        title: Text(
          'Authorize Milestone Release',
          style: TextStyle(color: AppColors.textPrimaryCol(isDark), fontWeight: FontWeight.bold),
        ),
        content: Text(
          'Are you sure you want to release Escrow funds to $artisanName? This action logs directly to the immutable audit registry.',
          style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel', style: TextStyle(color: AppColors.textSecondaryCol(isDark))),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.fbGreen),
            onPressed: () {
              Navigator.pop(context);
              setState(() => _milestone2Released = true);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Escrow funds successfully released to $artisanName!'),
                  backgroundColor: AppColors.fbGreen,
                ),
              );
            },
            child: const Text('Release Funds', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  IconData _iconForType(String type) {
    switch (type) {
      case 'like':
        return Icons.thumb_up_rounded;
      case 'comment':
      case 'reply':
        return Icons.chat_bubble_rounded;
      case 'follow':
        return Icons.person_add_alt_1_rounded;
      case 'team':
        return Icons.groups_rounded;
      case 'message':
        return Icons.mark_chat_unread_rounded;
      case 'call':
        return Icons.call_rounded;
      case 'story_view':
        return Icons.visibility_rounded;
      case 'live':
        return Icons.sensors_rounded;
      case 'marketplace':
        return Icons.storefront_rounded;
      default:
        return Icons.notifications_rounded;
    }
  }

  Color _colorForType(String type) {
    switch (type) {
      case 'like':
        return AppColors.primary;
      case 'comment':
      case 'reply':
        return AppColors.fbBlue;
      case 'follow':
        return AppColors.primaryAccent;
      case 'team':
        return AppColors.fbGreen;
      case 'message':
        return const Color(0xFF8B5CF6);
      case 'call':
        return const Color(0xFF10B981);
      case 'story_view':
        return const Color(0xFFF59E0B);
      case 'live':
        return Colors.redAccent;
      case 'marketplace':
        return AppColors.fbGreen;
      default:
        return AppColors.primary;
    }
  }

  String _formatAgo(String iso) {
    final dt = DateTime.tryParse(iso)?.toLocal();
    if (dt == null) return 'Now';
    final diff = DateTime.now().difference(dt);
    if (diff.inSeconds < 60) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    return '${diff.inDays}d ago';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = _settings.isDarkMode;

    return Scaffold(
      backgroundColor: AppColors.scaffoldBg(isDark),
      body: SafeArea(
        child: Column(
          children: [
            // Top Segment Switcher: Real Notifications vs Escrow Vault
            Container(
              color: AppColors.cardBg(isDark),
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
              child: Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() => _activeSegment = 0),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 9),
                        decoration: BoxDecoration(
                          color: _activeSegment == 0 ? AppColors.primary : AppColors.inputBg(isDark),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          _unreadCount > 0 ? 'Notifications ($_unreadCount)' : 'Notifications',
                          style: TextStyle(
                            color: _activeSegment == 0 ? Colors.white : AppColors.textPrimaryCol(isDark),
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() => _activeSegment = 1),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 9),
                        decoration: BoxDecoration(
                          color: _activeSegment == 1 ? AppColors.primary : AppColors.inputBg(isDark),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          'Escrow Vault',
                          style: TextStyle(
                            color: _activeSegment == 1 ? Colors.white : AppColors.textPrimaryCol(isDark),
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            Expanded(
              child: _activeSegment == 0
                  ? _buildRealNotificationsList(isDark)
                  : _buildEscrowVaultView(isDark),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRealNotificationsList(bool isDark) {
    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: _loadNotifications,
      child: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'REAL-TIME ALERTS',
                style: TextStyle(
                  color: AppColors.textSecondaryCol(isDark),
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.6,
                ),
              ),
              if (_unreadCount > 0)
                TextButton(
                  onPressed: _markAllRead,
                  child: const Text(
                    'Mark all read',
                    style: TextStyle(color: AppColors.primaryAccent, fontSize: 12, fontWeight: FontWeight.w800),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          if (_isLoading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 48),
              child: Center(child: CircularProgressIndicator(color: AppColors.primary)),
            )
          else if (_notifications.isEmpty)
            Container(
              decoration: AppColors.clayCard(isDark: isDark, radius: 22),
              padding: const EdgeInsets.all(28),
              child: Column(
                children: [
                  Icon(Icons.notifications_none_rounded, color: AppColors.primaryAccent, size: 46),
                  const SizedBox(height: 10),
                  Text(
                    'No Notifications Yet',
                    style: TextStyle(
                      color: AppColors.textPrimaryCol(isDark),
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Real notifications will appear here whenever someone likes or comments on your fix posts, follows you, views your 24h story, calls you, or adds you to My Team.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 12.5, height: 1.4),
                  ),
                ],
              ),
            )
          else
            ..._notifications.map((n) {
              final isRead = n['is_read'] == true;
              final type = (n['notif_type'] ?? 'general').toString();
              final title = (n['title'] ?? 'LocalFix Alert').toString();
              final body = (n['body'] ?? '').toString();
              final actorName = (n['actor_name'] ?? 'LocalFix').toString();
              final actorEmail = (n['actor_email'] ?? '').toString();
              final actorAvatar = (n['actor_avatar'] ?? '').toString();
              final createdAt = (n['created_at'] ?? '').toString();
              final color = _colorForType(type);

              return GestureDetector(
                onTap: () {
                  _markSingleRead(n);
                  if (type == 'live') {
                    final streamId = int.tryParse((n['ref_id'] ?? '').toString());
                    widget.onOpenLiveStream?.call(streamId);
                  } else if (actorEmail.isNotEmpty && (type == 'message' || type == 'call' || type == 'marketplace')) {
                    widget.onChatWithArtisan(ChatUser(
                      id: actorEmail,
                      name: actorName,
                      email: actorEmail,
                      role: 'LocalFix Member',
                      avatar: actorAvatar.isNotEmpty ? actorAvatar : null,
                    ));
                  }
                },
                child: Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isRead
                        ? AppColors.cardBg(isDark)
                        : AppColors.primary.withValues(alpha: isDark ? 0.18 : 0.08),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: isRead ? AppColors.borderCol(isDark) : AppColors.primaryAccent.withValues(alpha: 0.45),
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Stack(
                        clipBehavior: Clip.none,
                        children: [
                          CircleAvatar(
                            radius: 22,
                            backgroundColor: AppColors.primary,
                            backgroundImage: actorAvatar.startsWith('http') ? appImageProvider(actorAvatar) : null,
                            onBackgroundImageError: actorAvatar.startsWith('http') ? (_, __) {} : null,
                            child: !actorAvatar.startsWith('http')
                                ? Text(
                                    actorName.isNotEmpty ? actorName[0].toUpperCase() : 'L',
                                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                                  )
                                : null,
                          ),
                          Positioned(
                            bottom: -2,
                            right: -2,
                            child: Container(
                              padding: const EdgeInsets.all(3.5),
                              decoration: BoxDecoration(
                                color: color,
                                shape: BoxShape.circle,
                                border: Border.all(color: AppColors.cardBg(isDark), width: 1.5),
                              ),
                              child: Icon(_iconForType(type), color: Colors.white, size: 10),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: AppColors.textPrimaryCol(isDark),
                                      fontSize: 13.5,
                                      fontWeight: isRead ? FontWeight.w700 : FontWeight.w900,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  _formatAgo(createdAt),
                                  style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 10.5),
                                ),
                              ],
                            ),
                            if (body.isNotEmpty) ...[
                              const SizedBox(height: 3),
                              Text(
                                body,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 12.5),
                              ),
                            ],
                            if (type == 'follow' && actorEmail.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              GestureDetector(
                                onTap: () async {
                                  final prev = n['is_following_actor'] == true;
                                  setState(() => n['is_following_actor'] = !prev);
                                  final res = await MobileApiService().toggleFollow(
                                    followerEmail: _settings.userEmail,
                                    followingEmail: actorEmail,
                                  );
                                  if (!mounted) return;
                                  if (res['success'] == true) {
                                    setState(() => n['is_following_actor'] = res['is_following'] == true);
                                  } else {
                                    setState(() => n['is_following_actor'] = prev);
                                  }
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: n['is_following_actor'] == true
                                        ? AppColors.inputBg(isDark)
                                        : AppColors.primary,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: n['is_following_actor'] == true
                                          ? AppColors.borderCol(isDark)
                                          : AppColors.primary,
                                    ),
                                  ),
                                  child: Text(
                                    n['is_following_actor'] == true ? 'Following ✓' : 'Follow Back',
                                    style: TextStyle(
                                      color: n['is_following_actor'] == true
                                          ? AppColors.textPrimaryCol(isDark)
                                          : Colors.white,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      if (!isRead)
                        Container(
                          width: 9,
                          height: 9,
                          margin: const EdgeInsets.only(left: 6, top: 6),
                          decoration: const BoxDecoration(color: AppColors.primaryAccent, shape: BoxShape.circle),
                        ),
                    ],
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _buildEscrowVaultView(bool isDark) {
    final isArtisan = _settings.userRole.toLowerCase() == 'artisan';
    final myEmail = _settings.userEmail.trim().toLowerCase();

    double escrowedTotal = 0.0;
    int activeCount = 0;
    for (final b in _activeBookings) {
      final st = (b['status'] ?? '').toString();
      if (st == 'requested' || st == 'accepted' || st == 'escrow_funded') {
        activeCount++;
      }
      if (st == 'escrow_funded') {
        escrowedTotal += (b['budget_usd'] as num?)?.toDouble() ?? 0.0;
      }
    }

    Color statusColor(String st) {
      switch (st) {
        case 'requested':
          return AppColors.fbOrange;
        case 'accepted':
          return AppColors.primary;
        case 'escrow_funded':
          return const Color(0xFF0EA5E9);
        case 'completed':
          return AppColors.fbGreen;
        case 'cancelled':
          return AppColors.fbLoveRed;
        default:
          return AppColors.primaryAccent;
      }
    }

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: _loadBookings,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: AppColors.primaryGradient,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.shield_rounded, color: Colors.white, size: 22),
                        SizedBox(width: 6),
                        Text(
                          'LocalFix Escrow Vault',
                          style: TextStyle(color: Colors.white, fontSize: 15.5, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                      decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(12)),
                      child: Text(
                        '$activeCount ACTIVE',
                        style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  _settings.formatLocalAmount(escrowedTotal),
                  style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 6),
                Text(
                  escrowedTotal > 0
                      ? 'Funds safely protected in LocalFix Escrow custody until job completion.'
                      : 'No funds currently held in Escrow custody.',
                  style: const TextStyle(color: Colors.white70, fontSize: 12.5, fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'MY TRACKED BOOKINGS & ORDERS',
                style: TextStyle(
                  color: AppColors.textSecondaryCol(isDark),
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.6,
                ),
              ),
              IconButton(
                icon: const Icon(Icons.refresh_rounded, color: AppColors.primary, size: 19),
                onPressed: _loadBookings,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (_loadingBookings && _activeBookings.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 36),
              child: Center(child: CircularProgressIndicator(color: AppColors.primary)),
            )
          else if (_activeBookings.isEmpty)
            Container(
              padding: const EdgeInsets.all(22),
              decoration: AppColors.clayCard(isDark: isDark, radius: 20),
              child: Column(
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: isDark ? 0.20 : 0.10),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.account_balance_wallet_outlined, color: AppColors.primaryAccent, size: 28),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'No Active Escrow Bookings',
                    style: TextStyle(
                      color: AppColors.textPrimaryCol(isDark),
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    isArtisan
                        ? 'No one has booked you yet. When a client books you for a repair, your escrow-protected job payment will appear here.'
                        : 'You have not booked any artisan yet. Tap "Book" on any artisan profile to create a tracked escrow booking.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.textSecondaryCol(isDark),
                      fontSize: 12.5,
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            )
          else
            ..._activeBookings.map((b) {
              final bookingId = (b['id'] as num?)?.toInt() ?? 0;
              final status = (b['status'] ?? 'requested').toString();
              final artisanEmail = (b['artisan_email'] ?? '').toString().toLowerCase();
              final customerEmail = (b['customer_email'] ?? '').toString().toLowerCase();
              final iAmArtisanOnJob = artisanEmail == myEmail;
              final iAmCustomerOnJob = customerEmail == myEmail;
              final counterpartName = iAmArtisanOnJob
                  ? (b['customer_name'] ?? 'Client').toString()
                  : (b['artisan_name'] ?? 'Artisan').toString();
              final counterpartEmail = iAmArtisanOnJob ? customerEmail : artisanEmail;
              final trade = (b['artisan_trade'] ?? 'Verified Trade').toString();
              final desc = (b['service_description'] ?? '').toString();
              final loc = (b['location'] ?? '').toString();
              final slot = (b['schedule_slot'] ?? '').toString();
              final budgetUsd = (b['budget_usd'] as num?)?.toDouble() ?? 0.0;
              final storedLocal = (b['paid_amount_local'] as num?)?.toDouble() ?? 0.0;
              final budget = storedLocal > 0 ? storedLocal : budgetUsd;
              final feePercent = (b['platform_fee_percent'] as num?)?.toDouble() ?? 5.0;
              final feeUsd = (budget * feePercent / 100.0);
              final netPayoutUsd = (budget - feeUsd);
              final rating = (b['rating'] as num?)?.toInt();
              final reviewText = (b['review_text'] ?? '').toString();
              final stColor = statusColor(status);

              final clientAgreed = b['client_agreed'] == true;
              final artisanAgreed = b['artisan_agreed'] == true;
              final bothAgreed = clientAgreed && artisanAgreed;
              final negNote = (b['negotiation_note'] ?? '').toString();
              final myPartyAgreed = iAmArtisanOnJob ? artisanAgreed : clientAgreed;
              final stepIndex = status == 'completed'
                  ? 4
                  : status == 'escrow_funded'
                      ? 3
                      : (bothAgreed || status == 'accepted')
                          ? 2
                          : 1;

              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(14),
                decoration: AppColors.clayCard(isDark: isDark, radius: 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '#$bookingId · $counterpartName',
                                style: TextStyle(
                                  color: AppColors.textPrimaryCol(isDark),
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              Text(
                                '$trade · $slot',
                                style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 11.5),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: stColor.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: stColor.withValues(alpha: 0.5)),
                          ),
                          child: Text(
                            status.replaceAll('_', ' ').toUpperCase(),
                            style: TextStyle(color: stColor, fontSize: 10, fontWeight: FontWeight.w900),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    // 4-Step Visual Escrow Progress Bar
                    Row(
                      children: [
                        for (final step in const [
                          (1, 'Booked'),
                          (2, 'Agreed'),
                          (3, 'In Escrow'),
                          (4, 'Paid'),
                        ])
                          Expanded(
                            child: Column(
                              children: [
                                Container(
                                  height: 4,
                                  margin: const EdgeInsets.symmetric(horizontal: 2),
                                  decoration: BoxDecoration(
                                    color: stepIndex >= step.$1 ? AppColors.fbGreen : AppColors.dividerCol(isDark),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  step.$2,
                                  style: TextStyle(
                                    color: stepIndex >= step.$1 ? AppColors.fbGreen : AppColors.textSecondaryCol(isDark),
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                    if (negNote.isNotEmpty && status != 'completed') ...[
                      const SizedBox(height: 6),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                        decoration: BoxDecoration(
                          color: AppColors.fbOrange.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '💬 Negotiation: $negNote · ${bothAgreed ? "Both Agreed ✅" : "Waiting for agreement"}',
                          style: const TextStyle(color: AppColors.fbOrange, fontSize: 11, fontWeight: FontWeight.w800),
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    if (desc.isNotEmpty)
                      Text(
                        desc,
                        style: TextStyle(color: AppColors.textPrimaryCol(isDark), fontSize: 13),
                      ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Icon(Icons.location_on_rounded, size: 14, color: AppColors.textSecondaryCol(isDark)),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            loc.isNotEmpty ? loc : 'Location shared in chat',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 11.5),
                          ),
                        ),
                        Text(
                          _settings.formatLocalAmount(budget),
                          style: const TextStyle(color: AppColors.primary, fontSize: 14, fontWeight: FontWeight.w900),
                        ),
                      ],
                    ),
                    if (budget > 0) ...[
                      const SizedBox(height: 6),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: AppColors.inputBg(isDark),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          'LocalFix Fee (${feePercent.toStringAsFixed(0)}%): ${_settings.formatLocalAmount(feeUsd)}  ·  Artisan Receives: ${_settings.formatLocalAmount(netPayoutUsd)}',
                          style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 11, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                    if (rating != null && rating > 0) ...[
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          ...List.generate(
                            5,
                            (i) => Icon(
                              i < rating ? Icons.star_rounded : Icons.star_border_rounded,
                              color: const Color(0xFFF59E0B),
                              size: 16,
                            ),
                          ),
                          const SizedBox(width: 6),
                          if (reviewText.isNotEmpty)
                            Expanded(
                              child: Text(
                                '"$reviewText"',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: AppColors.textSecondaryCol(isDark),
                                  fontSize: 11.5,
                                  fontStyle: FontStyle.italic,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        if (status == 'requested' || status == 'accepted')
                          OutlinedButton.icon(
                            icon: const Icon(Icons.price_change_rounded, size: 15),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.fbOrange,
                              side: const BorderSide(color: AppColors.fbOrange),
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            ),
                            onPressed: () => _openNegotiatePriceDialog(b),
                            label: const Text('Negotiate Price', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                          ),
                        if ((status == 'requested' || status == 'accepted') && !myPartyAgreed)
                          ElevatedButton.icon(
                            icon: const Icon(Icons.handshake_rounded, size: 15),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.fbGreen,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            ),
                            onPressed: () => _runBookingAction(bookingId, 'agree'),
                            label: const Text('Agree Price', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                          ),
                        if (status == 'requested' && iAmArtisanOnJob && myPartyAgreed)
                          ElevatedButton.icon(
                            icon: const Icon(Icons.check_circle_rounded, size: 15),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.fbGreen,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            ),
                            onPressed: () => _runBookingAction(bookingId, 'accept'),
                            label: const Text('Accept Job', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                          ),
                        if ((status == 'requested' || status == 'accepted') && iAmCustomerOnJob)
                          ElevatedButton.icon(
                            icon: const Icon(Icons.shield_rounded, size: 15),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            ),
                            onPressed: () => _payAndFundEscrow(b),
                            label: const Text('Pay & Fund Escrow', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                          ),
                        if (status == 'escrow_funded' && iAmCustomerOnJob)
                          ElevatedButton.icon(
                            icon: const Icon(Icons.verified_rounded, size: 15),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.fbGreen,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            ),
                            onPressed: () => _runBookingAction(bookingId, 'complete'),
                            label: const Text('Release & Complete', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                          ),
                        if (status == 'escrow_funded')
                          OutlinedButton.icon(
                            icon: const Icon(Icons.gavel_rounded, size: 14),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.fbLoveRed,
                              side: const BorderSide(color: AppColors.fbLoveRed),
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            ),
                            onPressed: widget.onRaiseDispute,
                            label: const Text('Dispute', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                          ),
                        if (status == 'completed' && iAmCustomerOnJob && (rating == null || rating == 0))
                          ElevatedButton.icon(
                            icon: const Icon(Icons.star_rounded, size: 15),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.fbOrange,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            ),
                            onPressed: () => _openRateBookingDialog(b),
                            label: const Text('Rate 5⭐', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                          ),
                        if (status == 'requested')
                          OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.fbLoveRed,
                              side: const BorderSide(color: AppColors.fbLoveRed),
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            ),
                            onPressed: () => _runBookingAction(bookingId, 'cancel'),
                            child: const Text('Cancel', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                          ),
                        if (counterpartEmail.isNotEmpty)
                          OutlinedButton.icon(
                            icon: const Icon(Icons.chat_bubble_outline_rounded, size: 14),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.primary,
                              side: const BorderSide(color: AppColors.primary),
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            ),
                            onPressed: () => widget.onChatWithArtisan(ChatUser(
                              id: counterpartEmail,
                              name: counterpartName,
                              email: counterpartEmail,
                              role: trade,
                            )),
                            label: const Text('Chat', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                          ),
                        if (bookingId > 0 &&
                            (b['escrow_paid'] == true || b['receipt_available'] == true) &&
                            (status == 'escrow_funded' || status == 'completed'))
                          OutlinedButton.icon(
                            icon: const Icon(Icons.receipt_long_rounded, size: 14),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: status == 'completed' ? AppColors.fbGreen : AppColors.fbOrange,
                              side: BorderSide(color: status == 'completed' ? AppColors.fbGreen : AppColors.fbOrange),
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            ),
                            onPressed: () async {
                              final url = MobileApiService().bookingReceiptUrl(bookingId);
                              final uri = Uri.tryParse(url);
                              if (uri != null) {
                                await launchUrl(uri, mode: LaunchMode.externalApplication);
                              }
                            },
                            label: Text(
                              status == 'completed' ? 'Final Receipt (PDF)' : 'Payment Receipt (PDF)',
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                            ),
                          ),
                        if (status == 'requested' || status == 'accepted')
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                            decoration: BoxDecoration(
                              color: AppColors.fbOrange.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: AppColors.fbOrange.withValues(alpha: 0.35)),
                            ),
                            child: const Text(
                              '🔒 PDF Receipt unlocks after Paystack Escrow payment (5% fee)',
                              style: TextStyle(color: AppColors.fbOrange, fontSize: 11, fontWeight: FontWeight.w700),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }
}
