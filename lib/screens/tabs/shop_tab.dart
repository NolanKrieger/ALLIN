import 'package:flutter/material.dart';
import '../../widgets/common/animated_buttons.dart';
import '../../widgets/common/shared_widgets.dart';
import '../../widgets/shop/currency_card.dart';
import '../../widgets/shop/cosmetic_widgets.dart';
import '../../widgets/shop/chest_widgets.dart';
import '../../services/user_preferences.dart';
import '../../services/currency_service.dart';
import '../../services/iap_service.dart';
import '../../services/purchase_service.dart';
import 'dart:async';
import '../../widgets/shop/daily_spin_dialog.dart';
import '../../widgets/shop/gem_wheel_dialog.dart';
import '../../widgets/shop/free_chips_dialog.dart';
import '../../widgets/profile/lucky_hand_dialog.dart';

class ShopTab extends StatefulWidget {
  const ShopTab({super.key});

  @override
  State<ShopTab> createState() => ShopTabState();
}

class ShopTabState extends State<ShopTab> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  // ignore: unused_field
  int _selectedCategory = 0;
  StreamSubscription<PurchaseResult>? _purchaseSub;

  final List<Map<String, dynamic>> _categories = [
    {'icon': '✨', 'name': 'Featured'},
    {'icon': '💎', 'name': 'Currency'},
    {'icon': '🎨', 'name': 'Cosmetics'},
    {'icon': '📦', 'name': 'Chests'},
  ];

  void refreshBalance() {
    setState(() {});
  }

  /// Navigate to a specific tab by index (0=Featured, 1=Currency, 2=Cosmetics, 3=Chests)
  void navigateToTab(int index) {
    if (index >= 0 && index < _categories.length) {
      _tabController.animateTo(index);
      setState(() => _selectedCategory = index);
    }
  }

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: _categories.length, vsync: this);
    _tabController.addListener(() {
      if (_tabController.indexIsChanging) {
        setState(() => _selectedCategory = _tabController.index);
      }
    });
    _purchaseSub = PurchaseService.instance.results.listen(_onPurchaseResult);
  }

  @override
  void dispose() {
    _purchaseSub?.cancel();
    _tabController.dispose();
    super.dispose();
  }

  void _onPurchaseResult(PurchaseResult r) {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    messenger.clearSnackBars();
    switch (r.outcome) {
      case PurchaseOutcome.success:
        final parts = <String>[];
        if (r.chipsDelta != null && r.chipsDelta! > 0) {
          parts.add('+${CurrencyService.formatChips(r.chipsDelta!)} chips');
        }
        if (r.gemsDelta != null && r.gemsDelta! > 0) {
          parts.add('+${r.gemsDelta} gems');
        }
        messenger.showSnackBar(SnackBar(
          content: Text('Purchase complete. ${parts.join(', ')}'),
          backgroundColor: const Color(0xFF22C55E),
        ));
        refreshBalance();
        break;
      case PurchaseOutcome.pending:
        messenger.showSnackBar(const SnackBar(
          content: Text('Processing…'),
          duration: Duration(seconds: 2),
        ));
        break;
      case PurchaseOutcome.cancelled:
        // Silent — user chose to cancel
        break;
      case PurchaseOutcome.unavailable:
        messenger.showSnackBar(SnackBar(
          content: Text(r.error ?? 'Store not available on this platform'),
          backgroundColor: Colors.orange.shade700,
        ));
        break;
      case PurchaseOutcome.error:
        messenger.showSnackBar(SnackBar(
          content: Text('Purchase failed: ${r.error ?? "Unknown error"}'),
          backgroundColor: Colors.red.shade700,
        ));
        break;
    }
  }

  void _buy(String productId) {
    PurchaseService.instance.buy(productId);
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        children: [
          // Header
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                const Text(
                  'Shop',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 32,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.5,
                  ),
                ),
                Row(
                  children: [
                    BalanceChip(
                        emoji: '🪙',
                        amount: CurrencyService.formatChips(UserPreferences.chips),
                        color: Colors.white.withValues(alpha: 0.7)),
                    const SizedBox(width: 8),
                    BalanceChip(
                        emoji: '💎',
                        amount: UserPreferences.gems.toString(),
                        color: Colors.white.withValues(alpha: 0.7)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Category Tabs
          Container(
            height: 40,
            margin: const EdgeInsets.symmetric(horizontal: 20),
            child: TabBar(
              controller: _tabController,
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              indicator: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              indicatorSize: TabBarIndicatorSize.tab,
              indicatorPadding: const EdgeInsets.all(2),
              dividerColor: Colors.transparent,
              labelColor: Colors.white,
              unselectedLabelColor: Colors.white.withValues(alpha: 0.4),
              labelPadding: const EdgeInsets.symmetric(horizontal: 16),
              labelStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
              tabs: _categories.map((cat) => Tab(child: Text(cat['name']))).toList(),
            ),
          ),
          const SizedBox(height: 16),

          // Content
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [_buildFeaturedTab(), _buildCurrencyTab(), _buildCosmeticsTab(), _buildChestsTab()],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFeaturedTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Free Chips via rewarded ad
          AnimatedTapButton(
            onTap: () => _showFreeChipsDialog(context),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                color: const Color(0xFF6366F1).withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFF6366F1).withValues(alpha: 0.2)),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFF6366F1).withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.play_circle_fill_rounded, color: Color(0xFF6366F1), size: 24),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Free Chips',
                          style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w500),
                        ),
                        Text(
                          'Watch a video · +${CurrencyService.formatChips(500)} chips',
                          style: TextStyle(color: Colors.white.withValues(alpha: 0.4), fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(color: const Color(0xFF6366F1), borderRadius: BorderRadius.circular(8)),
                    child: const Text(
                      'Watch',
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.w500, fontSize: 13),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Daily Bonus - Minimalist
          AnimatedTapButton(
            onTap: () => _showDailySpinDialog(context),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: const Color(0xFF22C55E).withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFF22C55E).withValues(alpha: 0.2)),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFF22C55E).withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.refresh_rounded, color: Color(0xFF22C55E), size: 24),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Daily Spin',
                          style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w500),
                        ),
                        Text(
                          'Free chips & gems',
                          style: TextStyle(color: Colors.white.withValues(alpha: 0.4), fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(color: const Color(0xFF22C55E), borderRadius: BorderRadius.circular(8)),
                    child: const Text(
                      'Claim',
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.w500, fontSize: 13),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Mini Games Row - Simplified
          Row(
            children: [
              Expanded(
                child: AnimatedTapButton(
                  onTap: () => _showGemWheelDialog(context),
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.03),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
                    ),
                    child: Column(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.06),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(Icons.donut_large_rounded, color: Colors.white.withValues(alpha: 0.7), size: 24),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Gem Wheel',
                          style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w500),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.diamond_outlined, color: Colors.white.withValues(alpha: 0.5), size: 14),
                            const SizedBox(width: 4),
                            Text('50', style: TextStyle(color: Colors.white.withValues(alpha: 0.6), fontSize: 12)),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: AnimatedTapButton(
                  onTap: () => _showLuckyHandDialog(context),
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          const Color(0xFFD4AF37).withValues(alpha: 0.15),
                          const Color(0xFFD4AF37).withValues(alpha: 0.05),
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFD4AF37).withValues(alpha: 0.2)),
                    ),
                    child: Column(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: const Color(0xFFD4AF37).withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(Icons.style_rounded, color: Color(0xFFD4AF37), size: 24),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Lucky Hand',
                          style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w500),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          UserPreferences.todaysLuckyHand.name,
                          style: const TextStyle(color: Color(0xFFD4AF37), fontSize: 11, fontWeight: FontWeight.w600),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),

          // Hot Deals section label
          Text(
            'DEALS',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.4),
              fontSize: 11,
              fontWeight: FontWeight.w600,
              letterSpacing: 1.5,
            ),
          ),
          const SizedBox(height: 12),

          // Starter Pack - Compact horizontal card with rocket trail effect
          _buildStarterPackCard(),
          const SizedBox(height: 14),

          // VIP Bundle - Premium vertical card with animated shimmer border
          _buildVIPBundleCard(),
          const SizedBox(height: 30),
        ],
      ),
    );
  }

  Widget _buildStarterPackCard() {
    return AnimatedTapButton(
      onTap: () => _buy(IAPProducts.starterPack),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.03),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFF6366F1).withValues(alpha: 0.25), width: 1),
        ),
        child: Row(
          children: [
            // Rocket icon with subtle glow
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: const Color(0xFF6366F1).withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.rocket_launch_rounded, color: Color(0xFF6366F1), size: 26),
            ),
            const SizedBox(width: 14),
            // Content
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Text(
                        'Starter Pack',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: const Color(0xFF22C55E).withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: const Text(
                          '50% OFF',
                          style: TextStyle(color: Color(0xFF22C55E), fontSize: 9, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      _buildStarterItem(Icons.paid_rounded, '10K'),
                      const SizedBox(width: 12),
                      _buildStarterItem(Icons.diamond_rounded, '50'),
                      const SizedBox(width: 12),
                      _buildStarterItem(Icons.style_rounded, 'Card'),
                    ],
                  ),
                ],
              ),
            ),
            // Price column
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '\$5.99',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.3),
                    fontSize: 11,
                    decoration: TextDecoration.lineThrough,
                    decorationColor: Colors.white.withValues(alpha: 0.3),
                  ),
                ),
                const SizedBox(height: 4),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF6366F1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text(
                    '\$2.99',
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 13),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStarterItem(IconData icon, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: Colors.white.withValues(alpha: 0.5), size: 14),
        const SizedBox(width: 3),
        Text(
          label,
          style: TextStyle(color: Colors.white.withValues(alpha: 0.6), fontSize: 11, fontWeight: FontWeight.w500),
        ),
      ],
    );
  }

  Widget _buildVIPBundleCard() {
    return AnimatedTapButton(
      onTap: () => _buy(IAPProducts.proPack),
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              const Color(0xFFD4AF37).withValues(alpha: 0.08),
              const Color(0xFFD4AF37).withValues(alpha: 0.02),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            width: 1,
            color: const Color(0xFFD4AF37).withValues(alpha: 0.25),
          ),
        ),
        child: Column(
          children: [
            // Best Value header - subtle
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFFD4AF37).withValues(alpha: 0.1),
                borderRadius: const BorderRadius.vertical(top: Radius.circular(13)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.auto_awesome, color: const Color(0xFFD4AF37).withValues(alpha: 0.8), size: 14),
                  const SizedBox(width: 6),
                  Text(
                    'BEST VALUE',
                    style: TextStyle(
                      color: const Color(0xFFD4AF37).withValues(alpha: 0.9),
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.2,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Icon(Icons.auto_awesome, color: const Color(0xFFD4AF37).withValues(alpha: 0.8), size: 14),
                ],
              ),
            ),
            // Main content
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  // Premium emblem - more subtle
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: const Color(0xFFD4AF37).withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(Icons.workspace_premium_rounded, color: Color(0xFFD4AF37), size: 28),
                  ),
                  const SizedBox(width: 14),
                  // VIP content
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'VIP Bundle',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 6),
                        _buildVIPItem(Icons.paid_rounded, '100,000 Chips'),
                        const SizedBox(height: 3),
                        _buildVIPItem(Icons.diamond_rounded, '500 Gems'),
                        const SizedBox(height: 3),
                        _buildVIPItem(Icons.collections_rounded, 'Royal Card Set'),
                      ],
                    ),
                  ),
                  // Price
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: const Color(0xFF22C55E).withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: const Text(
                          'SAVE 60%',
                          style: TextStyle(color: Color(0xFF22C55E), fontSize: 9, fontWeight: FontWeight.w700),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '\$49.99',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.3),
                          fontSize: 11,
                          decoration: TextDecoration.lineThrough,
                          decorationColor: Colors.white.withValues(alpha: 0.3),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFD4AF37),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text(
                          '\$19.99',
                          style: TextStyle(color: Colors.black, fontWeight: FontWeight.w700, fontSize: 14),
                        ),
                      ),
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

  Widget _buildVIPItem(IconData icon, String label) {
    return Row(
      children: [
        Icon(icon, color: const Color(0xFFD4AF37).withValues(alpha: 0.7), size: 13),
        const SizedBox(width: 6),
        Text(
          label,
          style: TextStyle(color: Colors.white.withValues(alpha: 0.6), fontSize: 11),
        ),
      ],
    );
  }

  Widget _buildCurrencyTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Chips Section
          Text(
            'CHIPS',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.4),
              fontSize: 11,
              fontWeight: FontWeight.w600,
              letterSpacing: 1.5,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: CurrencyCard(
                  emoji: '🪙',
                  amount: '100K',
                  price: '\$0.99',
                  color: Colors.white.withValues(alpha: 0.6),
                  onTap: () => _buy(IAPProducts.chips100k),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: CurrencyCard(
                  emoji: '🪙',
                  amount: '1M',
                  price: '\$4.99',
                  color: Colors.white.withValues(alpha: 0.6),
                  bonus: '+100K',
                  onTap: () => _buy(IAPProducts.chips1m),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: CurrencyCard(
                  emoji: '🪙',
                  amount: '4M',
                  price: '\$9.99',
                  color: Colors.white.withValues(alpha: 0.6),
                  bonus: '+400K',
                  isBest: true,
                  onTap: () => _buy(IAPProducts.chips4m),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: CurrencyCard(
                  emoji: '🪙',
                  amount: '12M',
                  price: '\$19.99',
                  color: Colors.white.withValues(alpha: 0.6),
                  bonus: '+1.2M',
                  onTap: () => _buy(IAPProducts.chips12m),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: CurrencyCard(
                  emoji: '🪙',
                  amount: '40M',
                  price: '\$49.99',
                  color: Colors.white.withValues(alpha: 0.6),
                  bonus: '+4M',
                  onTap: () => _buy(IAPProducts.chips40m),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: CurrencyCard(
                  emoji: '🪙',
                  amount: '120M',
                  price: '\$99.99',
                  color: Colors.white.withValues(alpha: 0.6),
                  bonus: '+12M',
                  onTap: () => _buy(IAPProducts.chips120m),
                ),
              ),
            ],
          ),
          const SizedBox(height: 28),

          // Gems Section
          Text(
            'GEMS',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.4),
              fontSize: 11,
              fontWeight: FontWeight.w600,
              letterSpacing: 1.5,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: CurrencyCard(
                  emoji: '💎',
                  amount: '80',
                  price: '\$0.99',
                  color: Colors.white.withValues(alpha: 0.6),
                  onTap: () => _buy(IAPProducts.gems80),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: CurrencyCard(
                  emoji: '💎',
                  amount: '500',
                  price: '\$4.99',
                  color: Colors.white.withValues(alpha: 0.6),
                  bonus: '+50',
                  onTap: () => _buy(IAPProducts.gems500),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: CurrencyCard(
                  emoji: '💎',
                  amount: '1,200',
                  price: '\$9.99',
                  color: Colors.white.withValues(alpha: 0.6),
                  bonus: '+200',
                  isBest: true,
                  onTap: () => _buy(IAPProducts.gems1200),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: CurrencyCard(
                  emoji: '💎',
                  amount: '2,500',
                  price: '\$19.99',
                  color: Colors.white.withValues(alpha: 0.6),
                  bonus: '+500',
                  onTap: () => _buy(IAPProducts.gems3000),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: CurrencyCard(
                  emoji: '💎',
                  amount: '6,500',
                  price: '\$49.99',
                  color: Colors.white.withValues(alpha: 0.6),
                  bonus: '+1500',
                  onTap: () => _buy(IAPProducts.gems8000),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: CurrencyCard(
                  emoji: '💎',
                  amount: '14K',
                  price: '\$99.99',
                  color: Colors.white.withValues(alpha: 0.6),
                  bonus: '+4000',
                  onTap: () => _buy(IAPProducts.gems20000),
                ),
              ),
            ],
          ),
          const SizedBox(height: 30),
        ],
      ),
    );
  }

  Widget _buildCosmeticsTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: const [
          // Card Backs Category
          CosmeticCategoryDropdown(
            emoji: '🎴',
            title: 'Card Backs',
            commonItems: [
              CosmeticItemData(emoji: '🎴', name: 'Classic', price: 'Equipped', isOwned: true),
              CosmeticItemData(emoji: '🟤', name: 'Wood', price: '100'),
              CosmeticItemData(emoji: '🔘', name: 'Simple', price: '150'),
            ],
            rareItems: [
              CosmeticItemData(emoji: '🌟', name: 'Gold', price: '500'),
              CosmeticItemData(emoji: '🔵', name: 'Ocean', price: '500'),
              CosmeticItemData(emoji: '🟢', name: 'Forest', price: '600'),
            ],
            epicItems: [
              CosmeticItemData(emoji: '💎', name: 'Diamond', price: '1,000'),
              CosmeticItemData(emoji: '🔥', name: 'Fire', price: '1,200'),
              CosmeticItemData(emoji: '❄️', name: 'Ice', price: '1,200'),
            ],
            legendaryItems: [
              CosmeticItemData(emoji: '👑', name: 'Royal', price: '2,500'),
              CosmeticItemData(emoji: '🌈', name: 'Prismatic', price: '3,000'),
              CosmeticItemData(emoji: '⚡', name: 'Thunder', price: '3,500'),
            ],
          ),
          SizedBox(height: 12),

          // Table Themes Category
          CosmeticCategoryDropdown(
            emoji: '🎨',
            title: 'Table Themes',
            commonItems: [
              CosmeticItemData(emoji: '🟢', name: 'Classic', price: 'Equipped', isOwned: true),
              CosmeticItemData(emoji: '🟤', name: 'Brown', price: '100'),
              CosmeticItemData(emoji: '⚫', name: 'Dark', price: '150'),
            ],
            rareItems: [
              CosmeticItemData(emoji: '🔵', name: 'Royal Blue', price: '500'),
              CosmeticItemData(emoji: '🟣', name: 'Velvet', price: '750'),
              CosmeticItemData(emoji: '🔴', name: 'Vegas', price: '750'),
            ],
            epicItems: [
              CosmeticItemData(emoji: '⬛', name: 'Midnight', price: '1,000'),
              CosmeticItemData(emoji: '🌊', name: 'Ocean', price: '1,200'),
              CosmeticItemData(emoji: '🌸', name: 'Sakura', price: '1,200'),
            ],
            legendaryItems: [
              CosmeticItemData(emoji: '✨', name: 'Galaxy', price: '2,500'),
              CosmeticItemData(emoji: '🌋', name: 'Volcanic', price: '3,000'),
              CosmeticItemData(emoji: '💫', name: 'Nebula', price: '3,500'),
            ],
          ),
          SizedBox(height: 12),

          // Avatars Category
          CosmeticCategoryDropdown(
            emoji: '👤',
            title: 'Avatars',
            commonItems: [
              CosmeticItemData(emoji: '👤', name: 'Default', price: 'Equipped', isOwned: true),
              CosmeticItemData(emoji: '😊', name: 'Smiley', price: '100'),
              CosmeticItemData(emoji: '😐', name: 'Neutral', price: '100'),
            ],
            rareItems: [
              CosmeticItemData(emoji: '🤠', name: 'Cowboy', price: '300'),
              CosmeticItemData(emoji: '🎩', name: 'Fancy', price: '500'),
              CosmeticItemData(emoji: '🧢', name: 'Cool Guy', price: '400'),
            ],
            epicItems: [
              CosmeticItemData(emoji: '👸', name: 'Royalty', price: '750'),
              CosmeticItemData(emoji: '🤖', name: 'Robot', price: '800'),
              CosmeticItemData(emoji: '🦊', name: 'Fox', price: '850'),
            ],
            legendaryItems: [
              CosmeticItemData(emoji: '👽', name: 'Alien', price: '2,000'),
              CosmeticItemData(emoji: '🐉', name: 'Dragon', price: '2,500'),
              CosmeticItemData(emoji: '👻', name: 'Phantom', price: '3,000'),
            ],
          ),
          SizedBox(height: 12),

          // Emotes Category
          CosmeticCategoryDropdown(
            emoji: '😎',
            title: 'Emotes',
            commonItems: [
              CosmeticItemData(emoji: '👍', name: 'GG', price: 'Free', isOwned: true),
              CosmeticItemData(emoji: '👋', name: 'Wave', price: '50'),
              CosmeticItemData(emoji: '👏', name: 'Clap', price: '75'),
            ],
            rareItems: [
              CosmeticItemData(emoji: '😎', name: 'Cool', price: '200'),
              CosmeticItemData(emoji: '🤣', name: 'LOL', price: '200'),
              CosmeticItemData(emoji: '😱', name: 'Shock', price: '300'),
            ],
            epicItems: [
              CosmeticItemData(emoji: '🎉', name: 'Party', price: '500'),
              CosmeticItemData(emoji: '🃏', name: 'Bluff', price: '600'),
              CosmeticItemData(emoji: '💪', name: 'Flex', price: '550'),
            ],
            legendaryItems: [
              CosmeticItemData(emoji: '🔥', name: 'On Fire', price: '1,500'),
              CosmeticItemData(emoji: '💎', name: 'Rich', price: '2,000'),
              CosmeticItemData(emoji: '👑', name: 'King', price: '2,500'),
            ],
          ),
          SizedBox(height: 30),
        ],
      ),
    );
  }

  Widget _buildChestsTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Info banner
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.03),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
            ),
            child: Row(
              children: [
                Icon(Icons.info_outline_rounded, color: Colors.white.withValues(alpha: 0.4), size: 20),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Chests contain random rewards including chips, cosmetics, and rare items.',
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Chests Grid
          ModernChestCard(
            name: 'Bronze Chest',
            emoji: '🧰',
            price: 50,
            rewards: ['500-2K Chips', 'Common Emote', 'Card Back'],
            gradient: [const Color(0xFF8D6E63), const Color(0xFF5D4037)],
            rarity: 'Common',
          ),
          const SizedBox(height: 14),
          ModernChestCard(
            name: 'Silver Chest',
            emoji: '🪨',
            price: 150,
            rewards: ['2K-10K Chips', 'Rare Emote', 'Table Theme'],
            gradient: [const Color(0xFF90A4AE), const Color(0xFF607D8B)],
            rarity: 'Rare',
          ),
          const SizedBox(height: 14),
          ModernChestCard(
            name: 'Gold Chest',
            emoji: '👑',
            price: 500,
            rewards: ['10K-50K Chips', 'Epic Items', 'Dealer Skin'],
            gradient: [const Color(0xFFFFD54F), const Color(0xFFFF8F00)],
            rarity: 'Epic',
            isBest: true,
          ),
          const SizedBox(height: 14),
          ModernChestCard(
            name: 'Diamond Chest',
            emoji: '💎',
            price: 1000,
            rewards: ['50K-200K Chips', 'Legendary Items', 'Exclusive Set'],
            gradient: [const Color(0xFF00BCD4), const Color(0xFF0097A7)],
            rarity: 'Legendary',
          ),
          const SizedBox(height: 30),
        ],
      ),
    );
  }

  void _showDailySpinDialog(BuildContext context) {
    showDialog(context: context, builder: (context) => const DailySpinDialog()).then((_) => refreshBalance());
  }

  void _showGemWheelDialog(BuildContext context) {
    showDialog(context: context, builder: (context) => const GemWheelDialog()).then((_) => refreshBalance());
  }

  void _showLuckyHandDialog(BuildContext context) {
    showDialog(context: context, builder: (context) => const LuckyHandDialog()).then((_) => refreshBalance());
  }

  void _showFreeChipsDialog(BuildContext context) {
    FreeChipsDialog.show(context).then((_) => refreshBalance());
  }
}
