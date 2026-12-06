import 'package:flutter/material.dart';
import '../theme.dart';

/// Asks whether a scanned/imported receipt above the EUR 450 threshold
/// should be booked as an investment (5-year linear depreciation) instead
/// of a direct expense. Resolves to true only on an explicit "Yes".
Future<bool> askDepreciateAsInvestment(
  BuildContext context, {
  required bool isNl,
  required double amountExBtw,
  String? description,
}) async {
  final yearly = amountExBtw / 5;
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(isNl
          ? 'Dit lijkt een investering — afschrijven over 5 jaar?'
          : 'This looks like an investment — depreciate over 5 years?'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (description != null && description.isNotEmpty) ...[
            Text(description,
                style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    color: BigDoggTheme.teal800)),
            const SizedBox(height: 4),
          ],
          Text('€${amountExBtw.toStringAsFixed(2)} ${isNl ? 'ex BTW' : 'ex VAT'}',
              style: const TextStyle(color: BigDoggTheme.lightTextSecondary)),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: BigDoggTheme.teal100,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              isNl
                  ? 'Bedrijfsmiddelen boven € 450 ex BTW moet je afschrijven. Standaard lineair over 5 jaar: €${yearly.toStringAsFixed(2)} per jaar.'
                  : 'Business assets above € 450 ex VAT must be depreciated. Default linear over 5 years: €${yearly.toStringAsFixed(2)} per year.',
              style: const TextStyle(fontSize: 12, color: BigDoggTheme.teal800),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: Text(isNl ? 'Nee, gewone kosten' : 'No, normal expense'),
        ),
        ElevatedButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(isNl ? 'Ja, afschrijven' : 'Yes, depreciate'),
        ),
      ],
    ),
  );
  return result == true;
}
