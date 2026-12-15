import 'package:flutter/material.dart';
import 'package:madebyhands/core/legal/terms_document.dart';
import 'package:madebyhands/features/buyer/presentation/theme/buyer_theme.dart';
import 'package:madebyhands/features/buyer/presentation/widgets/buyer_background.dart';
import 'package:madebyhands/features/buyer/presentation/widgets/buyer_back_button.dart';

class BuyerTermsAndConditionsPage extends StatelessWidget {
  const BuyerTermsAndConditionsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BuyerBackground(
      child: Scaffold(
        appBar: AppBar(
          leading: const BuyerBackButton(),
          title: const Text('Terms & Conditions'),
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          child: Container(
            padding: const EdgeInsets.fromLTRB(18, 20, 18, 4),
            decoration: BoxDecoration(
              color: BuyerColors.card,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: BuyerColors.line, width: 1.5),
            ),
            child: const TermsDocument(
              headingColor: BuyerColors.maroonDeep,
              bodyColor: BuyerColors.body,
              mutedColor: BuyerColors.muted,
            ),
          ),
        ),
      ),
    );
  }
}
