import 'package:flutter/material.dart';
import '../../utils/helpers.dart';
import '../common/animated_buttons.dart';

// Cosmetic item data for the dropdown system
class CosmeticItemData {
  final String emoji;
  final String name;
  final String price;
  final bool isOwned;

  const CosmeticItemData({required this.emoji, required this.name, required this.price, this.isOwned = false});
}

// Cosmetic category dropdown with rarity sub-dropdowns
class CosmeticCategoryDropdown extends StatefulWidget {
  final String emoji;
  final String title;
  final List<CosmeticItemData> commonItems;
  final List<CosmeticItemData> rareItems;
  final List<CosmeticItemData> epicItems;
  final List<CosmeticItemData> legendaryItems;

  const CosmeticCategoryDropdown({
    required this.emoji,
    required this.title,
    required this.commonItems,
    required this.rareItems,
    required this.epicItems,
    required this.legendaryItems,
  });

  @override
  State<CosmeticCategoryDropdown> createState() => CosmeticCategoryDropdownState();
}

class CosmeticCategoryDropdownState extends State<CosmeticCategoryDropdown> {
  bool _isExpanded = false;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      child: Column(
        children: [
          // Main category header
          GestureDetector(
            onTap: () => setState(() => _isExpanded = !_isExpanded),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  Text(widget.emoji, style: const TextStyle(fontSize: 22)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      widget.title,
                      style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600),
                    ),
                  ),
                  AnimatedRotation(
                    turns: _isExpanded ? 0.5 : 0,
                    duration: const Duration(milliseconds: 200),
                    child: Icon(Icons.keyboard_arrow_down, color: Colors.white.withValues(alpha: 0.4), size: 22),
                  ),
                ],
              ),
            ),
          ),

          // Rarity sub-dropdowns
          if (_isExpanded) ...[
            Divider(height: 1, color: Colors.white.withValues(alpha: 0.06)),
            RaritySubDropdown(rarity: 'Common', color: const Color(0xFF9E9E9E), items: widget.commonItems),
            RaritySubDropdown(rarity: 'Rare', color: const Color(0xFF2196F3), items: widget.rareItems),
            RaritySubDropdown(rarity: 'Epic', color: const Color(0xFF9C27B0), items: widget.epicItems),
            RaritySubDropdown(rarity: 'Legendary', color: const Color(0xFFD4AF37), items: widget.legendaryItems),
          ],
        ],
      ),
    );
  }
}

// Rarity sub-dropdown widget
class RaritySubDropdown extends StatefulWidget {
  final String rarity;
  final Color color;
  final List<CosmeticItemData> items;

  const RaritySubDropdown({required this.rarity, required this.color, required this.items});

  @override
  State<RaritySubDropdown> createState() => RaritySubDropdownState();
}

class RaritySubDropdownState extends State<RaritySubDropdown> {
  bool _isExpanded = false;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Rarity header
        GestureDetector(
          onTap: () => setState(() => _isExpanded = !_isExpanded),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(color: widget.color.withValues(alpha: 0.08)),
            child: Row(
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: widget.color,
                    shape: BoxShape.circle,
                    boxShadow: [BoxShadow(color: widget.color.withValues(alpha: 0.5), blurRadius: 6, spreadRadius: 1)],
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    widget.rarity,
                    style: TextStyle(color: widget.color, fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                ),
                Text(
                  '${widget.items.length} items',
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.4), fontSize: 11),
                ),
                const SizedBox(width: 8),
                AnimatedRotation(
                  turns: _isExpanded ? 0.5 : 0,
                  duration: const Duration(milliseconds: 200),
                  child: Icon(Icons.keyboard_arrow_down, color: Colors.white.withValues(alpha: 0.4), size: 20),
                ),
              ],
            ),
          ),
        ),

        // Items grid
        if (_isExpanded)
          Container(
            padding: const EdgeInsets.all(12),
            color: Colors.white.withValues(alpha: 0.02),
            child: Wrap(
              spacing: 10,
              runSpacing: 10,
              children: widget.items
                  .map(
                    (item) => CosmeticGridItem(
                      emoji: item.emoji,
                      name: item.name,
                      price: item.price,
                      isOwned: item.isOwned,
                      rarityColor: widget.color,
                    ),
                  )
                  .toList(),
            ),
          ),
      ],
    );
  }
}

// Cosmetic grid item for rarity dropdowns
class CosmeticGridItem extends StatelessWidget {
  final String emoji;
  final String name;
  final String price;
  final bool isOwned;
  final Color rarityColor;

  const CosmeticGridItem({
    required this.emoji,
    required this.name,
    required this.price,
    required this.isOwned,
    required this.rarityColor,
  });

  @override
  Widget build(BuildContext context) {
    final child = Container(
      width: 85,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isOwned ? const Color(0xFF4CAF50).withValues(alpha: 0.4) : rarityColor.withValues(alpha: 0.2),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(emoji, style: const TextStyle(fontSize: 28)),
          const SizedBox(height: 4),
          Text(
            name,
            style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w600),
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
          if (isOwned)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: const Color(0xFF4CAF50).withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                price,
                style: const TextStyle(color: Color(0xFF4CAF50), fontSize: 10, fontWeight: FontWeight.w700),
              ),
            )
          else
            Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text('💎', style: TextStyle(fontSize: 9)),
                const SizedBox(width: 2),
                Flexible(
                  child: Text(
                    price,
                    style: TextStyle(color: rarityColor, fontSize: 10, fontWeight: FontWeight.w700),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
        ],
      ),
    );

    if (isOwned) return child;

    return AnimatedTapButton(
      onTap: () => _showPurchaseDialog(context),
      child: child,
    );
  }

  void _showPurchaseDialog(BuildContext context) {
    showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.85),
      builder: (context) => Dialog(
        backgroundColor: const Color(0xFF121212),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: rarityColor.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                  border: Border.all(color: rarityColor.withValues(alpha: 0.25)),
                ),
                child: Text(emoji, style: const TextStyle(fontSize: 48)),
              ),
              const SizedBox(height: 16),
              Text(
                name,
                style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 18, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text('💎', style: TextStyle(fontSize: 16)),
                  const SizedBox(width: 6),
                  Text(
                    price,
                    style: TextStyle(color: rarityColor, fontSize: 18, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.pop(context);
                    showFeedback(context, 'Purchased $name!', type: FeedbackType.success);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: rarityColor,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  child: const Text(
                    'Buy',
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 14),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text('Cancel', style: TextStyle(color: Colors.white.withValues(alpha: 0.4), fontSize: 13)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
