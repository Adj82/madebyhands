import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:madebyhands/core/theme/app_theme.dart';
import 'package:madebyhands/features/buyer/domain/entities/product.dart';
import 'package:madebyhands/features/buyer/presentation/theme/buyer_theme.dart';
import 'package:madebyhands/features/buyer/presentation/widgets/product_thumbnail.dart';

class ProductCard extends StatelessWidget {
  final Product product;
  final bool isSaved;
  final bool isUpdating;
  final VoidCallback? onTap;

  /// Hides the save button when null (e.g. a creator previewing their shop).
  final VoidCallback? onSave;

  const ProductCard({
    super.key,
    required this.product,
    required this.isSaved,
    this.isUpdating = false,
    this.onTap,
    this.onSave,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 2,
      color: BuyerColors.card,
      shadowColor: BuyerColors.maroonDeep.withValues(alpha: 0.35),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: BuyerColors.line, width: 1.2),
      ),
      clipBehavior: Clip.antiAlias,
      margin: EdgeInsets.zero,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ProductThumbnail(product: product, radius: 0, iconSize: 58),
                  if (!product.inStock) ...[
                    // Dim the photo so the tag reads clearly on any image.
                    ColoredBox(color: Colors.white.withValues(alpha: 0.35)),
                    const Positioned(
                      left: 8,
                      bottom: 8,
                      child: OutOfStockTag(),
                    ),
                  ],
                  if (onSave != null)
                    Positioned(
                      top: 8,
                      right: 8,
                      child: IconButton.filledTonal(
                        tooltip: isSaved ? 'Remove from saved' : 'Save item',
                        onPressed: onSave,
                        icon: Icon(
                          isSaved ? Icons.favorite : Icons.favorite_border,
                        ),
                        style: IconButton.styleFrom(
                          backgroundColor: BuyerColors.card.withValues(
                            alpha: 0.92,
                          ),
                          foregroundColor: isSaved
                              ? const Color(0xFF8B261D)
                              : const Color(0xFF8B261D).withValues(alpha: 0.7),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    product.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.montserrat(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      height: 1.2,
                      color: const Color(0xFF221512),
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    product.artisan,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.montserrat(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w500,
                      color: AppColors.mutedText,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '₹ ${product.price}',
                          style: GoogleFonts.montserrat(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: const Color(0xFF221512),
                          ),
                        ),
                      ),
                      if (product.rating > 0) ...[
                        const Icon(
                          Icons.star_rounded,
                          size: 17,
                          color: Color(0xFFE0A72F),
                        ),
                        Text(
                          product.rating.toStringAsFixed(1),
                          style: GoogleFonts.montserrat(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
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

/// Small "Out of stock" label shown on product photos.
class OutOfStockTag extends StatelessWidget {
  const OutOfStockTag({super.key});

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: const Color(0xFF3B2A26).withValues(alpha: 0.88),
      borderRadius: BorderRadius.circular(999),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      child: Text(
        'Out of stock',
        style: GoogleFonts.montserrat(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: Colors.white,
        ),
      ),
    ),
  );
}

/// One-tap "In stock" filter used on the Search and Category screens.
class InStockFilterChip extends StatelessWidget {
  final bool selected;
  final ValueChanged<bool> onChanged;

  const InStockFilterChip({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) => FilterChip(
    label: const Text('In stock'),
    selected: selected,
    onSelected: onChanged,
    showCheckmark: true,
    visualDensity: VisualDensity.compact,
    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
    selectedColor: BuyerColors.blush,
    side: const BorderSide(color: BuyerColors.gold, width: 1.1),
    labelStyle: GoogleFonts.montserrat(
      fontSize: 12,
      fontWeight: FontWeight.w600,
      color: const Color(0xFF331818),
    ),
  );
}
