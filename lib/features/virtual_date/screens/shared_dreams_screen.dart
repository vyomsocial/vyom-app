import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/buttons/primary_button.dart';
import '../../../core/widgets/cards/vyom_card.dart';

/// Shared Dreams & Couple Bucket List Canvas
/// Feature Module 6: Virtual Dates and Couple Experiences
class SharedDreamsScreen extends StatefulWidget {
  const SharedDreamsScreen({super.key});

  @override
  State<SharedDreamsScreen> createState() => _SharedDreamsScreenState();
}

class _SharedDreamsScreenState extends State<SharedDreamsScreen> {
  final TextEditingController _dreamController = TextEditingController();

  final List<Map<String, dynamic>> _dreams = [
    {
      'title': 'Private tour of Villa Necchi Campiglio at dusk',
      'category': 'Architecture',
      'addedBy': 'Elena',
      'status': 'Planning',
    },
    {
      'title': 'Vinyl listening & natural wine night in Zurich',
      'category': 'Music',
      'addedBy': 'Julian',
      'status': 'Dreaming',
    },
    {
      'title': 'Attend the Kyoto Contemporary Ceramics Exhibition',
      'category': 'Art & Travel',
      'addedBy': 'Elena',
      'status': 'Dreaming',
    },
  ];

  @override
  void dispose() {
    _dreamController.dispose();
    super.dispose();
  }

  void _addDream() {
    if (_dreamController.text.trim().isEmpty) return;
    setState(() {
      _dreams.add({
        'title': _dreamController.text.trim(),
        'category': 'Shared Dream',
        'addedBy': 'Julian',
        'status': 'Dreaming',
      });
      _dreamController.clear();
    });
    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        backgroundColor: AppColors.primary,
        content: Text('Dream added to your shared couple canvas.'),
      ),
    );
  }

  void _showAddModal() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: const BoxDecoration(
            color: AppColors.background,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Add to Shared Dreams',
                style: AppTextStyles.headlineSm(color: AppColors.onSurface),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _dreamController,
                decoration: InputDecoration(
                  hintText: 'e.g. Watch dawn break over Amalfi coast...',
                  border: OutlineInputBorder(
                    borderRadius: AppDimensions.roundedDefault,
                    borderSide: const BorderSide(
                      color: AppColors.outlineVariant,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              PrimaryButton(
                text: 'Add to Canvas',
                icon: Icons.add,
                onPressed: _addDream,
              ),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, size: 20),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: Text(
          'Shared Dreams & Horizons',
          style: AppTextStyles.titleSm(color: AppColors.onSurface),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(
              Icons.add_circle_outline,
              color: AppColors.primary,
            ),
            onPressed: _showAddModal,
          ),
        ],
      ),
      body: ListView.builder(
        padding: const EdgeInsets.all(AppDimensions.gutter),
        itemCount: _dreams.length,
        itemBuilder: (ctx, idx) {
          final dream = _dreams[idx];
          return Padding(
            padding: const EdgeInsets.only(bottom: 12.0),
            child: VyomCard(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppColors.primaryFixed,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.cloud_outlined,
                      color: AppColors.primary,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.surfaceContainerHigh,
                                borderRadius: AppDimensions.roundedFull,
                              ),
                              child: Text(
                                dream['category'] as String,
                                style: AppTextStyles.labelCaps(
                                  color: AppColors.onSurfaceVariant,
                                ).copyWith(fontSize: 9),
                              ),
                            ),
                            Text(
                              dream['status'] as String,
                              style: AppTextStyles.labelSm(
                                color: AppColors.primary,
                              ).copyWith(fontWeight: FontWeight.w700),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          dream['title'] as String,
                          style: AppTextStyles.titleSm(
                            color: AppColors.onSurface,
                          ).copyWith(fontSize: 15),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Added by ${dream['addedBy']}',
                          style: AppTextStyles.labelSm(
                            color: AppColors.outline,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('New Dream'),
        onPressed: _showAddModal,
      ),
    );
  }
}
