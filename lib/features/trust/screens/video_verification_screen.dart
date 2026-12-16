import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../../core/services/database_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/buttons/primary_button.dart';

/// Captures a verification video for manual Trust & Safety review.
class VideoVerificationScreen extends StatefulWidget {
  const VideoVerificationScreen({super.key});

  @override
  State<VideoVerificationScreen> createState() =>
      _VideoVerificationScreenState();
}

class _VideoVerificationScreenState extends State<VideoVerificationScreen> {
  final ImagePicker _picker = ImagePicker();
  int _step = 0;
  bool _isProcessing = false;

  Future<void> _nextStep() async {
    if (_step < 2) {
      setState(() => _step++);
      return;
    }

    try {
      final camStatus = await Permission.camera.request();
      if (!camStatus.isGranted) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Camera permission is required for Video Verification.',
            ),
            backgroundColor: AppColors.error,
          ),
        );
        return;
      }

      final video = await _picker.pickVideo(
        source: ImageSource.camera,
        preferredCameraDevice: CameraDevice.front,
        maxDuration: const Duration(seconds: 6),
      );
      if (video == null || !mounted) return;
      setState(() => _isProcessing = true);
      final bytes = await video.readAsBytes();
      final submitted = await DatabaseService.instance.submitVerificationMedia(
        bytes: bytes,
        fileName: 'video_verification.mp4',
        contentType: 'video/mp4',
      );
      if (!submitted) {
        throw StateError('The verification video could not be submitted.');
      }
      if (!mounted) return;
      setState(() {
        _isProcessing = false;
        _step = 3;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isProcessing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not submit verification video: $e'),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close, color: Colors.white),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: Text(
          'Video Verification',
          style: AppTextStyles.titleSm(color: Colors.white),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppDimensions.gutter),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_step < 3) ...[
                Text(
                  _getStepTitle(),
                  textAlign: TextAlign.center,
                  style: AppTextStyles.headlineSm(color: Colors.white)
                      .copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                Text(
                  _getStepDescription(),
                  textAlign: TextAlign.center,
                  style: AppTextStyles.bodySm(color: Colors.white70),
                ),
                const Spacer(),

                // Facial Oval Scanner Frame
                Center(
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Container(
                        width: 240,
                        height: 320,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.all(
                            Radius.elliptical(240, 320),
                          ),
                          border: Border.all(
                            color: _isProcessing
                                ? Colors.green
                                : AppColors.primary,
                            width: 3.5,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.primary.withValues(alpha: 0.4),
                              blurRadius: 30,
                              spreadRadius: 2,
                            ),
                          ],
                        ),
                      ),
                      if (_isProcessing)
                        const CircularProgressIndicator(
                          color: Colors.green,
                          strokeWidth: 3,
                        )
                      else
                        Icon(
                          _step == 1 ? Icons.face : Icons.arrow_back,
                          size: 64,
                          color: Colors.white38,
                        ),
                    ],
                  ),
                ),

                const Spacer(),

                PrimaryButton(
                  label: _isProcessing
                      ? 'Submitting for review...'
                      : 'Continue',
                  onPressed: _isProcessing ? null : _nextStep,
                ),
                const SizedBox(height: 16),
              ] else ...[
                // Success State
                const Spacer(),
                Center(
                  child: Container(
                    width: 90,
                    height: 90,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.green,
                    ),
                    child: const Icon(
                      Icons.check,
                      size: 54,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  'Video submitted',
                  textAlign: TextAlign.center,
                  style: AppTextStyles.headlineSm(color: Colors.white)
                      .copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                Text(
                  'Your video is waiting for manual review. Your profile will show a verified badge only after approval.',
                  textAlign: TextAlign.center,
                  style: AppTextStyles.bodySm(color: Colors.white70),
                ),
                const Spacer(),
                PrimaryButton(
                  label: 'Return to Profile',
                  icon: Icons.check,
                  onPressed: () => Navigator.pop(context),
                ),
                const SizedBox(height: 16),
              ],
            ],
          ),
        ),
      ),
    );
  }

  String _getStepTitle() {
    switch (_step) {
      case 0:
        return 'Prepare your verification video';
      case 1:
        return 'Turn your head slowly';
      case 2:
        return 'Blink and smile naturally';
      default:
        return 'Submitting...';
    }
  }

  String _getStepDescription() {
    switch (_step) {
      case 0:
        return 'Use good lighting and remove sunglasses or anything covering your face.';
      case 1:
        return 'Follow the on-screen prompt while recording the short front-camera video.';
      case 2:
        return 'The recording is sent privately for review; VYOM does not automatically analyze liveness.';
      default:
        return '';
    }
  }
}
