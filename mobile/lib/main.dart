import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'core/theme/app_colors.dart';
import 'core/localization/app_settings.dart';
import 'core/services/api_service.dart';
import 'core/services/call_ringtone_service.dart';
import 'core/services/notification_service.dart';
import 'core/services/security_guard.dart';
import 'core/widgets/localfix_logo.dart';
import 'core/widgets/global_search_sheet.dart';
import 'features/onboarding/screens/onboarding_slider_screen.dart';
import 'features/onboarding/screens/welcome_screen.dart';
import 'features/auth/screens/auth_screen.dart';
import 'features/home/screens/facebook_feed_screen.dart';
import 'features/map/screens/location_tracker_screen.dart';
import 'features/map/screens/map_discovery_screen.dart';
import 'features/worker_profile/screens/worker_profile_screen.dart';
import 'features/video_feed/screens/short_video_feed_screen.dart';
import 'features/video_feed/screens/video_upload_screen.dart';
import 'features/chat/models/chat_model.dart';
import 'features/chat/screens/chat_messenger_screen.dart';
import 'features/chat/screens/chat_detail_screen.dart';
import 'features/chat/screens/active_video_call_screen.dart';
import 'features/marketplace/screens/facebook_marketplace_screen.dart';
import 'features/marketplace/screens/marketplace_item_detail_screen.dart';
import 'features/marketplace/screens/pickup_pass_screen.dart';
import 'features/escrow/screens/facebook_escrow_screen.dart';
import 'features/menu/screens/facebook_menu_screen.dart';
import 'features/profile/screens/global_profile_settings_screen.dart';
import 'features/gear_locker/screens/gear_locker_screen.dart';
import 'features/trade_review/screens/trade_completed_review_screen.dart';
import 'features/ai/screens/localfix_ai_screen.dart';
import 'features/live/screens/live_stream_hub_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppSettings().loadSavedSession();
  await LocalNotificationService().init();
  runApp(const LocalFixApp());
}

class LocalFixApp extends StatelessWidget {
  const LocalFixApp({super.key});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: AppSettings(),
      builder: (context, _) {
        final isDark = AppSettings().isDarkMode;
        return MaterialApp(
          title: 'LocalFix Mobile',
          debugShowCheckedModeBanner: false,
          themeMode: isDark ? ThemeMode.dark : ThemeMode.light,
          theme: ThemeData(
            useMaterial3: true,
            brightness: Brightness.light,
            scaffoldBackgroundColor: AppColors.fbLightBg,
            primaryColor: AppColors.primary,
            colorScheme: const ColorScheme.light(
              primary: AppColors.primary,
              secondary: AppColors.primaryAccent,
              surface: Colors.white,
            ),
            fontFamily: 'Roboto',
          ),
          darkTheme: ThemeData(
            useMaterial3: true,
            brightness: Brightness.dark,
            scaffoldBackgroundColor: AppColors.fbDarkBg,
            primaryColor: AppColors.primaryAccent,
            colorScheme: const ColorScheme.dark(
              primary: AppColors.primaryAccent,
              secondary: AppColors.primaryVivid,
              surface: AppColors.fbCardBg,
            ),
            fontFamily: 'Roboto',
          ),
          // Non-const so theme toggles immediately propagate to the active screen without navigating away
          home: SecurityGate(child: FacebookMainShell()),
        );
      },
    );
  }
}

enum ScreenView {
  onboardingSlider,
  auth,
  facebookHome,
  videoFeed,
  artisanLocationTracker,
  marketplace,
  escrowNotifications,
  menu,
  chatMessenger,
  chatDetail,
  videoCall,
  mapDiscovery,
  workerProfile,
  videoUpload,
  marketplaceItemDetail,
  pickupPass,
  gearLocker,
  tradeCompletedReview,
  globalProfileSettings,
  localFixAi,
  liveStream,
  welcome,
}

class FacebookMainShell extends StatefulWidget {
  const FacebookMainShell({super.key});

  @override
  State<FacebookMainShell> createState() => _FacebookMainShellState();
}

class _FacebookMainShellState extends State<FacebookMainShell> with WidgetsBindingObserver {
  // 6 Facebook Main Tabs matching the user screenshot:
  // 0: Home, 1: Watch/Video, 2: Artisans/Location, 3: Marketplace, 4: Notifications/Escrow, 5: Menu/Profile
  int _activeTabIndex = 0;

  // Start on Home Feed if already logged in, Auth if signed up before, Onboarding only on very first launch
  late ScreenView _currentScreen;
  bool _showSwitcherModal = false;
  bool _locationDialogOpen = false;

  ChatConversation? _selectedConversation;
  ChatUser? _callCounterpart;
  Map<String, dynamic>? _activeIncomingCall;
  Map<String, dynamic>? _ringingIncomingCall;
  Map<String, dynamic>? _liveAlertBanner;
  int _lastShownLiveNotifId = 0;
  Timer? _liveBannerTimer;
  bool _callIsVideo = true;
  int _unreadMessagesCount = 0;
  int _unreadNotificationsCount = 0;
  int _activeLiveCount = 0;
  int? _initialLiveStreamId;
  bool _isAppForeground = true;
  int _pollCycle = 0;

  final ChatRepository _chatRepo = ChatRepository();
  Timer? _gpsSyncTimer;
  Timer? _presenceTimer;
  Timer? _incomingCallTimer;

