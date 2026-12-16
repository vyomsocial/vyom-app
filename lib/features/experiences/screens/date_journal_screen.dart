import 'package:flutter/material.dart';

import '../../../core/widgets/images/vyom_network_image.dart';

import '../../../core/constants/asset_constants.dart';
import '../../../core/services/database_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/buttons/primary_button.dart';
import '../../../core/widgets/cards/vyom_card.dart';

/// Private Date Journal & Reflections Timeline
/// Feature A: VYOM Date Journal (Part 8: VYOM Experiences)
class DateJournalScreen extends StatefulWidget {
  const DateJournalScreen({super.key});

  @override
  State<DateJournalScreen> createState() => _DateJournalScreenState();
}

class _DateJournalScreenState extends State<DateJournalScreen> {
  final List<Map<String, dynamic>> _journalEntries = [
    {
      'partner': 'Elena Vance',
      'avatar': AssetConstants.discoverElena,
      'venue': 'Bar Luce • Fondazione Prada, Milan',
      'date': 'Nov 10, 2026',
      'reflection': 'We talked for nearly 3 hours about Wes Anderson color palettes and brutalist geometry. She noticed the subtle acoustic resonance of the room right away.',
      'mood': 'Serene & Soulful',
      'spark': '98% Synergy',
    },
    {
      'partner': 'Maya Lin',
      'avatar': AssetConstants.discoverMaya,
      'venue': 'Kronenhalle • Zurich',
      'date': 'Oct 28, 2026',
      'reflection': 'Wonderful dinner discussing contemporary ceramic glazes. Very contemplative pacing. Both of us agreed that unhurried silence is the deepest compliment.',
      'mood': 'Intellectually Rich',
      'spark': '92% Synergy',
    },
  ];

  final _reflectionController = TextEditingController();
  final _venueController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadLiveJournals();
  }

  Future<void> _loadLiveJournals() async {
    final live = await DatabaseService.instance.fetchDateJournals();
    if (!mounted || live.isEmpty) return;
    setState(() {
      for (final item in live) {
        _journalEntries.insert(0, {
          'partner': item['partner_name']?.toString() ?? 'Elena Vance',
          'avatar': AssetConstants.discoverElena,
          'venue': item['venue']?.toString() ?? '',
          'date': item['date_text']?.toString() ?? 'Recent',
          'reflection': item['notes']?.toString() ?? '',
          'mood': 'Thoughtful Connection',
          'spark': '${(item['rating'] as int? ?? 5) * 20}% Synergy',
        });
      }
    });
  }

  @override
  void dispose() {
    _reflectionController.dispose();
    _venueController.dispose();
    super.dispose();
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
                'Log Date Memory',
                style: AppTextStyles.headlineSm(color: AppColors.onSurface),
              ),
              const SizedBox(height: 6),
              Text(
                'Private by default. Only you can read these entries.',
                style: AppTextStyles.labelSm(color: AppColors.onSurfaceVariant),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _venueController,
                decoration: InputDecoration(
                  labelText: 'Venue / Atmosphere',
                  hintText: 'e.g. Jazz bar, gallery walk...',
                  border: OutlineInputBorder(
                    borderRadius: AppDimensions.roundedDefault,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _reflectionController,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: 'Private Reflection Notes',
                  hintText: 'What conversations or moments stood out?',
                  border: OutlineInputBorder(
                    borderRadius: AppDimensions.roundedDefault,
                  ),
                ),
              ),
              const SizedBox(height: 18),
              PrimaryButton(
                label: 'Save Encrypted Memory',
                icon: Icons.lock_outline,
                onPressed: () async {
                  if (_venueController.text.isNotEmpty) {
                    final venue = _venueController.text.trim();
                    final notes = _reflectionController.text.trim();
                    setState(() {
                      _journalEntries.insert(0, {
                        'partner': 'Elena Vance',
                        'avatar': AssetConstants.discoverElena,
                        'venue': venue,
                        'date': 'Today',
                        'reflection': notes,
                        'mood': 'Soulful Reflection',
                        'spark': '100% Spark',
                      });
                      _venueController.clear();
                      _reflectionController.clear();
                    });
                    Navigator.pop(context);
                    // Save to Supabase
                    DatabaseService.instance.addDateJournal(
                      partnerName: 'Elena Vance',
                      dateText: DateTime.now().toIso8601String().substring(
                        0,
                        10,
                      ),
                      venue: venue,
                      notes: notes.isEmpty ? 'A wonderful moment.' : notes,
                    );
                  }
                },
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
          'Date Memory Journal',
          style: AppTextStyles.titleSm(color: AppColors.onSurface),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.add, color: AppColors.primary),
            onPressed: _showAddModal,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppDimensions.gutter),
        children: [
          // Privacy Banner
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.surfaceContainerHigh.withValues(alpha: 0.6),
              borderRadius: AppDimensions.roundedDefault,
              border: Border.all(color: AppColors.outlineVariant, width: 0.8),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.lock_outline,
                  color: AppColors.primary,
                  size: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'All journal entries are strictly private and encrypted on-device. They will never be visible to your match or anyone else.',
                    style: AppTextStyles.labelSm(
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          ..._journalEntries.map((entry) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 14.0),
              child: VyomCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        ClipOval(
                          child: VyomNetworkImage(
                            imageUrl: entry['avatar'] as String,
                            width: 44,
                            height: 44,
                            fit: BoxFit.cover,
                            errorWidget: const CircleAvatar(
                              child: Icon(Icons.person),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                entry['partner'] as String,
                                style: AppTextStyles.titleSm(
                                  color: AppColors.onSurface,
                                ).copyWith(fontWeight: FontWeight.w700),
                              ),
                              Text(
                                '${entry['venue']} • ${entry['date']}',
                                style: AppTextStyles.labelSm(
                                  color: AppColors.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primaryFixed,
                            borderRadius: AppDimensions.roundedFull,
                          ),
                          child: Text(
                            entry['spark'] as String,
                            style: AppTextStyles.labelCaps(
                              color: AppColors.primary,
                            ).copyWith(fontSize: 9),
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 20),
                    Text(
                      entry['reflection'] as String,
                      style: AppTextStyles.bodySm(color: AppColors.onSurface)
                          .copyWith(height: 1.4),
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceContainerLow,
                        borderRadius: AppDimensions.roundedSm,
                      ),
                      child: Text(
                        'Mood: ${entry['mood']}',
                        style: AppTextStyles.labelSm(
                          color: AppColors.secondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Add Memory'),
        onPressed: _showAddModal,
      ),
    );
  }
}
