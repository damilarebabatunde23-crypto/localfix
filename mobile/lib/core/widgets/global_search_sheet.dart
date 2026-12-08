import 'package:flutter/material.dart';
import '../localization/app_settings.dart';
import '../services/api_service.dart';
import '../theme/app_colors.dart';
import 'app_image.dart';
import 'user_profile_sheet.dart';
import '../../features/chat/models/chat_model.dart';

/// Global real-time Search Sheet for LocalFix:
/// Search Fixers / Artisans, Users, Repair Videos/Posts, and Marketplace Tools from anywhere.
class GlobalSearchSheet {
  static void show(
    BuildContext context, {
    ValueChanged<ChatUser>? onMessageUser,
  }) {
    final isDark = AppSettings().isDarkMode;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.cardBg(isDark),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (_) => _GlobalSearchBody(onMessageUser: onMessageUser),
    );
  }
}

class _GlobalSearchBody extends StatefulWidget {
  final ValueChanged<ChatUser>? onMessageUser;
  const _GlobalSearchBody({this.onMessageUser});

  @override
  State<_GlobalSearchBody> createState() => _GlobalSearchBodyState();
}

class _GlobalSearchBodyState extends State<_GlobalSearchBody> {
  final AppSettings _settings = AppSettings();
  final TextEditingController _queryCtrl = TextEditingController();
  bool _loading = true;
  List<Map<String, dynamic>> _users = [];
  List<Map<String, dynamic>> _posts = [];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _queryCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    final results = await Future.wait([
      MobileApiService().fetchUsers(excludeEmail: _settings.userEmail),
      MobileApiService().fetchFeed(email: _settings.userEmail),
    ]);
    if (!mounted) return;
    setState(() {
      _users = results[0];
      _posts = results[1];
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = _settings.isDarkMode;
    final q = _queryCtrl.text.trim().toLowerCase();

    final matchedUsers = _users.where((u) {
      if (q.isEmpty) return true;
      final name = (u['name'] ?? '').toString().toLowerCase();
      final trade = (u['trade'] ?? u['profession'] ?? '').toString().toLowerCase();
      final city = (u['city'] ?? '').toString().toLowerCase();
      final role = (u['role'] ?? '').toString().toLowerCase();
      return name.contains(q) || trade.contains(q) || city.contains(q) || role.contains(q);
    }).toList();

    final matchedPosts = _posts.where((p) {
      if (q.isEmpty) return false;
      final txt = (p['text'] ?? '').toString().toLowerCase();
      final author = (p['author_name'] ?? '').toString().toLowerCase();
      final badge = (p['badge_title'] ?? '').toString().toLowerCase();
      return txt.contains(q) || author.contains(q) || badge.contains(q);
    }).toList();

    return DraggableScrollableSheet(
      initialChildSize: 0.85,
      minChildSize: 0.55,
      maxChildSize: 0.95,
      expand: false,
      builder: (_, scrollCtrl) => Padding(
        padding: EdgeInsets.fromLTRB(16, 12, 16, MediaQuery.of(context).viewInsets.bottom + 16),
        child: Column(
          children: [
            Container(
              width: 42,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.borderCol(isDark),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 12),
            // Search Input Bar
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: AppColors.inputBg(isDark),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppColors.primary.withValues(alpha: 0.45)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.search_rounded, color: AppColors.primaryAccent, size: 22),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _queryCtrl,
                      autofocus: true,
                      onChanged: (_) => setState(() {}),
                      style: TextStyle(color: AppColors.textPrimaryCol(isDark), fontSize: 14),
                      decoration: InputDecoration(
                        hintText: 'Search fixers, plumbers, electricians, videos...',
                        hintStyle: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 13),
                        border: InputBorder.none,
                      ),
                    ),
                  ),
                  if (q.isNotEmpty)
                    IconButton(
                      icon: Icon(Icons.close_rounded, color: AppColors.textSecondaryCol(isDark), size: 18),
                      onPressed: () {
                        _queryCtrl.clear();
                        setState(() {});
                      },
                    ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            // Quick Trade Search Chips
            SizedBox(
              height: 32,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: ['Plumber', 'Electrician', 'Solar', 'Mechanic', 'Carpenter', 'AC Tech'].map((tag) {
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: GestureDetector(
                      onTap: () {
                        _queryCtrl.text = tag;
                        setState(() {});
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
                        ),
                        child: Text(
                          tag,
                          style: const TextStyle(color: AppColors.primaryAccent, fontSize: 11.5, fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
                  : ListView(
                      controller: scrollCtrl,
                      children: [
                        Text(
                          'FIXERS & USERS (${matchedUsers.length})',
                          style: TextStyle(
                            color: AppColors.textSecondaryCol(isDark),
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.5,
                          ),
                        ),
                        const SizedBox(height: 8),
                        if (matchedUsers.isEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            child: Text(
                              'No matching fixers found for "$q".',
                              style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 13),
                            ),
                          )
                        else
                          ...matchedUsers.take(25).map((u) {
                            final name = (u['name'] ?? 'LocalFix Pro').toString();
                            final email = (u['email'] ?? '').toString();
                            final avatar = (u['avatar_url'] ?? '').toString();
                            final role = (u['role'] ?? 'Artisan').toString();
                            final trade = (u['trade'] ?? u['profession'] ?? 'Verified Fixer').toString();
                            final city = (u['city'] ?? 'Global').toString();
                            final isVerified = u['is_verified'] == true;
                            final isOnline = u['is_online'] == true;

                            return Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                              decoration: BoxDecoration(
                                color: AppColors.inputBg(isDark),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Row(
                                children: [
                                  GestureDetector(
                                    onTap: () {
                                      Navigator.pop(context);
                                      UserProfileSheet.show(
                                        context,
                                        name: name,
                                        email: email,
                                        avatar: avatar,
                                        role: role,
                                        trade: trade,
                                        city: city,
                                        isVerified: isVerified,
                                        onMessageUser: widget.onMessageUser,
                                      );
                                    },
                                    child: Stack(
                                      children: [
                                        CircleAvatar(
                                          radius: 22,
                                          backgroundColor: AppColors.primary,
                                          backgroundImage: avatar.startsWith('http') ? appImageProvider(avatar) : null,
                                          child: !avatar.startsWith('http')
                                              ? Text(name.isNotEmpty ? name[0].toUpperCase() : 'U', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold))
                                              : null,
                                        ),
                                        if (isOnline)
                                          Positioned(
                                            right: 0,
                                            bottom: 0,
                                            child: Container(
                                              width: 10,
                                              height: 10,
                                              decoration: BoxDecoration(
                                                color: AppColors.fbGreen,
                                                shape: BoxShape.circle,
                                                border: Border.all(color: AppColors.cardBg(isDark), width: 1.5),
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: GestureDetector(
                                      onTap: () {
                                        Navigator.pop(context);
                                        UserProfileSheet.show(
                                          context,
                                          name: name,
                                          email: email,
                                          avatar: avatar,
                                          role: role,
                                          trade: trade,
                                          city: city,
                                          isVerified: isVerified,
                                          onMessageUser: widget.onMessageUser,
                                        );
                                      },
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Flexible(
                                                child: Text(
                                                  name,
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                  style: TextStyle(color: AppColors.textPrimaryCol(isDark), fontWeight: FontWeight.w800, fontSize: 13.5),
                                                ),
                                              ),
                                              if (isVerified) ...[
                                                const SizedBox(width: 4),
                                                const Icon(Icons.verified_rounded, color: AppColors.primaryAccent, size: 14),
                                              ],
                                            ],
                                          ),
                                          Text(
                                            '$trade · $city',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 11.5),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  ElevatedButton(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: AppColors.brandOrange,
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                                      minimumSize: Size.zero,
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                    ),
                                    onPressed: () {
                                      Navigator.pop(context);
                                      UserProfileSheet.showBookArtisanDialog(
                                        context,
                                        artisanName: name,
                                        artisanEmail: email,
                                        artisanTrade: trade,
                                        artisanCity: city,
                                      );
                                    },
                                    child: const Text('Book', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w900)),
                                  ),
                                ],
                              ),
                            );
                          }),
                        if (matchedPosts.isNotEmpty) ...[
                          const SizedBox(height: 14),
                          Text(
                            'MATCHING VIDEOS & POSTS (${matchedPosts.length})',
                            style: TextStyle(
                              color: AppColors.textSecondaryCol(isDark),
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.5,
                            ),
                          ),
                          const SizedBox(height: 8),
                          ...matchedPosts.take(10).map((p) {
                            final author = (p['author_name'] ?? 'Fixer').toString();
                            final authorEmail = (p['author_email'] ?? '').toString();
                            final txt = (p['text'] ?? '').toString();
                            final badge = (p['badge_title'] ?? 'Fix').toString();
                            return ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: CircleAvatar(
                                backgroundColor: AppColors.primary,
                                child: Text(author.isNotEmpty ? author[0].toUpperCase() : 'F', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                              ),
                              title: Text(author, style: TextStyle(color: AppColors.textPrimaryCol(isDark), fontWeight: FontWeight.w800, fontSize: 13)),
                              subtitle: Text(txt, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 12)),
                              trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.primaryAccent),
                              onTap: () {
                                Navigator.pop(context);
                                UserProfileSheet.show(
                                  context,
                                  name: author,
                                  email: authorEmail,
                                  trade: badge,
                                  onMessageUser: widget.onMessageUser,
                                );
                              },
                            );
                          }),
                        ],
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
