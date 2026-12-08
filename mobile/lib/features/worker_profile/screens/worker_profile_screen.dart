import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';

class WorkerProfileScreen extends StatelessWidget {
  final VoidCallback onBack;
  final VoidCallback onChat;
  final VoidCallback onBookQuote;

  const WorkerProfileScreen({
    Key? key,
    required this.onBack,
    required this.onChat,
    required this.onBookQuote,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFAF8FF),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: AppColors.textDark, size: 18),
          onPressed: onBack,
        ),
        title: Row(
          children: [
            Container(
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                color: const Color(0xFFF3E8FF),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.handyman_rounded, color: AppColors.primary, size: 14),
            ),
            const SizedBox(width: 8),
            const Text(
              'Provider Details',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: AppColors.textDark,
              ),
            ),
          ],
        ),
        actions: [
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
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
        decoration: BoxDecoration(
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.06),
              blurRadius: 18,
              offset: const Offset(0, -4),
            ),
          ],
          border: const Border(top: BorderSide(color: Color(0xFFF1F5F9))),
        ),
        child: SafeArea(
          top: false,
          child: Row(
            children: [
              // Chat Button
              GestureDetector(
                onTap: onChat,
                child: Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: const Color(0xFFF5F3FF),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: const Color(0xFFDDD6FE)),
                  ),
                  child: const Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.chat_bubble_outline_rounded, color: AppColors.primary, size: 20),
                      SizedBox(height: 2),
                      Text(
                        'Chat',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: AppColors.primary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),

              // Book or Request Quote Button
              Expanded(
                child: SizedBox(
                  height: 52,
                  child: ElevatedButton(
                    onPressed: onBookQuote,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                      elevation: 4,
                      shadowColor: AppColors.primary.withOpacity(0.4),
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          'Book or Request Quote',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                        SizedBox(width: 6),
                        Icon(Icons.arrow_forward_rounded, size: 16, color: Colors.white),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top Hero Card: Marcus Vance
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(28),
                border: Border.all(color: const Color(0xFFDDD6FE)),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.primary.withOpacity(0.08),
                    blurRadius: 20,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Column(
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Avatar with verified badge
                      Stack(
                        children: [
                          Container(
                            width: 64,
                            height: 64,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(color: AppColors.primary, width: 2),
                            ),
                            child: ClipOval(
                              child: Image.network(
                                'https://images.unsplash.com/photo-1621905251189-08b45d6a269e?w=200&h=200&fit=crop',
                                fit: BoxFit.cover,
                              ),
                            ),
                          ),
                          Positioned(
                            bottom: 0,
                            right: 0,
                            child: Container(
                              padding: const EdgeInsets.all(2),
                              decoration: const BoxDecoration(
                                color: AppColors.primary,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.check, size: 10, color: Colors.white),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(width: 14),

                      // Name, Profession, Rating
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Marcus Vance',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w900,
                                color: AppColors.textDark,
                              ),
                            ),
                            const SizedBox(height: 2),
                            const Text(
                              'Master Auto & Tech Specialist',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppColors.primary,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                const Icon(Icons.star_rounded, size: 14, color: AppColors.amber),
                                const SizedBox(width: 3),
                                const Text(
                                  '4.95',
                                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800),
                                ),
                                const Text(
                                  ' • 242 reviews • ',
                                  style: TextStyle(fontSize: 11, color: AppColors.textMuted),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFEDE9FE),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: const Text(
                                    '98% Success',
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),

                      // Favorite Heart Button
                      Container(
                        width: 34,
                        height: 34,
                        decoration: const BoxDecoration(
                          color: Color(0xFFF5F3FF),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.favorite_border_rounded, size: 18, color: AppColors.primary),
                      ),
                    ],
                  ),

                  const SizedBox(height: 14),

                  // Pill Badges: Top Rated Pro, Certified Mechanic, Available
                  Row(
                    children: [
                      _buildProPill(Icons.workspace_premium_rounded, 'Top Rated Pro'),
                      const SizedBox(width: 6),
                      _buildProPill(Icons.verified_user_rounded, 'Certified Mechanic'),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFFECFDF5),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          children: [
                            Container(width: 5, height: 5, decoration: const BoxDecoration(color: AppColors.emerald, shape: BoxShape.circle)),
                            const SizedBox(width: 4),
                            const Text(
                              'Available',
                              style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: AppColors.emerald),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 14),

                  // Stats Row: 8+ Yrs Experience, 310+ Jobs Done, ~15 min Response
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFAF8FF),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFEDE9FE)),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _buildStatColumn('8+ Yrs', 'Experience'),
                        Container(width: 1, height: 24, color: const Color(0xFFE2E8F0)),
                        _buildStatColumn('310+', 'Jobs Done'),
                        Container(width: 1, height: 24, color: const Color(0xFFE2E8F0)),
                        _buildStatColumn('~15 min', 'Response'),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // Available Services Header
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: const [
                Text(
                  'Available Services',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: AppColors.textDark),
                ),
                Text(
                  'Standard Rates',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.primary),
                ),
              ],
            ),

            const SizedBox(height: 10),

            _buildServiceRow(
              icon: Icons.directions_car_rounded,
              title: 'Comprehensive Diagnostic',
              subtitle: 'Full OBD2 scan & multi-point physical check',
              price: '\$35',
              priceSuffix: 'Flat fee',
            ),
            const SizedBox(height: 8),
            _buildServiceRow(
              icon: Icons.tune_rounded,
              title: 'Full Precision Tune-up',
              subtitle: 'Fluids, spark plugs, filters & timing check',
              price: '\$120',
              priceSuffix: 'Starting at',
            ),
            const SizedBox(height: 8),
            _buildServiceRow(
              icon: Icons.flash_on_rounded,
              title: 'On-Site Emergency Dispatch',
              subtitle: 'Rapid roadside or home garage visit',
              price: '\$75',
              priceSuffix: '/ hour',
            ),

            const SizedBox(height: 20),

            // Recent Completed Work
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: const [
                Text(
                  'Recent Completed Work',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: AppColors.textDark),
                ),
                Text(
                  '14 Photos',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.primary),
                ),
              ],
            ),

            const SizedBox(height: 10),

            Row(
              children: [
                Expanded(
                  child: _buildWorkThumbnail(
                    imageUrl: 'https://images.unsplash.com/photo-1486006920555-c77dce18193b?w=400&h=300&fit=crop',
                    title: 'Engine Refurbishment',
                    time: '2 days ago',
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _buildWorkThumbnail(
                    imageUrl: 'https://images.unsplash.com/photo-1621905251189-08b45d6a269e?w=400&h=300&fit=crop',
                    title: 'ECU Computer Calibrate',
                    time: 'Last week',
                  ),
                ),
              ],
            ),

            const SizedBox(height: 20),

            // Customer Feedback
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: const [
                Text(
                  'Customer Feedback',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: AppColors.textDark),
                ),
                Text(
                  'See all',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.primary),
                ),
              ],
            ),

            const SizedBox(height: 10),

            _buildReviewCard(
              avatarInitial: 'SL',
              name: 'Sarah Linwood',
              time: 'Yesterday',
              comment: '“Marcus arrived right on time with all his gear. Identified the alternator whine in under 10 minutes and had it fixed same day. Super trustworthy!”',
            ),
            const SizedBox(height: 8),
            _buildReviewCard(
              avatarInitial: 'DA',
              name: 'David Abram',
              time: 'Oct 14',
              comment: '“Fair pricing and zero hidden fees. Marcus documented before and after photos of my brake assembly. Will book again.”',
            ),

            const SizedBox(height: 16),

            // 100% Protection Guarantee Box
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFF3E8FF).withOpacity(0.6),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFFDDD6FE)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: const BoxDecoration(
                      color: AppColors.primary,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.verified_user_rounded, color: Colors.white, size: 20),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'LocalFix 100% Protection Guarantee',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: AppColors.textDark),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'All work is insured up to \$10,000 and backed by verified pro escrow.',
                          style: TextStyle(fontSize: 10.5, color: AppColors.textMuted),
                        ),
                      ],
                    ),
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

  Widget _buildProPill(IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFFEDE9FE),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Icon(icon, size: 12, color: AppColors.primary),
          const SizedBox(width: 4),
          Text(
            text,
            style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: AppColors.primary),
          ),
        ],
      ),
    );
  }

  Widget _buildStatColumn(String val, String label) {
    return Column(
      children: [
        Text(val, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: AppColors.primary)),
        const SizedBox(height: 2),
        Text(label, style: const TextStyle(fontSize: 9.5, color: AppColors.textMuted, fontWeight: FontWeight.w500)),
      ],
    );
  }

  Widget _buildServiceRow({
    required IconData icon,
    required String title,
    required String subtitle,
    required String price,
    required String priceSuffix,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFF1F5F9)),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: const Color(0xFFF3E8FF),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: AppColors.primary, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: AppColors.textDark)),
                const SizedBox(height: 2),
                Text(subtitle, style: const TextStyle(fontSize: 10.5, color: AppColors.textMuted)),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(price, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: AppColors.primary)),
              Text(priceSuffix, style: const TextStyle(fontSize: 9.5, color: AppColors.textLight)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildWorkThumbnail({required String imageUrl, required String title, required String time}) {
    return Container(
      height: 110,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        image: DecorationImage(image: NetworkImage(imageUrl), fit: BoxFit.cover),
      ),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: LinearGradient(
            colors: [Colors.transparent, Colors.black.withOpacity(0.8)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        padding: const EdgeInsets.all(10),
        alignment: Alignment.bottomLeft,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Colors.white)),
            Text(time, style: TextStyle(fontSize: 9.5, color: Colors.white.withOpacity(0.8))),
          ],
        ),
      ),
    );
  }

  Widget _buildReviewCard({
    required String avatarInitial,
    required String name,
    required String time,
    required String comment,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFF1F5F9)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 14,
                backgroundColor: const Color(0xFFEDE9FE),
                child: Text(
                  avatarInitial,
                  style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: AppColors.primary),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                    Row(
                      children: List.generate(
                        5,
                        (index) => const Icon(Icons.star_rounded, size: 11, color: AppColors.amber),
                      ),
                    ),
                  ],
                ),
              ),
              Text(time, style: const TextStyle(fontSize: 10, color: AppColors.textLight)),
            ],
          ),
          const SizedBox(height: 8),
          Text(comment, style: const TextStyle(fontSize: 11, color: AppColors.textSubtle, height: 1.4)),
        ],
      ),
    );
  }
}
