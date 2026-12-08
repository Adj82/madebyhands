import 'package:flutter/material.dart';
import 'package:madebyhands/features/buyer/presentation/theme/buyer_theme.dart';

/// Buyer navigation uses a simple chevron rather than Material's arrow with
/// a horizontal shaft. It intentionally has no filled or circular backdrop.
class BuyerBackButton extends StatelessWidget {
  final VoidCallback? onPressed;
  final Color? color;

  const BuyerBackButton({super.key, this.onPressed, this.color});

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: 'Back',
    onPressed: onPressed ?? () => Navigator.of(context).maybePop(),
    icon: Icon(
      Icons.arrow_back_ios_new_rounded,
      size: 20,
      color: color ?? BuyerColors.maroon,
    ),
  );
}
