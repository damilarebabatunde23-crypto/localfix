import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;

/// Mobile API Client connected to the live Render Django REST Framework backend.
/// Works worldwide on any Wi-Fi or mobile data connection 24/7.
class MobileApiService {
  static final MobileApiService _instance = MobileApiService._internal();
  factory MobileApiService() => _instance;
  MobileApiService._internal();

  static const String googleClientId =
      '589519175794-4ue3d2mdr4i2hk84qkljkdosf4ftbdf3.apps.googleusercontent.com';

  String baseUrl = 'https://localfix-app-backend.onrender.com/api';

  // Persistent Keep-Alive HTTP Client (avoids repeating TLS handshakes on every tap -> 2x-3x faster!)
  final HttpClient _httpClient = HttpClient()
    ..connectionTimeout = const Duration(seconds: 25)
    ..idleTimeout = const Duration(seconds: 30)
    ..maxConnectionsPerHost = 6
    ..autoUncompress = true;

  // Instant in-memory caches so switching tabs renders in 0ms (stale-while-revalidate)
  List<Map<String, dynamic>> cachedFeedPosts = [];
  List<Map<String, dynamic>> cachedReels = [];
  List<Map<String, dynamic>> cachedUsers = [];
  List<Map<String, dynamic>> cachedStories = [];
  List<Map<String, dynamic>> cachedNotifications = [];
  List<Map<String, dynamic>> cachedConversations = [];
  List<Map<String, dynamic>> cachedLiveStreams = [];
  List<Map<String, dynamic>> cachedMarketplaceListings = [];

  /// Fire-and-forget ping on app startup so Render wakes up immediately in background.
  Future<void> warmUpServer() async {
    try {
      await _request('GET', '/health/');
    } catch (_) {}
  }

  Future<Map<String, dynamic>> _request(
    String method,
    String path, {
    Map<String, dynamic>? body,
    Map<String, String>? headers,
  }) async {
    try {
      final uri = Uri.parse('$baseUrl$path');
      final req = await _httpClient.openUrl(method, uri);
      req.headers.contentType = ContentType.json;
      req.headers.set(HttpHeaders.connectionHeader, 'keep-alive');
      headers?.forEach((k, v) => req.headers.set(k, v));
      if (body != null) {
        req.write(jsonEncode(body));
      }
      final res = await req.close().timeout(const Duration(seconds: 40));
      final raw = await res.transform(utf8.decoder).join();
      final decoded = raw.isNotEmpty ? jsonDecode(raw) : <String, dynamic>{};
      if (decoded is Map<String, dynamic>) {
        decoded['statusCode'] = res.statusCode;
        return decoded;
      }
      return {'success': false, 'error': 'Unexpected server response', 'statusCode': res.statusCode};
    } on SocketException {
      return {'success': false, 'error': 'No internet connection. Please check your network.'};
    } catch (_) {
      return {'success': false, 'error': 'Server is waking up or unreachable. Please try again.'};
    }
  }

  /// Upload a real image or video file from the phone to Django `/api/media/upload/`
  Future<String?> uploadMediaFile(String filePath) async {
    try {
      final req = http.MultipartRequest('POST', Uri.parse('$baseUrl/media/upload/'));
      req.files.add(await http.MultipartFile.fromPath('file', filePath));
      final streamed = await req.send().timeout(const Duration(seconds: 120));
      final body = await streamed.stream.bytesToString();
      if (streamed.statusCode >= 200 && streamed.statusCode < 300) {
        final json = jsonDecode(body) as Map<String, dynamic>;
        if (json['success'] == true && json['url'] != null) {
          return json['url'].toString();
        }
      }
    } catch (_) {}
    return null;
  }

  /// Real Registration -> Django POST /api/auth/register/
  Future<Map<String, dynamic>> register({
    required String name,
    required String email,
    required String password,
    required String role,
    String? trade,
    double? calloutRate,
    String? currencyCode,
    String? city,
    String? countryCode,
  }) =>
      _request('POST', '/auth/register/', body: {
        'name': name,
        'email': email,
        'password': password,
        'role': role,
        if (trade != null && trade.isNotEmpty) 'trade': trade,
        if (trade != null && trade.isNotEmpty) 'profession': trade,
        if (calloutRate != null && calloutRate > 0) 'callout_rate': calloutRate,
        if (currencyCode != null && currencyCode.isNotEmpty) 'currency': currencyCode,
        if (city != null && city.isNotEmpty) 'city': city,
        if (countryCode != null && countryCode.isNotEmpty) 'country_code': countryCode,
      });

  /// Real Login -> Django POST /api/auth/login/
  Future<Map<String, dynamic>> login({
    required String email,
    required String password,
  }) =>
      _request('POST', '/auth/login/', body: {
        'email': email,
        'password': password,
      });

  /// Real Google OAuth verification -> Django POST /api/auth/google/
  Future<Map<String, dynamic>> googleAuth({
    required String idToken,
    required String role,
    String? trade,
    double? calloutRate,
    String? currencyCode,
    String? city,
    String? countryCode,
  }) =>
      _request('POST', '/auth/google/', body: {
        'id_token': idToken,
        'role': role,
        if (trade != null && trade.isNotEmpty) 'trade': trade,
        if (trade != null && trade.isNotEmpty) 'profession': trade,
        if (calloutRate != null && calloutRate > 0) 'callout_rate': calloutRate,
        if (currencyCode != null && currencyCode.isNotEmpty) 'currency': currencyCode,
        if (city != null && city.isNotEmpty) 'city': city,
        if (countryCode != null && countryCode.isNotEmpty) 'country_code': countryCode,
      });

