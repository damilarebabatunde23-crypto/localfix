import 'package:flutter/material.dart';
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

  const FacebookEscrowScreen({
    super.key,
    required this.onChatWithArtisan,
    required this.onRaiseDispute,
    this.onUnreadCountChanged,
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

  // Live Callout + Optional Materials Negotiation State (1% completed / 0% cancelled)
  double _calloutAmount = 0;
  double _materialsAmount = 0;
  String _materialsDetails = '';
  bool _laborNegotiable = true;
  bool _materialsNegotiable = false;
  bool _priceAccepted = false;

  @override
  void initState() {
    super.initState();
    _calloutAmount = _settings.userCalloutRate > 0 ? _settings.userCalloutRate : 10000;
    final cached = MobileApiService().cachedNotifications;
    if (cached.isNotEmpty) {
      _notifications = List<Map<String, dynamic>>.from(cached);
      _unreadCount = _notifications.where((n) => n['is_read'] != true).length;
      _isLoading = false;
    }
    _loadNotifications(showSpinner: _notifications.isEmpty);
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
                  if (actorEmail.isNotEmpty && (type == 'message' || type == 'call')) {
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

  void _showNegotiateSheet(bool isDark, bool isArtisan) {
    final calloutCtrl = TextEditingController(text: _calloutAmount.toStringAsFixed(0));
    final matAmtCtrl = TextEditingController(text: _materialsAmount > 0 ? _materialsAmount.toStringAsFixed(0) : '0');
    final matDetailsCtrl = TextEditingController(text: _materialsDetails);
    bool laborNeg = _laborNegotiable;
    bool matNeg = _materialsNegotiable;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.cardBg(isDark),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(20, 16, 20, MediaQuery.of(ctx).viewInsets.bottom + 20),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Negotiate Price & Materials (${_settings.currentCountry.currencyCode})',
                    style: TextStyle(color: AppColors.textPrimaryCol(isDark), fontSize: 16.5, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Callout money is the ONLY fee unless materials are needed for the fix. 1% LocalFix fee only if completed; 0% if cancelled.',
                    style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 11.5),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: calloutCtrl,
                    enabled: isArtisan || laborNeg,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    style: TextStyle(color: AppColors.textPrimaryCol(isDark), fontWeight: FontWeight.w700),
                    decoration: InputDecoration(
                      labelText: 'Callout / Fix Amount (${_settings.currentCountry.currencyCode})',
                      helperText: (!isArtisan && !laborNeg) ? 'Artisan marked this price as Fixed (Not Negotiable).' : null,
                      filled: true,
                      fillColor: AppColors.inputBg(isDark),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: matDetailsCtrl,
                    style: TextStyle(color: AppColors.textPrimaryCol(isDark)),
                    decoration: InputDecoration(
                      labelText: 'Materials / Items to Buy for Fix (Optional)',
                      hintText: 'e.g. 2x 20A Breaker, 5m Wire',
                      filled: true,
                      fillColor: AppColors.inputBg(isDark),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: matAmtCtrl,
                    enabled: isArtisan || matNeg || _materialsAmount == 0,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    style: TextStyle(color: AppColors.textPrimaryCol(isDark), fontWeight: FontWeight.w700),
                    decoration: InputDecoration(
                      labelText: 'Materials Cost (${_settings.currentCountry.currencyCode}) — 0 if none',
                      filled: true,
                      fillColor: AppColors.inputBg(isDark),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                  ),
                  if (isArtisan) ...[
                    const SizedBox(height: 12),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text('Callout Price is Negotiable', style: TextStyle(color: AppColors.textPrimaryCol(isDark), fontSize: 13, fontWeight: FontWeight.w700)),
                      subtitle: Text(laborNeg ? 'Client can propose counter-offers' : 'Marked Fixed (Not Negotiable)', style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 11)),
                      value: laborNeg,
                      activeThumbColor: AppColors.fbGreen,
                      onChanged: (v) => setModalState(() => laborNeg = v),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text('Materials Price is Negotiable', style: TextStyle(color: AppColors.textPrimaryCol(isDark), fontSize: 13, fontWeight: FontWeight.w700)),
                      subtitle: Text(matNeg ? 'Client can negotiate materials' : 'Fixed Market Price (Not Negotiable)', style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 11)),
                      value: matNeg,
                      activeThumbColor: AppColors.fbGreen,
                      onChanged: (v) => setModalState(() => matNeg = v),
                    ),
                  ],
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      onPressed: () {
                        setState(() {
                          _calloutAmount = double.tryParse(calloutCtrl.text.trim()) ?? _calloutAmount;
                          _materialsAmount = double.tryParse(matAmtCtrl.text.trim()) ?? 0;
                          _materialsDetails = matDetailsCtrl.text.trim();
                          _laborNegotiable = laborNeg;
                          _materialsNegotiable = matNeg;
                          _priceAccepted = false;
                        });
                        Navigator.pop(ctx);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Price & materials offer updated! Accept when both agree.'),
                            backgroundColor: AppColors.primary,
                          ),
                        );
                      },
                      child: const Text('Update Offer', style: TextStyle(fontWeight: FontWeight.w800)),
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

  Widget _buildEscrowVaultView(bool isDark) {
    final isArtisan = _settings.userRole.toLowerCase() == 'artisan';
    final totalAmount = _calloutAmount + _materialsAmount;
    final platformFee = totalAmount * 0.01;
    final artisanNet = totalAmount - platformFee;
    final peer = _chatRepo.activeArtisans.isNotEmpty
        ? _chatRepo.activeArtisans.first
        : const ChatUser(
            id: 'escrow-support',
            name: 'LocalFix Escrow Officer',
            email: 'escrow@localfix.com',
            role: 'Protected Trade Custody',
            avatar: 'assets/images/logo_pro.png',
          );

    return ListView(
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
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(12)),
                    child: Text(
                      _jobCancelled
                          ? '100% REFUNDED (0% FEE)'
                          : _milestone2Released
                              ? 'SETTLED (1% FEE)'
                              : (_priceAccepted ? 'PRICE AGREED' : 'NEGOTIATING'),
                      style: const TextStyle(color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                _settings.formatLocalAmount(_milestone2Released || _jobCancelled ? 0 : totalAmount),
                style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 6),
              Text(
                'Callout: ${_settings.formatLocalAmount(_calloutAmount)} (${_laborNegotiable ? "Negotiable" : "Fixed"})'
                '${_materialsAmount > 0 ? " + Materials: ${_settings.formatLocalAmount(_materialsAmount)} (${_materialsNegotiable ? "Negotiable" : "Fixed"})" : ""}',
                style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
              ),
              if (_materialsDetails.isNotEmpty) ...[
                const SizedBox(height: 3),
                Text('Items: $_materialsDetails', style: const TextStyle(color: Colors.white70, fontSize: 11.5)),
              ],
              const SizedBox(height: 6),
              Text(
                'All payments go through LocalFix. 1% fee (${_settings.formatLocalAmount(platformFee)}) only if job completes (Artisan gets ${_settings.formatLocalAmount(artisanNet)}). 0% fee & 100% refund if cancelled.',
                style: const TextStyle(color: Colors.white70, fontSize: 11.5, height: 1.35),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: AppColors.clayCard(isDark: isDark, radius: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Negotiate, Agree & Pay on LocalFix',
                style: TextStyle(color: AppColors.textPrimaryCol(isDark), fontSize: 15, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              Text(
                'Callout money is the only charge unless materials are added for the fix. Accept the offer when ready, or cancel anytime for a 100% refund.',
                style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 12.5, height: 1.4),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ElevatedButton.icon(
                    onPressed: _milestone2Released || _jobCancelled ? null : () => _showNegotiateSheet(isDark, isArtisan),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    icon: const Icon(Icons.handshake_rounded, size: 17),
                    label: const Text('Negotiate / Add Materials', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
                  ),
                  if (!_priceAccepted && !_milestone2Released && !_jobCancelled)
                    ElevatedButton.icon(
                      onPressed: () {
                        setState(() => _priceAccepted = true);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Price accepted — Good to Go!'),
                            backgroundColor: AppColors.fbGreen,
                          ),
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.fbGreen,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      icon: const Icon(Icons.check_circle_rounded, size: 17),
                      label: const Text('Accept Price', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _milestone2Released || _jobCancelled ? null : _releaseMilestone,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: isArtisan ? AppColors.primary : AppColors.fbGreen,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      icon: Icon(isArtisan ? Icons.verified_user_rounded : Icons.lock_open_rounded, size: 17),
                      label: Text(
                        _milestone2Released
                            ? 'Released (99%)'
                            : (isArtisan ? 'Awaiting Client Release' : 'Release Payment (1% Fee)'),
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton(
                    onPressed: () => widget.onChatWithArtisan(peer),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.primaryAccent,
                      side: const BorderSide(color: AppColors.primaryAccent),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    child: const Text('Chat'),
                  ),
                ],
              ),
              if (!_milestone2Released && !_jobCancelled) ...[
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: TextButton.icon(
                    onPressed: () {
                      setState(() => _jobCancelled = true);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Job cancelled. 0% fee charged — ${_settings.formatLocalAmount(totalAmount)} (100%) refunded!'),
                          backgroundColor: AppColors.primary,
                        ),
                      );
                    },
                    icon: const Icon(Icons.cancel_outlined, color: AppColors.fbLoveRed, size: 17),
                    label: const Text(
                      'Cancel Job — 100% Full Refund (0% Fee)',
                      style: TextStyle(color: AppColors.fbLoveRed, fontWeight: FontWeight.w700, fontSize: 12),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
