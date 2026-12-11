import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/localization/app_settings.dart';
import '../../../core/services/api_service.dart';
import '../../../core/widgets/app_image.dart';
import '../../../core/widgets/user_profile_sheet.dart';
import '../../chat/models/chat_model.dart';

class FacebookMarketplaceItem {
  final String id;
  final int? serverId;
  final String title;
  final String description;
  final double priceUsd;
  final String listingType; // 'sale' | 'rent'
  final String rentUnit; // 'hour' | 'day' | 'week'
  final double depositUsd;
  final String location;
  final String imageUrl;
  final String category;
  final String condition;
  final ChatUser seller;

  const FacebookMarketplaceItem({
    required this.id,
    this.serverId,
    required this.title,
    this.description = '',
    required this.priceUsd,
    this.listingType = 'sale',
    this.rentUnit = 'day',
    this.depositUsd = 0,
    required this.location,
    required this.imageUrl,
    required this.category,
    required this.condition,
    required this.seller,
  });

  bool get isRent => listingType == 'rent';

  factory FacebookMarketplaceItem.fromServerJson(Map<String, dynamic> j) {
    final sellerEmail = (j['seller_email'] ?? '').toString();
    final sellerAvatar = (j['seller_avatar'] ?? '').toString();
    return FacebookMarketplaceItem(
      id: 'srv_${j['id']}',
      serverId: (j['id'] as num?)?.toInt(),
      title: (j['title'] ?? '').toString(),
      description: (j['description'] ?? '').toString(),
      priceUsd: (j['price_usd'] as num?)?.toDouble() ?? 0,
      listingType: (j['listing_type'] ?? 'sale').toString(),
      rentUnit: (j['rent_unit'] ?? 'day').toString(),
      depositUsd: (j['deposit_usd'] as num?)?.toDouble() ?? 0,
      location: (j['location'] ?? 'Global').toString(),
      imageUrl: (j['image_url'] ?? '').toString(),
      category: (j['category'] ?? 'Power Tools').toString(),
      condition: (j['condition'] ?? 'Good').toString(),
      seller: ChatUser(
        id: sellerEmail,
        name: (j['seller_name'] ?? sellerEmail.split('@').first).toString(),
        email: sellerEmail,
        role: (j['seller_trade'] ?? j['seller_role'] ?? 'Member').toString(),
        accountRole: (j['seller_role'] ?? 'Customer').toString(),
        avatar: sellerAvatar.isNotEmpty ? sellerAvatar : null,
        isVerified: j['seller_is_verified'] == true,
        isCompanyVerified: j['seller_is_company'] == true,
        isOnline: j['seller_is_online'] == true,
        lastSeenAt: j['seller_last_seen_at']?.toString(),
      ),
    );
  }
}

/// Real Database-Backed LocalFix Marketplace:
/// - Buy, Sell & Rent Tools, Generators, Solar Kits, Ladders & Equipment
/// - Option A + C: Everyone can post (up to 2 active items unverified); Verified Profiles get Unlimited listings, Verified Seller badge & Top Placement!
/// - Renters: Filter by "For Rent", view hourly/daily/weekly rates + refundable Escrow deposit, and submit rental requests!
class FacebookMarketplaceScreen extends StatefulWidget {
  final Function(FacebookMarketplaceItem item) onSelectItem;
  final VoidCallback onOpenSell;
  final Function(ChatUser seller) onChatWithSeller;

  const FacebookMarketplaceScreen({
    super.key,
    required this.onSelectItem,
    required this.onOpenSell,
    required this.onChatWithSeller,
  });

  @override
  State<FacebookMarketplaceScreen> createState() => _FacebookMarketplaceScreenState();
}

class _FacebookMarketplaceScreenState extends State<FacebookMarketplaceScreen> {
  final AppSettings _settings = AppSettings();
  final ImagePicker _picker = ImagePicker();
  final TextEditingController _searchController = TextEditingController();

