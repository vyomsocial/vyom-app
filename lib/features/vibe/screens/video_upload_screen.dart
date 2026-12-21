import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';

import '../../../core/services/app_permission_service.dart';
import '../../../core/services/database_service.dart';
import '../../../core/services/storage_media_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/buttons/primary_button.dart';

/// Video Upload & Vibe Creation Screen
/// Allows users to record, select, validate, caption, and publish their video vibe prompts.
class VideoUploadScreen extends StatefulWidget {
  const VideoUploadScreen({super.key});

  @override
  State<VideoUploadScreen> createState() => _VideoUploadScreenState();
}

class _VideoUploadScreenState extends State<VideoUploadScreen> {
  final TextEditingController _captionController = TextEditingController();
  final ImagePicker _picker = ImagePicker();
  XFile? _selectedVideo;
  int? _selectedVideoBytesLength;
  String? _selectedVideoExt;
  String? _uploadIdempotencyKey;
  String _selectedPrompt = 'My Sunday morning ritual ☕';
  String _selectedSound = 'Acoustic Soul — Velvet Chill';
  bool _verifiedOnly = false;
  bool _isUploading = false;
  double _uploadProgress = 0.0;
  MediaUploadStage _uploadStage = MediaUploadStage.idle;

  final List<String> _prompts = [
    'My Sunday morning ritual ☕',
    'What makes me laugh uncontrollably 😂',
    'My ideal romantic evening looks like 🍷',
    'A controversial opinion I will defend 🎙️',
    'Teach me something about...',
  ];

  final List<String> _sounds = [
    'Acoustic Soul — Velvet Chill',
    'Midnight in Paris — Jazz Noir',
    'Golden Hour Ambient — Horizon',
    'Original Voice Note (Microphone)',
  ];

  @override
  void dispose() {
    _captionController.dispose();
    super.dispose();
  }

