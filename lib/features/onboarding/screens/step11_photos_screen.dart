import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/constants/asset_constants.dart';
import '../../../core/services/database_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/images/vyom_network_image.dart';
import '../data/onboarding_data.dart';
import '../widgets/onboarding_scaffold.dart';

class PhotoItem {
  final String id;
  final String path; // Can be asset, file, or network URL
  final bool isLocalFile;
  String? caption;
  bool isPrimary;

  PhotoItem({
    required this.id,
    required this.path,
    this.isLocalFile = false,
    this.caption,
    this.isPrimary = false,
  });
}

class Step11PhotosScreen extends StatefulWidget {
  final OnboardingData? data;
  final VoidCallback? onNext;
  final VoidCallback? onBack;

  const Step11PhotosScreen({super.key, this.data, this.onNext, this.onBack});

  @override
  State<Step11PhotosScreen> createState() => _Step11PhotosScreenState();
}

class _Step11PhotosScreenState extends State<Step11PhotosScreen> {
  final ImagePicker _picker = ImagePicker();
  final List<PhotoItem> _photos = [];
  bool _isCompressing = false;

  final List<String> _starterPortraits = [
    AssetConstants.elenaPortrait,
    AssetConstants.mayaPortrait,
    AssetConstants.julianPortrait,
    AssetConstants.noahPortrait,
  ];

  @override
  void initState() {
    super.initState();
    final d = widget.data;
    if (d?.photos != null && d!.photos.isNotEmpty) {
      for (int i = 0; i < d.photos.length; i++) {
        final path = d.photos[i];
        final caption = i < (d.photoCaptions.length)
            ? d.photoCaptions[i]
            : null;
        _photos.add(
          PhotoItem(
            id: 'photo_$i',
            path: path,
            isLocalFile: !path.startsWith('assets/'),
            caption: caption,
            isPrimary: i == d.primaryPhotoIndex,
          ),
        );
      }
    } else {
      // Default to curated starter portrait as initial primary
      _photos.add(
        PhotoItem(
          id: 'starter_primary',
          path: AssetConstants.mayaPortrait,
          isLocalFile: false,
          caption: 'Unmapped trails & vintage jazz records',
          isPrimary: true,
        ),
      );
    }
  }

