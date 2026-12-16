import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/widgets/experience/vyom_experience_scaffold.dart';
import '../../profile/widgets/vyom_profile_section_card.dart';
import '../services/advanced_experiences_service.dart';

class VoicePersonalityScreen extends StatefulWidget {
  const VoicePersonalityScreen({super.key});

  @override
  State<VoicePersonalityScreen> createState() => _VoicePersonalityScreenState();
}

class _VoicePersonalityScreenState extends State<VoicePersonalityScreen> {
  bool _isLoading = true;
  bool _isUploading = false;
  Map<String, dynamic>? _asset;
  File? _pendingFile;
  int _pendingDurationSeconds = 20;
  String _visibility = 'connections';
  VideoPlayerController? _player;
  bool _isPlaying = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadVoiceAsset();
  }

  @override
  void dispose() {
    _player?.dispose();
    super.dispose();
  }

  Future<void> _loadVoiceAsset() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final asset = await AdvancedExperiencesService.instance
          .fetchMyVoiceAsset();
      if (!mounted) return;
      setState(() {
        _asset = asset;
        _visibility = asset?['visibility']?.toString() ?? 'connections';
        _isLoading = false;
      });
      final signedUrl = asset?['signed_url']?.toString();
      if (signedUrl != null && signedUrl.isNotEmpty) {
        await _initNetworkPlayer(signedUrl);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _error = 'Could not load your voice profile.';
      });
    }
  }

  Future<void> _initNetworkPlayer(String url) async {
    await _player?.dispose();
    final ctrl = VideoPlayerController.networkUrl(Uri.parse(url));
    try {
      await ctrl.initialize();
      ctrl.addListener(_onPlayerTick);
      if (!mounted) {
        await ctrl.dispose();
        return;
      }
      setState(() {
        _player = ctrl;
        _isPlaying = false;
      });
    } catch (_) {
      await ctrl.dispose();
    }
  }

  Future<void> _initFilePlayer(File file) async {
    await _player?.dispose();
    final ctrl = VideoPlayerController.file(file);
    try {
      await ctrl.initialize();
      ctrl.addListener(_onPlayerTick);
      final secs = ctrl.value.duration.inSeconds;
      if (!mounted) {
        await ctrl.dispose();
        return;
      }
      setState(() {
        _player = ctrl;
        _isPlaying = false;
        if (secs > 0) {
          _pendingDurationSeconds = secs.clamp(1, 60);
        }
      });
    } catch (_) {
      await ctrl.dispose();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Could not preview this audio format on this device.',
            ),
          ),
        );
      }
    }
  }

  void _onPlayerTick() {
    if (!mounted || _player == null) return;
    final playing = _player!.value.isPlaying;
    if (playing != _isPlaying) {
      setState(() => _isPlaying = playing);
    }
  }

  Future<void> _pickAudioClip() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.audio,
        allowMultiple: false,
      );
      if (result == null || result.files.isEmpty) return;
      final path = result.files.single.path;
      if (path == null) return;
      final file = File(path);
      setState(() => _pendingFile = file);
      await _initFilePlayer(file);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not select audio file: $e')),
      );
    }
  }

  Future<void> _togglePlayback() async {
    final player = _player;
    if (player == null || !player.value.isInitialized) return;
    if (player.value.isPlaying) {
      await player.pause();
    } else {
      if (player.value.position >= player.value.duration) {
        await player.seekTo(Duration.zero);
      }
      await player.play();
    }
  }

  Future<void> _uploadPending() async {
    final file = _pendingFile;
    if (file == null || _isUploading) return;
    setState(() => _isUploading = true);
    try {
      final saved = await AdvancedExperiencesService.instance.uploadVoiceIntro(
        file: file,
        durationSeconds: _pendingDurationSeconds,
        visibility: _visibility,
      );
      if (!mounted) return;
      setState(() {
        _asset = saved;
        _pendingFile = null;
        _isUploading = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Voice personality intro uploaded!')),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isUploading = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Upload failed: $e')));
    }
  }

  Future<void> _updateVisibility(String value) async {
    setState(() => _visibility = value);
    if (_asset == null) return;
    try {
      await AdvancedExperiencesService.instance.updateVoiceVisibility(value);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Voice visibility updated.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not update visibility: $e')),
      );
    }
  }

  Future<void> _deleteVoice() async {
    try {
      final path = _asset?['object_path']?.toString();
      await _player?.pause();
      await _player?.dispose();
      _player = null;
      await AdvancedExperiencesService.instance.deleteVoiceIntro(path);
      if (!mounted) return;
      setState(() {
        _asset = null;
        _pendingFile = null;
        _isPlaying = false;
      });
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Voice intro removed.')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not remove voice intro: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final textCol = ThemeController.textColor(context);
    final subCol = ThemeController.subtextColor(context);
    final hasAudio = _pendingFile != null || _asset != null;

    return VyomExperienceScaffold(
      title: 'Voice Personality',
      subtitle: '15–30 second voice introduction',
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            )
          : _error != null
          ? VyomExperienceStateView(
              icon: Icons.mic_off_rounded,
              title: 'Unable to Load Voice Profile',
              message: _error!,
              actionLabel: 'Retry',
              onAction: _loadVoiceAsset,
            )
          : ListView(
              padding: const EdgeInsets.all(AppDimensions.gutter),
              children: [
                const VyomExperienceHeroCard(
                  icon: Icons.graphic_eq_rounded,
                  badge: 'VOICE INTRO',
                  title: 'Let People Hear Your Vibe',
                  description: 'Share a short 15–30 second voice clip introducing yourself, your favorite weekend plan, or a quick fun fact.',
                ),
                const SizedBox(height: 16),
                VyomProfileSectionCard(
                  icon: Icons.mic_rounded,
                  title: _pendingFile != null
                      ? 'Preview New Clip'
                      : _asset != null
                      ? 'Your Active Voice Intro'
                      : 'Add Your Voice Intro',
                  subtitle:
                      'Supported formats: M4A, AAC, MP3, WAV, OGG (max 10 MB)',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (hasAudio) ...[
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: ThemeController.surfaceLow(context),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Row(
                            children: [
                              IconButton.filled(
                                onPressed: _togglePlayback,
                                style: IconButton.styleFrom(
                                  backgroundColor: AppColors.primary,
                                ),
                                icon: Icon(
                                  _isPlaying
                                      ? Icons.pause_rounded
                                      : Icons.play_arrow_rounded,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _pendingFile != null
                                          ? 'Ready to upload ($_pendingDurationSeconds s)'
                                          : 'Saved voice intro (${_asset?['duration_seconds'] ?? _pendingDurationSeconds} s)',
                                      style: AppTextStyles.labelMd(
                                        color: textCol,
                                      ).copyWith(fontWeight: FontWeight.w700),
                                    ),
                                    Text(
                                      'Tap play to preview audio',
                                      style: AppTextStyles.bodySm(
                                        color: subCol,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (_asset != null && _pendingFile == null)
                                IconButton(
                                  onPressed: _deleteVoice,
                                  icon: const Icon(
                                    Icons.delete_outline_rounded,
                                    color: AppColors.error,
                                  ),
                                  tooltip: 'Delete voice intro',
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _isUploading ? null : _pickAudioClip,
                              icon: const Icon(Icons.audio_file_rounded),
                              label: Text(
                                hasAudio
                                    ? 'Replace Audio Clip'
                                    : 'Select Audio Clip',
                              ),
                            ),
                          ),
                          if (_pendingFile != null) ...[
                            const SizedBox(width: 10),
                            Expanded(
                              child: FilledButton.icon(
                                onPressed: _isUploading ? null : _uploadPending,
                                style: FilledButton.styleFrom(
                                  backgroundColor: AppColors.primary,
                                ),
                                icon: _isUploading
                                    ? const SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      )
                                    : const Icon(Icons.cloud_upload_rounded),
                                label: Text(
                                  _isUploading ? 'Uploading...' : 'Upload',
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                VyomProfileSectionCard(
                  icon: Icons.visibility_outlined,
                  title: 'Who Can Hear Your Voice?',
                  subtitle: 'Private clips are never shown publicly',
                  child: Column(
                    children: [
                      for (final opt in const [
                        (
                          'public',
                          'Everyone on VYOM',
                          'Plays on your public profile',
                        ),
                        (
                          'connections',
                          'Connections Only',
                          'Only people connected with you',
                        ),
                        (
                          'private',
                          'Only Me (Private)',
                          'Hidden from other users',
                        ),
                      ])
                        RadioListTile<String>(
                          value: opt.$1,
                          groupValue: _visibility,
                          activeColor: AppColors.primary,
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            opt.$2,
                            style: AppTextStyles.labelMd(color: textCol),
                          ),
                          subtitle: Text(
                            opt.$3,
                            style: AppTextStyles.bodySm(color: subCol),
                          ),
                          onChanged: (v) {
                            if (v != null) _updateVisibility(v);
                          },
                        ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}
