import 'dart:async';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/api_service.dart';

class UserFeedPost {
  final String id;
  final String authorName;
  final String authorAvatar;
  final String tradeBadge;
  final String location;
  final String caption;
  final String? mediaPath;
  final bool isVideo;
  final double priceUsd;

  const UserFeedPost({
    required this.id,
    required this.authorName,
    required this.authorAvatar,
    required this.tradeBadge,
    required this.location,
    required this.caption,
    this.mediaPath,
    this.isVideo = false,
    this.priceUsd = 0,
  });
}

class CountryCurrency {
  final String code;
  final String name;
  final String flag;
  final String currencyCode;
  final String symbol;
  final double exchangeRateFromUsd; // Base is USD = 1.0

  const CountryCurrency({
    required this.code,
    required this.name,
    required this.flag,
    required this.currencyCode,
    required this.symbol,
    required this.exchangeRateFromUsd,
  });
}

class AppSettings extends ChangeNotifier {
  static final AppSettings _instance = AppSettings._internal();
  factory AppSettings() => _instance;

  AppSettings._internal();

  // Theme Mode: Light & Dark Mode
  bool isDarkMode = false;

  void toggleDarkMode() {
    isDarkMode = !isDarkMode;
    notifyListeners();
    _persistSession();
  }

  void setDarkMode(bool value) {
    isDarkMode = value;
    notifyListeners();
    _persistSession();
  }

  // Available Worldwide Locations & Currencies
  final List<CountryCurrency> supportedCountries = const [
    CountryCurrency(
      code: 'US',
      name: 'United States',
      flag: '🇺🇸',
      currencyCode: 'USD',
      symbol: '\$',
      exchangeRateFromUsd: 1.0,
    ),
    CountryCurrency(
      code: 'GB',
      name: 'United Kingdom',
      flag: '🇬🇧',
      currencyCode: 'GBP',
      symbol: '£',
      exchangeRateFromUsd: 0.79,
    ),
    CountryCurrency(
      code: 'EU',
      name: 'European Union',
      flag: '🇪🇺',
      currencyCode: 'EUR',
      symbol: '€',
      exchangeRateFromUsd: 0.92,
    ),
    CountryCurrency(
      code: 'NG',
      name: 'Nigeria',
      flag: '🇳🇬',
      currencyCode: 'NGN',
      symbol: '₦',
      exchangeRateFromUsd: 1480.0,
    ),
    CountryCurrency(
      code: 'CA',
      name: 'Canada',
      flag: '🇨🇦',
      currencyCode: 'CAD',
      symbol: 'CA\$',
      exchangeRateFromUsd: 1.36,
    ),
    CountryCurrency(
      code: 'AE',
      name: 'United Arab Emirates',
      flag: '🇦🇪',
      currencyCode: 'AED',
      symbol: 'AED ',
      exchangeRateFromUsd: 3.67,
    ),
    CountryCurrency(
      code: 'GH',
      name: 'Ghana',
      flag: '🇬🇭',
      currencyCode: 'GHS',
      symbol: 'GH₵',
      exchangeRateFromUsd: 14.5,
    ),
    CountryCurrency(
      code: 'ZA',
      name: 'South Africa',
      flag: '🇿🇦',
      currencyCode: 'ZAR',
      symbol: 'R',
      exchangeRateFromUsd: 18.2,
    ),
    CountryCurrency(
      code: 'AU',
      name: 'Australia',
      flag: '🇦🇺',
      currencyCode: 'AUD',
      symbol: 'AU\$',
      exchangeRateFromUsd: 1.52,
    ),
    CountryCurrency(
      code: 'DE',
      name: 'Germany',
      flag: '🇩🇪',
      currencyCode: 'EUR',
      symbol: '€',
      exchangeRateFromUsd: 0.92,
    ),
    CountryCurrency(
      code: 'FR',
      name: 'France',
      flag: '🇫🇷',
      currencyCode: 'EUR',
      symbol: '€',
      exchangeRateFromUsd: 0.92,
    ),
    CountryCurrency(
      code: 'ES',
      name: 'Spain',
      flag: '🇪🇸',
      currencyCode: 'EUR',
      symbol: '€',
      exchangeRateFromUsd: 0.92,
    ),
    CountryCurrency(
      code: 'IT',
      name: 'Italy',
      flag: '🇮🇹',
      currencyCode: 'EUR',
      symbol: '€',
      exchangeRateFromUsd: 0.92,
    ),
    CountryCurrency(
      code: 'KE',
      name: 'Kenya',
      flag: '🇰🇪',
      currencyCode: 'KES',
      symbol: 'KSh',
      exchangeRateFromUsd: 130.0,
    ),
    CountryCurrency(
      code: 'UG',
      name: 'Uganda',
      flag: '🇺🇬',
      currencyCode: 'UGX',
      symbol: 'USh',
      exchangeRateFromUsd: 3700.0,
    ),
    CountryCurrency(
      code: 'TZ',
      name: 'Tanzania',
      flag: '🇹🇿',
      currencyCode: 'TZS',
      symbol: 'TSh',
      exchangeRateFromUsd: 2650.0,
    ),
    CountryCurrency(
      code: 'EG',
      name: 'Egypt',
      flag: '🇪🇬',
      currencyCode: 'EGP',
      symbol: 'E£',
      exchangeRateFromUsd: 49.0,
    ),
    CountryCurrency(
      code: 'CI',
      name: 'Côte d\'Ivoire (CFA)',
      flag: '🇨🇮',
      currencyCode: 'XOF',
      symbol: 'CFA ',
      exchangeRateFromUsd: 605.0,
    ),
    CountryCurrency(
      code: 'IN',
      name: 'India',
      flag: '🇮🇳',
      currencyCode: 'INR',
      symbol: '₹',
      exchangeRateFromUsd: 84.0,
    ),
    CountryCurrency(
      code: 'BR',
      name: 'Brazil',
      flag: '🇧🇷',
      currencyCode: 'BRL',
      symbol: 'R\$',
      exchangeRateFromUsd: 5.7,
    ),
  ];