  /// Submit Country ID + Selfie photo for 7-day AI Verification
  Future<Map<String, dynamic>> submitIdentityVerification({
    required String email,
    required String country,
    required String idType,
    required String idNumber,
    required String phone,
    required String address,
    required String idDocumentUrl,
    String selfieUrl = '',
  }) =>
      _request(
        'POST',
        '/auth/verify/',
        body: {
          'email': email,
          'country': country,
          'id_type': idType,
          'id_number': idNumber,
          'phone': phone,
          'location_name': address,
          'id_document_url': idDocumentUrl,
          'selfie_url': selfieUrl,
        },
        headers: email.isNotEmpty ? {'X-User-Email': email} : null,
      );

  /// Fetch ALL real registered users from Django (with Follow + Employer My Team flags)
  Future<List<Map<String, dynamic>>> fetchUsers({String? excludeEmail}) async {
    final query = (excludeEmail != null && excludeEmail.isNotEmpty)
        ? '?excludeEmail=${Uri.encodeComponent(excludeEmail)}&viewerEmail=${Uri.encodeComponent(excludeEmail)}'
        : '';
    final res = await _request('GET', '/users/$query');
    if (res['success'] == true && res['users'] is List) {
      cachedUsers = (res['users'] as List).whereType<Map<String, dynamic>>().toList();
      return cachedUsers;
    }
    return cachedUsers;
  }

  Future<Map<String, dynamic>> getProfile(String email) => _request(
        'GET',
        '/profile/',
        headers: email.isNotEmpty ? {'X-User-Email': email} : null,
      );

  Future<bool> updateProfile(Map<String, dynamic> profileData, {String? email}) async {
    final res = await _request(
      'PATCH',
      '/profile/',
      body: profileData,
      headers: email != null ? {'X-User-Email': email} : null,
    );
    return res['success'] == true;
  }

  // ---- REAL FEED POSTS, LIKES & COMMENTS ----

  Future<List<Map<String, dynamic>>> fetchFeed({String? email, String? authorEmail}) async {
    final params = <String>[];
    if (email != null && email.isNotEmpty) params.add('email=${Uri.encodeComponent(email)}');
    if (authorEmail != null && authorEmail.isNotEmpty) {
      params.add('author_email=${Uri.encodeComponent(authorEmail)}');
    }
    final query = params.isNotEmpty ? '?${params.join('&')}' : '';
    final res = await _request('GET', '/feed/$query');
    if (res['success'] == true && res['posts'] is List) {
      final list = (res['posts'] as List).whereType<Map<String, dynamic>>().toList();
      if (authorEmail == null || authorEmail.isEmpty) {
        cachedFeedPosts = list;
      }
      return list;
    }
    return (authorEmail == null || authorEmail.isEmpty) ? cachedFeedPosts : [];
  }

  Future<bool> deleteFeedPost({required int postId, required String email}) async {
    final res = await _request('DELETE', '/feed/$postId/?email=${Uri.encodeComponent(email)}');
    if (res['success'] == true) {
      cachedFeedPosts.removeWhere((p) => (p['id'] as num?)?.toInt() == postId);
      cachedReels.clear();
      return true;
    }
    return false;
  }

  Future<bool> deleteReel({required int reelId, required String email}) async {
    final res = await _request('DELETE', '/reels/$reelId/?email=${Uri.encodeComponent(email)}');
    if (res['success'] == true) {
      cachedReels.removeWhere((r) => (r['id'] as num?)?.toInt() == reelId);
      cachedFeedPosts.clear();
      return true;
    }
    return false;
  }

  Future<Map<String, dynamic>> createFeedPost({
    required String authorName,
    required String authorEmail,
    required String authorAvatar,
    required String badgeTitle,
    required String profession,
    required String location,
    required String text,
    String imageUrl = '',
    String videoUrl = '',
    bool isVideo = false,
    double escrowUsd = 0,
  }) =>
      _request('POST', '/feed/', body: {
        'author_name': authorName,
        'author_email': authorEmail,
        'author_avatar': authorAvatar,
        'badge_title': badgeTitle,
        'profession': profession,
        'location': location,
        'text': text,
        'image_url': imageUrl,
        'video_url': videoUrl,
        'is_video': isVideo,
        'escrow_usd': escrowUsd,
      });

  Future<Map<String, dynamic>> togglePostLike({required int postId, required String email}) =>
      _request('POST', '/feed/$postId/like/', body: {'email': email});

  Future<List<Map<String, dynamic>>> fetchPostLikes(int postId) async {
    final res = await _request('GET', '/feed/$postId/likes/');
    if (res['success'] == true && res['likers'] is List) {
      return (res['likers'] as List).whereType<Map<String, dynamic>>().toList();
    }
    return [];
  }

  Future<List<Map<String, dynamic>>> fetchReelLikes(int reelId) async {
    final res = await _request('GET', '/reels/$reelId/likes/');
    if (res['success'] == true && res['likers'] is List) {
      return (res['likers'] as List).whereType<Map<String, dynamic>>().toList();
    }
    return [];
  }

  Future<List<Map<String, dynamic>>> fetchPostComments(int postId) async {
    final res = await _request('GET', '/feed/$postId/comments/');
    if (res['success'] == true && res['comments'] is List) {
      return (res['comments'] as List).whereType<Map<String, dynamic>>().toList();
    }
    return [];
  }

  Future<Map<String, dynamic>> addPostComment({
    required int postId,
    required String authorName,
    required String authorEmail,
    required String authorAvatar,
    required String text,
    int? parentId,
  }) =>
      _request('POST', '/feed/$postId/comments/', body: {
        'author_name': authorName,
        'author_email': authorEmail,
        'author_avatar': authorAvatar,
        'text': text,
        if (parentId != null) 'parent_id': parentId,
      });

  // ---- REAL VIDEO REELS, LIKES & COMMENTS ----

