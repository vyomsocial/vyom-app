import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../../../core/services/app_permission_service.dart';
import '../../../core/services/database_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';

/// Modal bottom sheet to create a new VYOM Community Circle
class CreateCommunitySheet extends StatefulWidget {
  final VoidCallback? onCreated;

  const CreateCommunitySheet({super.key, this.onCreated});

  static void show(BuildContext context, {VoidCallback? onCreated}) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => CreateCommunitySheet(onCreated: onCreated),
    );
  }

  @override
  State<CreateCommunitySheet> createState() => _CreateCommunitySheetState();
}

class _CreateCommunitySheetState extends State<CreateCommunitySheet> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _countryController = TextEditingController(text: 'India');
  String _selectedCategory = 'art';
  String _geoScope = 'worldwide'; // 'worldwide', 'country', 'nearby'
  int _radiusKm = 25;
  bool _requiresApproval = false;
  double? _latitude;
  double? _longitude;
  bool _isLoading = false;

  final List<Map<String, String>> _categories = [
    {'id': 'art', 'name': 'Art & Design'},
    {'id': 'music', 'name': 'Music'},
    {'id': 'food', 'name': 'Food & Wine'},
    {'id': 'fitness', 'name': 'Fitness & Outdoors'},
    {'id': 'books', 'name': 'Literature'},
    {'id': 'technology', 'name': 'Technology'},
    {'id': 'travel', 'name': 'Travel'},
  ];

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _countryController.dispose();
    super.dispose();
  }

  Future<void> _captureLocationIfNeeded() async {
    if (_geoScope != 'nearby') return;
    if (!await AppPermissionService.instance.ensureLocationPermission(
      context,
    )) {
      return;
    }
    try {
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.low,
          timeLimit: Duration(seconds: 12),
        ),
      );
      if (mounted) {
        setState(() {
          _latitude = double.parse(pos.latitude.toStringAsFixed(2));
          _longitude = double.parse(pos.longitude.toStringAsFixed(2));
        });
      }
    } catch (_) {
      final last = await Geolocator.getLastKnownPosition();
      if (last != null && mounted) {
        setState(() {
          _latitude = double.parse(last.latitude.toStringAsFixed(2));
          _longitude = double.parse(last.longitude.toStringAsFixed(2));
        });
      }
    }
  }

  Future<void> _handleSubmit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);
    if (_geoScope == 'nearby' && (_latitude == null || _longitude == null)) {
      await _captureLocationIfNeeded();
      if (_latitude == null || _longitude == null) {
        if (mounted) {
          setState(() => _isLoading = false);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Enable location to create a Nearby Radius circle.',
              ),
            ),
          );
        }
        return;
      }
    }

    final name = _nameController.text.trim();
    final normalizedSlug = name
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    final slug = normalizedSlug.isEmpty ? 'circle' : normalizedSlug;
    final handle =
        '${slug.length > 24 ? slug.substring(0, 24) : slug}-${DateTime.now().millisecondsSinceEpoch.remainder(1000000)}';
    final communityId = await DatabaseService.instance.createCommunity(
      name: name,
      handle: handle,
      description: _descriptionController.text,
      category: _selectedCategory,
      geoScope: _geoScope,
      radiusKm: _radiusKm,
      country: _geoScope == 'country' ? _countryController.text.trim() : '',
      latitude: _geoScope == 'nearby' ? _latitude : null,
      longitude: _geoScope == 'nearby' ? _longitude : null,
      requiresApproval: _requiresApproval,
    );

    if (!mounted) return;
    setState(() => _isLoading = false);
    if (communityId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppColors.error,
          content: Text(
            'Could not create circle. Please check your connection and try again.',
          ),
        ),
      );
      return;
    }

    Navigator.pop(context);
    widget.onCreated?.call();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: AppColors.primaryRose,
        content: Text(
          'Circle "$name" created successfully.',
          style: const TextStyle(color: Colors.white),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.luxuryBorder,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Create a New Circle',
                style: AppTextStyles.headlineSm(color: AppColors.primaryText)
                    .copyWith(fontWeight: FontWeight.w800, fontSize: 20),
              ),
              const SizedBox(height: 4),
              Text(
                'Foster thoughtful dialogue with members who share your passion.',
                style: AppTextStyles.bodySm(color: AppColors.secondaryText),
              ),
              const SizedBox(height: 18),

              // Circle Name Field
              TextFormField(
                controller: _nameController,
                maxLength: 90,
                decoration: InputDecoration(
                  labelText: 'Circle Name',
                  hintText: 'e.g., Brutalist Architecture Salon',
                  filled: true,
                  fillColor: AppColors.luxurySecondaryBg,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: const BorderSide(color: AppColors.luxuryBorder),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: const BorderSide(color: AppColors.luxuryBorder),
                  ),
                ),
                validator: (val) {
                  final name = val?.trim() ?? '';
                  if (name.length < 2) {
                    return 'Circle name must be at least 2 characters';
                  }
                  if (name.length > 90) {
                    return 'Circle name must be 90 characters or fewer';
                  }
                  return null;
                },
              ),

              const SizedBox(height: 14),

              // Category Picker
              DropdownButtonFormField<String>(
                initialValue: _selectedCategory,
                decoration: InputDecoration(
                  labelText: 'Category',
                  filled: true,
                  fillColor: AppColors.luxurySecondaryBg,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: const BorderSide(color: AppColors.luxuryBorder),
                  ),
                ),
                items: _categories.map((c) {
                  return DropdownMenuItem<String>(
                    value: c['id'],
                    child: Text(c['name']!),
                  );
                }).toList(),
                onChanged: (val) {
                  if (val != null) setState(() => _selectedCategory = val);
                },
              ),

              const SizedBox(height: 14),

              // Description
              TextFormField(
                controller: _descriptionController,
                maxLines: 3,
                maxLength: 1000,
                decoration: InputDecoration(
                  labelText: 'Circle Rules & Description',
                  hintText: 'What is this circle about and what values do members honor?',
                  filled: true,
                  fillColor: AppColors.luxurySecondaryBg,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: const BorderSide(color: AppColors.luxuryBorder),
                  ),
                ),
                validator: (val) {
                  final description = val?.trim() ?? '';
                  if (description.isEmpty) {
                    return 'Please describe this circle';
                  }
                  if (description.length > 1000) {
                    return 'Description must be 1000 characters or fewer';
                  }
                  return null;
                },
              ),

              const SizedBox(height: 14),

              Text(
                'DISCOVERY LOCATION SCOPE',
                style: AppTextStyles.labelCaps(color: AppColors.primaryRose),
              ),
              const SizedBox(height: 8),
              Text(
                'This helps people discover your Circle; it does not restrict '
                'membership.',
                style: AppTextStyles.labelSm(color: AppColors.secondaryText),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final option in const [
                    ('worldwide', 'Worldwide', Icons.public),
                    ('country', 'Country-wise', Icons.flag_outlined),
                    ('nearby', 'Nearby Radius', Icons.near_me_outlined),
                  ])
                    ChoiceChip(
                      avatar: Icon(option.$3, size: 16),
                      label: Text(option.$2),
                      selected: _geoScope == option.$1,
                      onSelected: (_) {
                        setState(() => _geoScope = option.$1);
                        if (option.$1 == 'nearby') _captureLocationIfNeeded();
                      },
                    ),
                ],
              ),

              if (_geoScope == 'country') ...[
                const SizedBox(height: 12),
                TextFormField(
                  controller: _countryController,
                  decoration: InputDecoration(
                    labelText: 'Country to feature',
                    hintText: 'e.g., India',
                    filled: true,
                    fillColor: AppColors.luxurySecondaryBg,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: const BorderSide(
                        color: AppColors.luxuryBorder,
                      ),
                    ),
                  ),
                  validator: (val) =>
                      _geoScope == 'country' && (val?.trim().isEmpty ?? true)
                      ? 'Enter country name'
                      : null,
                ),
              ],

              if (_geoScope == 'nearby') ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.luxurySecondaryBg,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.luxuryBorder),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Discovery Radius',
                            style: AppTextStyles.titleSm(
                              color: AppColors.primaryText,
                            ).copyWith(fontSize: 13),
                          ),
                          Text(
                            '$_radiusKm km',
                            style: AppTextStyles.titleSm(
                              color: AppColors.primaryRose,
                            ).copyWith(fontWeight: FontWeight.w800),
                          ),
                        ],
                      ),
                      Slider(
                        value: _radiusKm.toDouble(),
                        min: 5,
                        max: 200,
                        divisions: 39,
                        activeColor: AppColors.primaryRose,
                        label: '$_radiusKm km',
                        onChanged: (val) =>
                            setState(() => _radiusKm = val.round()),
                      ),
                      Text(
                        _latitude != null
                            ? 'Centered near your current location (~1 km rounded).'
                            : 'Capturing your location for $_radiusKm km radius...',
                        style: AppTextStyles.labelSm(
                          color: AppColors.secondaryText,
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                activeThumbColor: AppColors.primaryRose,
                title: Text(
                  'Require Admin Approval to Join',
                  style: AppTextStyles.titleSm(color: AppColors.primaryText)
                      .copyWith(fontSize: 14),
                ),
                subtitle: Text(
                  'Members apply first; only approved users can join & post.',
                  style: AppTextStyles.labelSm(color: AppColors.secondaryText),
                ),
                value: _requiresApproval,
                onChanged: (v) => setState(() => _requiresApproval = v),
              ),

              const SizedBox(height: 14),

              // Submit Button
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _handleSubmit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryRose,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(100),
                    ),
                  ),
                  child: _isLoading
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text(
                          'Create Circle',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                          ),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