  // Selected Country & Currency (Default: US or Global)
  int _selectedCountryIndex = 0;
  CountryCurrency get currentCountry => supportedCountries[_selectedCountryIndex];

  // Available Languages
  final List<String> supportedLanguages = const [
    'English (Global)',
    'Français (French)',
    'Español (Spanish)',
    'العربية (Arabic)',
    'Deutsch (German)',
    'Português (Portuguese)',
    'Yorùbá',
    'Hausa',
    'Igbo',
  ];
  String _selectedLanguage = 'English (Global)';
  String get selectedLanguage => _selectedLanguage;

  // Notification Preferences
  bool pushNotifications = true;
  bool escrowMilestoneAlerts = true;
  bool chatMessageAlerts = true;
  bool nearbyArtisanDispatches = true;

  // Full Editable User Profile & Authentication State
  bool hasSeenOnboarding = false;
  bool isLoggedIn = false;
  String? authToken;
  String userEmail = '';
  String userName = 'LocalFix Member';
  String userHandle = '@localfix_member';
  String userPhone = '';
  String userBio = 'Connecting with verified global artisans for home, solar, and smart repair projects.';
  String userTrade = 'Verified Member';
  String userCity = 'Detecting your GPS location...';
  String userExactAddress = '';
  String detectedIp = '';
  double? userLatitude;
  double? userLongitude;
  double? userGpsAccuracy;
  bool isDetectingLocation = false;
  bool locationServiceDisabled = false;
  bool locationPermissionDenied = false;
  String locationStatusMessage = '';
  String userRole = 'Customer'; // 'Customer' or 'Artisan'
  String userAvatarUrl = 'assets/images/avatar_user.jpg';
  List<String> spokenLanguages = ['English'];
  double userCalloutRate = 0.0;
  bool userPriceNegotiable = true;
  bool isVerified = false;
  bool isCompanyVerified = false;
  String verifiedPlan = '';
  String verifiedUntil = '';
  // Country ID + Selfie 7-day AI Verification State
  String verificationStatus = 'unverified'; // unverified, pending, verified, rejected
  String idCountry = '';
  String idType = 'national_id';
  String idNumber = '';
  String idDocumentUrl = '';
  String selfieUrl = '';
  String verificationReviewDeadline = '';

  // User-published posts (photos & videos uploaded from the Create Post page)
  final List<UserFeedPost> userPosts = [];

  void addUserPost({
    required String caption,
    required String category,
    String? mediaPath,
    bool isVideo = false,
    double priceUsd = 0,
  }) {
    userPosts.insert(
      0,
      UserFeedPost(
        id: 'user-post-${DateTime.now().millisecondsSinceEpoch}',
        authorName: userName,
        authorAvatar: userAvatarUrl,
        tradeBadge: category,
        location: userCity,
        caption: caption,
        mediaPath: mediaPath,
        isVideo: isVideo,
        priceUsd: priceUsd,
      ),
    );
    notifyListeners();
  }

