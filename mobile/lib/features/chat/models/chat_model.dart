import '../../../core/services/api_service.dart';
import '../../../core/localization/app_settings.dart';

class ChatUser {
  final String id;
  final String name;
  final String email;
  final String role;
  final String accountRole;
  final String? avatar;
  final bool isOnline;
  final String? lastSeenAt;
  final String? phone;
  final String city;
  final String exactAddress;
  final double? latitude;
  final double? longitude;
  final double? gpsAccuracy;
  final String? locationUpdatedAt;
  final bool isVerified;
  final bool isCompanyVerified;
  final bool isFollowing;
  final bool followsMe;
  final int followersCount;
  final bool inMyTeam;

  const ChatUser({
    required this.id,
    required this.name,
    this.email = '',
    required this.role,
    this.accountRole = 'Customer',
    this.avatar,
    this.isOnline = false,
    this.lastSeenAt,
    this.phone,
    this.city = '',
    this.exactAddress = '',
    this.latitude,
    this.longitude,
    this.gpsAccuracy,
    this.locationUpdatedAt,
    this.isVerified = false,
    this.isCompanyVerified = false,
    this.isFollowing = false,
    this.followsMe = false,
    this.followersCount = 0,
    this.inMyTeam = false,
  });

  ChatUser copyWith({
    bool? isFollowing,
    int? followersCount,
    bool? inMyTeam,
    bool? isOnline,
    String? lastSeenAt,
  }) {
    return ChatUser(
      id: id,
      name: name,
      email: email,
      role: role,
      accountRole: accountRole,
      avatar: avatar,
      isOnline: isOnline ?? this.isOnline,
      lastSeenAt: lastSeenAt ?? this.lastSeenAt,
      phone: phone,
      city: city,
      exactAddress: exactAddress,
      latitude: latitude,
      longitude: longitude,
      gpsAccuracy: gpsAccuracy,
      locationUpdatedAt: locationUpdatedAt,
      isVerified: isVerified,
      isCompanyVerified: isCompanyVerified,
      isFollowing: isFollowing ?? this.isFollowing,
      followsMe: followsMe,
      followersCount: followersCount ?? this.followersCount,
      inMyTeam: inMyTeam ?? this.inMyTeam,
    );
  }

  bool get hasExactGps => latitude != null && longitude != null;

  /// True when the server reports this user is actively online (server enforces 120s heartbeat timeout).
  bool get isTrulyOnline => isOnline;

  /// Human-readable presence string: "Online" or "Offline · 2 mins ago" / "5 mins ago" / "2 hours ago" / "3 days ago".
  String get presenceLabel {
    if (isTrulyOnline) return 'Online';
    final iso = (lastSeenAt != null && lastSeenAt!.isNotEmpty) ? lastSeenAt : locationUpdatedAt;
    if (iso == null || iso.isEmpty) return 'Offline';
    final dt = DateTime.tryParse(iso)?.toLocal();
    if (dt == null) return 'Offline';
    final diff = DateTime.now().difference(dt);
    if (diff.isNegative || diff.inMinutes < 1) return 'Offline · just now';
    if (diff.inMinutes < 60) {
      final m = diff.inMinutes;
      return m == 1 ? 'Offline · 1 min ago' : 'Offline · $m mins ago';
    }
    if (diff.inHours < 24) {
      final h = diff.inHours;
      return h == 1 ? 'Offline · 1 hour ago' : 'Offline · $h hours ago';
    }
    final d = diff.inDays;
    return d == 1 ? 'Offline · 1 day ago' : 'Offline · $d days ago';
  }

  /// Compact badge text for avatars: "5m", "2h", "3d", or "Off" when offline.
  String get shortOfflineLabel {
    if (isTrulyOnline) return 'Online';
    final iso = (lastSeenAt != null && lastSeenAt!.isNotEmpty) ? lastSeenAt : locationUpdatedAt;
    if (iso == null || iso.isEmpty) return 'Off';
    final dt = DateTime.tryParse(iso)?.toLocal();
    if (dt == null) return 'Off';
    final diff = DateTime.now().difference(dt);
    if (diff.isNegative || diff.inMinutes < 1) return '1m';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m';
    if (diff.inHours < 24) return '${diff.inHours}h';
    return '${diff.inDays}d';
  }

