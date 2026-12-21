import 'package:flutter/material.dart';

import '../../../core/services/billing_service.dart';

class BillingProductTile extends StatelessWidget {
  const BillingProductTile({
    required this.productId,
    required this.title,
    required this.description,
    super.key,
  });

  final String productId;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    final service = BillingService.instance;
    return AnimatedBuilder(
      animation: service,
      builder: (context, _) {
        final product = service.productFor(productId);
        final state = service.purchaseStateFor(productId);
        final isBusy =
            state == BillingPurchaseState.launching ||
            state == BillingPurchaseState.pending ||
            state == BillingPurchaseState.verifying;
        final stateLabel = switch (state) {
          BillingPurchaseState.launching => 'Opening Google Play...',
          BillingPurchaseState.pending => 'Purchase pending in Google Play',
          BillingPurchaseState.verifying => 'Verifying purchase securely...',
          BillingPurchaseState.purchased => 'Purchase verified',
          BillingPurchaseState.restored => 'Purchase restored and verified',
          BillingPurchaseState.cancelled => 'Purchase cancelled',
          BillingPurchaseState.failed =>
            service.lastError ?? 'Purchase could not be verified',
          BillingPurchaseState.idle => null,
        };

        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 4),
                Text(description),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        product?.price ?? 'Unavailable on Google Play',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                    ),
                    FilledButton(
                      onPressed:
                          product == null || !service.isStoreAvailable || isBusy
                          ? null
                          : () async {
                              try {
                                await service.purchaseProduct(productId);
                              } catch (error) {
                                if (!context.mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      error.toString().replaceFirst(
                                        'Bad state: ',
                                        '',
                                      ),
                                    ),
                                  ),
                                );
                              }
                            },
                      child: Text(
                        isBusy
                            ? 'Please wait'
                            : BillingService.isSubscriptionProduct(productId)
                            ? 'Subscribe'
                            : 'Buy',
                      ),
                    ),
                  ],
                ),
                if (stateLabel != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    stateLabel,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}
