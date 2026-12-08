import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../widgets/buyer_card_modal.dart';

class MarketplaceItemDetailScreen extends StatefulWidget {
  final VoidCallback onBack;
  final VoidCallback onArrangePickup;

  const MarketplaceItemDetailScreen({
    Key? key,
    required this.onBack,
    required this.onArrangePickup,
  }) : super(key: key);

  @override
  State<MarketplaceItemDetailScreen> createState() => _MarketplaceItemDetailScreenState();
}

class _MarketplaceItemDetailScreenState extends State<MarketplaceItemDetailScreen> {
  final TextEditingController _msgCtrl = TextEditingController();

  void _showPreviewModal() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => BuyerCardModal(
        onClose: () => Navigator.pop(context),
        onPublishListing: () {
          Navigator.pop(context);
          widget.onArrangePickup();
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFAF8FF),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: AppColors.textDark, size: 18),
          onPressed: widget.onBack,
        ),
        title: Row(
          children: [
            Container(
              width: 26,
              height: 26,
              decoration: BoxDecoration(color: const Color(0xFFF3E8FF), borderRadius: BorderRadius.circular(8)),
              child: const Icon(Icons.handyman_rounded, color: AppColors.primary, size: 14),
            ),
            const SizedBox(width: 8),
            const Text(
              'Provider Details',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.textDark),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.preview_rounded, color: AppColors.primary),
            tooltip: 'Buyer Card Preview',
            onPressed: _showPreviewModal,
          ),
          IconButton(
            icon: const Icon(Icons.more_vert_rounded, color: AppColors.textMuted),
            onPressed: () {},
          ),
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: CircleAvatar(
              radius: 16,
              backgroundImage: const NetworkImage(
                'https://images.unsplash.com/photo-1534528741775-53994a69daeb?w=100&h=100&fit=crop',
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
        decoration: BoxDecoration(
          color: Colors.white,
          boxShadow: [
            BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 16, offset: const Offset(0, -4)),
          ],
          border: const Border(top: BorderSide(color: Color(0xFFF1F5F9))),
        ),
        child: SafeArea(
          top: false,
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _showPreviewModal,
                  icon: const Icon(Icons.local_offer_outlined, size: 15, color: AppColors.primary),
                  label: const Text('Make Offer', style: TextStyle(color: AppColors.primary, fontSize: 13, fontWeight: FontWeight.w800)),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: Color(0xFFDDD6FE)),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: widget.onArrangePickup,
                  icon: const Icon(Icons.handshake_outlined, size: 16, color: Colors.white),
                  label: const Text('Arrange Pickup', style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w800)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    elevation: 0,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Gallery Hero Card
            Container(
              height: 230,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                image: const DecorationImage(
                  image: NetworkImage('https://images.unsplash.com/photo-1504148455328-c376907d081c?w=600&h=400&fit=crop'),
                  fit: BoxFit.cover,
                ),
              ),
              child: Stack(
                children: [
                  Positioned(
                    top: 10,
                    left: 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(10)),
                      child: const Row(
                        children: [
                          Icon(Icons.bolt_rounded, size: 11, color: Colors.white),
                          SizedBox(width: 2),
                          Text('Pristine • Like New', style: TextStyle(color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.w800)),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    top: 10,
                    right: 10,
                    child: Row(
                      children: [
                        Container(
                          width: 32,
                          height: 32,
                          decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                          child: const Icon(Icons.share_rounded, size: 15, color: AppColors.textDark),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          width: 32,
                          height: 32,
                          decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                          child: const Icon(Icons.favorite_rounded, size: 16, color: AppColors.rose),
                        ),
                      ],
                    ),
                  ),
                  Positioned(
                    bottom: 10,
                    left: 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(8)),
                      child: const Row(
                        children: [
                          Icon(Icons.location_on_rounded, size: 11, color: Colors.white),
                          SizedBox(width: 2),
                          Text('Brooklyn Navy Yard • 1.2 mi', style: TextStyle(color: Colors.white, fontSize: 9.5)),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: 10,
                    right: 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                      decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(6)),
                      child: const Text('1 / 5', style: TextStyle(color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.w700)),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 10),

            // Thumbnail Row
            Row(
              children: List.generate(
                5,
                (index) => Container(
                  width: 44,
                  height: 44,
                  margin: const EdgeInsets.only(right: 6),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: index == 0 ? AppColors.primary : const Color(0xFFE2E8F0), width: index == 0 ? 2 : 1),
                    image: const DecorationImage(
                      image: NetworkImage('https://images.unsplash.com/photo-1504148455328-c376907d081c?w=100&h=100&fit=crop'),
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
              ),
            ),

            const SizedBox(height: 14),

            // Price & Title
            Row(
              children: [
                const Text('\$145', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: AppColors.primary)),
                const SizedBox(width: 8),
                const Text('\$239 MSRP', style: TextStyle(fontSize: 13, color: AppColors.textLight, decoration: TextDecoration.lineThrough)),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(color: const Color(0xFFEDE9FE), borderRadius: BorderRadius.circular(6)),
                  child: const Text('Save 39%', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: AppColors.primary)),
                ),
              ],
            ),
            const SizedBox(height: 4),
            const Text(
              'DeWalt 20V Max Cordless Drill & Impact Driver Combo Kit',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: AppColors.textDark),
            ),

            const SizedBox(height: 10),

            // Spec Tags
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: const [
                _SpecPill(text: 'Brand: DeWalt', icon: Icons.check_circle_rounded),
                _SpecPill(text: '20V MAX Li-Ion (2x 4.0Ah)', icon: Icons.battery_charging_full_rounded),
                _SpecPill(text: 'Brushless Motors', icon: Icons.speed_rounded),
                _SpecPill(text: 'ToughCase Included', icon: Icons.business_center_rounded),
              ],
            ),

            const SizedBox(height: 12),

            // Direct Trade (P2P) Info Box
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFFAF8FF),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFEDE9FE)),
              ),
              child: Row(
                children: const [
                  Icon(Icons.shield_outlined, size: 20, color: AppColors.primary),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Direct Trade (P2P): In-person inspection and digital or cash settlement upon handoff. Feel free to inspect & run battery tests at pickup.',
                      style: TextStyle(fontSize: 10.5, color: AppColors.textSubtle, height: 1.35),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 14),

            // Seller Card: Marcus Vance
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFFF1F5F9)),
              ),
              child: Row(
                children: [
                  const CircleAvatar(
                    radius: 20,
                    backgroundImage: NetworkImage('https://images.unsplash.com/photo-1621905251189-08b45d6a269e?w=100&h=100&fit=crop'),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Text('Marcus Vance', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
                            const SizedBox(width: 4),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                              decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(4)),
                              child: const Text('PRO TECH', style: TextStyle(color: Colors.white, fontSize: 7.5, fontWeight: FontWeight.w900)),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        const Text('★ 5.0 • ~12 min response • 42 deals', style: TextStyle(fontSize: 10, color: AppColors.textMuted)),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(color: const Color(0xFFF3E8FF), borderRadius: BorderRadius.circular(12)),
                    child: const Text('Profile', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: AppColors.primary)),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 14),

            // LocalFix Safety Inspection Checklist
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFFAF8FF),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFFEDE9FE)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: const [
                  Text('LocalFix Safety Inspection Checklist', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: AppColors.primary)),
                  SizedBox(height: 8),
                  _ChecklistRow(text: 'Motor run & spark test verified clean'),
                  _ChecklistRow(text: 'Battery diagnostic LED test 100% cycle healthy'),
                  _ChecklistRow(text: 'Original serial numbers intact, unengraved chassis'),
                ],
              ),
            ),

            const SizedBox(height: 14),

            // Pickup & Hand-off Zone Map Preview
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFFF1F5F9)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: const [
                      Text('Pickup & Hand-off Zone', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800)),
                      Text('1.2 miles away', style: TextStyle(fontSize: 10.5, color: AppColors.primary, fontWeight: FontWeight.w700)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.network(
                      'https://images.unsplash.com/photo-1524661135-423995f22d0b?w=600&h=140&fit=crop',
                      height: 80,
                      width: double.infinity,
                      fit: BoxFit.cover,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text('Verified Public Trade Spot • Gate 4 Security Kiosk', style: TextStyle(fontSize: 10, color: AppColors.textMuted)),
                ],
              ),
            ),

            const SizedBox(height: 14),

            // Message Marcus Chat Box
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: const Color(0xFFEDE9FE)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: const [
                      CircleAvatar(
                        radius: 12,
                        backgroundImage: NetworkImage('https://images.unsplash.com/photo-1621905251189-08b45d6a269e?w=100&h=100&fit=crop'),
                      ),
                      SizedBox(width: 8),
                      Text('Message Marcus', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                      Spacer(),
                      Icon(Icons.chat_bubble_outline_rounded, size: 14, color: AppColors.primary),
                    ],
                  ),
                  const SizedBox(height: 8),

                  // Quick prompt chips
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: const [
                        _QuickChip(text: 'Is this still available?'),
                        SizedBox(width: 6),
                        _QuickChip(text: 'Can I test batteries on pickup?'),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Simulated chat bubbles
                  Container(
                    alignment: Alignment.centerRight,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(12)),
                      child: const Text('Hey Marcus! Can I test and pick it up around 5:30 PM?', style: TextStyle(color: Colors.white, fontSize: 10.5)),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(color: const Color(0xFFF1F5F9), borderRadius: BorderRadius.circular(12)),
                      child: const Text('Sounds great! I have a 4x4 test lumber block ready at Gate 4.', style: TextStyle(fontSize: 10.5)),
                    ),
                  ),
                  const SizedBox(height: 8),

                  // Message Input
                  Row(
                    children: [
                      const Icon(Icons.camera_alt_outlined, color: AppColors.textMuted, size: 18),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Container(
                          height: 36,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          decoration: BoxDecoration(color: const Color(0xFFF5F3FF), borderRadius: BorderRadius.circular(18)),
                          child: TextField(
                            controller: _msgCtrl,
                            decoration: const InputDecoration(
                              hintText: 'Write a message to Marcus...',
                              hintStyle: TextStyle(fontSize: 11, color: AppColors.textLight),
                              border: InputBorder.none,
                              isDense: true,
                            ),
                            style: const TextStyle(fontSize: 11),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        width: 32,
                        height: 32,
                        decoration: const BoxDecoration(color: AppColors.primary, shape: BoxShape.circle),
                        child: const Icon(Icons.send_rounded, color: Colors.white, size: 15),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}

class _SpecPill extends StatelessWidget {
  final String text;
  final IconData icon;

  const _SpecPill({Key? key, required this.text, required this.icon}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: AppColors.primary),
          const SizedBox(width: 4),
          Text(text, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: AppColors.textDark)),
        ],
      ),
    );
  }
}

class _ChecklistRow extends StatelessWidget {
  final String text;

  const _ChecklistRow({Key? key, required this.text}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          const Icon(Icons.check_circle_rounded, size: 13, color: AppColors.primary),
          const SizedBox(width: 6),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 10.5, color: AppColors.textDark, fontWeight: FontWeight.w500))),
        ],
      ),
    );
  }
}

class _QuickChip extends StatelessWidget {
  final String text;

  const _QuickChip({Key? key, required this.text}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Text(text, style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w600, color: AppColors.textDark)),
    );
  }
}