  /// Automatically detects user's current city, country, coordinates, and currency from their IP address.
  Future<bool> detectLocationFromIp() async {
    if (isDetectingLocation) return false;
    isDetectingLocation = true;
    notifyListeners();
    try {
      final loc = await MobileApiService().detectIpLocation();
      if (loc != null) {
        final city = (loc['city'] ?? '').toString().trim();
        final country = (loc['country'] ?? '').toString().trim();
        final countryCode = (loc['country_code'] ?? '').toString().trim().toUpperCase();

        if (city.isNotEmpty && country.isNotEmpty) {
          userCity = '$city, $country';
        } else if (country.isNotEmpty) {
          userCity = country;
        }
        detectedIp = (loc['ip'] ?? '').toString();
        userLatitude = (loc['latitude'] as num?)?.toDouble();
        userLongitude = (loc['longitude'] as num?)?.toDouble();

        // Automatically match local currency to detected IP country code
        if (countryCode.isNotEmpty) {
          final idx = supportedCountries.indexWhere((c) => c.code == countryCode);
          if (idx != -1) {
            _selectedCountryIndex = idx;
          } else if (const {'FR', 'DE', 'ES', 'IT', 'NL', 'BE', 'PT', 'IE', 'AT', 'FI'}.contains(countryCode)) {
            final euIdx = supportedCountries.indexWhere((c) => c.code == 'EU');
            if (euIdx != -1) _selectedCountryIndex = euIdx;
          }
        }
        isDetectingLocation = false;
        notifyListeners();
        return true;
      }
    } catch (_) {}
    if (userCity == 'Detecting your GPS location...') {
      userCity = 'Global Location';
    }
    isDetectingLocation = false;
    notifyListeners();
    return false;
  }

  /// Automatically asks the device to turn on Location Services & grant GPS permission,
  /// grabs exact latitude/longitude + street address, and stores it on Django for employers.
  Future<bool> captureDeviceGpsLocation({bool openSettingsIfOff = false}) async {
    if (isDetectingLocation) return false;
    isDetectingLocation = true;
    locationServiceDisabled = false;
    locationPermissionDenied = false;
    locationStatusMessage = 'Grabbing exact device GPS location...';
    notifyListeners();

    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        locationServiceDisabled = true;
        locationStatusMessage = 'Device Location (GPS) is OFF. Turn it on to auto-detect your exact place.';
        isDetectingLocation = false;
        notifyListeners();
        if (openSettingsIfOff) {
          await Geolocator.openLocationSettings();
        }
        return false;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
        locationPermissionDenied = true;
        locationStatusMessage = 'Location permission denied. Allow GPS access so your exact location is recorded.';
        isDetectingLocation = false;
        notifyListeners();
        if (openSettingsIfOff && permission == LocationPermission.deniedForever) {
          await Geolocator.openAppSettings();
        }
        return false;
      }

      // Grab instant last-known GPS first (<50ms) so UI & map snap immediately
      Position? pos;
      try {
        final lastKnown = await Geolocator.getLastKnownPosition();
        if (lastKnown != null) {
          userLatitude = lastKnown.latitude;
          userLongitude = lastKnown.longitude;
          userGpsAccuracy = lastKnown.accuracy;
          notifyListeners();
        }
      } catch (_) {}