  Future<List<Map<String, dynamic>>> fetchReels({String? email}) async {
    final query = (email != null && email.isNotEmpty) ? '?email=${Uri.encodeComponent(email)}' : '';
    final res = await _request('GET', '/reels/$query');
    if (res['success'] == true && res['reels'] is List) {
      cachedReels = (res['reels'] as List).whereType<Map<String, dynamic>>().toList();
      return cachedReels;
    }
    return cachedReels;
  }

  Future<Map<String, dynamic>> publishReel({
    required String creatorName,
    String creatorEmail = '',
    String creatorAvatar = '',
    required String title,
    required String caption,
    required String category,
    String profession = '',
    required double priceUsd,
    String thumbnailUrl = '',
    String videoUrl = '',
    String location = 'Global',
  }) =>
      _request('POST', '/reels/', body: {
        'creator_name': creatorName,
        'creator_email': creatorEmail,
        'creator_avatar': creatorAvatar,
        'title': title,
        'caption': caption,
        'trade_tag': (profession.isNotEmpty ? profession : category).toUpperCase(),
        'profession': profession.isNotEmpty ? profession : category,
        'price_usd': priceUsd,
        'thumbnail_url': thumbnailUrl,
        'video_url': videoUrl,
        'location': location,
      });

  Future<Map<String, dynamic>> toggleReelLike({required int reelId, required String email}) =>
      _request('POST', '/reels/$reelId/like/', body: {'email': email});

  Future<List<Map<String, dynamic>>> fetchReelComments(int reelId) async {
    final res = await _request('GET', '/reels/$reelId/comments/');
    if (res['success'] == true && res['comments'] is List) {
      return (res['comments'] as List).whereType<Map<String, dynamic>>().toList();
    }
    return [];
  }

  Future<Map<String, dynamic>> addReelComment({
    required int reelId,
    required String authorName,
    required String authorEmail,
    required String text,
    int? parentId,
  }) =>
      _request('POST', '/reels/$reelId/comments/', body: {
        'author_name': authorName,
        'author_email': authorEmail,
        'text': text,
        if (parentId != null) 'parent_id': parentId,
      });

  // ---- REAL PERSISTENT CHAT ----

  Future<List<Map<String, dynamic>>> fetchChatConversations(String myEmail) async {
    if (myEmail.isEmpty) return [];
    final res = await _request('GET', '/chat/conversations/?email=${Uri.encodeComponent(myEmail)}');
    if (res['success'] == true && res['conversations'] is List) {
      return (res['conversations'] as List).whereType<Map<String, dynamic>>().toList();
    }
    return [];
  }

  Future<List<Map<String, dynamic>>> fetchChatMessages(String user1, String user2) async {
    if (user1.isEmpty || user2.isEmpty) return [];
    final res = await _request(
      'GET',
      '/chat/messages/?user1=${Uri.encodeComponent(user1)}&user2=${Uri.encodeComponent(user2)}',
    );
    if (res['success'] == true && res['messages'] is List) {
      return (res['messages'] as List).whereType<Map<String, dynamic>>().toList();
    }
    return [];
  }

  Future<Map<String, dynamic>> sendChatMessage({
    required String senderEmail,
    required String senderName,
    required String receiverEmail,
    required String receiverName,
    required String text,
    String messageType = 'text',
    String mediaUrl = '',
    int audioDurationSec = 0,
  }) =>
      _request('POST', '/chat/messages/', body: {
        'sender_email': senderEmail,
        'sender_name': senderName,
        'receiver_email': receiverEmail,
        'receiver_name': receiverName,
        'text': text,
        'message_type': messageType,
        if (mediaUrl.isNotEmpty) 'media_url': mediaUrl,
        if (audioDurationSec > 0) 'audio_duration_sec': audioDurationSec,
      });

  Future<bool> deleteChatMessage({required String messageId, required String email}) async {
    final res = await _request(
      'DELETE',
      '/chat/messages/$messageId/?email=${Uri.encodeComponent(email)}',
    );
    return res['success'] == true;
  }

  Future<int> fetchUnreadChatCount(String myEmail) async {
    if (myEmail.isEmpty) return 0;
    final res = await _request('GET', '/chat/unread/?email=${Uri.encodeComponent(myEmail)}');
    if (res['success'] == true) {
      return (res['unread_count'] as num?)?.toInt() ?? 0;
    }
    return 0;
  }

  /// Starts real Paystack/Stripe checkout session for Weekly/Monthly/Yearly Verification Badge
  Future<Map<String, dynamic>> startVerificationCheckout({
    required String email,
    required String plan,
    String currency = 'USD',
  }) =>
      _request('POST', '/subscription/checkout/', body: {
        'email': email,
        'plan': plan,
        'currency': currency,
      });

  /// Strictly verifies real Paystack/Stripe payment before granting Verification Badge
  Future<Map<String, dynamic>> verifyVerificationPayment({
    required String email,
    required String plan,
    required String reference,
    required String provider,
  }) =>
      _request('POST', '/subscription/verify/', body: {
        'email': email,
        'plan': plan,
        'reference': reference,
        'provider': provider,
      });

