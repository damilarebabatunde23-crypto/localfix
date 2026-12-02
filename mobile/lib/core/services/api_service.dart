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
    return res['success'] == true;
  }

  Future<Map<String, dynamic>> createFeedPost({
    required String authorName,
    required String authorEmail,
    required String authorAvatar,
    required String badgeTitle,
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
        'location': location,
        'text': text,
        'image_url': imageUrl,
        'video_url': videoUrl,
        'is_video': isVideo,
        'escrow_usd': escrowUsd,
      });

  Future<Map<String, dynamic>> togglePostLike({required int postId, required String email}) =>
      _request('POST', '/feed/$postId/like/', body: {'email': email});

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
        'trade_tag': category.toUpperCase(),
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

    // 1. Primary: Main LocalFix Django AI Assistant with real Gemini Vision + full repair/general Q&A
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
      final res = await req.close().timeout(const Duration(seconds: 35));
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
      // Fall through to secondary backend
    }

    // 2. Fallback: Secondary mobile backend AI endpoint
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

  Future<Map<String, dynamic>> fetchNotifications(String email) async {
    if (email.isEmpty) return {'unread_count': 0, 'notifications': <Map<String, dynamic>>[]};
    final res = await _request('GET', '/notifications/?email=${Uri.encodeComponent(email)}');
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