      try {
        pos = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            timeLimit: Duration(seconds: 10),
          ),
        );
      } catch (_) {
        pos = await Geolocator.getLastKnownPosition();
      }
      if (pos == null) {
        isDetectingLocation = false;
        notifyListeners();
        return detectLocationFromIp();
      }

      userLatitude = pos.latitude;
      userLongitude = pos.longitude;
      userGpsAccuracy = pos.accuracy;

      String exactAddr = '';
      String shortCity = '';
      String isoCode = '';

      // Reverse-geocode exact GPS coordinates worldwide to street/building address
      final rev = await MobileApiService().reverseGeocodeCoordinates(pos.latitude, pos.longitude);
      if (rev != null) {
        exactAddr = rev['exact_address'] ?? '';
        shortCity = rev['city'] ?? '';
        isoCode = (rev['country_code'] ?? '').toUpperCase();
      }

      if (exactAddr.isEmpty) {
        exactAddr = '${pos.latitude.toStringAsFixed(5)}, ${pos.longitude.toStringAsFixed(5)}';
      }
      if (shortCity.isEmpty) {
        shortCity = exactAddr;
      }

      userExactAddress = exactAddr;
      userCity = shortCity;
      locationStatusMessage = 'Live GPS Locked (±${pos.accuracy.toStringAsFixed(0)}m)';

      // Match local currency automatically from real GPS country
      if (isoCode.isNotEmpty) {
        final idx = supportedCountries.indexWhere((c) => c.code == isoCode);
        if (idx != -1) {
          _selectedCountryIndex = idx;
        } else if (const {'FR', 'DE', 'ES', 'IT', 'NL', 'BE', 'PT', 'IE', 'AT', 'FI'}.contains(isoCode)) {
          final euIdx = supportedCountries.indexWhere((c) => c.code == 'EU');
          if (euIdx != -1) _selectedCountryIndex = euIdx;
        }
      }

      // Persist exact GPS coordinates & street address to Django DB + LocationLog!
      if (userEmail.isNotEmpty) {
        await MobileApiService().updateLiveGpsLocation(
          email: userEmail,
          latitude: pos.latitude,
          longitude: pos.longitude,
          exactAddress: userExactAddress,
          city: userCity,
          countryCode: isoCode,
          accuracy: pos.accuracy,
        );
      }

      isDetectingLocation = false;
      notifyListeners();
      _persistSession();
      startLiveLocationTracking();
      return true;
    } catch (_) {
      // Headless widget tests or GPS timeout fallback -> use IP location without crashing
      isDetectingLocation = false;
      notifyListeners();
      return detectLocationFromIp();
    }
  }

  StreamSubscription<Position>? _gpsPositionSub;
  DateTime? _lastMovedSyncAt;

  /// Continuously tracks device movement and automatically updates city, country/currency,
  /// and backend GPS coordinates whenever the user moves 80+ meters!
  void startLiveLocationTracking() {
    if (_gpsPositionSub != null) return;
    try {
      const settings = LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 80, // Auto-fires whenever user moves 80+ meters
      );
      _gpsPositionSub = Geolocator.getPositionStream(locationSettings: settings).listen(
        (Position pos) async {
          final now = DateTime.now();
          if (_lastMovedSyncAt != null && now.difference(_lastMovedSyncAt!).inSeconds < 15) {
            return;
          }
          _lastMovedSyncAt = now;

          userLatitude = pos.latitude;
          userLongitude = pos.longitude;
          userGpsAccuracy = pos.accuracy;
          locationStatusMessage = 'Live GPS Moving (±${pos.accuracy.toStringAsFixed(0)}m)';

          String isoCode = '';
          try {
            final geo = await MobileApiService().reverseGeocodeCoordinates(pos.latitude, pos.longitude);
            if (geo != null) {
              if ((geo['exact_address'] ?? '').isNotEmpty) {
                userExactAddress = geo['exact_address']!;
              }
              if ((geo['city'] ?? '').isNotEmpty) {
                userCity = geo['city']!;
              }
              isoCode = (geo['country_code'] ?? '').toUpperCase();
            }
          } catch (_) {}

          if (isoCode.isNotEmpty) {
            final idx = supportedCountries.indexWhere((c) => c.code == isoCode);
            if (idx != -1) {
              _selectedCountryIndex = idx;
            } else if (const {'FR', 'DE', 'ES', 'IT', 'NL', 'BE', 'PT', 'IE', 'AT', 'FI'}.contains(isoCode)) {
              final euIdx = supportedCountries.indexWhere((c) => c.code == 'EU');
              if (euIdx != -1) _selectedCountryIndex = euIdx;
            }
          }

          notifyListeners();
          _persistSession();

          if (userEmail.isNotEmpty) {
            MobileApiService().updateLiveGpsLocation(
              email: userEmail,
              latitude: pos.latitude,
              longitude: pos.longitude,
              exactAddress: userExactAddress,
              city: userCity,
              countryCode: isoCode,
              accuracy: pos.accuracy,
            );
          }
        },
        onError: (_) {},
      );
    } catch (_) {}
  }

  /// Uploads a real profile photo from phone Camera/Gallery to Render Django DB storage
  /// and permanently saves avatar_url on the user's profile.
  Future<String?> uploadProfilePicture(String localFilePath) async {
    final remoteUrl = await MobileApiService().uploadMediaFile(localFilePath);
    if (remoteUrl == null || remoteUrl.isEmpty) return null;

    userAvatarUrl = remoteUrl;
    notifyListeners();
    await _persistSession();

    if (userEmail.isNotEmpty) {
      await MobileApiService().updateProfile(
        {
          'email': userEmail,
          'avatar_url': remoteUrl,
          'name': userName,
        },
        email: userEmail,
      );
    }
    return remoteUrl;
  }

  /// Restores saved login session, onboarding completion, theme, and profile across app restarts.
  Future<void> loadSavedSession() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      hasSeenOnboarding = prefs.getBool('lf_has_seen_onboarding') ?? false;
      isLoggedIn = prefs.getBool('lf_is_logged_in') ?? false;
      isDarkMode = prefs.getBool('lf_is_dark_mode') ?? false;
      authToken = prefs.getString('lf_auth_token');
      userEmail = prefs.getString('lf_user_email') ?? '';
      userName = prefs.getString('lf_user_name') ?? 'LocalFix Member';
      userHandle = prefs.getString('lf_user_handle') ?? '@localfix_member';
      userPhone = prefs.getString('lf_user_phone') ?? '';
      userBio = prefs.getString('lf_user_bio') ?? userBio;
      userTrade = prefs.getString('lf_user_trade') ?? 'Verified Member';
      final savedCity = prefs.getString('lf_user_city') ?? '';
      if (savedCity.isNotEmpty) userCity = savedCity;
      userExactAddress = prefs.getString('lf_user_exact_address') ?? '';
      userLatitude = prefs.getDouble('lf_user_lat');
      userLongitude = prefs.getDouble('lf_user_lng');
      userRole = prefs.getString('lf_user_role') ?? 'Customer';
      final savedAvatar = prefs.getString('lf_user_avatar') ?? '';
      if (savedAvatar.isNotEmpty) userAvatarUrl = savedAvatar;
      final savedLangs = prefs.getStringList('lf_spoken_languages');
      if (savedLangs != null && savedLangs.isNotEmpty) {
        spokenLanguages = List<String>.from(savedLangs);
      }
      isVerified = prefs.getBool('lf_is_verified') ?? false;
      isCompanyVerified = prefs.getBool('lf_is_company_verified') ?? false;
      verifiedPlan = prefs.getString('lf_verified_plan') ?? '';
      verifiedUntil = prefs.getString('lf_verified_until') ?? '';
      userCalloutRate = prefs.getDouble('lf_user_callout_rate') ?? 0.0;
      userPriceNegotiable = prefs.getBool('lf_user_price_negotiable') ?? true;
      verificationStatus = prefs.getString('lf_verification_status') ?? (isVerified ? 'verified' : 'unverified');
      idCountry = prefs.getString('lf_id_country') ?? '';
      idType = prefs.getString('lf_id_type') ?? 'national_id';
      idNumber = prefs.getString('lf_id_number') ?? '';
      idDocumentUrl = prefs.getString('lf_id_doc_url') ?? '';
      selfieUrl = prefs.getString('lf_selfie_url') ?? '';
      verificationReviewDeadline = prefs.getString('lf_verify_deadline') ?? '';
      final savedCountry = prefs.getInt('lf_country_index');
      if (savedCountry != null && savedCountry >= 0 && savedCountry < supportedCountries.length) {
        _selectedCountryIndex = savedCountry;
      }
      if (isLoggedIn) {
        hasSeenOnboarding = true;
      }
      notifyListeners();
    } catch (_) {
      // Safe fallback in headless widget tests without SharedPreferences channel
    }
  }

  Future<void> _persistSession() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('lf_has_seen_onboarding', hasSeenOnboarding);
      await prefs.setBool('lf_is_logged_in', isLoggedIn);
      await prefs.setBool('lf_is_dark_mode', isDarkMode);
      if (authToken != null) {
        await prefs.setString('lf_auth_token', authToken!);
      } else {
        await prefs.remove('lf_auth_token');
      }
      await prefs.setString('lf_user_email', userEmail);
      await prefs.setString('lf_user_name', userName);
      await prefs.setString('lf_user_handle', userHandle);
      await prefs.setString('lf_user_phone', userPhone);
      await prefs.setString('lf_user_bio', userBio);
      await prefs.setString('lf_user_trade', userTrade);
      await prefs.setString('lf_user_city', userCity);
      await prefs.setString('lf_user_exact_address', userExactAddress);
      if (userLatitude != null) await prefs.setDouble('lf_user_lat', userLatitude!);
      if (userLongitude != null) await prefs.setDouble('lf_user_lng', userLongitude!);
      await prefs.setString('lf_user_role', userRole);
      await prefs.setString('lf_user_avatar', userAvatarUrl);
      await prefs.setStringList('lf_spoken_languages', spokenLanguages);
      await prefs.setBool('lf_is_verified', isVerified);
      await prefs.setBool('lf_is_company_verified', isCompanyVerified);
      await prefs.setString('lf_verified_plan', verifiedPlan);
      await prefs.setString('lf_verified_until', verifiedUntil);
      await prefs.setDouble('lf_user_callout_rate', userCalloutRate);
      await prefs.setBool('lf_user_price_negotiable', userPriceNegotiable);
      await prefs.setString('lf_verification_status', verificationStatus);
      await prefs.setString('lf_id_country', idCountry);
      await prefs.setString('lf_id_type', idType);
      await prefs.setString('lf_id_number', idNumber);
      await prefs.setString('lf_id_doc_url', idDocumentUrl);
      await prefs.setString('lf_selfie_url', selfieUrl);
      await prefs.setString('lf_verify_deadline', verificationReviewDeadline);
      await prefs.setInt('lf_country_index', _selectedCountryIndex);
    } catch (_) {}
  }

  void markOnboardingSeen() {
    if (!hasSeenOnboarding) {
      hasSeenOnboarding = true;
      notifyListeners();
      _persistSession();
    }
  }

  void applyServerUser(Map<String, dynamic> user, {String? token}) {
    isLoggedIn = true;
    hasSeenOnboarding = true;
    if (token != null) authToken = token;
    if ((user['name'] ?? '').toString().isNotEmpty) userName = user['name'].toString();
    if ((user['email'] ?? '').toString().isNotEmpty) userEmail = user['email'].toString();
    if ((user['handle'] ?? '').toString().isNotEmpty) userHandle = user['handle'].toString();
    if ((user['phone'] ?? '').toString().isNotEmpty) userPhone = user['phone'].toString();
    if ((user['bio'] ?? '').toString().isNotEmpty) userBio = user['bio'].toString();
    if ((user['trade'] ?? '').toString().isNotEmpty) userTrade = user['trade'].toString();
    if ((user['city'] ?? '').toString().isNotEmpty) userCity = user['city'].toString();
    if ((user['exact_address'] ?? '').toString().isNotEmpty) userExactAddress = user['exact_address'].toString();
    if (user['latitude'] is num) userLatitude = (user['latitude'] as num).toDouble();
    if (user['longitude'] is num) userLongitude = (user['longitude'] as num).toDouble();
    if ((user['role'] ?? '').toString().isNotEmpty) userRole = user['role'].toString();
    final avatar = (user['avatar_url'] ?? '').toString();
    if (avatar.isNotEmpty) userAvatarUrl = avatar;
    if (user['spoken_languages'] is List) {
      final parsedLangs = (user['spoken_languages'] as List)
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .toList();
      if (parsedLangs.isNotEmpty) spokenLanguages = parsedLangs;
    }
    isVerified = user['is_verified'] == true;
    isCompanyVerified = user['is_company_verified'] == true || userEmail.toLowerCase().endsWith('@localfix.com');
    verifiedPlan = (user['verified_plan'] ?? '').toString();
    verifiedUntil = (user['verified_until'] ?? '').toString();
    if (user['callout_rate'] is num) userCalloutRate = (user['callout_rate'] as num).toDouble();
    if (user['price_negotiable'] is bool) userPriceNegotiable = user['price_negotiable'] as bool;
    if ((user['verification_status'] ?? '').toString().isNotEmpty) {
      verificationStatus = user['verification_status'].toString();
    } else if (isVerified) {
      verificationStatus = 'verified';
    }
    if ((user['country'] ?? '').toString().isNotEmpty) idCountry = user['country'].toString();
    if ((user['id_type'] ?? '').toString().isNotEmpty) idType = user['id_type'].toString();
    if ((user['id_number'] ?? '').toString().isNotEmpty) idNumber = user['id_number'].toString();
    if ((user['id_document_url'] ?? '').toString().isNotEmpty) idDocumentUrl = user['id_document_url'].toString();
    if ((user['selfie_url'] ?? '').toString().isNotEmpty) selfieUrl = user['selfie_url'].toString();
    if ((user['verification_review_deadline'] ?? '').toString().isNotEmpty) {
      verificationReviewDeadline = user['verification_review_deadline'].toString();
    }
    notifyListeners();
    _persistSession();
    // Immediately ask device for exact GPS & sync to backend!
    captureDeviceGpsLocation();
  }

  /// Verifies REAL Paystack/Stripe payment on Render backend BEFORE activating Verification Badge.
  Future<Map<String, dynamic>> verifyPaidVerificationPlan({
    required String plan,
    required String reference,
    required String provider,
  }) async {
    if (userEmail.isEmpty) return {'success': false, 'error': 'Please sign in first.'};
    final res = await MobileApiService().verifyVerificationPayment(
      email: userEmail,
      plan: plan,
      reference: reference,
      provider: provider,
    );
    if (res['success'] == true && res['user'] is Map<String, dynamic>) {
      final u = res['user'] as Map<String, dynamic>;
      isVerified = u['is_verified'] == true;
      verifiedPlan = (u['verified_plan'] ?? plan).toString();
      verifiedUntil = (u['verified_until'] ?? '').toString();
      notifyListeners();
      await _persistSession();
    }
    return res;
  }

  String get userInitials {
    final parts = userName.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return 'LF';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  void updateProfile({
    String? name,
    String? handle,
    String? email,
    String? phone,
    String? bio,
    String? trade,
    String? role,
    String? avatarUrl,
    double? calloutRate,
    bool? priceNegotiable,
  }) {
    if (name != null && name.trim().isNotEmpty) userName = name.trim();
    if (handle != null && handle.trim().isNotEmpty) userHandle = handle.trim();
    if (email != null && email.trim().isNotEmpty) userEmail = email.trim();
    if (phone != null && phone.trim().isNotEmpty) userPhone = phone.trim();
    if (bio != null) userBio = bio.trim();
    if (trade != null && trade.trim().isNotEmpty) userTrade = trade.trim();
    if (role != null && role.trim().isNotEmpty) userRole = role.trim();
    if (avatarUrl != null && avatarUrl.trim().isNotEmpty) userAvatarUrl = avatarUrl.trim();
    if (calloutRate != null && calloutRate >= 0) userCalloutRate = calloutRate;
    if (priceNegotiable != null) userPriceNegotiable = priceNegotiable;
    notifyListeners();
    _persistSession();

    // Sync profile edits live to Render Django backend (location stays GPS-locked!)
    MobileApiService().updateProfile(
      {
        'name': userName,
        'handle': userHandle,
        'email': userEmail,
        'phone': userPhone,
        'bio': userBio,
        'trade': userTrade,
        'profession': userTrade,
        'role': userRole,
        'avatar_url': userAvatarUrl,
        'callout_rate': userCalloutRate,
        'price_negotiable': userPriceNegotiable,
        'is_dark_mode': isDarkMode,
        'language': _selectedLanguage,
        'spoken_languages': spokenLanguages,
        'country_code': currentCountry.code,
        'currency_code': currentCountry.currencyCode,
      },
      email: userEmail.isNotEmpty ? userEmail : null,
    );
  }

  /// Updates the list of languages spoken by the user (shown with count & chips on profile).
  Future<void> updateSpokenLanguages(List<String> langs) async {
    final cleaned = langs
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toSet()
        .toList();
    spokenLanguages = cleaned.isEmpty ? ['English'] : cleaned;
    notifyListeners();
    await _persistSession();
    if (userEmail.isNotEmpty) {
      await MobileApiService().updateProfile(
        {
          'email': userEmail,
          'spoken_languages': spokenLanguages,
        },
        email: userEmail,
      );
    }
  }

  /// Submits Country ID + Selfie photo for 7-day AI verification.
  Future<Map<String, dynamic>> submitIdentityVerification({
    required String country,
    required String type,
    required String number,
    required String phone,
    required String address,
    required String docUrl,
    String? selfie,
  }) async {
    idCountry = country.trim();
    idType = type.trim();
    idNumber = number.trim();
    if (phone.trim().isNotEmpty) userPhone = phone.trim();
    idDocumentUrl = docUrl;
    if (selfie != null && selfie.isNotEmpty) selfieUrl = selfie;

    final deadline = DateTime.now().add(const Duration(days: 7)).toIso8601String();
    verificationStatus = 'pending';
    verificationReviewDeadline = deadline;
    notifyListeners();
    await _persistSession();

    final res = await MobileApiService().submitIdentityVerification(
      email: userEmail,
      country: idCountry,
      idType: idType,
      idNumber: idNumber,
      phone: userPhone,
      address: address,
      idDocumentUrl: idDocumentUrl,
      selfieUrl: selfieUrl,
    );
    if (res['verification_status'] != null) {
      verificationStatus = res['verification_status'].toString();
      if (verificationStatus == 'verified') isVerified = true;
      notifyListeners();
      await _persistSession();
    }
    return res;
  }

  /// Format a raw amount directly in the user's current location currency (no USD conversion).
  String formatLocalAmount(double localAmount) {
    final country = currentCountry;
    final formatted = localAmount
        .toStringAsFixed(localAmount.truncateToDouble() == localAmount ? 0 : 2)
        .replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (Match m) => '${m[1]},');
    return '${country.symbol}$formatted';
  }

  void setCountry(int index) {
    if (index >= 0 && index < supportedCountries.length) {
      _selectedCountryIndex = index;
      notifyListeners();
      _persistSession();
    }
  }

  void setLanguage(String lang) {
    _selectedLanguage = lang;
    notifyListeners();
    _persistSession();
  }

  /// Live multi-language translator for core app UI labels across all 9 supported languages!
  String t(String key) {
    final lang = _selectedLanguage.toLowerCase();
    final map = <String, Map<String, String>>{
      'home': {
        'fr': 'Accueil', 'es': 'Inicio', 'ar': 'الرئيسية', 'de': 'Start',
        'pt': 'Início', 'yo': 'Ile', 'ha': 'Gida', 'ig': 'Ụlọ',
      },
      'watch': {
        'fr': 'Vidéos', 'es': 'Videos', 'ar': 'فيديو', 'de': 'Videos',
        'pt': 'Vídeos', 'yo': 'Fídíò', 'ha': 'Bidiyo', 'ig': 'Vidio',
      },
      'nearby': {
        'fr': 'Proche', 'es': 'Cerca', 'ar': 'قريب', 'de': 'In der Nähe',
        'pt': 'Perto', 'yo': 'Nítòsí', 'ha': 'Kusa', 'ig': 'Nso',
      },
      'market': {
        'fr': 'Marché', 'es': 'Mercado', 'ar': 'السوق', 'de': 'Markt',
        'pt': 'Mercado', 'yo': 'Ọjà', 'ha': 'Kasuwa', 'ig': 'Ahịa',
      },
      'alerts': {
        'fr': 'Alertes', 'es': 'Alertas', 'ar': 'تنبيهات', 'de': 'Hinweise',
        'pt': 'Alertas', 'yo': 'Ìfitónilétí', 'ha': 'Sanarwa', 'ig': 'Ọkwa',
      },
      'menu': {
        'fr': 'Menu', 'es': 'Menú', 'ar': 'القائمة', 'de': 'Menü',
        'pt': 'Menu', 'yo': 'Àtòjọ', 'ha': 'Menu', 'ig': 'Nchịkọta',
      },
      'upload_video': {
        'fr': 'Publier Vidéo / Post', 'es': 'Subir Video / Post', 'ar': 'رفع فيديو / منشور',
        'de': 'Video / Beitrag teilen', 'pt': 'Enviar Vídeo / Post',
        'yo': 'Fi Fídíò Sílẹ̀', 'ha': 'Loda Bidiyo', 'ig': 'Bulite Vidio',
      },
      'go_live': {
        'fr': 'Passer en Direct', 'es': 'Ir en Vivo', 'ar': 'بث مباشر',
        'de': 'Live gehen', 'pt': 'Ao Vivo',
        'yo': 'Lọ Láyìfù', 'ha': 'Fara Live', 'ig': 'Gaa Live',
      },
      'ai_assistant': {
        'fr': 'Assistant IA LocalFix', 'es': 'Asistente IA LocalFix', 'ar': 'مساعد LocalFix الذكي',
        'de': 'LocalFix KI-Assistent', 'pt': 'Assistente IA LocalFix',
        'yo': 'Olùrànlọ́wọ́ AI LocalFix', 'ha': 'Mataimakin AI LocalFix', 'ig': 'Enyemaka AI LocalFix',
      },
    };

    String code = 'en';
    if (lang.contains('français') || lang.contains('french')) code = 'fr';
    else if (lang.contains('español') || lang.contains('spanish')) code = 'es';
    else if (lang.contains('العربية') || lang.contains('arabic')) code = 'ar';
    else if (lang.contains('deutsch') || lang.contains('german')) code = 'de';
    else if (lang.contains('português') || lang.contains('portuguese')) code = 'pt';
    else if (lang.contains('yorùbá') || lang.contains('yoruba')) code = 'yo';
    else if (lang.contains('hausa')) code = 'ha';
    else if (lang.contains('igbo')) code = 'ig';

    if (code != 'en' && map[key]?[code] != null) return map[key]![code]!;
    switch (key) {
      case 'home': return 'Home';
      case 'watch': return 'Watch';
      case 'nearby': return 'Nearby';
      case 'market': return 'Market';
      case 'alerts': return 'Alerts';
      case 'menu': return 'Menu';
      case 'upload_video': return 'Upload Video / Post';
      case 'go_live': return 'Go Live / Live Hub';
      case 'ai_assistant': return 'LocalFix AI Assistant';
      default: return key;
    }
  }

  void setNotifications({
    bool? push,
    bool? escrow,
    bool? chat,
    bool? dispatches,
  }) {
    if (push != null) pushNotifications = push;
    if (escrow != null) escrowMilestoneAlerts = escrow;
    if (chat != null) chatMessageAlerts = chat;
    if (dispatches != null) nearbyArtisanDispatches = dispatches;
    notifyListeners();
  }

  void login({required String email, required String name, required String role}) {
    isLoggedIn = true;
    hasSeenOnboarding = true;
    userEmail = email;
    userName = name;
    userRole = role;
    notifyListeners();
    _persistSession();
  }

  void logout() {
    isLoggedIn = false;
    hasSeenOnboarding = true; // Never show onboarding again once user signed up/logged in
    authToken = null;
    notifyListeners();
    _persistSession();
  }

  /// Format an amount in USD to current country's currency with appropriate symbol
  String formatAmount(double usdAmount) {
    final country = currentCountry;
    final converted = usdAmount * country.exchangeRateFromUsd;

    if (country.currencyCode == 'NGN' || country.currencyCode == 'ZAR') {
      return '${country.symbol}${converted.toStringAsFixed(0).replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (Match m) => '${m[1]},')}';
    } else {
      return '${country.symbol}${converted.toStringAsFixed(converted.truncateToDouble() == converted ? 0 : 2).replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (Match m) => '${m[1]},')}';
    }
  }
}
