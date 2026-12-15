import 'package:flutter/material.dart';
import 'package:madebyhands/core/legal/legal_info.dart';
import 'package:madebyhands/core/legal/terms_text.dart';

/// The full Terms and Conditions, laid out for reading on a phone. Buyers and
/// creators see the same document; each side passes its own colours.
class TermsDocument extends StatelessWidget {
  final Color headingColor;
  final Color bodyColor;
  final Color mutedColor;

  const TermsDocument({
    super.key,
    required this.headingColor,
    required this.bodyColor,
    required this.mutedColor,
  });

  @override
  Widget build(BuildContext context) {
    final effective = termsEffectiveDate.trim();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'MadeByHands Terms and Conditions',
          style: TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.bold,
            color: headingColor,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          effective.isEmpty
              ? 'Version $termsVersion'
              : 'Version $termsVersion  |  Effective $effective',
          style: TextStyle(fontSize: 12, color: mutedColor),
        ),
        const SizedBox(height: 4),
        Text(
          'Applies to madebyhands.shop and the MadeByHands Android, iOS and web apps',
          style: TextStyle(fontSize: 12, color: mutedColor),
        ),
        const SizedBox(height: 14),
        Divider(height: 1, color: mutedColor.withValues(alpha: 0.4)),
        const SizedBox(height: 18),
        for (final section in termsSections)
          _Section(
            section: section,
            headingColor: headingColor,
            bodyColor: bodyColor,
            mutedColor: mutedColor,
          ),
      ],
    );
  }
}

class _Section extends StatelessWidget {
  final TermsSection section;
  final Color headingColor;
  final Color bodyColor;
  final Color mutedColor;

  const _Section({
    required this.section,
    required this.headingColor,
    required this.bodyColor,
    required this.mutedColor,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(
              '${section.number}. ${section.title.toUpperCase()}',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: headingColor,
              ),
            ),
          ),
          const SizedBox(height: 8),
          for (final clause in section.clauses)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 38,
                    child: Text(
                      clause.number,
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.55,
                        fontWeight: FontWeight.w600,
                        color: mutedColor,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      resolveTermsText(clause.text),
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.55,
                        color: bodyColor,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