  String _listingMode = 'all'; // 'all' | 'sale' | 'rent'
  String _selectedCategory = 'All';
  String _searchQuery = '';
  bool _isLoading = true;
  List<FacebookMarketplaceItem> _serverItems = [];

  final List<String> _categories = const [
    'All',
    'Power Tools',
    'Generators',
    'Solar & Inverters',
    'Ladders & Scaffolding',
    'Plumbing',
    'Spare Parts',
  ];

  late final List<FacebookMarketplaceItem> _starterItems;

  @override
  void initState() {
    super.initState();
    const verifiedVendor = ChatUser(
      id: 'localfix-store',
      name: 'LocalFix Verified Store',
      email: 'support@localfix.com',
      role: 'Verified Equipment Supplier',
      avatar: 'assets/images/logo_pro.png',
      isVerified: true,
      isCompanyVerified: true,
    );
    _starterItems = const [
      FacebookMarketplaceItem(
        id: 'item-1',
        title: 'Felicity Solar 5kVA Hybrid Inverter 48V',
        priceUsd: 285.0,
        listingType: 'sale',
        location: 'Global Delivery',
        imageUrl: 'assets/images/solar_work.jpg',
        category: 'Solar & Inverters',
        condition: 'New in Box',
        seller: verifiedVendor,
      ),
      FacebookMarketplaceItem(
        id: 'item-rent-1',
        title: 'Heavy-Duty 10kVA Soundproof Generator (Rent)',
        priceUsd: 25.0,
        listingType: 'rent',
        rentUnit: 'day',
        depositUsd: 60.0,
        location: 'Same-Day Pickup',
        imageUrl: 'assets/images/tech_work.jpg',
        category: 'Generators',
        condition: 'Well Maintained',
        seller: verifiedVendor,
      ),
      FacebookMarketplaceItem(
        id: 'item-2',
        title: 'DeWalt 20V Max Brushless Cordless Drill Kit',
        priceUsd: 65.0,
        listingType: 'sale',
        location: 'Global Delivery',
        imageUrl: 'assets/images/electrician_work.jpg',
        category: 'Power Tools',
        condition: 'Like New',
        seller: verifiedVendor,
      ),
      FacebookMarketplaceItem(
        id: 'item-rent-2',
        title: 'Industrial Welding Machine & Safety Kit (Rent)',
        priceUsd: 15.0,
        listingType: 'rent',
        rentUnit: 'day',
        depositUsd: 35.0,
        location: 'Local Pickup',
        imageUrl: 'assets/images/welder_work.jpg',
        category: 'Power Tools',
        condition: 'Pro Grade',
        seller: verifiedVendor,
      ),
    ];

    if (MobileApiService().cachedMarketplaceListings.isNotEmpty) {
      _serverItems = MobileApiService()
          .cachedMarketplaceListings
          .map(FacebookMarketplaceItem.fromServerJson)
          .toList();
      _isLoading = false;
    }
    _loadListings(showSpinner: _serverItems.isEmpty);
  }

