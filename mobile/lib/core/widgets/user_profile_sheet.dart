import 'package:flutter/material.dart';
import '../localization/app_settings.dart';
import '../services/api_service.dart';
import '../theme/app_colors.dart';
import 'app_image.dart';
import 'app_video_player.dart';
import '../../features/chat/models/chat_model.dart';

/// Universal profile viewer sheet usable from ANY screen in LocalFix
/// (Home, Watch, Live, Chat, Marketplace, Map, Comments).
/// Displays live profile info, Follow, Message, Book Artisan (with instant booking dialog), and all their posts.
class UserProfileSheet {
  static Future<void> show(
    BuildContext context, {
    required String name,
    String email = '',
    String avatar = '',
    String role = 'Artisan',
    String trade = 'Verified Fixer',
    String city = 'Global',
    bool isVerified = false,
    bool isCompanyVerified = false,
    int followersCount = 0,
    bool isFollowing = false,
    bool isOnline = false,
    String statusLabel = '',
    ValueChanged<ChatUser>? onMessageUser,
  }) async {
    final settings = AppSettings();
    final isDark = settings.isDarkMode;
    final cleanEmail = email.trim().toLowerCase();
    final isMe = cleanEmail.isNotEmpty && cleanEmail == settings.userEmail.trim().toLowerCase();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.cardBg(isDark),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => _UserProfileSheetBody(
        initialName: name,
        email: cleanEmail,
        initialAvatar: avatar,
        initialRole: role,
        initialTrade: trade,
        initialCity: city,
        initialIsVerified: isVerified,
        initialIsCompany: isCompanyVerified,
        initialFollowersCount: followersCount,
        initialIsFollowing: isFollowing,
        initialIsOnline: isOnline,
        initialStatusLabel: statusLabel,
        isMe: isMe,
        onMessageUser: onMessageUser,
      ),
    );
  }

  /// Opens the instant Book Artisan / Request Service dialog from anywhere.
  static Future<void> showBookArtisanDialog(
    BuildContext context, {
    required String artisanName,
    required String artisanEmail,
    String artisanTrade = 'Verified Fixer',
    String artisanCity = 'Global',
  }) async {
    final settings = AppSettings();
    final isDark = settings.isDarkMode;
    final issueCtrl = TextEditingController();
    final budgetCtrl = TextEditingController();
    final locationCtrl = TextEditingController(
      text: settings.userCity.isNotEmpty ? settings.userCity : artisanCity,
    );
    String urgency = 'Today (Express)';
    bool submitting = false;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.cardBg(isDark),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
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
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        gradient: AppColors.primaryGradient,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(Icons.calendar_month_rounded, color: Colors.white, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Book $artisanName',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: AppColors.textPrimaryCol(isDark),
                              fontSize: 16.5,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          Text(
                            '$artisanTrade · Escrow Protected',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: AppColors.textSecondaryCol(isDark),
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: issueCtrl,
                  maxLines: 3,
                  style: TextStyle(color: AppColors.textPrimaryCol(isDark), fontSize: 13.5),
                  decoration: InputDecoration(
                    labelText: 'What needs to be fixed? *',
                    hintText: 'Describe the repair, appliance, wiring, or job details...',
                    filled: true,
                    fillColor: AppColors.inputBg(isDark),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: locationCtrl,
                        style: TextStyle(color: AppColors.textPrimaryCol(isDark), fontSize: 13),
                        decoration: InputDecoration(
                          labelText: 'Job Location',
                          prefixIcon: const Icon(Icons.location_on_outlined, size: 18),
                          filled: true,
                          fillColor: AppColors.inputBg(isDark),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    SizedBox(
                      width: 120,
                      child: TextField(
                        controller: budgetCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        style: TextStyle(color: AppColors.textPrimaryCol(isDark), fontSize: 13),
                        decoration: InputDecoration(
                          labelText: 'Your Price (${settings.currentCountry.symbol})',
                          hintText: 'Enter price',
                          filled: true,
                          fillColor: AppColors.inputBg(isDark),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: ['Today (Express)', 'Tomorrow', 'This Weekend'].map((slot) {
                    final selected = urgency == slot;
                    return GestureDetector(
                      onTap: () => setSheetState(() => urgency = slot),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                        decoration: BoxDecoration(
                          color: selected ? AppColors.primary : AppColors.inputBg(isDark),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Text(
                          slot,
                          style: TextStyle(
                            color: selected ? Colors.white : AppColors.textSecondaryCol(isDark),
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    icon: submitting
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                          )
                        : const Icon(Icons.check_circle_rounded, size: 18),
                    label: Text(
                      submitting ? 'Sending Booking Request...' : 'Confirm & Send Booking Request',
                      style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13.5),
                    ),
                    onPressed: submitting
                        ? null
                        : () async {
                            final desc = issueCtrl.text.trim();
                            if (desc.isEmpty) {
                              ScaffoldMessenger.of(ctx).showSnackBar(
                                const SnackBar(
                                  content: Text('Please describe what you need fixed.'),
                                  backgroundColor: AppColors.fbLoveRed,
                                ),
                              );
                              return;
                            }
                            setSheetState(() => submitting = true);
                            final budgetRaw = budgetCtrl.text.trim().replaceAll(',', '');
                            final parsedLocal = double.tryParse(budgetRaw) ?? 0.0;
                            if (parsedLocal <= 0) {
                              setSheetState(() => submitting = false);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('Please enter your proposed price in ${settings.currentCountry.currencyCode}.'),
                                  backgroundColor: AppColors.fbOrange,
                                ),
                              );
                              return;
                            }
                            final rate = settings.currentCountry.exchangeRateFromUsd;
                            final budgetUsdVal = rate > 0 ? (parsedLocal / rate) : parsedLocal;
                            final loc = locationCtrl.text.trim();
                            final sym = settings.currentCountry.symbol;
                            if (artisanEmail.isNotEmpty && settings.userEmail.isNotEmpty) {
                              await MobileApiService().createBooking(
                                customerEmail: settings.userEmail,
                                customerName: settings.userName,
                                artisanEmail: artisanEmail,
                                artisanName: artisanName,
                                artisanTrade: artisanTrade,
                                serviceDescription: desc,
                                location: loc,
                                scheduleSlot: urgency,
                                budgetUsd: budgetUsdVal,
                                amountLocal: parsedLocal,
                                currency: settings.currentCountry.currencyCode,
                              );
                              await MobileApiService().sendChatMessage(
                                senderEmail: settings.userEmail,
                                senderName: settings.userName,
                                receiverEmail: artisanEmail,
                                receiverName: artisanName,
                                text: '📅 NEW BOOKING REQUEST\n'
                                    '• Service: $desc\n'
                                    '• Schedule: $urgency\n'
                                    '• Location: $loc\n'
                                    '• Proposed Budget: $sym$budgetRaw (Escrow Protected)',
                              );
                            }
                            if (!ctx.mounted) return;
                            Navigator.pop(ctx);
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('📅 Booking request sent to $artisanName! Check Messenger for their reply.'),
                                backgroundColor: AppColors.fbGreen,
                              ),
                            );
                          },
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

class _UserProfileSheetBody extends StatefulWidget {
  final String initialName;
  final String email;
  final String initialAvatar;
  final String initialRole;
  final String initialTrade;
  final String initialCity;
  final bool initialIsVerified;
  final bool initialIsCompany;
  final int initialFollowersCount;
  final bool initialIsFollowing;
  final bool initialIsOnline;
  final String initialStatusLabel;
  final bool isMe;
  final ValueChanged<ChatUser>? onMessageUser;

  const _UserProfileSheetBody({
    required this.initialName,
    required this.email,
    required this.initialAvatar,
    required this.initialRole,
    required this.initialTrade,
    required this.initialCity,
    required this.initialIsVerified,
    required this.initialIsCompany,
    required this.initialFollowersCount,
    required this.initialIsFollowing,
    required this.initialIsOnline,
    required this.initialStatusLabel,
    required this.isMe,
    this.onMessageUser,
  });

  @override
  State<_UserProfileSheetBody> createState() => _UserProfileSheetBodyState();
}

class _UserProfileSheetBodyState extends State<_UserProfileSheetBody> {
  final AppSettings _settings = AppSettings();
  late String _name;
  late String _avatar;
  late String _role;
  late String _trade;
  late String _city;
  late String _exactAddress;
  late String _phone;
  late String _bio;
  late List<String> _languages;
  late bool _isVerified;
  late bool _isCompany;
  late bool _isOnline;
  late String _statusLabel;
  late int _followersCount;
  late bool _isFollowing;
  bool _loading = true;
  List<Map<String, dynamic>> _posts = [];

  @override
  void initState() {
    super.initState();
    _name = widget.initialName;
    _avatar = widget.initialAvatar;
    _role = widget.initialRole;
    _trade = widget.initialTrade;
    _city = widget.initialCity;
    _exactAddress = '';
    _phone = '';
    _bio = '';
    _languages = [];
    _isVerified = widget.initialIsVerified;
    _isCompany = widget.initialIsCompany;
    _isOnline = widget.initialIsOnline;
    _statusLabel = widget.initialStatusLabel;
    _followersCount = widget.initialFollowersCount;
    _isFollowing = widget.initialIsFollowing;
    _loadProfileAndPosts();
  }

  Future<void> _loadProfileAndPosts() async {
    if (widget.email.isEmpty) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    try {
      final results = await Future.wait([
        MobileApiService().getProfile(widget.email),
        MobileApiService().fetchFeed(email: _settings.userEmail, authorEmail: widget.email),
      ]);
      if (!mounted) return;
      final profRes = results[0] as Map<String, dynamic>;
      final posts = results[1] as List<Map<String, dynamic>>;
      final u = (profRes['user'] is Map<String, dynamic>) ? profRes['user'] as Map<String, dynamic> : profRes;
      setState(() {
        if ((u['name'] ?? '').toString().isNotEmpty) _name = u['name'].toString();
        if ((u['avatar_url'] ?? '').toString().isNotEmpty) _avatar = u['avatar_url'].toString();
        if ((u['role'] ?? '').toString().isNotEmpty) _role = u['role'].toString();
        if ((u['trade'] ?? '').toString().isNotEmpty) _trade = u['trade'].toString();
        if ((u['city'] ?? '').toString().isNotEmpty) _city = u['city'].toString();
        if ((u['exact_address'] ?? '').toString().isNotEmpty) _exactAddress = u['exact_address'].toString();
        if ((u['phone'] ?? '').toString().isNotEmpty) _phone = u['phone'].toString();
        if ((u['bio'] ?? '').toString().isNotEmpty) _bio = u['bio'].toString();
        if (u['spoken_languages'] is List) {
          _languages = (u['spoken_languages'] as List).map((e) => e.toString()).where((e) => e.isNotEmpty).toList();
        }
        if (u['is_verified'] == true) _isVerified = true;
        if (u['is_company_verified'] == true) _isCompany = true;
        if (u['is_online'] == true) {
          _isOnline = true;
          _statusLabel = 'Online now';
        } else if ((u['last_seen_at'] ?? '').toString().isNotEmpty && _statusLabel.isEmpty) {
          final dt = DateTime.tryParse(u['last_seen_at'].toString())?.toLocal();
          if (dt != null) {
            final diff = DateTime.now().difference(dt);
            if (diff.inMinutes < 3) {
              _isOnline = true;
              _statusLabel = 'Online now';
            } else if (diff.inMinutes < 60) {
              _statusLabel = 'Active ${diff.inMinutes}m ago';
            } else if (diff.inHours < 24) {
              _statusLabel = 'Active ${diff.inHours}h ago';
            } else {
              _statusLabel = 'Active ${diff.inDays}d ago';
            }
          }
        }
        if (u['followers_count'] is num) _followersCount = (u['followers_count'] as num).toInt();
        _posts = posts;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _toggleFollow() async {
    if (_settings.userEmail.isEmpty || widget.email.isEmpty || widget.isMe) return;
    setState(() {
      _isFollowing = !_isFollowing;
      _followersCount = (_followersCount + (_isFollowing ? 1 : -1)).clamp(0, 999999);
    });
    await MobileApiService().toggleFollow(
      followerEmail: _settings.userEmail,
      followingEmail: widget.email,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = _settings.isDarkMode;
    final isArtisan = _role.toLowerCase() == 'artisan' ||
        _role.toLowerCase() == 'fixer' ||
        (_trade.isNotEmpty && _trade.toLowerCase() != 'customer' && _trade.toLowerCase() != 'member');

    final chatUser = ChatUser(
      id: widget.email.isNotEmpty ? widget.email : _name,
      name: _name,
      email: widget.email,
      role: _trade,
      accountRole: _role,
      avatar: _avatar.startsWith('http') ? _avatar : null,
      isOnline: true,
      city: _city,
      isVerified: _isVerified,
      isCompanyVerified: _isCompany,
      isFollowing: _isFollowing,
      followersCount: _followersCount,
    );

    return DraggableScrollableSheet(
      initialChildSize: 0.76,
      minChildSize: 0.45,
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
              CircleAvatar(
                radius: 30,
                backgroundColor: AppColors.primary,
                backgroundImage: _avatar.startsWith('http') ? appImageProvider(_avatar) : null,
                onBackgroundImageError: _avatar.startsWith('http') ? (_, __) {} : null,
                child: !_avatar.startsWith('http')
                    ? Text(
                        _name.isNotEmpty ? _name[0].toUpperCase() : 'U',
                        style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
                      )
                    : null,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            _name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: AppColors.textPrimaryCol(isDark),
                              fontSize: 17,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        if (_isVerified) ...[
                          const SizedBox(width: 4),
                          Icon(
                            Icons.verified_rounded,
                            color: _isCompany ? const Color(0xFFF59E0B) : AppColors.primaryAccent,
                            size: 17,
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
                      decoration: BoxDecoration(
                        color: (isArtisan ? AppColors.primary : AppColors.fbBlue).withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        isArtisan ? '🔧 ARTISAN PRO · $_trade' : '💼 CUSTOMER',
                        style: TextStyle(
                          color: isArtisan ? AppColors.primaryAccent : AppColors.fbBlue,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${_city.isNotEmpty ? _city : "Global"} · $_followersCount followers',
                      style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 11.5),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Facebook-Style Status + Full "About / Intro" Details Card
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.inputBg(isDark),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.borderCol(isDark)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 9,
                      height: 9,
                      decoration: BoxDecoration(
                        color: _isOnline ? AppColors.fbGreen : Colors.grey,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 7),
                    Text(
                      _statusLabel.isNotEmpty
                          ? _statusLabel
                          : (_isOnline ? 'Online now · Available for jobs' : 'Offline · Send a message or book'),
                      style: TextStyle(
                        color: _isOnline ? AppColors.fbGreen : AppColors.textSecondaryCol(isDark),
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                _buildInfoRow(Icons.handyman_rounded, 'Trade / Profession: $_trade', isDark),
                _buildInfoRow(
                  Icons.location_on_rounded,
                  'Location: ${_exactAddress.isNotEmpty ? _exactAddress : (_city.isNotEmpty ? _city : "Global")}',
                  isDark,
                ),
                if (_phone.isNotEmpty) _buildInfoRow(Icons.phone_rounded, 'Phone: $_phone', isDark),
                if (widget.email.isNotEmpty) _buildInfoRow(Icons.email_outlined, 'Email: ${widget.email}', isDark),
                if (_languages.isNotEmpty)
                  _buildInfoRow(Icons.translate_rounded, 'Languages: ${_languages.join(", ")}', isDark),
                if (_bio.isNotEmpty) _buildInfoRow(Icons.info_outline_rounded, _bio, isDark),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _buildStatPill('${_posts.length}', 'Posts', isDark),
                    _buildStatPill('$_followersCount', 'Followers', isDark),
                    _buildStatPill('4.9 ⭐', 'Rating', isDark),
                    _buildStatPill(_isVerified ? 'Verified' : 'Member', 'Status', isDark),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (!widget.isMe)
            Row(
              children: [
                Expanded(
                  flex: 3,
                  child: ElevatedButton.icon(
                    onPressed: () {
                      Navigator.pop(context);
                      UserProfileSheet.showBookArtisanDialog(
                        context,
                        artisanName: _name,
                        artisanEmail: widget.email,
                        artisanTrade: _trade,
                        artisanCity: _city,
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.brandOrange,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    icon: const Icon(Icons.calendar_month_rounded, size: 17),
                    label: const Text('Book Now', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12.5)),
                  ),
                ),
                if (widget.onMessageUser != null) ...[
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 2,
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.pop(context);
                        widget.onMessageUser!(chatUser);
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 11),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      icon: const Icon(Icons.chat_rounded, size: 16),
                      label: const Text('Chat', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5)),
                    ),
                  ),
                ],
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: _toggleFollow,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _isFollowing ? AppColors.textSecondaryCol(isDark) : AppColors.primaryAccent,
                    side: BorderSide(color: _isFollowing ? AppColors.borderCol(isDark) : AppColors.primaryAccent),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  child: Text(
                    _isFollowing ? 'Following' : '+ Follow',
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
                  ),
                ),
              ],
            ),
          const SizedBox(height: 16),
          Row(
            children: [
              const Icon(Icons.grid_view_rounded, size: 15, color: AppColors.primaryAccent),
              const SizedBox(width: 6),
              Text(
                'VIDEOS & POSTS BY ${_name.toUpperCase()} (${_posts.length})',
                style: TextStyle(
                  color: AppColors.textSecondaryCol(isDark),
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.5,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 28),
              child: Center(child: CircularProgressIndicator(color: AppColors.primary)),
            )
          else if (_posts.isEmpty)
            Text(
              'No public videos or posts yet.',
              style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 13),
            )
          else
            // 4-Column Row & Column Grid for all profile videos & posts!
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 4,
                crossAxisSpacing: 5,
                mainAxisSpacing: 5,
                childAspectRatio: 0.72,
              ),
              itemCount: _posts.length,
              itemBuilder: (_, idx) {
                final p = _posts[idx];
                final txt = (p['text'] ?? '').toString();
                final img = (p['image_url'] ?? '').toString();
                final vid = (p['video_url'] ?? '').toString();
                final isVid = p['is_video'] == true && vid.isNotEmpty;
                final likes = (p['likes'] as num?)?.toInt() ?? 0;

                return GestureDetector(
                  onTap: () => _openPostViewer(context, p, isDark),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      color: AppColors.inputBg(isDark),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          if (img.startsWith('http'))
                            appImage(img, fit: BoxFit.cover)
                          else
                            Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: isVid
                                      ? const [Color(0xFF162438), Color(0xFF12161F)]
                                      : const [Color(0xFF1B212E), Color(0xFF232B3B)],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                txt.isNotEmpty ? txt : (isVid ? 'Video' : 'Post'),
                                maxLines: 4,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: const TextStyle(color: Colors.white70, fontSize: 9.5, fontWeight: FontWeight.w600),
                              ),
                            ),
                          if (isVid)
                            Center(
                              child: Container(
                                padding: const EdgeInsets.all(5),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.55),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 18),
                              ),
                            ),
                          Positioned(
                            left: 4,
                            bottom: 4,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1.5),
                              decoration: BoxDecoration(
                                color: Colors.black54,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                '❤️ $likes',
                                style: const TextStyle(color: Colors.white, fontSize: 8.5, fontWeight: FontWeight.w800),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(IconData icon, String text, bool isDark) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 15, color: AppColors.primaryAccent),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(color: AppColors.textPrimaryCol(isDark), fontSize: 12.5, height: 1.3),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatPill(String val, String label, bool isDark) {
    return Column(
      children: [
        Text(val, style: TextStyle(color: AppColors.textPrimaryCol(isDark), fontSize: 13.5, fontWeight: FontWeight.w900)),
        Text(label, style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 10)),
      ],
    );
  }

  void _openPostViewer(BuildContext context, Map<String, dynamic> post, bool isDark) {
    final postId = (post['id'] as num?)?.toInt() ?? 0;
    final txt = (post['text'] ?? '').toString();
    final img = (post['image_url'] ?? '').toString();
    final vid = (post['video_url'] ?? '').toString();
    final isVid = vid.startsWith('http');
    final settings = AppSettings();

    bool likedByMe = post['liked_by_me'] == true;
    int likesCount = (post['likes'] as num?)?.toInt() ?? 0;
    int activeTab = 0; // 0 = Comments, 1 = People Who Liked
    bool loadingMeta = true;
    List<Map<String, dynamic>> comments = [];
    List<Map<String, dynamic>> likers = [];
    final commentCtrl = TextEditingController();
    bool sendingComment = false;
    bool initialized = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.cardBg(isDark),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          if (!initialized) {
            initialized = true;
            if (postId > 0) {
              Future.wait([
                MobileApiService().fetchPostComments(postId),
                MobileApiService().fetchPostLikes(postId),
              ]).then((results) {
                if (!ctx.mounted) return;
                setModalState(() {
                  comments = results[0];
                  likers = results[1];
                  if (likers.length > likesCount) likesCount = likers.length;
                  loadingMeta = false;
                });
              });
            } else {
              loadingMeta = false;
            }
          }

          return SafeArea(
            child: SizedBox(
              height: MediaQuery.of(ctx).size.height * 0.88,
              child: Padding(
                padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
                child: Column(
                  children: [
                    // Drag handle + Header
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 10, 8, 6),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 16,
                            backgroundColor: AppColors.primary,
                            backgroundImage: _avatar.startsWith('http') ? appImageProvider(_avatar) : null,
                            child: !_avatar.startsWith('http')
                                ? Text(_name.isNotEmpty ? _name[0].toUpperCase() : 'U', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold))
                                : null,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(color: AppColors.textPrimaryCol(isDark), fontWeight: FontWeight.w900, fontSize: 14),
                                ),
                                Text(
                                  isVid ? 'Past Repair Video' : 'Repair Post',
                                  style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 11),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: Icon(Icons.close_rounded, color: AppColors.iconCol(isDark)),
                            onPressed: () => Navigator.pop(ctx),
                          ),
                        ],
                      ),
                    ),
                    const Divider(height: 1),

                    // Scrollable Media + Likes & Comments Tabs
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.all(14),
                        children: [
                          if (isVid)
                            ClipRRect(
                              borderRadius: BorderRadius.circular(14),
                              child: AppVideoPlayer(videoUrl: vid, height: 280, autoPlay: true),
                            )
                          else if (img.startsWith('http'))
                            ClipRRect(
                              borderRadius: BorderRadius.circular(14),
                              child: appImage(img, width: double.infinity, height: 240, fit: BoxFit.cover),
                            ),
                          if (txt.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            Text(
                              txt,
                              style: TextStyle(color: AppColors.textPrimaryCol(isDark), fontSize: 13.5, height: 1.4),
                            ),
                          ],
                          const SizedBox(height: 12),

                          // Facebook-style Action Bar: Like + View Likers + View Comments
                          Row(
                            children: [
                              GestureDetector(
                                onTap: () async {
                                  if (postId <= 0 || settings.userEmail.isEmpty) return;
                                  setModalState(() {
                                    likedByMe = !likedByMe;
                                    likesCount = (likesCount + (likedByMe ? 1 : -1)).clamp(0, 999999);
                                  });
                                  final res = await MobileApiService().togglePostLike(
                                    postId: postId,
                                    email: settings.userEmail,
                                  );
                                  final freshLikers = await MobileApiService().fetchPostLikes(postId);
                                  if (!ctx.mounted) return;
                                  setModalState(() {
                                    if (res['likes'] is num) likesCount = (res['likes'] as num).toInt();
                                    likers = freshLikers;
                                    post['likes'] = likesCount;
                                    post['liked_by_me'] = likedByMe;
                                  });
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                                  decoration: BoxDecoration(
                                    color: likedByMe ? AppColors.fbLoveRed.withValues(alpha: 0.16) : AppColors.inputBg(isDark),
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        likedByMe ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                                        color: likedByMe ? AppColors.fbLoveRed : AppColors.textSecondaryCol(isDark),
                                        size: 16,
                                      ),
                                      const SizedBox(width: 5),
                                      Text(
                                        likedByMe ? 'Liked' : 'Like',
                                        style: TextStyle(
                                          color: likedByMe ? AppColors.fbLoveRed : AppColors.textPrimaryCol(isDark),
                                          fontSize: 12,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: GestureDetector(
                                  onTap: () => setModalState(() => activeTab = 0),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(vertical: 7),
                                    decoration: BoxDecoration(
                                      color: activeTab == 0 ? AppColors.primary : AppColors.inputBg(isDark),
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                    alignment: Alignment.center,
                                    child: Text(
                                      '💬 Comments (${comments.length})',
                                      style: TextStyle(
                                        color: activeTab == 0 ? Colors.white : AppColors.textPrimaryCol(isDark),
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: GestureDetector(
                                  onTap: () => setModalState(() => activeTab = 1),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(vertical: 7),
                                    decoration: BoxDecoration(
                                      color: activeTab == 1 ? AppColors.fbLoveRed : AppColors.inputBg(isDark),
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                    alignment: Alignment.center,
                                    child: Text(
                                      '❤️ Likes ($likesCount)',
                                      style: TextStyle(
                                        color: activeTab == 1 ? Colors.white : AppColors.textPrimaryCol(isDark),
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),

                          if (loadingMeta)
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 24),
                              child: Center(child: CircularProgressIndicator(color: AppColors.primary, strokeWidth: 2)),
                            )
                          else if (activeTab == 1) ...[
                            // Exact list of people who liked this past video / post!
                            if (likers.isEmpty)
                              Padding(
                                padding: const EdgeInsets.symmetric(vertical: 20),
                                child: Center(
                                  child: Text(
                                    'No likes yet. Be the first to like this!',
                                    style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 12.5),
                                  ),
                                ),
                              )
                            else
                              ...likers.map((lk) {
                                final lName = (lk['name'] ?? 'LocalFix User').toString();
                                final lEmail = (lk['email'] ?? '').toString();
                                final lAvatar = (lk['avatar'] ?? '').toString();
                                final lRole = (lk['role'] ?? 'Customer').toString();
                                final lTrade = (lk['trade'] ?? '').toString();
                                final lCity = (lk['city'] ?? '').toString();
                                return ListTile(
                                  dense: true,
                                  contentPadding: EdgeInsets.zero,
                                  leading: CircleAvatar(
                                    radius: 18,
                                    backgroundColor: AppColors.primary,
                                    backgroundImage: lAvatar.startsWith('http') ? appImageProvider(lAvatar) : null,
                                    child: !lAvatar.startsWith('http')
                                        ? Text(lName.isNotEmpty ? lName[0].toUpperCase() : 'U', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12))
                                        : null,
                                  ),
                                  title: Text(lName, style: TextStyle(color: AppColors.textPrimaryCol(isDark), fontWeight: FontWeight.w800, fontSize: 13)),
                                  subtitle: Text(
                                    lTrade.isNotEmpty ? '$lTrade · $lCity' : (lCity.isNotEmpty ? lCity : lRole),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 11),
                                  ),
                                  trailing: const Icon(Icons.favorite_rounded, color: AppColors.fbLoveRed, size: 16),
                                  onTap: lEmail.isEmpty
                                      ? null
                                      : () {
                                          Navigator.pop(ctx);
                                          UserProfileSheet.show(
                                            context,
                                            name: lName,
                                            email: lEmail,
                                            avatar: lAvatar,
                                            role: lRole,
                                            trade: lTrade,
                                            city: lCity,
                                            onMessageUser: widget.onMessageUser,
                                          );
                                        },
                                );
                              }),
                          ] else ...[
                            // Exact list of people who commented on this past video / post!
                            if (comments.isEmpty)
                              Padding(
                                padding: const EdgeInsets.symmetric(vertical: 20),
                                child: Center(
                                  child: Text(
                                    'No comments yet. Write the first comment below!',
                                    style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 12.5),
                                  ),
                                ),
                              )
                            else
                              ...comments.map((cm) {
                                final cName = (cm['author_name'] ?? 'Member').toString();
                                final cEmail = (cm['author_email'] ?? '').toString();
                                final cAvatar = (cm['author_avatar'] ?? '').toString();
                                final cText = (cm['text'] ?? '').toString();
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      GestureDetector(
                                        onTap: cEmail.isEmpty
                                            ? null
                                            : () {
                                                Navigator.pop(ctx);
                                                UserProfileSheet.show(
                                                  context,
                                                  name: cName,
                                                  email: cEmail,
                                                  avatar: cAvatar,
                                                  onMessageUser: widget.onMessageUser,
                                                );
                                              },
                                        child: CircleAvatar(
                                          radius: 16,
                                          backgroundColor: AppColors.primary,
                                          backgroundImage: cAvatar.startsWith('http') ? appImageProvider(cAvatar) : null,
                                          child: !cAvatar.startsWith('http')
                                              ? Text(cName.isNotEmpty ? cName[0].toUpperCase() : 'U', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 11))
                                              : null,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                                          decoration: BoxDecoration(
                                            color: AppColors.inputBg(isDark),
                                            borderRadius: BorderRadius.circular(14),
                                          ),
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                cName,
                                                style: TextStyle(color: AppColors.textPrimaryCol(isDark), fontWeight: FontWeight.w800, fontSize: 12),
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                cText,
                                                style: TextStyle(color: AppColors.textPrimaryCol(isDark), fontSize: 12.5, height: 1.35),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              }),
                          ],
                        ],
                      ),
                    ),

                    // Add Comment Input Bar (right inside the Profile Video/Post Viewer!)
                    if (postId > 0)
                      Container(
                        padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                        decoration: BoxDecoration(
                          color: AppColors.cardBg(isDark),
                          border: Border(top: BorderSide(color: AppColors.dividerCol(isDark))),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: commentCtrl,
                                style: TextStyle(color: AppColors.textPrimaryCol(isDark), fontSize: 13),
                                decoration: InputDecoration(
                                  hintText: 'Write a comment...',
                                  hintStyle: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 12.5),
                                  filled: true,
                                  fillColor: AppColors.inputBg(isDark),
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: BorderSide.none),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            IconButton(
                              onPressed: sendingComment
                                  ? null
                                  : () async {
                                      final text = commentCtrl.text.trim();
                                      if (text.isEmpty || settings.userEmail.isEmpty) return;
                                      setModalState(() => sendingComment = true);
                                      final res = await MobileApiService().addPostComment(
                                        postId: postId,
                                        authorName: settings.userName,
                                        authorEmail: settings.userEmail,
                                        authorAvatar: settings.userAvatarUrl,
                                        text: text,
                                      );
                                      if (!ctx.mounted) return;
                                      commentCtrl.clear();
                                      final fresh = await MobileApiService().fetchPostComments(postId);
                                      if (!ctx.mounted) return;
                                      setModalState(() {
                                        sendingComment = false;
                                        comments = fresh;
                                        activeTab = 0;
                                        if (res['success'] == true) {
                                          post['comments_count'] = fresh.length;
                                        }
                                      });
                                    },
                              icon: sendingComment
                                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary))
                                  : const Icon(Icons.send_rounded, color: AppColors.primary),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
