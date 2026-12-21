import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';

import '../../../core/routes/route_names.dart';
import '../../../core/services/database_service.dart';
import '../../../core/services/storage_media_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/buttons/primary_button.dart';
import '../../../core/widgets/cards/vyom_card.dart';
import '../models/community_feed_post_model.dart';
import 'create_community_sheet.dart';

enum PostPublishDestination { explore, circle }

/// Create Post Screen supporting two distinct publishing destinations:
/// - Mode A: Public Explore Post (no Circle membership required)
/// - Mode B: Circle Post (requires Circle selection & membership)
class CreatePostScreen extends StatefulWidget {
  final PostType postType;
  final String? initialCommunityId;
  final PostPublishDestination? destination;

  const CreatePostScreen({
    super.key,
    this.postType = PostType.standard,
    this.initialCommunityId,
    this.destination,
  });

  @override
  State<CreatePostScreen> createState() => _CreatePostScreenState();
}

class _CreatePostScreenState extends State<CreatePostScreen> {
  final _titleController = TextEditingController();
  final _bodyController = TextEditingController();
  List<Map<String, dynamic>> _communities = [];
  String? _selectedCommunityId;
  late PostPublishDestination _destination;
  bool _isLoadingCommunities = true;
  bool _isPublishing = false;
  MediaUploadStage _uploadStage = MediaUploadStage.idle;
  Uint8List? _selectedMediaBytes;
  String? _selectedMediaPathOrExt;
  String? _selectedMediaIdempotencyKey;
  MediaKind _selectedMediaKind = MediaKind.image;
  final ImagePicker _picker = ImagePicker();

  bool get _isLockedToCircle => widget.initialCommunityId != null;
  bool get _isCircleMode => _destination == PostPublishDestination.circle;
  bool get _hasContent =>
      _bodyController.text.trim().isNotEmpty || _selectedMediaBytes != null;

  @override
  void initState() {
    super.initState();
    _destination =
        widget.destination ??
        (widget.initialCommunityId != null
            ? PostPublishDestination.circle
            : PostPublishDestination.explore);
    _bodyController.addListener(() {
      if (mounted) setState(() {});
    });
    _loadCommunities();
  }

  Future<void> _loadCommunities() async {
    final communities = await DatabaseService.instance.fetchMyCommunities();
    if (!mounted) return;
    setState(() {
      _communities = communities;
      _selectedCommunityId =
          communities.any(
            (community) =>
                community['id']?.toString() == widget.initialCommunityId,
          )
          ? widget.initialCommunityId
          : communities.isEmpty
          ? null
          : communities.first['id']?.toString();
      _isLoadingCommunities = false;
    });
  }