  void _handleContinue() {
    if (_photos.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please add at least one portrait photo to continue'),
        ),
      );
      return;
    }

    final primaryIdx = _photos.indexWhere((p) => p.isPrimary);

    widget.data?.setStepData(11, {
      'photos': _photos.map((p) => p.path).toList(),
      'photoCaptions': _photos.map((p) => p.caption ?? '').toList(),
      'primaryPhotoIndex': primaryIdx >= 0 ? primaryIdx : 0,
    });

    widget.onNext?.call();
  }

  Future<void> _pickImage(ImageSource source) async {
    if (_photos.length >= 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Maximum 6 photos allowed in gallery')),
      );
      return;
    }

    try {
      setState(() => _isCompressing = true);
      final XFile? picked = await _picker.pickImage(
        source: source,
        maxWidth: 1920,
        maxHeight: 1920,
        imageQuality: 85,
      );

      if (picked == null) {
        if (!mounted) return;
        setState(() => _isCompressing = false);
        return;
      }

      // Validate file extension
      final lower = picked.path.toLowerCase();
      if (!lower.endsWith('.jpg') &&
          !lower.endsWith('.jpeg') &&
          !lower.endsWith('.png') &&
          !lower.endsWith('.webp')) {
        if (!mounted) return;
        setState(() => _isCompressing = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Unsupported format. Please select a JPG, PNG, or WebP image.',
            ),
          ),
        );
        return;
      }

      final isFirst = _photos.isEmpty;
      final bytes = await picked.readAsBytes();
      final ext = picked.path.split('.').last;
      final uploadedUrl = await DatabaseService.instance.uploadUserPhoto(
        bytes: bytes,
        extension: ext,
        isAvatar: isFirst,
      );

      final newItem = PhotoItem(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        path: uploadedUrl ?? picked.path,
        isLocalFile: uploadedUrl == null,
        isPrimary: isFirst,
      );

      if (!mounted) return;
      setState(() {
        _photos.add(newItem);
        _isCompressing = false;
      });
      if (uploadedUrl != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Photo uploaded securely.'),
            backgroundColor: AppColors.primary,
          ),
        );
      }
    } catch (e) {
      setState(() => _isCompressing = false);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Could not access image: $e')));
      }
    }
  }

  void _addStarterPortrait(String assetPath) {
    if (_photos.length >= 6) return;
    setState(() {
      _photos.add(
        PhotoItem(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          path: assetPath,
          isLocalFile: false,
          isPrimary: _photos.isEmpty,
        ),
      );
    });
  }

  void _showMediaSourceSelector() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Add Profile Photo',
                style: AppTextStyles.titleSm(
                  color: Theme.of(ctx).colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 16),
              ListTile(
                leading: const Icon(
                  Icons.photo_library_rounded,
                  color: AppColors.primary,
                ),
                title: const Text('Choose from Photo Gallery'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _pickImage(ImageSource.gallery);
                },
              ),
              ListTile(
                leading: const Icon(
                  Icons.camera_alt_rounded,
                  color: AppColors.primary,
                ),
                title: const Text('Capture with Camera'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _pickImage(ImageSource.camera);
                },
              ),
              const Divider(),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    Text(
                      'Or choose curated demo portrait:',
                      style: AppTextStyles.bodySm(
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(
                height: 70,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: _starterPortraits.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 12),
                  itemBuilder: (context, i) {
                    final asset = _starterPortraits[i];
                    return GestureDetector(
                      onTap: () {
                        Navigator.of(ctx).pop();
                        _addStarterPortrait(asset);
                      },
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.asset(
                          asset,
                          width: 60,
                          height: 60,
                          fit: BoxFit.cover,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _editPhotoOptions(PhotoItem photo) {
    final captionController = TextEditingController(text: photo.caption ?? '');
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 20,
          bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Photo Settings',
              style: AppTextStyles.titleSm(
                color: Theme.of(ctx).colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: captionController,
              maxLength: 100,
              decoration: InputDecoration(
                labelText: 'Add Caption / Context',
                hintText: 'e.g. Exploring Venice during Biennale',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: 12),
            if (!photo.isPrimary)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.star_rounded, color: Colors.amber),
                title: const Text('Set as Primary Profile Photo'),
                onTap: () {
                  setState(() {
                    for (final p in _photos) {
                      p.isPrimary = (p.id == photo.id);
                    }
                  });
                  Navigator.of(ctx).pop();
                },
              ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(
                Icons.delete_outline_rounded,
                color: AppColors.error,
              ),
              title: const Text(
                'Remove Photo',
                style: TextStyle(color: AppColors.error),
              ),
              onTap: () {
                setState(() {
                  _photos.removeWhere((p) => p.id == photo.id);
                  if (photo.isPrimary && _photos.isNotEmpty) {
                    _photos.first.isPrimary = true;
                  }
                });
                Navigator.of(ctx).pop();
              },
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () {
                  setState(() {
                    photo.caption = captionController.text.trim();
                  });
                  Navigator.of(ctx).pop();
                },
                child: const Text('Save Caption'),
              ),
            ),
          ],
        ),
      ),
    ).whenComplete(captionController.dispose);
  }

  Widget _buildPhotoSlot(int index) {
    if (index < _photos.length) {
      final photo = _photos[index];
      return Stack(
        fit: StackFit.expand,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: VyomNetworkImage.isNetworkReference(photo.path)
                ? VyomNetworkImage(imageUrl: photo.path, fit: BoxFit.cover)
                : (photo.isLocalFile && !kIsWeb
                      ? Image.file(File(photo.path), fit: BoxFit.cover)
                      : Image.asset(photo.path, fit: BoxFit.cover)),
          ),
          // Primary Badge
          if (photo.isPrimary)
            Positioned(
              top: 8,
              left: 8,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.star_rounded, color: Colors.white, size: 14),
                    SizedBox(width: 4),
                    Text(
                      'Primary',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          // Caption indicator
          if (photo.caption != null && photo.caption!.isNotEmpty)
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  gradient: AppColors.cardScrimGradient,
                  borderRadius: const BorderRadius.vertical(
                    bottom: Radius.circular(14),
                  ),
                ),
                child: Text(
                  photo.caption!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontSize: 11),
                ),
              ),
            ),
          // Tap overlay
          Positioned.fill(
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => _editPhotoOptions(photo),
              ),
            ),
          ),
        ],
      );
    } else {
      // Empty slot
      return GestureDetector(
        onTap: _showMediaSourceSelector,
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: AppColors.outlineVariant,
              style: BorderStyle.solid,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.add_a_photo_outlined,
                color: AppColors.primary,
                size: 28,
              ),
              const SizedBox(height: 6),
              Text(
                index == 0 ? 'Primary Photo' : 'Slot ${index + 1}',
                style: AppTextStyles.bodySm(color: AppColors.onSurfaceVariant),
              ),
            ],
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return OnboardingScaffold(
      stepNumber: 11,
      title: 'Profile Gallery & Photos',
      subtitle: 'Upload 1 to 6 photos. Real portraits build trust and trigger authentic algorithmic resonance.',
      isLoading: _isCompressing,
      onNext: _handleContinue,
      onBack: widget.onBack,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Security and consent reminder
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.verified_user_outlined,
                  color: AppColors.tertiary,
                  size: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Community Standards: Photos must be of yourself with your full consent. Group photos or photos of non-consenting individuals are strictly prohibited.',
                    style: AppTextStyles.bodySm(
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // 6-Photo Grid
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: 6,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              childAspectRatio: 0.78,
            ),
            itemBuilder: (context, index) => _buildPhotoSlot(index),
          ),

          const SizedBox(height: 20),
          Text(
            'Tip: Tap any uploaded photo to set as primary, write a caption, or delete it.',
            style: AppTextStyles.bodySm(color: AppColors.onSurfaceVariant),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}