  /// LocalFix AI Assistant for both Clients and Artisans (supports text + photo vision!)
  Future<Map<String, dynamic>> askLocalFixAi({
    required String question,
    required String role,
    required String city,
    required String currency,
    required String userName,
    String? imageBase64,
    String? imageMimeType,
  }) async {
    final now = DateTime.now();
    const weekdays = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
    const months = [
      'January', 'February', 'March', 'April', 'May', 'June',
      'July', 'August', 'September', 'October', 'November', 'December',
    ];
    final clientDate = '${weekdays[now.weekday - 1]}, ${months[now.month - 1]} ${now.day}, ${now.year}';
    final hour12 = now.hour % 12 == 0 ? 12 : now.hour % 12;
    final amPm = now.hour >= 12 ? 'PM' : 'AM';
    final clientTime = '$hour12:${now.minute.toString().padLeft(2, '0')} $amPm';

    // 1. Primary for text questions: LocalFix Mobile Backend AI (knows 100% of LocalFix mobile features + Gemini!)
    if (imageBase64 == null || imageBase64.isEmpty) {
      final mobileRes = await _request('POST', '/ai/ask/', body: {
        'question': question,
        'message': question,
        'role': role,
        'city': city,
        'currency': currency,
        'user_name': userName,
        'client_date': clientDate,
        'client_time': clientTime,
      });
      if (mobileRes['success'] == true && (mobileRes['answer'] ?? '').toString().trim().isNotEmpty) {
        return mobileRes;
      }
    }

    // 2. Vision / Secondary: Main LocalFix Django AI Assistant (supports Gemini Vision for uploaded photos)
    try {
      final uri = Uri.parse('https://localfix-qsv2.onrender.com/api/assistant/chat/');
      final req = await _httpClient.openUrl('POST', uri);
      req.headers.contentType = ContentType.json;
      req.write(jsonEncode({
        'message': question,
        'question': question,
        'role': role,
        'location': city,
        'city': city,
        'currency': currency,
        'user_name': userName,
        'client_date': clientDate,
        'client_time': clientTime,
        if (imageBase64 != null && imageBase64.isNotEmpty) 'image_base64': imageBase64,
        if (imageMimeType != null && imageMimeType.isNotEmpty) 'image_mime_type': imageMimeType,
      }));
      final res = await req.close().timeout(const Duration(seconds: 25));
      final raw = await res.transform(utf8.decoder).join();
      if (res.statusCode >= 200 && res.statusCode < 300 && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          final answer = (decoded['reply'] ?? decoded['answer'] ?? '').toString().trim();
          if (answer.isNotEmpty) {
            return {'success': true, 'answer': answer, 'data': decoded};
          }
        }
      }
    } catch (_) {
      // Fall through to mobile backend fallback
    }