  @override
  void dispose() {
    _titleController.dispose();
    _bodyController.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto({ImageSource source = ImageSource.gallery}) async {
    if (_isPublishing) return;
    try {
      final XFile? image = await _picker.pickImage(
        source: source,
        imageQuality: 85,
        maxWidth: 1600,
      );
      if (image == null || !mounted) return;
      final bytes = await image.readAsBytes();
      if (!mounted) return;
      final rawExt = image.name.isNotEmpty ? image.name : image.path;
      final validation = StorageMediaService.validateMedia(
        bytes: bytes,
        bucket: 'photos',
        rawPathOrExt: rawExt,
        fallbackKind: MediaKind.image,
      );
      if (!validation.isValid) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: context.vyomColors.error,
            content: Text(
              validation.errorMessage ?? 'Selected image is not supported.',
            ),
          ),
        );
        return;
      }
      setState(() {
        _selectedMediaBytes = bytes;
        _selectedMediaPathOrExt = validation.normalizedExtension;
        _selectedMediaIdempotencyKey = const Uuid().v4();
        _selectedMediaKind = MediaKind.image;
      });
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not access photo library.')),
      );
    }
  }

  Future<void> _pickVideo() async {
    if (_isPublishing) return;
    try {
      final XFile? video = await _picker.pickVideo(
        source: ImageSource.gallery,
        maxDuration: const Duration(seconds: 60),
      );
      if (video == null || !mounted) return;
      final bytes = await video.readAsBytes();
      if (!mounted) return;
      final rawExt = video.name.isNotEmpty ? video.name : video.path;
      final validation = StorageMediaService.validateMedia(
        bytes: bytes,
        bucket: 'photos',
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
        _selectedMediaBytes = bytes;
        _selectedMediaPathOrExt = validation.normalizedExtension;
        _selectedMediaIdempotencyKey = const Uuid().v4();
        _selectedMediaKind = MediaKind.video;
      });
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not access video library.')),
      );
    }
  }

  Future<void> _submitPost() async {
    if (_isPublishing) return;
    final title = _titleController.text.trim();
    final body = _bodyController.text.trim();
    if (body.isEmpty && _selectedMediaBytes == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Write something or attach media before publishing.'),
        ),
      );
      return;
    }

    String? communityId;
    String circleName = 'Explore';

    if (_isCircleMode) {
      if (title.isEmpty && body.isEmpty && _selectedMediaBytes == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Add a title, message, or media for your Circle post.',
            ),
          ),
        );
        return;
      }
      communityId = _selectedCommunityId;
      if (communityId == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Select a Circle or switch to Public Explore.'),
          ),
        );
        return;
      }
      final community = _communities.firstWhere(
        (row) => row['id']?.toString() == communityId,
        orElse: () => <String, dynamic>{},
      );
      circleName = community['name']?.toString() ?? 'Community';
    }

    setState(() {
      _isPublishing = true;
      _uploadStage = _selectedMediaBytes != null
          ? MediaUploadStage.uploading
          : MediaUploadStage.publishing;
    });

    String? mediaUrl;
    String mediaType = 'image';
    if (_selectedMediaBytes != null) {
      final uploadResult = await DatabaseService.instance
          .uploadCommunityPostMedia(
            bytes: _selectedMediaBytes!,
            rawPathOrExt: _selectedMediaPathOrExt ?? 'jpg',
            fallbackKind: _selectedMediaKind,
            idempotencyKey: _selectedMediaIdempotencyKey,
          );
      mediaUrl = uploadResult.url;
      mediaType = uploadResult.mediaType;
      if (mediaUrl == null) {
        if (mounted) {
          setState(() {
            _isPublishing = false;
            _uploadStage = MediaUploadStage.failed;
          });
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: context.vyomColors.error,
              content: Text(
                uploadResult.errorMessage ??
                    'Media upload failed. Your post was not published.',
              ),
            ),
          );
        }
        return;
      }
    }

    if (mounted) {
      setState(() => _uploadStage = MediaUploadStage.publishing);
    }

    final effectiveTitle = title.isNotEmpty
        ? title
        : (body.isNotEmpty
              ? ''
              : (_selectedMediaKind == MediaKind.video
                    ? 'Video in $circleName'
                    : 'Photo in $circleName'));

    final ok = await DatabaseService.instance.createCommunityPost(
      circleName: circleName,
      communityId: communityId,
      title: effectiveTitle,
      content: body,
      tags: _isCircleMode
          ? const ['Discussion', 'Community']
          : const ['Explore'],
      mediaUrl: mediaUrl,
      mediaType: mediaType,
      postType: widget.postType == PostType.question
          ? 'question'
          : _isCircleMode
          ? 'conversation'
          : 'thought',
    );

    if (!ok && mediaUrl != null) {
      await StorageMediaService.instance.removeObjectQuietly(
        reference: mediaUrl,
      );
    }

    if (!mounted) return;
    setState(() {
      _isPublishing = false;
      _uploadStage = ok ? MediaUploadStage.completed : MediaUploadStage.failed;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: ok
            ? context.vyomColors.primary
            : context.vyomColors.error,
        content: Text(
          ok
              ? (_isCircleMode
                    ? 'Published to $circleName!'
                    : 'Published to Explore!')
              : (DatabaseService.instance.lastCommunityPostError ??
                    'Could not publish post. Please sign in and try again.'),
        ),
        action:
            !ok &&
                (DatabaseService.instance.lastCommunityPostError
                        ?.toLowerCase()
                        .contains('onboarding') ==
                    true)
            ? SnackBarAction(
                label: 'Verify Age',
                textColor: Colors.white,
                onPressed: () {
                  Navigator.pushNamed(context, RouteNames.onboardingFlow);
                },
              )
            : null,
      ),
    );
    if (ok) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.vyomColors;
    final canPublish =
        !_isPublishing &&
        _hasContent &&
        (!_isCircleMode || _selectedCommunityId != null);

    return Scaffold(
      backgroundColor: tokens.background,
      appBar: AppBar(
        leading: IconButton(
          icon: Icon(Icons.close, size: 20, color: tokens.textPrimary),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: Text(
          widget.postType == PostType.question
              ? 'Ask the Community'
              : _isCircleMode
              ? 'Create Circle Post'
              : 'Create Post',
          style: AppTextStyles.titleSm(color: tokens.textPrimary),
        ),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppDimensions.gutter),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Destination Switcher (unless locked to a specific Circle)
            if (!_isLockedToCircle && _communities.isNotEmpty) ...[
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: tokens.surfaceSecondary,
                  borderRadius: AppDimensions.roundedFull,
                  border: Border.all(color: tokens.border),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _buildDestinationChip(
                        label: 'Public Explore',
                        icon: Icons.public_rounded,
                        selected: !_isCircleMode,
                        onTap: _isPublishing
                            ? null
                            : () => setState(
                                () => _destination =
                                    PostPublishDestination.explore,
                              ),
                      ),
                    ),
                    Expanded(
                      child: _buildDestinationChip(
                        label: 'Circle Post',
                        icon: Icons.groups_outlined,
                        selected: _isCircleMode,
                        onTap: _isPublishing
                            ? null
                            : () => setState(
                                () => _destination =
                                    PostPublishDestination.circle,
                              ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
            ],

            // Destination Indicator / Circle Picker
            if (!_isCircleMode)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: tokens.primarySoft,
                  borderRadius: AppDimensions.roundedDefault,
                  border: Border.all(color: tokens.borderSubtle),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.public_rounded,
                      size: 18,
                      color: tokens.interactiveAccent,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Public • Visible to everyone on Explore',
                        style: AppTextStyles.labelSm(
                          color: tokens.interactiveAccent,
                        ).copyWith(fontSize: 12),
                      ),
                    ),
                  ],
                ),
              )
            else if (_isLoadingCommunities)
              const Center(child: CircularProgressIndicator())
            else if (_communities.isEmpty)
              VyomCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Join a Circle to post in a community, or switch to Public Explore.',
                      style: AppTextStyles.bodySm(color: tokens.textSecondary),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: [
                        FilledButton.tonal(
                          onPressed: () => CreateCommunitySheet.show(
                            context,
                            onCreated: _loadCommunities,
                          ),
                          child: const Text('Create Circle'),
                        ),
                        TextButton(
                          onPressed: () => setState(
                            () => _destination = PostPublishDestination.explore,
                          ),
                          child: const Text('Switch to Public Explore'),
                        ),
                      ],
                    ),
                  ],
                ),
              )
            else
              VyomCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _selectedCommunityId,
                    isExpanded: true,
                    dropdownColor: tokens.surfaceElevated,
                    icon: Icon(
                      Icons.arrow_drop_down,
                      color: tokens.interactiveAccent,
                    ),
                    items: _communities.map((community) {
                      final id = community['id']?.toString();
                      return DropdownMenuItem<String>(
                        value: id,
                        child: Text(
                          'Circle: ${community['name']?.toString() ?? 'Community'}',
                          style: AppTextStyles.bodySm(
                            color: tokens.textPrimary,
                          ),
                        ),
                      );
                    }).toList(),
                    onChanged: _isPublishing || _isLockedToCircle
                        ? null
                        : (value) =>
                              setState(() => _selectedCommunityId = value),
                  ),
                ),
              ),
            const SizedBox(height: 16),

            // Title (required in Circle mode, optional in Public Explore)
            TextField(
              controller: _titleController,
              maxLength: 120,
              style: AppTextStyles.titleSm(color: tokens.textPrimary),
              decoration: InputDecoration(
                hintText: _isCircleMode
                    ? 'Discussion title...'
                    : 'Headline (optional)...',
                hintStyle: AppTextStyles.titleSm(color: tokens.textSecondary),
                filled: true,
                fillColor: tokens.surface,
              ),
            ),
            const SizedBox(height: 14),

            // Body
            TextField(
              controller: _bodyController,
              maxLines: 7,
              maxLength: 5000,
              style: AppTextStyles.bodyMd(color: tokens.textPrimary),
              decoration: InputDecoration(
                hintText: _isCircleMode
                    ? 'Share your perspective or question with the Circle...'
                    : 'Share a thought, photo, or moment on Explore...',
                hintStyle: AppTextStyles.bodySm(color: tokens.textSecondary),
                filled: true,
                fillColor: tokens.surface,
              ),
            ),
            const SizedBox(height: 14),

            // Media Attachment (Photo Gallery, Camera, Video)
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _isPublishing
                        ? null
                        : () => _pickPhoto(source: ImageSource.gallery),
                    icon: Icon(
                      Icons.add_photo_alternate_outlined,
                      size: 18,
                      color: tokens.interactiveAccent,
                    ),
                    label: Text(
                      _selectedMediaBytes == null
                          ? 'Photo'
                          : _selectedMediaKind == MediaKind.video
                          ? 'Replace Video'
                          : 'Replace Photo',
                      style: AppTextStyles.labelSm(
                        color: tokens.interactiveAccent,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: tokens.border),
                      shape: RoundedRectangleBorder(
                        borderRadius: AppDimensions.roundedDefault,
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  onPressed: _isPublishing
                      ? null
                      : () => _pickPhoto(source: ImageSource.camera),
                  icon: Icon(
                    Icons.photo_camera_outlined,
                    size: 18,
                    color: tokens.interactiveAccent,
                  ),
                  label: Text(
                    'Camera',
                    style: AppTextStyles.labelSm(
                      color: tokens.interactiveAccent,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: tokens.border),
                    shape: RoundedRectangleBorder(
                      borderRadius: AppDimensions.roundedDefault,
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 12,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  onPressed: _isPublishing ? null : _pickVideo,
                  icon: Icon(
                    Icons.videocam_outlined,
                    size: 18,
                    color: tokens.interactiveAccent,
                  ),
                  label: Text(
                    'Video',
                    style: AppTextStyles.labelSm(
                      color: tokens.interactiveAccent,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: tokens.border),
                    shape: RoundedRectangleBorder(
                      borderRadius: AppDimensions.roundedDefault,
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 12,
                    ),
                  ),
                ),
              ],
            ),
            if (_selectedMediaBytes != null) ...[
              const SizedBox(height: 10),
              Stack(
                children: [
                  ClipRRect(
                    borderRadius: AppDimensions.roundedDefault,
                    child: _selectedMediaKind == MediaKind.video
                        ? Container(
                            height: 140,
                            width: double.infinity,
                            color: tokens.surfaceSecondary,
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.videocam_rounded,
                                  size: 40,
                                  color: tokens.interactiveAccent,
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Video attached (${(_selectedMediaBytes!.length / (1024 * 1024)).toStringAsFixed(1)} MB)',
                                  style: AppTextStyles.labelSm(
                                    color: tokens.textPrimary,
                                  ),
                                ),
                              ],
                            ),
                          )
                        : Image.memory(
                            _selectedMediaBytes!,
                            height: 200,
                            width: double.infinity,
                            fit: BoxFit.cover,
                          ),
                  ),
                  if (!_isPublishing)
                    Positioned(
                      top: 8,
                      right: 8,
                      child: InkWell(
                        onTap: () => setState(() {
                          _selectedMediaBytes = null;
                          _selectedMediaPathOrExt = null;
                        }),
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.65),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.close,
                            size: 16,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
            if (_isCircleMode) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: tokens.surfaceSecondary,
                  borderRadius: AppDimensions.roundedSm,
                  border: Border.all(color: tokens.borderSubtle, width: 0.8),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.shield_outlined,
                      size: 16,
                      color: tokens.interactiveAccent,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Circle posts are moderated by Circle admins for respectful discussion.',
                        style: AppTextStyles.labelSm(
                          color: tokens.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (_isPublishing) ...[
              const SizedBox(height: 16),
              LinearProgressIndicator(
                backgroundColor: tokens.surfaceSecondary,
                color: tokens.primary,
              ),
              const SizedBox(height: 6),
              Text(
                _uploadStage == MediaUploadStage.uploading
                    ? 'Uploading media...'
                    : 'Publishing post...',
                textAlign: TextAlign.center,
                style: AppTextStyles.labelSm(color: tokens.interactiveAccent),
              ),
            ],
            const SizedBox(height: 24),

            PrimaryButton(
              text: _isPublishing
                  ? 'Publishing...'
                  : _isCircleMode
                  ? 'Publish to Circle'
                  : 'Publish Post',
              icon: _isPublishing ? null : Icons.send,
              onPressed: canPublish ? _submitPost : null,
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildDestinationChip({
    required String label,
    required IconData icon,
    required bool selected,
    required VoidCallback? onTap,
  }) {
    final tokens = context.vyomColors;
    return InkWell(
      onTap: onTap,
      borderRadius: AppDimensions.roundedFull,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: BoxDecoration(
          color: selected ? tokens.primary : Colors.transparent,
          borderRadius: AppDimensions.roundedFull,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 15,
              color: selected ? tokens.textOnPrimary : tokens.textSecondary,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style:
                  AppTextStyles.labelSm(
                    color: selected
                        ? tokens.textOnPrimary
                        : tokens.textSecondary,
                  ).copyWith(
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}