  factory ChatUser.fromServerJson(Map<String, dynamic> json) {
    final email = (json['email'] ?? '').toString();
    final avatar = (json['avatar_url'] ?? '').toString();
    final exactAddr = (json['exact_address'] ?? '').toString();
    final city = (json['city'] ?? '').toString();
    final lastSeen = (json['last_seen_at'] ?? json['updated_at'])?.toString();
    return ChatUser(
      id: (json['id'] ?? email).toString(),
      name: (json['name'] ?? email.split('@').first).toString(),
      email: email,
      role: (json['trade'] ?? json['role'] ?? 'Member').toString(),
      accountRole: (json['role'] ?? 'Customer').toString(),
      avatar: avatar.isNotEmpty ? avatar : null,
      isOnline: json['is_online'] == true,
      lastSeenAt: lastSeen,
      phone: (json['phone'] ?? '').toString(),
      city: city,
      exactAddress: exactAddr.isNotEmpty ? exactAddr : city,
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      gpsAccuracy: (json['gps_accuracy'] as num?)?.toDouble(),
      locationUpdatedAt: json['location_updated_at']?.toString(),
      isVerified: json['is_verified'] == true,
      isCompanyVerified: json['is_company_verified'] == true || email.toLowerCase().endsWith('@localfix.com'),
      isFollowing: json['is_following'] == true,
      followsMe: json['follows_me'] == true,
      followersCount: (json['followers_count'] as num?)?.toInt() ?? 0,
      inMyTeam: json['in_my_team'] == true,
    );
  }
}

enum ChatMessageType { text, image, video, call, thumbsUp, voice, system }

class ChatMessage {
  final String id;
  final String senderId; // 'me' or counterpart email
  final String text;
  final String timestamp;
  final bool isRead;
  final String? mediaUrl;
  final int audioDurationSec;
  final ChatMessageType type;
  final List<String> reactions;

  ChatMessage({
    required this.id,
    required this.senderId,
    required this.text,
    required this.timestamp,
    this.isRead = true,
    this.mediaUrl,
    this.audioDurationSec = 0,
    this.type = ChatMessageType.text,
    List<String>? reactions,
  }) : reactions = reactions ?? [];

  bool get isMe => senderId == 'me';
}

class ChatConversation {
  final String id;
  final ChatUser counterpart;
  final String lastMessage;
  final String lastMessageTime;
  final int unreadCount;
  final List<ChatMessage> messages;

  ChatConversation({
    required this.id,
    required this.counterpart,
    required this.lastMessage,
    required this.lastMessageTime,
    this.unreadCount = 0,
    List<ChatMessage>? messages,
  }) : messages = messages ?? [];
}

/// Real database-backed chat repository synced with Render Django backend.
/// Contains ZERO hardcoded fake users or fake conversations.
class ChatRepository {
  static final ChatRepository _instance = ChatRepository._internal();
  factory ChatRepository() => _instance;
  ChatRepository._internal();

  final List<ChatUser> activeArtisans = [];
  final List<ChatConversation> _conversations = [];

  List<ChatConversation> get conversations => List.unmodifiable(_conversations);

  Future<List<ChatUser>> refreshRealUsers() async {
    final myEmail = AppSettings().userEmail;
    final rawUsers = await MobileApiService().fetchUsers(excludeEmail: myEmail);
    activeArtisans
      ..clear()
      ..addAll(rawUsers.map(ChatUser.fromServerJson));
    return activeArtisans;
  }

  Future<List<ChatConversation>> refreshRealConversations() async {
    final myEmail = AppSettings().userEmail;
    if (myEmail.isEmpty) return _conversations;
    final raw = await MobileApiService().fetchChatConversations(myEmail);
    _conversations
      ..clear()
      ..addAll(raw.map((c) {
        final otherEmail = (c['counterpart_email'] ?? '').toString();
        final avatar = (c['counterpart_avatar'] ?? '').toString();
        final user = ChatUser(
          id: otherEmail,
          name: (c['counterpart_name'] ?? otherEmail).toString(),
          email: otherEmail,
          role: (c['counterpart_role'] ?? 'Member').toString(),
          accountRole: (c['counterpart_account_role'] ?? 'Customer').toString(),
          avatar: avatar.isNotEmpty ? avatar : null,
          isOnline: c['counterpart_is_online'] == true,
          lastSeenAt: c['counterpart_last_seen_at']?.toString(),
          isVerified: c['counterpart_is_verified'] == true,
        );
        return ChatConversation(
          id: 'conv_$otherEmail',
          counterpart: user,
          lastMessage: (c['last_message'] ?? '').toString(),
          lastMessageTime: _formatTime((c['last_message_time'] ?? '').toString()),
          unreadCount: (c['unread_count'] as num?)?.toInt() ?? 0,
        );
      }));
    return _conversations;
  }