    // 3. Final backend attempt (for image fallback)
    return _request('POST', '/ai/ask/', body: {
      'question': question,
      'message': question,
      'role': role,
      'city': city,
      'currency': currency,
      'user_name': userName,
      if (imageBase64 != null && imageBase64.isNotEmpty) 'image_base64': imageBase64,
      if (imageMimeType != null && imageMimeType.isNotEmpty) 'image_mime_type': imageMimeType,
    });
  }

  // ---- 24-HOUR WORK & JOB STORIES ----

  Future<List<Map<String, dynamic>>> fetchStories({String? email}) async {
    final query = (email != null && email.isNotEmpty) ? '?email=${Uri.encodeComponent(email)}' : '';
    final res = await _request('GET', '/stories/$query');
    if (res['success'] == true && res['stories'] is List) {
      cachedStories = (res['stories'] as List).whereType<Map<String, dynamic>>().toList();
      return cachedStories;
    }
    return cachedStories;
  }

  Future<Map<String, dynamic>> createStory({
    required String authorEmail,
    required String authorName,
    String authorAvatar = '',
    String authorRole = 'Member',
    String mediaUrl = '',
    bool isVideo = false,
    String caption = '',
    String location = '',
  }) =>
      _request('POST', '/stories/', body: {
        'author_email': authorEmail,
        'author_name': authorName,
        'author_avatar': authorAvatar,
        'author_role': authorRole,
        'media_url': mediaUrl,
        'is_video': isVideo,
        'caption': caption,
        'location': location,
      });

  Future<int?> markStoryViewed(
    int storyId, {
    required String viewerEmail,
    required String viewerName,
    String viewerAvatar = '',
  }) async {
    final res = await _request('POST', '/stories/$storyId/view/', body: {
      'viewer_email': viewerEmail,
      'viewer_name': viewerName,
      'viewer_avatar': viewerAvatar,
    });
    if (res['success'] == true) {
      return (res['views_count'] as num?)?.toInt();
    }
    return null;
  }

  Future<List<Map<String, dynamic>>> fetchStoryViewers(int storyId) async {
    final res = await _request('GET', '/stories/$storyId/viewers/');
    if (res['success'] == true && res['viewers'] is List) {
      return (res['viewers'] as List).whereType<Map<String, dynamic>>().toList();
    }
    return [];
  }

  Future<bool> deleteStory(int storyId) async {
    final res = await _request('DELETE', '/stories/$storyId/');
    return res['success'] == true;
  }

  // ---- FOLLOW PRO & EMPLOYER'S "MY TEAM" ----

  Future<Map<String, dynamic>> toggleFollow({
    required String followerEmail,
    required String followingEmail,
  }) =>
      _request('POST', '/follow/toggle/', body: {
        'follower_email': followerEmail,
        'following_email': followingEmail,
      });

  Future<Map<String, dynamic>> toggleTeamMember({
    required String employerEmail,
    required String employeeEmail,
    String label = 'Team Employee',
  }) =>
      _request('POST', '/team/toggle/', body: {
        'employer_email': employerEmail,
        'employee_email': employeeEmail,
        'label': label,
      });

  // ---- REAL PERSISTENT NOTIFICATIONS ----

  Future<Map<String, dynamic>> fetchNotifications(String email, {bool isForeground = false}) async {
    if (email.isEmpty) return {'unread_count': 0, 'notifications': <Map<String, dynamic>>[]};
    final activeFlag = isForeground ? '&active=1' : '';
    final res = await _request('GET', '/notifications/?email=${Uri.encodeComponent(email)}$activeFlag');
    if (res['success'] == true && res['notifications'] is List) {
      cachedNotifications = (res['notifications'] as List).whereType<Map<String, dynamic>>().toList();
      return {
        'unread_count': (res['unread_count'] as num?)?.toInt() ?? 0,
        'notifications': cachedNotifications,
      };
    }
    return {'unread_count': 0, 'notifications': cachedNotifications};
  }

  Future<int> markNotificationsRead(String email, {int? id}) async {
    if (email.isEmpty) return 0;
    final res = await _request('POST', '/notifications/read/', body: {
      'email': email,
      if (id != null) 'id': id,
    });
    return (res['unread_count'] as num?)?.toInt() ?? 0;
  }

  // ---- REAL-TIME PRESENCE (ONLINE / OFFLINE + LAST SEEN) ----

  Future<void> updatePresence({
    required String email,
    required bool isOnline,
  }) async {
    if (email.isEmpty) return;
    try {
      await _request('POST', '/presence/', body: {
        'email': email,
        'is_online': isOnline,
      });
    } catch (_) {}
  }

  // ---- REAL-TIME LIVE STREAMS (DISCOVERY, HOSTING, VIEWER SYNC) ----

  Future<List<Map<String, dynamic>>> fetchLiveStreams({String? viewerEmail}) async {
    final query = (viewerEmail != null && viewerEmail.isNotEmpty)
        ? '?viewerEmail=${Uri.encodeComponent(viewerEmail)}'
        : '';
    final res = await _request('GET', '/live/$query');
    if (res['success'] == true && res['streams'] is List) {
      cachedLiveStreams = (res['streams'] as List).whereType<Map<String, dynamic>>().toList();
      return cachedLiveStreams;
    }
    return cachedLiveStreams;
  }

  Future<Map<String, dynamic>> startLiveStream({
    required String hostEmail,
    required String hostName,
    String hostAvatar = '',
    String hostRole = 'Member',
    String hostTrade = 'Verified Member',
    String hostCity = '',
    required String title,
    String fixerGroup = 'All Fixers',
    String roomMode = 'video', // 'video' | 'multiplayer' | 'voice_stage'
  }) =>
      _request('POST', '/live/start/', body: {
        'host_email': hostEmail,
        'host_name': hostName,
        'host_avatar': hostAvatar,
        'host_role': hostRole,
        'host_trade': hostTrade,
        'host_city': hostCity,
        'title': title,
        'fixer_group': fixerGroup,
        'room_mode': roomMode,
      });

  Future<Map<String, dynamic>?> fetchLiveStreamDetail(int streamId) async {
    final res = await _request('GET', '/live/$streamId/');
    if (res['success'] == true && res['stream'] is Map<String, dynamic>) {
      return res['stream'] as Map<String, dynamic>;
    }
    return null;
  }

  Future<Map<String, dynamic>?> heartbeatLiveStream(int streamId) async {
    final res = await _request('POST', '/live/$streamId/heartbeat/');
    if (res['success'] == true && res['stream'] is Map<String, dynamic>) {
      return res['stream'] as Map<String, dynamic>;
    }
    return null;
  }

  Future<Map<String, dynamic>?> joinLiveStream(int streamId, {required String viewerName}) async {
    final res = await _request('POST', '/live/$streamId/join/', body: {
      'viewer_name': viewerName,
    });
    if (res['success'] == true && res['stream'] is Map<String, dynamic>) {
      return res['stream'] as Map<String, dynamic>;
    }
    return null;
  }

  Future<void> leaveLiveStream(int streamId, {String viewerName = '', String viewerEmail = ''}) async {
    try {
      await _request('POST', '/live/$streamId/leave/', body: {
        if (viewerName.isNotEmpty) 'viewer_name': viewerName,
        if (viewerEmail.isNotEmpty) 'viewer_email': viewerEmail,
      });
    } catch (_) {}
  }

  Future<Map<String, dynamic>?> inviteOnlineToLive({
    required int streamId,
    required String senderEmail,
    required String senderName,
    required String targetEmail,
    required String targetName,
  }) async {
    final res = await _request('POST', '/live/$streamId/invite/', body: {
      'sender_email': senderEmail,
      'sender_name': senderName,
      'target_email': targetEmail,
      'target_name': targetName,
    });
    if (res['success'] == true && res['stream'] is Map<String, dynamic>) {
      return res['stream'] as Map<String, dynamic>;
    }
    return null;
  }

  Future<Map<String, dynamic>?> interactLiveStream(
    int streamId, {
    required String action, // 'comment' | 'like' | 'gift' | 'share'
    required String userName,
    String userEmail = '',
    String text = '',
    int count = 1,
    String giftName = '',
    String giftEmoji = '',
    int coins = 0,
    String tier = 'standard',
    String target = 'host',
  }) async {
    final res = await _request('POST', '/live/$streamId/interact/', body: {
      'action': action,
      'user_name': userName,
      if (userEmail.isNotEmpty) 'user_email': userEmail,
      if (text.isNotEmpty) 'text': text,
      if (action == 'like') 'count': count,
      if (action == 'gift') ...{
        'gift_name': giftName,
        'gift_emoji': giftEmoji,
        'coins': coins,
        'tier': tier,
        'target': target,
      },
    });
    if (res['insufficient_coins'] == true) {
      return res;
    }
    if (res['success'] == true && res['stream'] is Map<String, dynamic>) {
      return res['stream'] as Map<String, dynamic>;
    }
    return null;
  }

  Future<Map<String, dynamic>?> requestLiveGuest({
    required int streamId,
    required String email,
    required String name,
    String avatar = '',
    required String mode, // 'talk' | 'battle'
  }) async {
    final res = await _request('POST', '/live/$streamId/guest/request/', body: {
      'email': email,
      'name': name,
      'avatar': avatar,
      'mode': mode,
    });
    if (res['success'] == true && res['stream'] is Map<String, dynamic>) {
      return res['stream'] as Map<String, dynamic>;
    }
    return null;
  }

  Future<Map<String, dynamic>?> respondLiveGuest({
    required int streamId,
    required String action, // 'accept' | 'decline' | 'remove' | 'invite' | 'mute' | 'start_battle' | 'set_room_mode'
    String guestEmail = '',
    String guestName = '',
    String guestAvatar = '',
    String mode = 'talk',
    bool? muted,
    String? roomMode,
  }) async {
    final res = await _request('POST', '/live/$streamId/guest/respond/', body: {
      'action': action,
      if (guestEmail.isNotEmpty) 'guest_email': guestEmail,
      if (guestName.isNotEmpty) 'guest_name': guestName,
      if (guestAvatar.isNotEmpty) 'guest_avatar': guestAvatar,
      'mode': mode,
      if (muted != null) 'muted': muted,
      if (roomMode != null && roomMode.isNotEmpty) 'room_mode': roomMode,
    });
    if (res['success'] == true && res['stream'] is Map<String, dynamic>) {
      return res['stream'] as Map<String, dynamic>;
    }
    return null;
  }

  Future<Map<String, dynamic>> fetchWallet({required String email}) =>
      _request('GET', '/wallet/?email=${Uri.encodeComponent(email)}');

  Future<Map<String, dynamic>> requestWithdrawal({
    required String email,
    required int amountCoins,
    required String payoutMethod,
    required String bankName,
    String bankCode = '',
    required String accountNumber,
    required String accountName,
    required String pin,
  }) =>
      _request('POST', '/wallet/withdraw/', body: {
        'email': email,
        'amount_coins': amountCoins,
        'payout_method': payoutMethod,
        'bank_name': bankName,
        if (bankCode.isNotEmpty) 'bank_code': bankCode,
        'account_number': accountNumber,
        'account_name': accountName,
        'pin': pin,
      });

  Future<Map<String, dynamic>> initCoinTopUp({
    required String email,
    required int coins,
    String currency = 'USD',
    double? amountLocal,
  }) =>
      _request('POST', '/wallet/topup/init/', body: {
        'email': email,
        'coins': coins,
        'currency': currency,
        if (amountLocal != null) 'amount_local': double.parse(amountLocal.toStringAsFixed(2)),
      });

  Future<Map<String, dynamic>> verifyCoinTopUp({required String reference}) =>
      _request('POST', '/wallet/topup/verify/', body: {'reference': reference});

  Future<List<Map<String, dynamic>>> fetchPaystackBanks() async {
    final res = await _request('GET', '/paystack/banks/');
    if (res['success'] == true && res['banks'] is List) {
      return (res['banks'] as List).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    }
    return [];
  }

  Future<Map<String, dynamic>> resolveBankAccount({
    required String accountNumber,
    required String bankCode,
  }) =>
      _request('POST', '/paystack/resolve-account/', body: {
        'account_number': accountNumber,
        'bank_code': bankCode,
      });

  Future<List<Map<String, dynamic>>> fetchBookings({required String email}) async {
    final res = await _request('GET', '/bookings/?email=${Uri.encodeComponent(email)}');
    if (res['success'] == true && res['bookings'] is List) {
      return (res['bookings'] as List).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    }
    return [];
  }

  Future<Map<String, dynamic>> createBooking({
    required String customerEmail,
    required String customerName,
    required String artisanEmail,
    required String artisanName,
    required String artisanTrade,
    required String serviceDescription,
    required String location,
    required String scheduleSlot,
    required double budgetUsd,
    double? amountLocal,
    String currency = 'USD',
  }) =>
      _request('POST', '/bookings/', body: {
        'customer_email': customerEmail,
        'customer_name': customerName,
        'artisan_email': artisanEmail,
        'artisan_name': artisanName,
        'artisan_trade': artisanTrade,
        'service_description': serviceDescription,
        'location': location,
        'schedule_slot': scheduleSlot,
        'budget_usd': double.parse(budgetUsd.toStringAsFixed(2)),
        if (amountLocal != null && amountLocal > 0) 'amount_local': double.parse(amountLocal.toStringAsFixed(2)),
        'currency': currency,
      });

  Future<Map<String, dynamic>> bookingAction({
    required int bookingId,
    required String action,
    String actorEmail = '',
    double? proposedBudgetUsd,
    double? proposedAmountLocal,
    String currency = '',
    String note = '',
    int? rating,
    String reviewText = '',
  }) =>
      _request('POST', '/bookings/$bookingId/action/', body: {
        'action': action,
        if (actorEmail.isNotEmpty) 'actor_email': actorEmail,
        if (proposedBudgetUsd != null) 'proposed_budget_usd': double.parse(proposedBudgetUsd.toStringAsFixed(2)),
        if (proposedAmountLocal != null && proposedAmountLocal > 0)
          'proposed_amount_local': double.parse(proposedAmountLocal.toStringAsFixed(2)),
        if (currency.isNotEmpty) 'currency': currency,
        if (note.isNotEmpty) 'note': note,
        if (rating != null) 'rating': rating,
        if (reviewText.isNotEmpty) 'review_text': reviewText,
      });

  Future<Map<String, dynamic>> initBookingEscrowPay({
    required int bookingId,
    required String email,
    required String currency,
    double? amountLocal,
  }) =>
      _request('POST', '/bookings/$bookingId/pay/init/', body: {
        'email': email,
        'currency': currency,
        if (amountLocal != null && amountLocal > 0) 'amount_local': double.parse(amountLocal.toStringAsFixed(2)),
      });

  Future<Map<String, dynamic>> verifyBookingEscrowPay({
    required int bookingId,
    required String reference,
  }) =>
      _request('POST', '/bookings/$bookingId/pay/verify/', body: {
        'reference': reference,
      });

  String bookingReceiptUrl(int bookingId) => '$baseUrl/bookings/$bookingId/receipt/';

  Future<Map<String, dynamic>> fetchReferralInfo({required String email}) =>
      _request('GET', '/referrals/?email=${Uri.encodeComponent(email)}');

  Future<Map<String, dynamic>> applyReferralCode({required String email, required String code}) =>
      _request('POST', '/referrals/', body: {'email': email, 'code': code});

  Future<Map<String, dynamic>> submitKycVerification({
    required String email,
    required String idType,
    required String idNumber,
    String currency = 'USD',
    double? amountLocal,
    String documentUrl = '',
    String selfieUrl = '',
  }) =>
      _request('POST', '/kyc/submit/', body: {
        'email': email,
        'id_type': idType,
        'id_number': idNumber,
        'currency': currency,
        if (amountLocal != null) 'amount_local': double.parse(amountLocal.toStringAsFixed(2)),
        'document_url': documentUrl,
        'selfie_url': selfieUrl,
      });

  Future<void> endLiveStream(int streamId) async {
    try {
      await _request('POST', '/live/$streamId/end/');
    } catch (_) {}
  }

  // ---- 1-TO-MANY WEBRTC LIVE VIDEO SIGNALING ----

  Future<Map<String, dynamic>?> sendLiveWebRtcOffer({
    required int streamId,
    required String viewerId,
    required String viewerEmail,
    required String viewerName,
    required Map<String, dynamic> offer,
  }) async {
    final res = await _request('POST', '/live/$streamId/webrtc/offer/', body: {
      'viewer_id': viewerId,
      'viewer_email': viewerEmail,
      'viewer_name': viewerName,
      'offer': offer,
    });
    if (res['success'] == true && res['peer'] is Map<String, dynamic>) {
      return res['peer'] as Map<String, dynamic>;
    }
    return null;
  }

  Future<List<Map<String, dynamic>>> fetchLiveWebRtcPeers(int streamId) async {
    final res = await _request('GET', '/live/$streamId/webrtc/peers/');
    if (res['success'] == true && res['peers'] is List) {
      return (res['peers'] as List).whereType<Map<String, dynamic>>().toList();
    }
    return [];
  }

  Future<void> sendLiveWebRtcAnswer({
    required int streamId,
    required String viewerId,
    required Map<String, dynamic> answer,
  }) async {
    try {
      await _request('POST', '/live/$streamId/webrtc/answer/', body: {
        'viewer_id': viewerId,
        'answer': answer,
      });
    } catch (_) {}
  }

  Future<void> sendLiveWebRtcIce({
    required int streamId,
    required String viewerId,
    required String role, // 'host' | 'viewer'
    required Map<String, dynamic> candidate,
  }) async {
    try {
      await _request('POST', '/live/$streamId/webrtc/ice/', body: {
        'viewer_id': viewerId,
        'role': role,
        'candidate': candidate,
      });
    } catch (_) {}
  }

  Future<Map<String, dynamic>?> fetchLiveWebRtcPeerDetail(int streamId, String viewerId) async {
    final res = await _request('GET', '/live/$streamId/webrtc/peer/${Uri.encodeComponent(viewerId)}/');
    if (res['success'] == true && res['peer'] is Map<String, dynamic>) {
      return res['peer'] as Map<String, dynamic>;
    }
    return null;
  }

  // ---- REAL MARKETPLACE (BUY, SELL & RENT + VERIFIED SELLER PRIORITY) ----

  Future<List<Map<String, dynamic>>> fetchMarketplaceListings({
    String? listingType, // 'sale' | 'rent'
    String? category,
  }) async {
    final params = <String>[];
    if (listingType != null && listingType.isNotEmpty) {
      params.add('listing_type=${Uri.encodeComponent(listingType)}');
    }
    if (category != null && category.isNotEmpty && category != 'All') {
      params.add('category=${Uri.encodeComponent(category)}');
    }
    final query = params.isNotEmpty ? '?${params.join('&')}' : '';
    final res = await _request('GET', '/marketplace/$query');
    if (res['success'] == true && res['listings'] is List) {
      final list = (res['listings'] as List).whereType<Map<String, dynamic>>().toList();
      if (params.isEmpty) cachedMarketplaceListings = list;
      return list;
    }
    return cachedMarketplaceListings;
  }

  Future<Map<String, dynamic>> createMarketplaceListing({
    required String sellerEmail,
    required String sellerName,
    String sellerAvatar = '',
    String sellerRole = 'Member',
    required String listingType, // 'sale' | 'rent'
    required String title,
    String description = '',
    required String category,
    required String condition,
    required double priceUsd,
    String rentUnit = 'day',
    double depositUsd = 0,
    String location = 'Global',
    String imageUrl = '',
  }) =>
      _request('POST', '/marketplace/', body: {
        'seller_email': sellerEmail,
        'seller_name': sellerName,
        'seller_avatar': sellerAvatar,
        'seller_role': sellerRole,
        'listing_type': listingType,
        'title': title,
        'description': description,
        'category': category,
        'condition': condition,
        'price_usd': priceUsd,
        'rent_unit': rentUnit,
        'deposit_usd': depositUsd,
        'location': location,
        'image_url': imageUrl,
      });

  Future<bool> deleteMarketplaceListing({required int listingId, required String email}) async {
    final res = await _request('DELETE', '/marketplace/$listingId/?email=${Uri.encodeComponent(email)}');
    return res['success'] == true;
  }

  Future<Map<String, dynamic>> requestMarketplaceRental({
    required int listingId,
    required String renterEmail,
    required String renterName,
    required int durationCount,
  }) =>
      _request('POST', '/marketplace/$listingId/rent/', body: {
        'renter_email': renterEmail,
        'renter_name': renterName,
        'duration_count': durationCount,
      });

  // ---- REAL 2-WAY WEBRTC AUDIO & VIDEO CALL SIGNALING ----

  Future<Map<String, dynamic>> startCall({
    required String callerEmail,
    required String callerName,
    String callerAvatar = '',
    required String calleeEmail,
    required String calleeName,
    String calleeAvatar = '',
    required bool isVideo,
    required Map<String, dynamic> offer,
  }) =>
      _request('POST', '/calls/start/', body: {
        'caller_email': callerEmail,
        'caller_name': callerName,
        'caller_avatar': callerAvatar,
        'callee_email': calleeEmail,
        'callee_name': calleeName,
        'callee_avatar': calleeAvatar,
        'is_video': isVideo,
        'offer': offer,
      });

  Future<Map<String, dynamic>?> checkIncomingCall(String myEmail) async {
    if (myEmail.isEmpty) return null;
    final res = await _request('GET', '/calls/incoming/?email=${Uri.encodeComponent(myEmail)}');
    if (res['success'] == true && res['call'] is Map<String, dynamic>) {
      return res['call'] as Map<String, dynamic>;
    }
    return null;
  }

  Future<Map<String, dynamic>?> fetchCallDetail(int callId) async {
    final res = await _request('GET', '/calls/$callId/');
    if (res['success'] == true && res['call'] is Map<String, dynamic>) {
      return res['call'] as Map<String, dynamic>;
    }
    return null;
  }

  Future<Map<String, dynamic>> answerCall({
    required int callId,
    required Map<String, dynamic> answer,
  }) =>
      _request('POST', '/calls/$callId/answer/', body: {'answer': answer});

  Future<void> sendIceCandidate({
    required int callId,
    required String role,
    required Map<String, dynamic> candidate,
  }) async {
    await _request('POST', '/calls/$callId/ice/', body: {
      'role': role,
      'candidate': candidate,
    });
  }

  Future<void> endCall(int callId, {String status = 'ended'}) async {
    await _request('POST', '/calls/$callId/end/', body: {'status': status});
  }

  /// Stores the device's exact GPS coordinates & reverse-geocoded street address on Django.
  Future<Map<String, dynamic>> updateLiveGpsLocation({
    required String email,
    required double latitude,
    required double longitude,
    required String exactAddress,
    required String city,
    String? countryCode,
    double? accuracy,
  }) =>
      _request('POST', '/location/update/', body: {
        'email': email,
        'latitude': latitude,
        'longitude': longitude,
        'exact_address': exactAddress,
        'city': city,
        if (countryCode != null && countryCode.isNotEmpty) 'country_code': countryCode,
        if (accuracy != null) 'accuracy': accuracy,
      });

  /// Fallback worldwide reverse geocoder (OpenStreetMap Nominatim) when device geocoder is unavailable.
  Future<Map<String, String>?> reverseGeocodeCoordinates(double lat, double lng) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      final uri = Uri.parse(
        'https://nominatim.openstreetmap.org/reverse?format=jsonv2&lat=$lat&lon=$lng&addressdetails=1',
      );
      final req = await client.getUrl(uri);
      req.headers.set('User-Agent', 'LocalFix-Mobile/1.0');
      final res = await req.close().timeout(const Duration(seconds: 8));
      if (res.statusCode == 200) {
        final raw = await res.transform(utf8.decoder).join();
        final data = jsonDecode(raw) as Map<String, dynamic>;
        final displayName = (data['display_name'] ?? '').toString().trim();
        final addr = (data['address'] as Map<String, dynamic>?) ?? {};
        final city = (addr['city'] ?? addr['town'] ?? addr['village'] ?? addr['state'] ?? '').toString().trim();
        final country = (addr['country'] ?? '').toString().trim();
        final countryCode = (addr['country_code'] ?? '').toString().trim().toUpperCase();
        final shortCity = [city, country].where((s) => s.isNotEmpty).join(', ');
        return {
          'exact_address': displayName.isNotEmpty ? displayName : shortCity,
          'city': shortCity.isNotEmpty ? shortCity : displayName,
          'country_code': countryCode,
        };
      }
    } catch (_) {
    } finally {
      client.close();
    }
    return null;
  }

  /// Detects the user's real current location from their public IP address.
  Future<Map<String, dynamic>?> detectIpLocation() async {
    final directUrls = [
      'https://ipwho.is/',
      'https://ipapi.co/json/',
    ];
    for (final url in directUrls) {
      final client = HttpClient()..connectionTimeout = const Duration(seconds: 6);
      try {
        final req = await client.getUrl(Uri.parse(url));
        req.headers.set('User-Agent', 'LocalFix-Mobile/1.0');
        final res = await req.close().timeout(const Duration(seconds: 6));
        if (res.statusCode == 200) {
          final raw = await res.transform(utf8.decoder).join();
          final data = jsonDecode(raw) as Map<String, dynamic>;
          if (url.contains('ipwho.is') && data['success'] == true) {
            final currency = (data['currency'] as Map<String, dynamic>?) ?? {};
            return {
              'ip': data['ip'] ?? '',
              'city': data['city'] ?? '',
              'region': data['region'] ?? '',
              'country': data['country'] ?? '',
              'country_code': data['country_code'] ?? 'US',
              'currency_code': currency['code'] ?? 'USD',
              'latitude': (data['latitude'] as num?)?.toDouble(),
              'longitude': (data['longitude'] as num?)?.toDouble(),
            };
          }
          if (url.contains('ipapi.co') && data['error'] != true) {
            return {
              'ip': data['ip'] ?? '',
              'city': data['city'] ?? '',
              'region': data['region'] ?? '',
              'country': data['country_name'] ?? '',
              'country_code': data['country_code'] ?? 'US',
              'currency_code': data['currency'] ?? 'USD',
              'latitude': (data['latitude'] as num?)?.toDouble(),
              'longitude': (data['longitude'] as num?)?.toDouble(),
            };
          }
        }
      } catch (_) {
      } finally {
        client.close();
      }
    }

    final backendRes = await _request('GET', '/location/ip/');
    if (backendRes['success'] == true && backendRes['location'] is Map<String, dynamic>) {
      return backendRes['location'] as Map<String, dynamic>;
    }
    return null;
  }
}
