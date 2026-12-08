import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/localization/app_settings.dart';
import '../../../core/widgets/app_image.dart';
import '../models/chat_model.dart';

class ChatMessengerScreen extends StatefulWidget {
  final Function(ChatConversation conversation) onSelectConversation;
  final Function(ChatUser user) onStartChatWithUser;
  final VoidCallback? onBack;

  const ChatMessengerScreen({
    super.key,
    required this.onSelectConversation,
    required this.onStartChatWithUser,
    this.onBack,
  });

  @override
  State<ChatMessengerScreen> createState() => _ChatMessengerScreenState();
}

class _ChatMessengerScreenState extends State<ChatMessengerScreen> {
  final ChatRepository _chatRepo = ChatRepository();
  final AppSettings _settings = AppSettings();
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  bool _isLoading = true;
  List<ChatUser> _realUsers = [];
  List<ChatConversation> _conversations = [];

  @override
  void initState() {
    super.initState();
    _loadRealChats();
  }

  Future<void> _loadRealChats() async {
    if (mounted) setState(() => _isLoading = true);
    final results = await Future.wait([
      _chatRepo.refreshRealUsers(),
      _chatRepo.refreshRealConversations(),
    ]);
    if (!mounted) return;
    setState(() {
      _realUsers = results[0] as List<ChatUser>;
      _conversations = results[1] as List<ChatConversation>;
      _isLoading = false;
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = _settings.isDarkMode;
    final q = _searchQuery.trim().toLowerCase();

    final filteredUsers = _realUsers.where((u) {
      if (q.isEmpty) return true;
      return u.name.toLowerCase().contains(q) || u.email.toLowerCase().contains(q) || u.role.toLowerCase().contains(q);
    }).toList();

    final filteredConvs = _conversations.where((c) {
      if (q.isEmpty) return true;
      return c.counterpart.name.toLowerCase().contains(q) || c.lastMessage.toLowerCase().contains(q);
    }).toList();

    return Scaffold(
      backgroundColor: AppColors.scaffoldBg(isDark),
      appBar: AppBar(
        backgroundColor: AppColors.cardBg(isDark),
        elevation: 0,
        leading: widget.onBack != null
            ? IconButton(
                icon: Icon(Icons.arrow_back_ios_new_rounded, color: AppColors.iconCol(isDark), size: 20),
                onPressed: widget.onBack,
              )
            : null,
        title: Text(
          'LocalFix Messenger',
          style: TextStyle(
            color: AppColors.textPrimaryCol(isDark),
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
        actions: [
          IconButton(
            icon: Icon(Icons.refresh_rounded, color: AppColors.primaryAccent),
            onPressed: _loadRealChats,
          ),
        ],
      ),
      body: RefreshIndicator(
        color: AppColors.primary,
        onRefresh: _loadRealChats,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Search Box
            Container(
              height: 42,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: AppColors.inputBg(isDark),
                borderRadius: BorderRadius.circular(22),
              ),
              child: TextField(
                controller: _searchController,
                onChanged: (v) => setState(() => _searchQuery = v),
                style: TextStyle(color: AppColors.textPrimaryCol(isDark), fontSize: 13.5),
                decoration: InputDecoration(
                  hintText: 'Search real registered users...',
                  hintStyle: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 13),
                  icon: Icon(Icons.search_rounded, color: AppColors.textSecondaryCol(isDark), size: 20),
                  border: InputBorder.none,
                ),
              ),
            ),

            const SizedBox(height: 14),

            // Saved Messages (Message Yourself — Send images, voice notes & notes to yourself!)
            if (_settings.userEmail.isNotEmpty)
              GestureDetector(
                onTap: () {
                  final selfUser = ChatUser(
                    id: _settings.userEmail,
                    name: 'Saved Messages (You)',
                    email: _settings.userEmail,
                    role: 'Personal Cloud Notes & Media',
                    avatar: _settings.userAvatarUrl.startsWith('http') ? _settings.userAvatarUrl : null,
                    isVerified: _settings.isVerified,
                    isCompanyVerified: _settings.isCompanyVerified,
                  );
                  widget.onStartChatWithUser(selfUser);
                },
                child: Container(
                  margin: const EdgeInsets.only(bottom: 16),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: AppColors.clayCard(isDark: isDark, radius: 18),
                  child: Row(
                    children: [
                      const CircleAvatar(
                        radius: 22,
                        backgroundColor: AppColors.primary,
                        child: Icon(Icons.bookmark_rounded, color: Colors.white, size: 22),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Saved Messages (You)',
                              style: TextStyle(
                                color: AppColors.textPrimaryCol(isDark),
                                fontSize: 14.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              'Send photos, voice notes & reminders to yourself',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_right_rounded, color: AppColors.primaryAccent),
                    ],
                  ),
                ),
              ),

            // Registered Users Row (Tap any real user to start chatting!)
            Text(
              'REGISTERED USERS (${filteredUsers.length})',
              style: TextStyle(
                color: AppColors.textSecondaryCol(isDark),
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.6,
              ),
            ),
            const SizedBox(height: 10),

            if (_isLoading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 28),
                child: Center(child: CircularProgressIndicator(color: AppColors.primary)),
              )
            else if (filteredUsers.isEmpty)
              Container(
                decoration: AppColors.clayCard(isDark: isDark, radius: 18),
                padding: const EdgeInsets.all(18),
                child: Text(
                  'No other registered users found yet. Invite friends or register a second account on another phone to start real-time chatting!',
                  style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 13),
                ),
              )
            else
              SizedBox(
                height: 102,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: filteredUsers.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 12),
                  itemBuilder: (_, idx) {
                    final u = filteredUsers[idx];
                    final online = u.isTrulyOnline;
                    return GestureDetector(
                      onTap: () => widget.onStartChatWithUser(u),
                      child: SizedBox(
                        width: 72,
                        child: Column(
                          children: [
                            Stack(
                              clipBehavior: Clip.none,
                              children: [
                                CircleAvatar(
                                  radius: 26,
                                  backgroundColor: AppColors.primary,
                                  backgroundImage: u.avatar != null ? appImageProvider(u.avatar!) : null,
                                  onBackgroundImageError: u.avatar != null ? (_, __) {} : null,
                                  child: u.avatar == null
                                      ? Text(
                                          u.name.isNotEmpty ? u.name[0].toUpperCase() : 'U',
                                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 17),
                                        )
                                      : null,
                                ),
                                Positioned(
                                  right: -2,
                                  bottom: -1,
                                  child: online
                                      ? Container(
                                          width: 13,
                                          height: 13,
                                          decoration: BoxDecoration(
                                            color: AppColors.fbGreen,
                                            shape: BoxShape.circle,
                                            border: Border.all(color: AppColors.scaffoldBg(isDark), width: 2),
                                          ),
                                        )
                                      : Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                                          decoration: BoxDecoration(
                                            color: isDark ? const Color(0xFF374151) : const Color(0xFFE5E7EB),
                                            borderRadius: BorderRadius.circular(8),
                                            border: Border.all(color: AppColors.scaffoldBg(isDark), width: 1.5),
                                          ),
                                          child: Text(
                                            u.shortOfflineLabel,
                                            style: TextStyle(
                                              color: isDark ? Colors.white70 : const Color(0xFF4B5563),
                                              fontSize: 8.5,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 5),
                            Text(
                              u.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: AppColors.textPrimaryCol(isDark),
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              online ? 'Online' : 'Offline',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: online ? AppColors.fbGreen : AppColors.textSecondaryCol(isDark),
                                fontSize: 9.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),

            const SizedBox(height: 18),

            // Active Conversations
            Text(
              'RECENT CHATS (${filteredConvs.length})',
              style: TextStyle(
                color: AppColors.textSecondaryCol(isDark),
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.6,
              ),
            ),
            const SizedBox(height: 10),

            if (!_isLoading && filteredConvs.isEmpty)
              Container(
                decoration: AppColors.clayCard(isDark: isDark, radius: 18),
                padding: const EdgeInsets.all(18),
                child: Text(
                  'No messages yet. Tap any registered user above to send your first message!',
                  style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 13),
                ),
              )
            else
              ...filteredConvs.map((conv) {
                final peerOnline = conv.counterpart.isTrulyOnline;
                final isSelf = conv.counterpart.email.toLowerCase() == _settings.userEmail.toLowerCase() &&
                    _settings.userEmail.isNotEmpty;
                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  decoration: AppColors.clayCard(isDark: isDark, radius: 18),
                  child: Material(
                    type: MaterialType.transparency,
                    child: ListTile(
                      onTap: () => widget.onSelectConversation(conv),
                      leading: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          CircleAvatar(
                            radius: 22,
                            backgroundColor: AppColors.primary,
                            backgroundImage: (conv.counterpart.avatar != null && conv.counterpart.avatar!.startsWith('http'))
                                ? appImageProvider(conv.counterpart.avatar!)
                                : null,
                            onBackgroundImageError:
                                (conv.counterpart.avatar != null && conv.counterpart.avatar!.startsWith('http'))
                                    ? (_, __) {}
                                    : null,
                            child: (conv.counterpart.avatar == null || !conv.counterpart.avatar!.startsWith('http'))
                                ? Text(
                                    conv.counterpart.name.isNotEmpty ? conv.counterpart.name[0].toUpperCase() : 'U',
                                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                                  )
                                : null,
                          ),
                          if (!isSelf)
                            Positioned(
                              right: -1,
                              bottom: -1,
                              child: Container(
                                width: 12,
                                height: 12,
                                decoration: BoxDecoration(
                                  color: peerOnline ? AppColors.fbGreen : const Color(0xFF9CA3AF),
                                  shape: BoxShape.circle,
                                  border: Border.all(color: AppColors.cardBg(isDark), width: 2),
                                ),
                              ),
                            ),
                        ],
                      ),
                      title: Row(
                        children: [
                          Flexible(
                            child: Text(
                              conv.counterpart.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: AppColors.textPrimaryCol(isDark), fontWeight: FontWeight.bold),
                            ),
                          ),
                          const SizedBox(width: 5),
                          if (!isSelf)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                              decoration: BoxDecoration(
                                color: peerOnline
                                    ? AppColors.fbGreen.withValues(alpha: 0.14)
                                    : AppColors.inputBg(isDark),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                conv.counterpart.presenceLabel,
                                style: TextStyle(
                                  color: peerOnline ? AppColors.fbGreen : AppColors.textSecondaryCol(isDark),
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                        ],
                      ),
                      subtitle: Text(
                        conv.lastMessage,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: conv.unreadCount > 0
                              ? AppColors.textPrimaryCol(isDark)
                              : AppColors.textSecondaryCol(isDark),
                          fontSize: 12.5,
                          fontWeight: conv.unreadCount > 0 ? FontWeight.w800 : FontWeight.normal,
                        ),
                      ),
                      trailing: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            conv.lastMessageTime,
                            style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 11),
                          ),
                          if (conv.unreadCount > 0) ...[
                            const SizedBox(height: 4),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: AppColors.fbLoveRed,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                '${conv.unreadCount}',
                                style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }
}