  Future<void> _loadListings({bool showSpinner = false}) async {
    if (showSpinner && mounted) setState(() => _isLoading = true);
    final raw = await MobileApiService().fetchMarketplaceListings();
    if (!mounted) return;
    setState(() {
      _serverItems = raw.map(FacebookMarketplaceItem.fromServerJson).toList();
      _isLoading = false;
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _openPostListingSheet() {
    final isDark = _settings.isDarkMode;
    final titleCtrl = TextEditingController();
    final priceCtrl = TextEditingController();
    final depositCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    String mode = 'sale'; // 'sale' | 'rent'
    String rentUnit = 'day';
    String category = 'Power Tools';
    String condition = 'New';
    String? uploadedImageUrl;
    bool uploading = false;
    bool submitting = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.cardBg(isDark),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final isVerified = _settings.isVerified || _settings.isCompanyVerified;
          return Padding(
            padding: EdgeInsets.fromLTRB(16, 14, 16, MediaQuery.of(ctx).viewInsets.bottom + 18),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(color: AppColors.dividerCol(isDark), borderRadius: BorderRadius.circular(4)),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      const Icon(Icons.storefront_rounded, color: AppColors.primaryAccent, size: 22),
                      const SizedBox(width: 8),
                      Text(
                        'Post on LocalFix Marketplace',
                        style: TextStyle(color: AppColors.textPrimaryCol(isDark), fontSize: 16.5, fontWeight: FontWeight.w900),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  // Option A + C Verification Priority Banner
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                    decoration: BoxDecoration(
                      color: isVerified
                          ? AppColors.fbGreen.withValues(alpha: 0.14)
                          : AppColors.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: isVerified ? AppColors.fbGreen : AppColors.primaryAccent.withValues(alpha: 0.5),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          isVerified ? Icons.verified_rounded : Icons.shield_outlined,
                          color: isVerified ? AppColors.fbGreen : AppColors.primaryAccent,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            isVerified
                                ? 'Verified Profile: Unlimited listings + Top Verified Seller placement!'
                                : 'Standard Profile: Up to 2 active listings. Verify your profile for unlimited posts & top placement!',
                            style: TextStyle(
                              color: AppColors.textPrimaryCol(isDark),
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 12),

                  // For Sale vs For Rent (Renters) Toggle
                  Row(
                    children: [
                      Expanded(
                        child: GestureDetector(
                          onTap: () => setSheetState(() => mode = 'sale'),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            decoration: BoxDecoration(
                              color: mode == 'sale' ? AppColors.primary : AppColors.inputBg(isDark),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              '🏷️ For Sale',
                              style: TextStyle(
                                color: mode == 'sale' ? Colors.white : AppColors.textPrimaryCol(isDark),
                                fontWeight: FontWeight.w800,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: GestureDetector(
                          onTap: () => setSheetState(() => mode = 'rent'),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            decoration: BoxDecoration(
                              color: mode == 'rent' ? AppColors.fbGreen : AppColors.inputBg(isDark),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              '🔑 For Rent (Renters)',
                              style: TextStyle(
                                color: mode == 'rent' ? Colors.white : AppColors.textPrimaryCol(isDark),
                                fontWeight: FontWeight.w800,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 12),

                  // Photo Picker
                  GestureDetector(
                    onTap: uploading
                        ? null
                        : () async {
                            final picked = await _picker.pickImage(source: ImageSource.gallery, imageQuality: 78, maxWidth: 1200);
                            if (picked == null) return;
                            setSheetState(() => uploading = true);
                            final url = await MobileApiService().uploadMediaFile(picked.path);
                            if (ctx.mounted) {
                              setSheetState(() {
                                uploadedImageUrl = url;
                                uploading = false;
                              });
                            }
                          },
                    child: Container(
                      height: 110,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: AppColors.inputBg(isDark),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppColors.borderCol(isDark)),
                      ),
                      child: uploading
                          ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
                          : (uploadedImageUrl != null && uploadedImageUrl!.isNotEmpty)
                              ? ClipRRect(
                                  borderRadius: BorderRadius.circular(15),
                                  child: Image(image: appImageProvider(uploadedImageUrl!), fit: BoxFit.cover),
                                )
                              : Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(Icons.add_a_photo_rounded, color: AppColors.primaryAccent, size: 28),
                                    const SizedBox(height: 4),
                                    Text(
                                      'Tap to add item photo',
                                      style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 12, fontWeight: FontWeight.w700),
                                    ),
                                  ],
                                ),
                    ),
                  ),

                  const SizedBox(height: 10),
                  TextField(
                    controller: titleCtrl,
                    style: TextStyle(color: AppColors.textPrimaryCol(isDark)),
                    decoration: InputDecoration(
                      labelText: mode == 'rent' ? 'Tool / Equipment to Rent Out' : 'Item Title',
                      filled: true,
                      fillColor: AppColors.inputBg(isDark),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: priceCtrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          style: TextStyle(color: AppColors.textPrimaryCol(isDark)),
                          decoration: InputDecoration(
                            labelText: mode == 'rent'
                                ? 'Rent Rate (${_settings.currentCountry.symbol} ${_settings.currentCountry.currencyCode})'
                                : 'Price (${_settings.currentCountry.symbol} ${_settings.currentCountry.currencyCode})',
                            filled: true,
                            fillColor: AppColors.inputBg(isDark),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                          ),
                        ),
                      ),
                      if (mode == 'rent') ...[
                        const SizedBox(width: 8),
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            value: rentUnit,
                            dropdownColor: AppColors.cardBg(isDark),
                            style: TextStyle(color: AppColors.textPrimaryCol(isDark), fontWeight: FontWeight.w700),
                            decoration: InputDecoration(
                              labelText: 'Per',
                              filled: true,
                              fillColor: AppColors.inputBg(isDark),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                            ),
                            items: const [
                              DropdownMenuItem(value: 'hour', child: Text('Per Hour')),
                              DropdownMenuItem(value: 'day', child: Text('Per Day')),
                              DropdownMenuItem(value: 'week', child: Text('Per Week')),
                            ],
                            onChanged: (v) => setSheetState(() => rentUnit = v ?? 'day'),
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (mode == 'rent') ...[
                    const SizedBox(height: 10),
                    TextField(
                      controller: depositCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      style: TextStyle(color: AppColors.textPrimaryCol(isDark)),
                      decoration: InputDecoration(
                        labelText: 'Refundable Escrow Deposit (USD, optional)',
                        filled: true,
                        fillColor: AppColors.inputBg(isDark),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          value: category,
                          dropdownColor: AppColors.cardBg(isDark),
                          style: TextStyle(color: AppColors.textPrimaryCol(isDark), fontSize: 13),
                          decoration: InputDecoration(
                            labelText: 'Category',
                            filled: true,
                            fillColor: AppColors.inputBg(isDark),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                          ),
                          items: _categories
                              .where((c) => c != 'All')
                              .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                              .toList(),
                          onChanged: (v) => setSheetState(() => category = v ?? 'Power Tools'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          value: condition,
                          dropdownColor: AppColors.cardBg(isDark),
                          style: TextStyle(color: AppColors.textPrimaryCol(isDark), fontSize: 13),
                          decoration: InputDecoration(
                            labelText: 'Condition',
                            filled: true,
                            fillColor: AppColors.inputBg(isDark),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                          ),
                          items: const [
                            DropdownMenuItem(value: 'New', child: Text('New')),
                            DropdownMenuItem(value: 'Like New', child: Text('Like New')),
                            DropdownMenuItem(value: 'Good', child: Text('Good')),
                          ],
                          onChanged: (v) => setSheetState(() => condition = v ?? 'New'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: descCtrl,
                    maxLines: 2,
                    style: TextStyle(color: AppColors.textPrimaryCol(isDark)),
                    decoration: InputDecoration(
                      labelText: 'Description / Pickup Details',
                      filled: true,
                      fillColor: AppColors.inputBg(isDark),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                    ),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: mode == 'rent' ? AppColors.fbGreen : AppColors.primary,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      ),
                      onPressed: submitting
                          ? null
                          : () async {
                              final t = titleCtrl.text.trim();
                              final p = double.tryParse(priceCtrl.text.trim()) ?? 0;
                              if (t.isEmpty || p <= 0) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('Please enter a title and valid price.')),
                                );
                                return;
                              }
                              setSheetState(() => submitting = true);
                              final rate = _settings.currentCountry.exchangeRateFromUsd;
                              final localDeposit = double.tryParse(depositCtrl.text.trim()) ?? 0;
                              final priceInUsd = rate > 0 ? (p / rate) : p;
                              final depositInUsd = rate > 0 ? (localDeposit / rate) : localDeposit;
                              final res = await MobileApiService().createMarketplaceListing(
                                sellerEmail: _settings.userEmail,
                                sellerName: _settings.userName,
                                sellerAvatar: _settings.userAvatarUrl,
                                sellerRole: _settings.userRole,
                                listingType: mode,
                                title: t,
                                description: descCtrl.text.trim(),
                                category: category,
                                condition: condition,
                                priceUsd: double.parse(priceInUsd.toStringAsFixed(2)),
                                rentUnit: rentUnit,
                                depositUsd: double.parse(depositInUsd.toStringAsFixed(2)),
                                location: _settings.userCity,
                                imageUrl: uploadedImageUrl ?? '',
                              );
                              if (!ctx.mounted) return;
                              setSheetState(() => submitting = false);
                              if (res['success'] == true) {
                                Navigator.pop(ctx);
                                _loadListings();
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(mode == 'rent'
                                        ? 'Published to Marketplace (For Rent)!'
                                        : 'Published to LocalFix Marketplace!'),
                                    backgroundColor: AppColors.fbGreen,
                                  ),
                                );
                              } else {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text((res['error'] ?? 'Could not publish listing.').toString()),
                                    backgroundColor: AppColors.fbLoveRed,
                                  ),
                                );
                              }
                            },
                      child: submitting
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                            )
                          : Text(
                              mode == 'rent' ? 'Publish for Rent 🔑' : 'Publish to Marketplace 🏷️',
                              style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w900),
                            ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _openRentBookingSheet(FacebookMarketplaceItem item) {
    final isDark = _settings.isDarkMode;
    int duration = 1;

    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.cardBg(isDark),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final totalRent = item.priceUsd * duration;
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Rent ${item.title}',
                    style: TextStyle(color: AppColors.textPrimaryCol(isDark), fontSize: 16, fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Owner: ${item.seller.name} · ${_settings.formatAmount(item.priceUsd)} / ${item.rentUnit}',
                    style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 12.5),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Text('Duration (${item.rentUnit}s):', style: TextStyle(color: AppColors.textPrimaryCol(isDark), fontWeight: FontWeight.w700)),
                      const Spacer(),
                      IconButton(
                        onPressed: duration > 1 ? () => setSheetState(() => duration--) : null,
                        icon: const Icon(Icons.remove_circle_outline_rounded, color: AppColors.primaryAccent),
                      ),
                      Text('$duration', style: TextStyle(color: AppColors.textPrimaryCol(isDark), fontSize: 16, fontWeight: FontWeight.w900)),
                      IconButton(
                        onPressed: () => setSheetState(() => duration++),
                        icon: const Icon(Icons.add_circle_outline_rounded, color: AppColors.primaryAccent),
                      ),
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.inputBg(isDark),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('Rental Fee ($duration ${item.rentUnit}s)', style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 12.5)),
                            Text(_settings.formatAmount(totalRent), style: TextStyle(color: AppColors.textPrimaryCol(isDark), fontWeight: FontWeight.w800)),
                          ],
                        ),
                        if (item.depositUsd > 0) ...[
                          const SizedBox(height: 4),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('Refundable Escrow Deposit', style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 12.5)),
                              Text(_settings.formatAmount(item.depositUsd), style: const TextStyle(color: AppColors.fbGreen, fontWeight: FontWeight.w800)),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.fbGreen,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      icon: const Icon(Icons.key_rounded, size: 18),
                      label: const Text('Request Rental & Chat Owner', style: TextStyle(fontWeight: FontWeight.w900)),
                      onPressed: () async {
                        Navigator.pop(ctx);
                        if (item.serverId != null && _settings.userEmail.isNotEmpty) {
                          await MobileApiService().requestMarketplaceRental(
                            listingId: item.serverId!,
                            renterEmail: _settings.userEmail,
                            renterName: _settings.userName,
                            durationCount: duration,
                          );
                        }
                        if (!mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Rental request sent to ${item.seller.name}!'),
                            backgroundColor: AppColors.fbGreen,
                          ),
                        );
                        widget.onChatWithSeller(item.seller);
                      },
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = _settings.isDarkMode;
    final allItems = [..._serverItems, ..._starterItems];

    final filteredItems = allItems.where((item) {
      final matchesMode = _listingMode == 'all' || item.listingType == _listingMode;
      final matchesCat = _selectedCategory == 'All' || item.category.toLowerCase() == _selectedCategory.toLowerCase();
      final matchesSearch = _searchQuery.isEmpty ||
          item.title.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          item.category.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          item.seller.name.toLowerCase().contains(_searchQuery.toLowerCase());
      return matchesMode && matchesCat && matchesSearch;
    }).toList();

    return Scaffold(
      backgroundColor: AppColors.scaffoldBg(isDark),
      body: RefreshIndicator(
        color: AppColors.primary,
        onRefresh: () => _loadListings(showSpinner: false),
        child: CustomScrollView(
          slivers: [
            // 1. Header + Post / Rent Out Button + Buy/Rent Filter Switch
            SliverToBoxAdapter(
              child: Container(
                color: AppColors.cardBg(isDark),
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Marketplace & Rentals',
                              style: TextStyle(
                                color: AppColors.textPrimaryCol(isDark),
                                fontSize: 21,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            Text(
                              'Buy, Sell & Rent Tools · Verified Sellers First',
                              style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 11.5, fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                            elevation: 0,
                          ),
                          onPressed: _openPostListingSheet,
                          icon: const Icon(Icons.add_rounded, size: 17),
                          label: const Text('Post / Rent', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // All | For Sale | For Rent Tabs
                    Row(
                      children: [
                        _buildModePill('All', 'all', isDark),
                        const SizedBox(width: 8),
                        _buildModePill('🏷️ For Sale', 'sale', isDark),
                        const SizedBox(width: 8),
                        _buildModePill('🔑 For Rent', 'rent', isDark, isGreen: true),
                      ],
                    ),

                    const SizedBox(height: 10),

                    // Search Bar
                    Container(
                      height: 40,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: AppColors.inputBg(isDark),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: TextField(
                        controller: _searchController,
                        onChanged: (v) => setState(() => _searchQuery = v),
                        style: TextStyle(color: AppColors.textPrimaryCol(isDark), fontSize: 13),
                        decoration: InputDecoration(
                          hintText: 'Search tools, generators, rentals...',
                          hintStyle: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 13),
                          icon: Icon(Icons.search_rounded, color: AppColors.textSecondaryCol(isDark), size: 19),
                          border: InputBorder.none,
                        ),
                      ),
                    ),

                    const SizedBox(height: 10),

                    // Categories
                    SizedBox(
                      height: 32,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: _categories.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 8),
                        itemBuilder: (_, idx) {
                          final cat = _categories[idx];
                          final active = _selectedCategory == cat;
                          return GestureDetector(
                            onTap: () => setState(() => _selectedCategory = cat),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              decoration: BoxDecoration(
                                color: active ? AppColors.primary : AppColors.inputBg(isDark),
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Text(
                                cat,
                                style: TextStyle(
                                  color: active ? Colors.white : AppColors.textSecondaryCol(isDark),
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),

            if (_isLoading)
              const SliverFillRemaining(
                child: Center(child: CircularProgressIndicator(color: AppColors.primary)),
              )
            else if (filteredItems.isEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Center(
                    child: Text(
                      'No listings match this filter yet. Tap "Post / Rent" to list your item!',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.textSecondaryCol(isDark), fontSize: 13),
                    ),
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.all(12),
                sliver: SliverGrid(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 10,
                    childAspectRatio: 0.64,
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (context, idx) => _buildListingCard(filteredItems[idx], isDark),
                    childCount: filteredItems.length,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildModePill(String label, String value, bool isDark, {bool isGreen = false}) {
    final active = _listingMode == value;
    final activeCol = isGreen ? AppColors.fbGreen : AppColors.primary;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _listingMode = value),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: active ? activeCol : AppColors.inputBg(isDark),
            borderRadius: BorderRadius.circular(14),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              color: active ? Colors.white : AppColors.textSecondaryCol(isDark),
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildListingCard(FacebookMarketplaceItem item, bool isDark) {
    final isOwn = item.serverId != null &&
        item.seller.email.toLowerCase() == _settings.userEmail.toLowerCase() &&
        _settings.userEmail.isNotEmpty;

    return GestureDetector(
      onTap: () => item.isRent ? _openRentBookingSheet(item) : widget.onSelectItem(item),
      child: Container(
        decoration: AppColors.clayCard(isDark: isDark, radius: 18),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Image + FOR SALE / FOR RENT + Verified Seller Badge
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (item.imageUrl.isNotEmpty)
                    Image(
                      image: appImageProvider(item.imageUrl),
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Container(
                        color: AppColors.inputBg(isDark),
                        child: const Icon(Icons.handyman_rounded, color: AppColors.primaryAccent, size: 36),
                      ),
                    )
                  else
                    Container(
                      color: AppColors.inputBg(isDark),
                      child: const Icon(Icons.handyman_rounded, color: AppColors.primaryAccent, size: 36),
                    ),
                  Positioned(
                    top: 6,
                    left: 6,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                      decoration: BoxDecoration(
                        color: item.isRent ? AppColors.fbGreen : AppColors.primary,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        item.isRent ? 'FOR RENT' : 'FOR SALE',
                        style: const TextStyle(color: Colors.white, fontSize: 8.5, fontWeight: FontWeight.w900),
                      ),
                    ),
                  ),
                  if (item.seller.isVerified)
                    Positioned(
                      top: 6,
                      right: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.72),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.verified_rounded,
                              color: item.seller.isCompanyVerified ? const Color(0xFFF59E0B) : const Color(0xFF38BDF8),
                              size: 11,
                            ),
                            const SizedBox(width: 2),
                            const Text('Verified', style: TextStyle(color: Colors.white, fontSize: 8.5, fontWeight: FontWeight.w800)),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),

            Padding(
              padding: const EdgeInsets.fromLTRB(9, 8, 9, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.isRent
                        ? '${_settings.formatAmount(item.priceUsd)} / ${item.rentUnit}'
                        : _settings.formatAmount(item.priceUsd),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: item.isRent ? AppColors.fbGreen : AppColors.primaryAccent,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    item.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: AppColors.textPrimaryCol(isDark),
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      height: 1.2,
                    ),
                  ),
                  const SizedBox(height: 3),
                  GestureDetector(
                    onTap: () => UserProfileSheet.show(
                      context,
                      name: item.seller.name,
                      email: item.seller.email,
                      avatar: item.seller.avatar ?? '',
                      role: item.seller.accountRole,
                      trade: item.seller.role,
                      city: item.location,
                      isVerified: item.seller.isVerified,
                      isCompanyVerified: item.seller.isCompanyVerified,
                      onMessageUser: widget.onChatWithSeller,
                    ),
                    child: Text(
                      item.isRent && item.depositUsd > 0
                          ? 'Deposit ${_settings.formatAmount(item.depositUsd)} · ${item.seller.name}'
                          : '👤 ${item.seller.name} · ${item.location}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppColors.primaryAccent,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: GestureDetector(
                          onTap: () => item.isRent ? _openRentBookingSheet(item) : widget.onChatWithSeller(item.seller),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            decoration: BoxDecoration(
                              color: item.isRent ? AppColors.fbGreen : AppColors.primary,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              item.isRent ? 'Rent Now' : 'Message',
                              style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w900),
                            ),
                          ),
                        ),
                      ),
                      if (isOwn) ...[
                        const SizedBox(width: 6),
                        GestureDetector(
                          onTap: () async {
                            await MobileApiService().deleteMarketplaceListing(
                              listingId: item.serverId!,
                              email: _settings.userEmail,
                            );
                            _loadListings();
                          },
                          child: Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: AppColors.fbLoveRed.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(Icons.delete_outline_rounded, color: AppColors.fbLoveRed, size: 15),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
