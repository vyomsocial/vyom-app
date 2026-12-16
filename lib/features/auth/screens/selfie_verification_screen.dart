import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../../core/routes/route_names.dart';
import '../../../core/services/database_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/buttons/primary_button.dart';

/// Captures a selfie and submits it for manual Trust & Safety review.
class SelfieVerificationScreen extends StatefulWidget {
  const SelfieVerificationScreen({super.key});

  @override
  State<SelfieVerificationScreen> createState() =>
      _SelfieVerificationScreenState();
}

class _SelfieVerificationScreenState extends State<SelfieVerificationScreen> {
  final ImagePicker _picker = ImagePicker();
  Uint8List? _capturedBytes;
  bool _isUploading = false;

  Future<void> _captureAndVerifySelfie() async {
    try {
      final camStatus = await Permission.camera.request();
      if (!camStatus.isGranted) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Camera permission is required for Selfie Verification.',
            ),
            backgroundColor: AppColors.error,
          ),
        );
        return;
      }

      final picked = await _picker.pickImage(
        source: ImageSource.camera,
        preferredCameraDevice: CameraDevice.front,
        imageQuality: 85,
        maxWidth: 1080,
      );
      if (picked == null || !mounted) return;
      final bytes = await picked.readAsBytes();
      if (!mounted) return;
      setState(() {
        _capturedBytes = bytes;
        _isUploading = true;
      });

      final submitted = await DatabaseService.instance.submitVerificationMedia(
        bytes: bytes,
        fileName: 'selfie_verification.jpg',
        contentType: 'image/jpeg',
      );
      if (!submitted) {
        throw StateError('The selfie could not be submitted for review.');
      }

      if (!mounted) return;
      setState(() => _isUploading = false);
      _showSuccessDialog(context);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isUploading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not submit selfie: $e'),
          backgroundColor: AppColors.error,
        ),
      );
    }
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
          'Selfie Verification',
          style: AppTextStyles.titleSm(color: AppColors.onSurface),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppDimensions.margin),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const SizedBox(height: 16),
              Text(
                'TRUST & SAFETY REVIEW',
                style: AppTextStyles.labelCaps(color: AppColors.primary),
              ),
              const SizedBox(height: 8),
              Text(
                'Submit a verification selfie',
                style: AppTextStyles.headlineLgMobile(
                  color: AppColors.onSurface,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Your selfie will be stored privately and reviewed by the VYOM team. Capturing a selfie does not automatically verify your identity.',
                textAlign: TextAlign.center,
                style: AppTextStyles.bodyMd(color: AppColors.onSurfaceVariant),
              ),
              const SizedBox(height: 36),

              // Scanner Oval Frame Graphic
              Center(
                child: Container(
                  width: 220,
                  height: 280,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(110),
                    border: Border.all(
                      color: _capturedBytes != null
                          ? Colors.green
                          : AppColors.primary,
                      width: 2.5,
                    ),
                    color: AppColors.surfaceContainerLow,
                    boxShadow: AppDimensions.roseGlowShadow,
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      if (_capturedBytes != null)
                        Image.memory(
                          _capturedBytes!,
                          width: 220,
                          height: 280,
                          fit: BoxFit.cover,
                        )
                      else
                        const Icon(
                          Icons.face_retouching_natural,
                          size: 96,
                          color: AppColors.outlineVariant,
                        ),
                      if (_isUploading)
                        Container(
                          color: Colors.black45,
                          child: const Center(
                            child: CircularProgressIndicator(
                              color: Colors.white,
                            ),
                          ),
                        ),
                      Positioned(
                        bottom: 24,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: AppDimensions.roundedFull,
                            boxShadow: AppDimensions.softShadow,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.verified,
                                size: 16,
                                color: _capturedBytes != null
                                    ? Colors.green
                                    : AppColors.primary,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                _isUploading
                                    ? 'Uploading...'
                                    : 'Selfie preview',
                                style: AppTextStyles.labelSm(
                                  color: AppColors.onSurface,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const Spacer(),

              // Trust Disclaimer
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.lock_outline,
                    size: 16,
                    color: AppColors.outline,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Uploaded to private verification storage for review',
                    style: AppTextStyles.labelSm(color: AppColors.outline),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Action Buttons
              PrimaryButton(
                label: _isUploading
                    ? 'Submitting...'
                    : 'Capture & Submit Selfie',
                icon: Icons.camera_alt,
                onPressed: _isUploading ? null : _captureAndVerifySelfie,
              ),
              const SizedBox(height: 12),
              TextButton(
                onPressed: () {
                  Navigator.pushReplacementNamed(context, RouteNames.mainShell);
                },
                child: Text(
                  'Skip for Now →',
                  style: AppTextStyles.bodySm(
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }

  void _showSuccessDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Theme.of(ctx).colorScheme.surface,
        shape: RoundedRectangleBorder(borderRadius: AppDimensions.roundedLg),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: const BoxDecoration(
                color: Color(0xFFE8F5E9),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.check_circle,
                color: Color(0xFF2E7D32),
                size: 36,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Selfie submitted',
              style: AppTextStyles.titleSm(color: AppColors.onSurface),
            ),
            const SizedBox(height: 8),
            Text(
              'Your selfie is pending manual review. A verified badge is shown only if your submission is approved.',
              textAlign: TextAlign.center,
              style: AppTextStyles.bodySm(color: AppColors.onSurfaceVariant),
            ),
            const SizedBox(height: 20),
            PrimaryButton(
              label: 'Enter VYOM',
              onPressed: () {
                Navigator.pop(ctx);
                Navigator.pushReplacementNamed(context, RouteNames.mainShell);
              },
            ),
          ],
        ),
      ),
    );
  }
}