  Future<void> _pickVideo(ImageSource source) async {
    if (_isUploading) return;
    try {
      final hasPermission = source == ImageSource.camera
          ? await AppPermissionService.instance.ensureCameraPermission(context)
          : await AppPermissionService.instance.ensureGalleryPermission(
              context,
            );
      if (!hasPermission || !mounted) return;
      final XFile? video = await _picker.pickVideo(
        source: source,
        maxDuration: const Duration(seconds: 60),
      );
      if (video == null || !mounted) return;
      final bytes = await video.readAsBytes();
      if (!mounted) return;
      final rawExt = video.name.isNotEmpty ? video.name : video.path;
      final validation = StorageMediaService.validateMedia(
        bytes: bytes,
        bucket: 'vibe-videos',
        rawPathOrExt: rawExt,
        fallbackKind: MediaKind.video,
      );
      if (!validation.isValid) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: context.vyomColors.error,
            content: Text(
              validation.errorMessage ?? 'Selected video is not supported.',
            ),
          ),
        );
        return;
      }
      setState(() {
        _selectedVideo = video;
        _selectedVideoBytesLength = bytes.length;
        _selectedVideoExt = validation.normalizedExtension;
        _uploadIdempotencyKey = const Uuid().v4();
        _uploadStage = MediaUploadStage.idle;
      });
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Could not access video.')));
    }
  }

  Future<void> _publishVibe() async {
    if (_isUploading) return;
    if (_selectedVideo == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please record or select a video first.')),
      );
      return;
    }

    setState(() {
      _isUploading = true;
      _uploadStage = MediaUploadStage.validating;
      _uploadProgress = 0.15;
    });

    try {
      final bytes = await _selectedVideo!.readAsBytes();
      if (!mounted) return;
      final rawExt =
          _selectedVideoExt ??
          (_selectedVideo!.name.isNotEmpty
              ? _selectedVideo!.name
              : _selectedVideo!.path);
      final validation = StorageMediaService.validateMedia(
        bytes: bytes,
        bucket: 'vibe-videos',
        rawPathOrExt: rawExt,
        fallbackKind: MediaKind.video,
      );
      if (!validation.isValid) {
        setState(() {
          _isUploading = false;
          _uploadStage = MediaUploadStage.failed;
          _uploadProgress = 0.0;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: context.vyomColors.error,
            content: Text(
              validation.errorMessage ?? 'Video validation failed.',
            ),
          ),
        );
        return;
      }

      setState(() {
        _uploadStage = MediaUploadStage.uploading;
        _uploadProgress = 0.55;
      });

      final url = await DatabaseService.instance.uploadVibeVideo(
        bytes: bytes,
        extension: validation.normalizedExtension,
        prompt: _selectedPrompt,
        audioTrack: _selectedSound,
        caption: _captionController.text,
        idempotencyKey: _uploadIdempotencyKey,
        onProgress: (progress, stage) {
          if (!mounted) return;
          setState(() {
            _uploadProgress = progress;
            _uploadStage = stage;
          });
        },
      );

      if (!mounted) return;
      setState(() {
        _isUploading = false;
        _uploadStage = url != null
            ? MediaUploadStage.completed
            : MediaUploadStage.failed;
        _uploadProgress = url != null ? 1.0 : 0.0;
      });

      if (url != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Vibe published!'),
            backgroundColor: context.vyomColors.primary,
            duration: const Duration(seconds: 2),
          ),
        );
        Navigator.pop(context, true);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              DatabaseService.instance.lastVibeUploadError ??
                  'Upload failed. Please sign in and check your network.',
            ),
            backgroundColor: context.vyomColors.error,
          ),
        );
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isUploading = false;
        _uploadStage = MediaUploadStage.failed;
        _uploadProgress = 0.0;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Could not publish Vibe. Please retry.'),
          backgroundColor: context.vyomColors.error,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.vyomColors;
    final sizeMb = _selectedVideoBytesLength != null
        ? (_selectedVideoBytesLength! / (1024 * 1024)).toStringAsFixed(1)
        : null;

    return Scaffold(
      backgroundColor: tokens.background,
      appBar: AppBar(
        title: Text(
          'Post a Vibe',
          style: AppTextStyles.headlineSm(color: tokens.textPrimary)
              .copyWith(fontWeight: FontWeight.w700),
        ),
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back_ios_new,
            size: 20,
            color: tokens.textPrimary,
          ),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppDimensions.gutter),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Video Preview / Recorder Container
            Container(
              height: 260,
              width: double.infinity,
              decoration: BoxDecoration(
                color: const Color(0xFF100D14),
                borderRadius: AppDimensions.roundedDefault,
                border: Border.all(color: tokens.border),
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          _selectedVideo != null
                              ? Icons.check_circle_outline
                              : Icons.videocam_outlined,
                          size: 52,
                          color: _selectedVideo != null
                              ? tokens.primary
                              : Colors.white54,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          _selectedVideo != null
                              ? 'Selected: ${_selectedVideo!.name}${sizeMb != null ? ' ($sizeMb MB)' : ''}'
                              : 'Record or Select a Video',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Up to 1 minute • Max 250 MB • MP4 / MOV',
                          style: TextStyle(color: Colors.white60, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  Positioned(
                    bottom: 16,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _buildMediaOptionButton(
                          Icons.camera_alt_outlined,
                          'Camera',
                          () => _pickVideo(ImageSource.camera),
                        ),
                        const SizedBox(width: 14),
                        _buildMediaOptionButton(
                          Icons.photo_library_outlined,
                          'Gallery',
                          () => _pickVideo(ImageSource.gallery),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Prompt Selector
            Text(
              'Select a Vibe Prompt',
              style: AppTextStyles.titleSm(color: tokens.textPrimary),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: tokens.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: tokens.border),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: _selectedPrompt,
                  isExpanded: true,
                  dropdownColor: tokens.surfaceElevated,
                  icon: Icon(Icons.keyboard_arrow_down, color: tokens.primary),
                  items: _prompts.map((p) {
                    return DropdownMenuItem(
                      value: p,
                      child: Text(
                        p,
                        style: AppTextStyles.bodySm(color: tokens.textPrimary),
                      ),
                    );
                  }).toList(),
                  onChanged: _isUploading
                      ? null
                      : (val) {
                          if (val != null) {
                            setState(() => _selectedPrompt = val);
                          }
                        },
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Caption
            Text(
              'Vibe Caption & Tags',
              style: AppTextStyles.titleSm(color: tokens.textPrimary),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _captionController,
              maxLines: 3,
              style: AppTextStyles.bodyMd(color: tokens.textPrimary),
              decoration: InputDecoration(
                hintText: 'Share what makes this moment genuine...',
                hintStyle: AppTextStyles.bodySm(color: tokens.textSecondary),
                filled: true,
                fillColor: tokens.surface,
              ),
            ),
            const SizedBox(height: 16),

            // Background Soundtrack
            Text(
              'Soundtrack / Audio',
              style: AppTextStyles.titleSm(color: tokens.textPrimary),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: tokens.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: tokens.border),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: _selectedSound,
                  isExpanded: true,
                  dropdownColor: tokens.surfaceElevated,
                  icon: Icon(Icons.music_note, color: tokens.primary),
                  items: _sounds.map((s) {
                    return DropdownMenuItem(
                      value: s,
                      child: Text(
                        s,
                        style: AppTextStyles.bodySm(color: tokens.textPrimary),
                      ),
                    );
                  }).toList(),
                  onChanged: _isUploading
                      ? null
                      : (val) {
                          if (val != null) {
                            setState(() => _selectedSound = val);
                          }
                        },
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Privacy Switch
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: tokens.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: tokens.border),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Verified Matches Only',
                          style: AppTextStyles.labelMd(
                            color: tokens.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Only show this Vibe to ID-verified users',
                          style: AppTextStyles.caption(
                            color: tokens.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: _verifiedOnly,
                    onChanged: _isUploading
                        ? null
                        : (val) => setState(() => _verifiedOnly = val),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Progress bar if uploading
            if (_isUploading) ...[
              LinearProgressIndicator(
                value: _uploadProgress,
                backgroundColor: tokens.surfaceSecondary,
                color: tokens.primary,
              ),
              const SizedBox(height: 8),
              Center(
                child: Text(
                  '${_uploadStage == MediaUploadStage.validating ? 'Validating video' : 'Uploading & publishing'}... ${(_uploadProgress * 100).toInt()}%',
                  style: AppTextStyles.caption(color: tokens.primary),
                ),
              ),
              const SizedBox(height: 16),
            ],

            // Submit Button
            PrimaryButton(
              text: _isUploading ? 'Publishing...' : 'Publish Vibe',
              icon: _isUploading ? null : Icons.auto_awesome,
              onPressed: _isUploading ? null : _publishVibe,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMediaOptionButton(
    IconData icon,
    String label,
    VoidCallback onTap,
  ) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.white30),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: Colors.white, size: 18),
            const SizedBox(width: 6),
            Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