  ChatConversation getOrCreateConversation(ChatUser user) {
    final key = user.email.isNotEmpty ? user.email.toLowerCase() : user.id;
    final existingIdx = _conversations.indexWhere(
      (c) => c.counterpart.email.toLowerCase() == key || c.counterpart.id == user.id,
    );
    if (existingIdx != -1) return _conversations[existingIdx];

    final newConv = ChatConversation(
      id: 'conv_$key',
      counterpart: user,
      lastMessage: 'Start a conversation',
      lastMessageTime: 'Now',
      messages: [],
    );
    _conversations.insert(0, newConv);
    return newConv;
  }

  Future<List<ChatMessage>> loadMessages(ChatConversation conv) async {
    final myEmail = AppSettings().userEmail.toLowerCase();
    final otherEmail = conv.counterpart.email.toLowerCase();
    if (myEmail.isEmpty || otherEmail.isEmpty) return conv.messages;

    final raw = await MobileApiService().fetchChatMessages(myEmail, otherEmail);
    conv.messages
      ..clear()
      ..addAll(raw.map((m) {
        final sender = (m['sender_email'] ?? '').toString().toLowerCase();
        final typeStr = (m['message_type'] ?? 'text').toString().toLowerCase();
        final rawText = (m['text'] ?? '').toString();
        final mediaUrl = (m['media_url'] ?? '').toString();
        final ChatMessageType msgType;
        if (typeStr == 'call' || rawText.startsWith('[CALL:')) {
          msgType = ChatMessageType.call;
        } else if (typeStr == 'video' || mediaUrl.toLowerCase().endsWith('.mp4') || mediaUrl.toLowerCase().endsWith('.mov') || mediaUrl.toLowerCase().endsWith('.webm')) {
          msgType = ChatMessageType.video;
        } else if (typeStr == 'image') {
          msgType = ChatMessageType.image;
        } else if (typeStr == 'voice') {
          msgType = ChatMessageType.voice;
        } else {
          msgType = ChatMessageType.text;
        }
        return ChatMessage(
          id: (m['id'] ?? '').toString(),
          senderId: sender == myEmail ? 'me' : sender,
          text: rawText,
          timestamp: _formatTime((m['created_at'] ?? '').toString()),
          mediaUrl: mediaUrl.isNotEmpty ? mediaUrl : null,
          audioDurationSec: (m['audio_duration_sec'] as num?)?.toInt() ?? 0,
          type: msgType,
        );
      }));
    return conv.messages;
  }

  Future<bool> sendRealMessage({
    required ChatConversation conv,
    required String text,
    ChatMessageType type = ChatMessageType.text,
    String? mediaUrl,
    int audioDurationSec = 0,
  }) async {
    final myEmail = AppSettings().userEmail;
    final myName = AppSettings().userName;
    final otherEmail = conv.counterpart.email;

    final optimistic = ChatMessage(
      id: 'local_${DateTime.now().millisecondsSinceEpoch}',
      senderId: 'me',
      text: text,
      timestamp: 'Just now',
      type: type,
      mediaUrl: mediaUrl,
      audioDurationSec: audioDurationSec,
    );
    conv.messages.add(optimistic);

    if (myEmail.isEmpty || otherEmail.isEmpty) return false;

    final typeStr = type == ChatMessageType.image
        ? 'image'
        : type == ChatMessageType.video
            ? 'video'
            : type == ChatMessageType.call
                ? 'call'
                : (type == ChatMessageType.voice ? 'voice' : 'text');

    final res = await MobileApiService().sendChatMessage(
      senderEmail: myEmail,
      senderName: myName,
      receiverEmail: otherEmail,
      receiverName: conv.counterpart.name,
      text: text,
      messageType: typeStr,
      mediaUrl: mediaUrl ?? '',
      audioDurationSec: audioDurationSec,
    );
    if (res['success'] == true && res['message'] is Map<String, dynamic>) {
      final serverId = (res['message']['id'] ?? '').toString();
      if (serverId.isNotEmpty) {
        final idx = conv.messages.indexWhere((m) => m.id == optimistic.id);
        if (idx != -1) {
          conv.messages[idx] = ChatMessage(
            id: serverId,
            senderId: 'me',
            text: text,
            timestamp: optimistic.timestamp,
            type: type,
            mediaUrl: mediaUrl,
            audioDurationSec: audioDurationSec,
          );
        }
      }
      return true;
    }
    return false;
  }

  Future<bool> deleteMessage({required ChatConversation conv, required ChatMessage message}) async {
    conv.messages.removeWhere((m) => m.id == message.id);
    final myEmail = AppSettings().userEmail;
    if (myEmail.isEmpty || message.id.startsWith('local_')) return true;
    return MobileApiService().deleteChatMessage(messageId: message.id, email: myEmail);
  }

  static String _formatTime(String iso) {
    final dt = DateTime.tryParse(iso)?.toLocal();
    if (dt == null) return 'Now';
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }
}