  final Map<ScreenView, String> _screenTitles = {
    ScreenView.onboardingSlider: '1. 3-Screen Onboarding Tour',
    ScreenView.auth: '2. Login & Sign Up (Roles)',
    ScreenView.facebookHome: '3. Facebook Home Feed & Stories',
    ScreenView.videoFeed: '4. Facebook Watch / Reels',
    ScreenView.artisanLocationTracker: '5. Artisans & GPS Location Tracker',
    ScreenView.marketplace: '6. Facebook Marketplace',
    ScreenView.escrowNotifications: '7. Notifications & Escrow Vault',
    ScreenView.menu: '8. Facebook Menu & Shortcuts',
    ScreenView.chatMessenger: '9. Facebook Messenger (Chats)',
    ScreenView.chatDetail: '10. Direct Chat',
    ScreenView.videoCall: '11. 2-Way HD Video Call',
    ScreenView.globalProfileSettings: '12. Country, Currency & Language',
    ScreenView.mapDiscovery: '13. Map Discovery & Search',
    ScreenView.workerProfile: '14. Artisan Profile',
    ScreenView.videoUpload: '15. Creator Reel Upload',
    ScreenView.marketplaceItemDetail: '16. Marketplace Item Detail',
    ScreenView.pickupPass: '17. QR Pickup Pass',
    ScreenView.gearLocker: "18. Buyer's Gear Locker",
    ScreenView.tradeCompletedReview: '19. Trade Complete & Review',
  };

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final settings = AppSettings();
    if (settings.isLoggedIn) {
      _currentScreen = ScreenView.facebookHome;
    } else if (settings.hasSeenOnboarding) {
      _currentScreen = ScreenView.auth;
    } else {
      _currentScreen = ScreenView.onboardingSlider;
    }
    if (_chatRepo.conversations.isNotEmpty) {
      _selectedConversation = _chatRepo.conversations.first;
    }
    // Wake Render server, announce online presence & grab device GPS in parallel immediately on startup
    WidgetsBinding.instance.addPostFrameCallback((_) {
      MobileApiService().warmUpServer();
      _sendPresence(true);
      _requestAndPromptDeviceLocation();
    });
    _presenceTimer = Timer.periodic(const Duration(seconds: 25), (_) {
      if (_isAppForeground && AppSettings().isLoggedIn) {
        _sendPresence(true);
      }
    });
    _gpsSyncTimer = Timer.periodic(const Duration(seconds: 45), (_) {
      if (AppSettings().isLoggedIn) {
        AppSettings().captureDeviceGpsLocation();
      }
    });
    _incomingCallTimer = Timer.periodic(const Duration(seconds: 3), (_) async {
      final s = AppSettings();
      if (!s.isLoggedIn || s.userEmail.isEmpty) return;
      if (_currentScreen != ScreenView.videoCall) {
        final incoming = await MobileApiService().checkIncomingCall(s.userEmail);
        if (!mounted) return;
        if (incoming != null) {
          if (_ringingIncomingCall?['id'] != incoming['id']) {
            setState(() => _ringingIncomingCall = incoming);
            CallRingtoneService().playIncomingRingtone();
            LocalNotificationService().showIncomingCall(
              callerName: (incoming['caller_name'] ?? 'LocalFix User').toString(),
              isVideo: incoming['is_video'] == true,
            );
          }
        } else if (_ringingIncomingCall != null) {
          setState(() => _ringingIncomingCall = null);
          CallRingtoneService().stop();
          LocalNotificationService().cancelIncomingCall();
        }
      }
      _pollCycle++;
      final results = await Future.wait([
        MobileApiService().fetchUnreadChatCount(s.userEmail),
        MobileApiService().fetchNotifications(s.userEmail, isForeground: _isAppForeground),
        if (_pollCycle % 3 == 1) MobileApiService().fetchLiveStreams(viewerEmail: s.userEmail),
      ]);
      final unreadMsg = results[0] as int;
      final notifData = results[1] as Map<String, dynamic>;
      final liveCount = results.length > 2 ? (results[2] as List).length : _activeLiveCount;
      final unreadNotif = (notifData['unread_count'] as num?)?.toInt() ?? 0;
      if (mounted && (unreadMsg != _unreadMessagesCount || unreadNotif != _unreadNotificationsCount || liveCount != _activeLiveCount)) {
        if (unreadMsg > _unreadMessagesCount) {
          LocalNotificationService().show(
            title: 'New LocalFix Message',
            body: 'You have $unreadMsg unread message(s) in LocalFix Chat.',
          );
        } else if (unreadNotif > _unreadNotificationsCount) {
          final list = (notifData['notifications'] as List?) ?? const [];
          final first = list.isNotEmpty && list.first is Map ? list.first as Map : null;
          LocalNotificationService().show(
            title: (first?['title'] ?? 'LocalFix Alert').toString(),
            body: (first?['body'] ?? 'You have $unreadNotif new notification(s).').toString(),
          );
          if (first != null && (first['notif_type'] ?? '').toString() == 'live') {
            final nid = (first['id'] as num?)?.toInt() ?? 0;
            if (nid != _lastShownLiveNotifId && _currentScreen != ScreenView.liveStream) {
              _lastShownLiveNotifId = nid;
              _liveBannerTimer?.cancel();
              _liveAlertBanner = Map<String, dynamic>.from(first);
              _liveBannerTimer = Timer(const Duration(seconds: 10), () {
                if (mounted) setState(() => _liveAlertBanner = null);
              });
            }
          }
        }
        setState(() {
          _unreadMessagesCount = unreadMsg;
          _unreadNotificationsCount = unreadNotif;
          _activeLiveCount = liveCount;
        });
      }
    });
  }

  Future<void> _refreshUnreadBadgesNow() async {
    final email = AppSettings().userEmail;
    if (email.isEmpty) return;
    final unreadMsg = await MobileApiService().fetchUnreadChatCount(email);
    final notifData = await MobileApiService().fetchNotifications(email);
    final unreadNotif = (notifData['unread_count'] as num?)?.toInt() ?? 0;
    if (mounted) {
      setState(() {
        _unreadMessagesCount = unreadMsg;
        _unreadNotificationsCount = unreadNotif;
      });
    }
  }

  void _sendPresence(bool isOnline) {
    final s = AppSettings();
    if (!s.isLoggedIn || s.userEmail.isEmpty) return;
    MobileApiService().updatePresence(email: s.userEmail, isOnline: isOnline);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _isAppForeground = true;
      _sendPresence(true);
      // Automatically re-grab exact GPS right after user turns on Location in Android Settings
      AppSettings().captureDeviceGpsLocation();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached ||
        state == AppLifecycleState.hidden) {
      _isAppForeground = false;
      _sendPresence(false);
    }
  }

  Future<void> _requestAndPromptDeviceLocation() async {
    final s = AppSettings();
    final ok = await s.captureDeviceGpsLocation();
    if (!mounted || ok) return;
    if ((s.locationServiceDisabled || s.locationPermissionDenied) && !_locationDialogOpen) {
      _locationDialogOpen = true;
      final isDark = s.isDarkMode;
      await showDialog<void>(
        context: context,
        barrierDismissible: true,
        builder: (ctx) => AlertDialog(
          backgroundColor: AppColors.cardBg(isDark),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
          title: Row(
            children: [
              const Icon(Icons.location_on_rounded, color: AppColors.primaryAccent, size: 24),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Turn On Device Location',
                  style: TextStyle(
                    color: AppColors.textPrimaryCol(isDark),
                    fontSize: 16.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          content: Text(
            s.locationServiceDisabled
                ? 'Your phone GPS/Location is currently turned OFF. Turn on Location so LocalFix can automatically grab your exact location worldwide.'
                : 'Please allow LocalFix to access your device GPS location so your exact place is automatically detected.',
            style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 13.5, height: 1.4),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text('Later', style: TextStyle(color: AppColors.textSecondaryCol(isDark))),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              onPressed: () async {
                Navigator.pop(ctx);
                await AppSettings().captureDeviceGpsLocation(openSettingsIfOff: true);
              },
              child: const Text('Turn On Location', style: TextStyle(fontWeight: FontWeight.w800)),
            ),
          ],
        ),
      );
      _locationDialogOpen = false;
    }
  }

  @override
  void dispose() {
    _sendPresence(false);
    WidgetsBinding.instance.removeObserver(this);
    _gpsSyncTimer?.cancel();
    _presenceTimer?.cancel();
    _incomingCallTimer?.cancel();
    _liveBannerTimer?.cancel();
    super.dispose();
  }

  bool _isTrackingBookedArtisan = false;
  final List<ScreenView> _screenHistory = [];
  DateTime? _lastBackPressAt;

  void _navigateTo(ScreenView screen) {
    if (_currentScreen != screen &&
        _currentScreen != ScreenView.onboardingSlider &&
        _currentScreen != ScreenView.auth) {
      _screenHistory.add(_currentScreen);
      if (_screenHistory.length > 20) _screenHistory.removeAt(0);
    }
    setState(() {
      _currentScreen = screen;
      _showSwitcherModal = false;
      if (screen == ScreenView.facebookHome) _activeTabIndex = 0;
      if (screen == ScreenView.videoFeed) _activeTabIndex = 1;
      if (screen == ScreenView.artisanLocationTracker) _activeTabIndex = 2;
      if (screen == ScreenView.marketplace) _activeTabIndex = 3;
      if (screen == ScreenView.escrowNotifications) _activeTabIndex = 4;
      if (screen == ScreenView.menu) _activeTabIndex = 5;
    });
  }

  void _switchTab(int index) {
    final target = switch (index) {
      0 => ScreenView.facebookHome,
      1 => ScreenView.videoFeed,
      2 => ScreenView.artisanLocationTracker,
      3 => ScreenView.marketplace,
      4 => ScreenView.escrowNotifications,
      _ => ScreenView.menu,
    };
    if (_currentScreen != target) {
      _screenHistory.add(_currentScreen);
      if (_screenHistory.length > 20) _screenHistory.removeAt(0);
    }
    setState(() {
      _activeTabIndex = index;
      _currentScreen = target;
    });
  }

  void _openChatWithUser(ChatUser user) {
    final conv = _chatRepo.getOrCreateConversation(user);
    if (_currentScreen != ScreenView.chatDetail) {
      _screenHistory.add(_currentScreen);
      if (_screenHistory.length > 20) _screenHistory.removeAt(0);
    }
    setState(() {
      _selectedConversation = conv;
      _currentScreen = ScreenView.chatDetail;
    });
  }

  void _handleSystemBack() {
    if (_showSwitcherModal) {
      setState(() => _showSwitcherModal = false);
      return;
    }
    if (_screenHistory.isNotEmpty) {
      final prev = _screenHistory.removeLast();
      setState(() {
        _currentScreen = prev;
        if (prev == ScreenView.facebookHome) _activeTabIndex = 0;
        if (prev == ScreenView.videoFeed) _activeTabIndex = 1;
        if (prev == ScreenView.artisanLocationTracker) _activeTabIndex = 2;
        if (prev == ScreenView.marketplace) _activeTabIndex = 3;
        if (prev == ScreenView.escrowNotifications) _activeTabIndex = 4;
        if (prev == ScreenView.menu) _activeTabIndex = 5;
      });
      return;
    }
    if (_currentScreen != ScreenView.facebookHome &&
        _currentScreen != ScreenView.onboardingSlider &&
        _currentScreen != ScreenView.auth) {
      setState(() {
        _currentScreen = ScreenView.facebookHome;
        _activeTabIndex = 0;
      });
      return;
    }
    final now = DateTime.now();
    if (_lastBackPressAt != null && now.difference(_lastBackPressAt!).inSeconds < 2) {
      SystemNavigator.pop();
      return;
    }
    _lastBackPressAt = now;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Press back again to exit LocalFix'),
        duration: Duration(seconds: 2),
        backgroundColor: AppColors.primary,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Listen directly to AppSettings so Dark/Light mode flips IMMEDIATELY on the current page!
    return ListenableBuilder(
      listenable: AppSettings(),
      builder: (context, _) {
        final bool isMainTab = _currentScreen == ScreenView.facebookHome ||
            _currentScreen == ScreenView.videoFeed ||
            _currentScreen == ScreenView.artisanLocationTracker ||
            _currentScreen == ScreenView.marketplace ||
            _currentScreen == ScreenView.escrowNotifications ||
            _currentScreen == ScreenView.menu;

        final isDark = AppSettings().isDarkMode;

        return PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) _handleSystemBack();
          },
          child: Scaffold(
          backgroundColor: AppColors.scaffoldBg(isDark),
          body: Stack(
            children: [
              Column(
                children: [
                  // 1. LocalFix Purple & White Top Navigation Header
                  if (isMainTab) _buildFacebookTopHeader(isDark),

                  // 2. Active Screen Content
                  Expanded(
                    child: _buildCurrentScreen(),
                  ),
                ],
              ),

              // Clean Developer Switcher Modal (Opened from Menu tab, NOT floating over feed!)
              if (_showSwitcherModal) _buildQuickSwitcherModal(),

              // Real-Time Incoming Audio / Video Call Banner (Anywhere in the App!)
              if (_ringingIncomingCall != null && _currentScreen != ScreenView.videoCall)
                _buildIncomingCallBanner(_ringingIncomingCall!),

              // Real-Time Floating LIVE Stream Notification Banner (1-tap Watch Live!)
              if (_liveAlertBanner != null && _currentScreen != ScreenView.liveStream && _ringingIncomingCall == null)
                Positioned(
                  top: MediaQuery.of(context).padding.top + 10,
                  left: 14,
                  right: 14,
                  child: Material(
                    color: Colors.transparent,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(colors: [Color(0xFFDC2626), Color(0xFF2196F3)]),
                        borderRadius: BorderRadius.circular(18),
                        boxShadow: [
                          BoxShadow(color: Colors.redAccent.withValues(alpha: 0.45), blurRadius: 18, offset: const Offset(0, 6)),
                        ],
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.sensors_rounded, color: Colors.white, size: 26),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  (_liveAlertBanner!['title'] ?? 'Someone is LIVE now!').toString(),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w900),
                                ),
                                Text(
                                  (_liveAlertBanner!['body'] ?? 'Tap to watch live!').toString(),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(color: Colors.white70, fontSize: 11.5),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: Colors.redAccent,
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              minimumSize: Size.zero,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                            ),
                            onPressed: () {
                              final sid = int.tryParse((_liveAlertBanner!['ref_id'] ?? '').toString());
                              setState(() {
                                _liveAlertBanner = null;
                                _initialLiveStreamId = sid;
                                _currentScreen = ScreenView.liveStream;
                              });
                            },
                            child: const Text('Watch', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w900)),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
          // 3. 6-Icon Bottom Navigation Bar (Light/Dark aware)
          bottomNavigationBar: isMainTab ? _buildFacebookBottomNavBar(isDark) : null,
        ),
        );
      },
    );
  }

  /// LocalFix Top Header — Exact Facebook Mobile Layout:
  /// Left: [Logo + LocalFix] wordmark with clean breathing room
  /// Right: ONLY 3 crisp circular buttons: [+] Create/Live/AI, [🔍] Search, [💬] Messenger
  /// (Dark/Light toggle, AI, Live, Escrow & Settings live cleanly inside the ☰ Menu tab)
  Widget _buildFacebookTopHeader(bool isDark) {
    return Container(
      color: AppColors.cardBg(isDark),
      padding: EdgeInsets.fromLTRB(14, MediaQuery.of(context).padding.top + 8, 14, 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // Left: Hamburger Menu [☰] BEFORE Logo + LocalFix Wordmark
          Expanded(
            child: Row(
              children: [
                GestureDetector(
                  onTap: () => _switchTab(5),
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: AppColors.inputBg(isDark),
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: Icon(Icons.menu_rounded, color: AppColors.iconCol(isDark), size: 21),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: GestureDetector(
                    onTap: () => _switchTab(0),
                    child: LocalFixLogo(
                      size: 42,
                      showWordmark: false,
                      isDark: isDark,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Right: Exact Facebook 3-circle cluster: [+], [🔍], [💬]
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // [+] Quick Create Sheet (Upload Video / Go Live / AI Concierge)
              GestureDetector(
                onTap: () => _openQuickCreateSheet(isDark),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: AppColors.inputBg(isDark),
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: Icon(Icons.add_rounded, color: AppColors.iconCol(isDark), size: 22),
                      ),
                    ),
                    if (_activeLiveCount > 0)
                      Positioned(
                        top: -2,
                        right: -2,
                        child: Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: Colors.redAccent,
                            shape: BoxShape.circle,
                            border: Border.all(color: AppColors.cardBg(isDark), width: 1.5),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              // [🔍] Global Search
              _buildTopIconButton(
                icon: Icons.search_rounded,
                isDark: isDark,
                onTap: () => GlobalSearchSheet.show(
                  context,
                  onMessageUser: _openChatWithUser,
                ),
              ),
              const SizedBox(width: 8),
              // [💬] Messenger with unread badge
              GestureDetector(
                onTap: () => _navigateTo(ScreenView.chatMessenger),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: AppColors.inputBg(isDark),
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: Icon(Icons.chat_bubble_rounded, color: AppColors.iconCol(isDark), size: 19),
                      ),
                    ),
                    if (_unreadMessagesCount > 0)
                      Positioned(
                        top: -4,
                        right: -4,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                          decoration: BoxDecoration(
                            color: AppColors.fbLoveRed,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: AppColors.cardBg(isDark), width: 1.5),
                          ),
                          child: Text(
                            _unreadMessagesCount > 9 ? '9+' : '$_unreadMessagesCount',
                            style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Facebook-style [+] Create Sheet (keeps the top bar ultra-clean while keeping Live, Video & AI 1 tap away)
  void _openQuickCreateSheet(bool isDark) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.cardBg(isDark),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(color: AppColors.dividerCol(isDark), borderRadius: BorderRadius.circular(4)),
              ),
              const SizedBox(height: 12),
              ListTile(
                leading: CircleAvatar(
                  backgroundColor: AppColors.primary.withValues(alpha: 0.16),
                  child: const Icon(Icons.video_call_rounded, color: AppColors.primary),
                ),
                title: Text('Upload Video / Post', style: TextStyle(color: AppColors.textPrimaryCol(isDark), fontWeight: FontWeight.w800)),
                subtitle: Text('Share a repair reel or fix photo', style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 12)),
                onTap: () {
                  Navigator.pop(ctx);
                  _navigateTo(ScreenView.videoUpload);
                },
              ),
              ListTile(
                leading: CircleAvatar(
                  backgroundColor: Colors.redAccent.withValues(alpha: 0.16),
                  child: const Icon(Icons.sensors_rounded, color: Colors.redAccent),
                ),
                title: Row(
                  children: [
                    Text('Go Live / Live Hub', style: TextStyle(color: AppColors.textPrimaryCol(isDark), fontWeight: FontWeight.w800)),
                    if (_activeLiveCount > 0) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(color: Colors.redAccent, borderRadius: BorderRadius.circular(10)),
                        child: Text('$_activeLiveCount LIVE', style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w900)),
                      ),
                    ],
                  ],
                ),
                subtitle: Text('Broadcast live, battles & voice rooms', style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 12)),
                onTap: () {
                  Navigator.pop(ctx);
                  _navigateTo(ScreenView.liveStream);
                },
              ),
              ListTile(
                leading: CircleAvatar(
                  backgroundColor: AppColors.fbOrange.withValues(alpha: 0.16),
                  child: const Icon(Icons.auto_awesome_rounded, color: AppColors.fbOrange),
                ),
                title: Text('LocalFix AI Assistant', style: TextStyle(color: AppColors.textPrimaryCol(isDark), fontWeight: FontWeight.w800)),
                subtitle: Text('Instant repair help & app guide', style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 12)),
                onTap: () {
                  Navigator.pop(ctx);
                  _navigateTo(ScreenView.localFixAi);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTopIconButton({required IconData icon, required bool isDark, required VoidCallback onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: AppColors.inputBg(isDark),
          shape: BoxShape.circle,
        ),
        child: Center(
          child: Icon(icon, color: AppColors.iconCol(isDark), size: 20),
        ),
      ),
    );
  }

  Widget _buildFacebookBottomNavBar(bool isDark) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.cardBg(isDark),
        border: Border(
          top: BorderSide(color: AppColors.dividerCol(isDark), width: 0.7),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            _buildBottomNavItem(
              index: 0,
              icon: _activeTabIndex == 0 ? Icons.home_filled : Icons.home_outlined,
              label: AppSettings().t('home'),
              isDark: isDark,
            ),
            _buildBottomNavItem(
              index: 1,
              icon: _activeTabIndex == 1 ? Icons.smart_display : Icons.smart_display_outlined,
              label: AppSettings().t('watch'),
              isDark: isDark,
            ),
            _buildBottomNavItem(
              index: 2,
              icon: _activeTabIndex == 2 ? Icons.people_alt : Icons.people_alt_outlined,
              label: AppSettings().t('nearby'),
              isDark: isDark,
            ),
            _buildBottomNavItem(
              index: 3,
              icon: _activeTabIndex == 3 ? Icons.storefront : Icons.storefront_outlined,
              label: AppSettings().t('market'),
              isDark: isDark,
            ),
            _buildBottomNavItem(
              index: 4,
              icon: _activeTabIndex == 4 ? Icons.notifications : Icons.notifications_none_rounded,
              label: AppSettings().t('alerts'),
              badgeText: _unreadNotificationsCount > 0
                  ? (_unreadNotificationsCount > 9 ? '9+' : '$_unreadNotificationsCount')
                  : null,
              isDark: isDark,
            ),
            _buildBottomNavItem(
              index: 5,
              icon: Icons.menu_rounded,
              label: AppSettings().t('menu'),
              isDark: isDark,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomNavItem({
    required int index,
    required IconData icon,
    required String label,
    required bool isDark,
    String? badgeText,
  }) {
    final isSelected = _activeTabIndex == index;
    final activeColor = isDark ? const Color(0xFF38BDF8) : AppColors.primary;

    return Expanded(
      child: InkWell(
        onTap: () => _switchTab(index),
        child: Container(
          decoration: BoxDecoration(
            border: Border(
              top: BorderSide(
                color: isSelected ? activeColor : Colors.transparent,
                width: 2.5,
              ),
            ),
          ),
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Icon(
                    icon,
                    color: isSelected ? activeColor : AppColors.textSecondaryCol(isDark),
                    size: 24,
                  ),
                  if (badgeText != null)
                    Positioned(
                      top: -4,
                      right: -6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                        decoration: BoxDecoration(
                          color: AppColors.fbLoveRed,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: AppColors.cardBg(isDark), width: 1.5),
                        ),
                        child: Text(
                          badgeText,
                          style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: isSelected ? activeColor : AppColors.textSecondaryCol(isDark),
                  fontSize: 10,
                  fontWeight: isSelected ? FontWeight.w800 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCurrentScreen() {
    switch (_currentScreen) {
      // 1. 3-Screen Onboarding Flow (Only on first launch before signup/login)
      case ScreenView.onboardingSlider:
        return OnboardingSliderScreen(
          onFinishOnboarding: () {
            AppSettings().markOnboardingSeen();
            _navigateTo(ScreenView.auth);
          },
        );

      // 2. Authentication: Log In & Sign Up with Roles
      case ScreenView.auth:
        return AuthScreen(
          onAuthSuccess: () {
            AppSettings().markOnboardingSeen();
            _sendPresence(true);
            _navigateTo(ScreenView.facebookHome);
            _requestAndPromptDeviceLocation();
          },
          onBack: () {
            if (AppSettings().isLoggedIn) {
              _navigateTo(ScreenView.facebookHome);
            } else if (!AppSettings().hasSeenOnboarding) {
              _navigateTo(ScreenView.onboardingSlider);
            }
          },
        );

      // 3. Tab 0: Facebook Home Feed
      case ScreenView.facebookHome:
        return FacebookFeedScreen(
          onOpenMessenger: () => _navigateTo(ScreenView.chatMessenger),
          onOpenSearch: () => _navigateTo(ScreenView.artisanLocationTracker),
          onOpenCreatePost: () => _navigateTo(ScreenView.videoUpload),
          onOpenArtisanChat: (user) => _openChatWithUser(user),
          onOpenMarketplace: () => _switchTab(3),
          onOpenEscrowVault: () => _switchTab(4),
          onOpenMenu: () => _switchTab(5),
          onOpenVideoCall: () {
            setState(() {
              _callIsVideo = true;
              _currentScreen = ScreenView.videoCall;
            });
          },
        );

      // 4. Tab 1: Facebook Watch / Video Reels
      case ScreenView.videoFeed:
        return ShortVideoFeedScreen(
          currentNavIndex: 1,
          onNavTap: (i) => _switchTab(i),
          onFabTap: () => _navigateTo(ScreenView.videoUpload),
          onBookDirectService: () => _navigateTo(ScreenView.workerProfile),
          onCreatorProfile: () => _navigateTo(ScreenView.workerProfile),
        );

      // 5. Tab 2: Artisans & GPS Location Tracker (Near you worldwide)
      case ScreenView.artisanLocationTracker:
        return LocationTrackerScreen(
          isTrackingBookedArtisan: _isTrackingBookedArtisan,
          onBack: () {
            setState(() => _isTrackingBookedArtisan = false);
            _switchTab(0);
          },
          onChatWithArtisan: (user) => _openChatWithUser(user),
          onCallArtisan: (user) {
            setState(() {
              _callCounterpart = user;
              _activeIncomingCall = null;
              _callIsVideo = false;
              _currentScreen = ScreenView.videoCall;
            });
          },
        );

      // 6. Tab 3: Facebook Marketplace
      case ScreenView.marketplace:
        return FacebookMarketplaceScreen(
          onSelectItem: (item) => _navigateTo(ScreenView.marketplaceItemDetail),
          onOpenSell: () => _navigateTo(ScreenView.videoUpload),
          onChatWithSeller: (seller) => _openChatWithUser(seller),
        );

      // 7. Tab 4: Real Notifications & Escrow Vault
      case ScreenView.escrowNotifications:
        return FacebookEscrowScreen(
          onChatWithArtisan: (user) => _openChatWithUser(user),
          onRaiseDispute: () => _navigateTo(ScreenView.pickupPass),
          onUnreadCountChanged: (count) {
            if (mounted && count != _unreadNotificationsCount) {
              setState(() => _unreadNotificationsCount = count);
            }
          },
          onOpenLiveStream: (streamId) {
            setState(() {
              _initialLiveStreamId = streamId;
              _currentScreen = ScreenView.liveStream;
            });
          },
        );

      // 8. Tab 5: Menu & Profile
      case ScreenView.menu:
        return FacebookMenuScreen(
          onOpenProfile: () => _navigateTo(ScreenView.globalProfileSettings),
          onOpenMap: () => _navigateTo(ScreenView.artisanLocationTracker),
          onOpenMessenger: () => _navigateTo(ScreenView.chatMessenger),
          onOpenMarketplace: () => _switchTab(3),
          onOpenEscrowVault: () => _switchTab(4),
          onOpenVideoFeed: () => _switchTab(1),
          onOpenAiConcierge: () => _navigateTo(ScreenView.localFixAi),
          onOpenGearLocker: () => _navigateTo(ScreenView.gearLocker),
          onOpenSupport: () => _navigateTo(ScreenView.tradeCompletedReview),
          onOpenLanguageCurrency: () => _navigateTo(ScreenView.globalProfileSettings),
          onOpenScreenSwitcher: () => setState(() => _showSwitcherModal = true),
          onOpenAuth: () {
            _sendPresence(false);
            AppSettings().logout();
            _navigateTo(ScreenView.auth);
          },
        );

      case ScreenView.globalProfileSettings:
        return GlobalProfileSettingsScreen(
          onBack: () => _switchTab(5),
          onSignOut: () {
            _sendPresence(false);
            AppSettings().logout();
            _navigateTo(ScreenView.auth);
          },
        );

      case ScreenView.chatMessenger:
        return ChatMessengerScreen(
          onBack: () {
            _switchTab(0);
            _refreshUnreadBadgesNow();
          },
          onSelectConversation: (conv) {
            setState(() {
              _selectedConversation = conv;
              _currentScreen = ScreenView.chatDetail;
            });
          },
          onStartChatWithUser: (user) => _openChatWithUser(user),
        );

      case ScreenView.chatDetail:
        final activeConv = _selectedConversation ??
            (_chatRepo.conversations.isNotEmpty ? _chatRepo.conversations.first : null);
        if (activeConv == null) {
          return ChatMessengerScreen(
            onBack: () => _switchTab(0),
            onSelectConversation: (conv) {
              setState(() {
                _selectedConversation = conv;
                _currentScreen = ScreenView.chatDetail;
              });
            },
            onStartChatWithUser: (user) => _openChatWithUser(user),
          );
        }
        return ChatDetailScreen(
          conversation: activeConv,
          onBack: () {
            _navigateTo(ScreenView.chatMessenger);
            _refreshUnreadBadgesNow();
          },
          onStartVoiceCall: () {
            setState(() {
              _callCounterpart = activeConv.counterpart;
              _activeIncomingCall = null;
              _callIsVideo = false;
              _currentScreen = ScreenView.videoCall;
            });
          },
          onStartVideoCall: () {
            setState(() {
              _callCounterpart = activeConv.counterpart;
              _activeIncomingCall = null;
              _callIsVideo = true;
              _currentScreen = ScreenView.videoCall;
            });
          },
        );

      case ScreenView.videoCall:
        final counterpart = _callCounterpart ??
            _selectedConversation?.counterpart ??
            (_chatRepo.activeArtisans.isNotEmpty
                ? _chatRepo.activeArtisans.first
                : const ChatUser(
                    id: 'localfix-support',
                    name: 'LocalFix Video Consult',
                    email: 'support@localfix.com',
                    role: 'Live Diagnostics',
                    avatar: 'assets/images/logo_pro.png',
                  ));
        return ActiveVideoCallScreen(
          counterpart: counterpart,
          isVideo: _callIsVideo,
          incomingCall: _activeIncomingCall,
          onEndCall: () {
            setState(() {
              _activeIncomingCall = null;
              _ringingIncomingCall = null;
            });
            _navigateTo(ScreenView.chatMessenger);
          },
        );

      case ScreenView.localFixAi:
        return LocalFixAiScreen(
          onBack: () => _switchTab(0),
        );

      case ScreenView.liveStream:
        return LiveStreamHubScreen(
          initialStreamId: _initialLiveStreamId,
          onBack: () {
            setState(() => _initialLiveStreamId = null);
            _switchTab(0);
          },
        );

      case ScreenView.mapDiscovery:
        return MapDiscoveryScreen(
          currentNavIndex: 1,
          onNavTap: (i) => _switchTab(i),
          onFabTap: () => _navigateTo(ScreenView.videoUpload),
          onProviderBook: () => _navigateTo(ScreenView.workerProfile),
          onProviderMessage: () => _navigateTo(ScreenView.chatMessenger),
          onSelectNearbyWorker: (id) => _navigateTo(ScreenView.workerProfile),
        );

      case ScreenView.workerProfile:
        return WorkerProfileScreen(
          onBack: () => _switchTab(0),
          onChat: () => _navigateTo(ScreenView.chatMessenger),
          onBookQuote: () {
            setState(() => _isTrackingBookedArtisan = true);
            _navigateTo(ScreenView.artisanLocationTracker);
          },
        );

      case ScreenView.videoUpload:
        return VideoUploadScreen(
          onBack: () => _switchTab(0),
          onPublish: () => _switchTab(0),
        );

      case ScreenView.marketplaceItemDetail:
        return MarketplaceItemDetailScreen(
          onBack: () => _switchTab(3),
          onArrangePickup: () => _navigateTo(ScreenView.pickupPass),
        );

      case ScreenView.pickupPass:
        return PickupPassScreen(
          onBack: () => _switchTab(4),
          onCompleteTrade: () => _navigateTo(ScreenView.tradeCompletedReview),
          onChatWithSeller: () => _navigateTo(ScreenView.chatMessenger),
        );

      case ScreenView.gearLocker:
        return GearLockerScreen(
          onBack: () => _switchTab(5),
          onNavigateToMarketplace: () => _switchTab(3),
        );

      case ScreenView.tradeCompletedReview:
        return TradeCompletedReviewScreen(
          onBackToHome: () => _switchTab(0),
          onGoToGearLocker: () => _navigateTo(ScreenView.gearLocker),
        );

      case ScreenView.welcome:
        return WelcomeScreen(
          onGetStarted: () => _switchTab(0),
          onSignIn: () => _switchTab(0),
        );
    }
  }

  Widget _buildQuickSwitcherModal() {
    return Positioned(
      top: MediaQuery.of(context).padding.top + 20,
      left: 16,
      right: 16,
      bottom: 40,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: AppColors.fbBlue.withOpacity(0.6), width: 1.5),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.4),
              blurRadius: 28,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: const BoxDecoration(
                  color: AppColors.fbBlue,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.dashboard_rounded, color: Colors.white, size: 18),
                        SizedBox(width: 8),
                        Text(
                          'LocalFix Mobile Suite (19 Screens)',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    GestureDetector(
                      onTap: () => setState(() => _showSwitcherModal = false),
                      child: const Icon(Icons.close_rounded, color: Colors.white, size: 22),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  itemCount: _screenTitles.length,
                  separatorBuilder: (context, index) => const Divider(
                    color: AppColors.fbLightDivider,
                    height: 1,
                    indent: 16,
                    endIndent: 16,
                  ),
                  itemBuilder: (context, index) {
                    final screen = _screenTitles.keys.elementAt(index);
                    final title = _screenTitles[screen]!;
                    final isSelected = screen == _currentScreen;

                    return ListTile(
                      dense: true,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 2),
                      leading: Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: isSelected ? AppColors.fbBlue : AppColors.fbLightInput,
                          shape: BoxShape.circle,
                        ),
                        child: Center(
                          child: Text(
                            '${index + 1}',
                            style: TextStyle(
                              color: isSelected ? Colors.white : AppColors.fbLightTextSecondary,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                      title: Text(
                        title,
                        style: TextStyle(
                          color: isSelected ? AppColors.fbBlue : AppColors.fbLightTextPrimary,
                          fontSize: 13,
                          fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                        ),
                      ),
                      trailing: isSelected
                          ? const Icon(Icons.check_circle_rounded, color: AppColors.fbGreen, size: 18)
                          : const Icon(Icons.chevron_right, color: AppColors.fbLightTextSecondary, size: 16),
                      onTap: () => _navigateTo(screen),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildIncomingCallBanner(Map<String, dynamic> call) {
    final callerName = (call['caller_name'] ?? 'LocalFix User').toString();
    final callerEmail = (call['caller_email'] ?? '').toString();
    final callerAvatar = (call['caller_avatar'] ?? '').toString();
    final isVideo = call['is_video'] == true;
    final callId = (call['id'] as num?)?.toInt();

    return Positioned(
      top: MediaQuery.of(context).padding.top + 10,
      left: 12,
      right: 12,
      child: Material(
        color: Colors.transparent,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF1B212E), Color(0xFF1580D8)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: AppColors.primaryAccent, width: 1.5),
            boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 18, offset: Offset(0, 8))],
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: AppColors.primary,
                child: Text(
                  callerName.isNotEmpty ? callerName[0].toUpperCase() : 'U',
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      callerName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white, fontSize: 14.5, fontWeight: FontWeight.w800),
                    ),
                    Text(
                      isVideo ? 'Incoming Live Video Call...' : 'Incoming Live Voice Call...',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Color(0xFF6EE7B7), fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: () {
                  CallRingtoneService().stop();
                  LocalNotificationService().cancelIncomingCall();
                  if (callId != null) {
                    MobileApiService().endCall(callId, status: 'rejected');
                  }
                  setState(() => _ringingIncomingCall = null);
                },
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: const BoxDecoration(color: Color(0xFFEF4444), shape: BoxShape.circle),
                  child: const Icon(Icons.call_end_rounded, color: Colors.white, size: 20),
                ),
              ),
              const SizedBox(width: 10),
              GestureDetector(
                onTap: () {
                  CallRingtoneService().stop();
                  LocalNotificationService().cancelIncomingCall();
                  setState(() {
                    _callCounterpart = ChatUser(
                      id: callerEmail,
                      name: callerName,
                      email: callerEmail,
                      role: 'LocalFix Member',
                      avatar: callerAvatar.isNotEmpty ? callerAvatar : null,
                    );
                    _callIsVideo = isVideo;
                    _activeIncomingCall = call;
                    _ringingIncomingCall = null;
                    _currentScreen = ScreenView.videoCall;
                  });
                },
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: const BoxDecoration(color: Color(0xFF10B981), shape: BoxShape.circle),
                  child: Icon(isVideo ? Icons.videocam_rounded : Icons.call_rounded, color: Colors.white, size: 20),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
