import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../../core/routes/route_names.dart';
import '../../../core/services/billing_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/buttons/primary_button.dart';
import '../services/verified_profile_service.dart';

class VerifiedProfileScreen extends StatefulWidget {
  const VerifiedProfileScreen({super.key});

  @override
  State<VerifiedProfileScreen> createState() => _VerifiedProfileScreenState();
}

class _VerifiedProfileScreenState extends State<VerifiedProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _countryCtrl = TextEditingController(text: 'India');
  final _noteCtrl = TextEditingController();
  final _picker = ImagePicker();

  IdentityVerificationStatusSnapshot? _snapshot;
  bool _loading = true;
  bool _submitting = false;
  String? _error;

  String _documentType = 'aadhaar_masked';
  Uint8List? _selfieBytes;
  Uint8List? _idDocBytes;
  bool _consentAccepted = false;

  static const _docTypeLabels = <String, String>{
    'aadhaar_masked': 'Masked Aadhaar Card',
    'pan_card': 'PAN Card',
    'passport': 'Passport',
    'drivers_license': "Driver's License",
    'national_id': 'National ID Card',
  };

  @override
  void initState() {
    super.initState();
    _loadStatus();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _countryCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadStatus() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await BillingService.instance.refreshEntitlement().catchError(
        (_) => BillingService.instance.entitlement,
      );
      final status = await VerifiedProfileService.instance.fetchStatus();
      if (!mounted) return;
      if (status.fullLegalName != null && _nameCtrl.text.isEmpty) {
        _nameCtrl.text = status.fullLegalName!;
      }
      if (status.documentType != null &&
          _docTypeLabels.containsKey(status.documentType)) {
        _documentType = status.documentType!;
      }
      setState(() {
        _snapshot = status;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _captureSelfie() async {
    final cam = await Permission.camera.request();
    if (!cam.isGranted) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Camera permission is required for live selfie capture.',
          ),
        ),
      );
      return;
    }
    final picked = await _picker.pickImage(
      source: ImageSource.camera,
      preferredCameraDevice: CameraDevice.front,
      imageQuality: 85,
      maxWidth: 1200,
    );
    if (picked == null || !mounted) return;
    final bytes = await picked.readAsBytes();
    if (!mounted) return;
    setState(() => _selfieBytes = bytes);
  }

  Future<void> _pickIdDocument(ImageSource source) async {
    if (source == ImageSource.camera) {
      final cam = await Permission.camera.request();
      if (!cam.isGranted) return;
    }
    final picked = await _picker.pickImage(
      source: source,
      imageQuality: 88,
      maxWidth: 1600,
    );
    if (picked == null || !mounted) return;
    final bytes = await picked.readAsBytes();
    if (!mounted) return;
    setState(() => _idDocBytes = bytes);
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selfieBytes == null || _idDocBytes == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Please upload both a live selfie and a government ID.',
          ),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }
    if (!_consentAccepted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please accept the identity verification consent.'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    setState(() => _submitting = true);
    try {
      await VerifiedProfileService.instance.submitApplication(
        fullLegalName: _nameCtrl.text,
        documentType: _documentType,
        documentCountry: _countryCtrl.text,
        selfieBytes: _selfieBytes!,
        idDocumentBytes: _idDocBytes!,
        consentAccepted: true,
        applicantNote: _noteCtrl.text,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Application submitted for Trust & Safety review.'),
          backgroundColor: AppColors.success,
        ),
      );
      await _loadStatus();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Submission failed: $e'),
          backgroundColor: AppColors.error,
        ),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _withdraw() async {
    final appId = _snapshot?.applicationId;
    if (appId == null) return;
    setState(() => _submitting = true);
    try {
      await VerifiedProfileService.instance.withdrawApplication(appId);
      if (!mounted) return;
      await _loadStatus();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not withdraw: $e'),
          backgroundColor: AppColors.error,
        ),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(
          'VYOM Verified Badge',
          style: AppTextStyles.titleSm(color: AppColors.onSurface),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(AppDimensions.gutter),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(_error!, textAlign: TextAlign.center),
                      const SizedBox(height: 12),
                      ElevatedButton(
                        onPressed: _loadStatus,
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
              )
            : _buildContent(context),
      ),
    );
  }

  Widget _buildContent(BuildContext context) {
    final snap = _snapshot!;
    if (snap.isVerified || snap.status == 'approved') {
      return _buildApprovedState(snap);
    }
    if (snap.status == 'submitted' || snap.status == 'under_review') {
      return _buildPendingState(snap);
    }
    if (!snap.canApplyForVerifiedBadge &&
        snap.status != 'additional_information_required') {
      return _buildUpgradeGate(snap);
    }
    return _buildApplicationForm(snap);
  }

  Widget _buildApprovedState(IdentityVerificationStatusSnapshot snap) {
    return Padding(
      padding: const EdgeInsets.all(AppDimensions.gutter),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Icon(
            Icons.verified_rounded,
            size: 72,
            color: Color(0xFF326DBB),
          ),
          const SizedBox(height: 16),
          Text(
            'Your Profile Is VYOM Verified',
            textAlign: TextAlign.center,
            style: AppTextStyles.headlineSm(color: AppColors.onSurface),
          ),
          const SizedBox(height: 8),
          Text(
            'Your verified badge is displayed on your profile, Explore posts, and comments. Verification remains active even if your membership changes.',
            textAlign: TextAlign.center,
            style: AppTextStyles.bodyMd(color: AppColors.onSurfaceVariant),
          ),
          if (snap.reviewedAt != null) ...[
            const SizedBox(height: 12),
            Text(
              'Approved ${DateFormat.yMMMd().format(snap.reviewedAt!.toLocal())}',
              textAlign: TextAlign.center,
              style: AppTextStyles.bodySm(color: AppColors.onSurfaceVariant),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPendingState(IdentityVerificationStatusSnapshot snap) {
    return Padding(
      padding: const EdgeInsets.all(AppDimensions.gutter),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Icon(
            Icons.hourglass_top_rounded,
            size: 64,
            color: Color(0xFF326DBB),
          ),
          const SizedBox(height: 16),
          Text(
            snap.status == 'under_review'
                ? 'Verification Under Review'
                : 'Application Submitted',
            textAlign: TextAlign.center,
            style: AppTextStyles.headlineSm(color: AppColors.onSurface),
          ),
          const SizedBox(height: 8),
          Text(
            'Our Trust & Safety team is reviewing your private selfie and government ID. You will receive a notification as soon as a decision is made.',
            textAlign: TextAlign.center,
            style: AppTextStyles.bodyMd(color: AppColors.onSurfaceVariant),
          ),
          if (snap.submittedAt != null) ...[
            const SizedBox(height: 12),
            Text(
              'Submitted ${DateFormat.yMMMd().add_jm().format(snap.submittedAt!.toLocal())}',
              textAlign: TextAlign.center,
              style: AppTextStyles.bodySm(color: AppColors.onSurfaceVariant),
            ),
          ],
          const SizedBox(height: 24),
          if (snap.applicationId != null)
            OutlinedButton(
              onPressed: _submitting ? null : _withdraw,
              child: const Text('Withdraw Application'),
            ),
        ],
      ),
    );
  }

  Widget _buildUpgradeGate(IdentityVerificationStatusSnapshot snap) {
    return Padding(
      padding: const EdgeInsets.all(AppDimensions.gutter),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Icon(
            Icons.verified_user_outlined,
            size: 68,
            color: Color(0xFF326DBB),
          ),
          const SizedBox(height: 16),
          Text(
            'Get Your VYOM Verified Badge',
            textAlign: TextAlign.center,
            style: AppTextStyles.headlineSm(color: AppColors.onSurface),
          ),
          const SizedBox(height: 10),
          Text(
            'Applying for the VYOM Verified Profile Badge is exclusively available to active VYOM Plus Pro and Elite members. Badges are only awarded after manual Trust & Safety review.',
            textAlign: TextAlign.center,
            style: AppTextStyles.bodyMd(color: AppColors.onSurfaceVariant),
          ),
          const SizedBox(height: 12),
          Text(
            'Current plan: ${snap.entitlementTier.toUpperCase()}',
            textAlign: TextAlign.center,
            style: AppTextStyles.bodySm(color: AppColors.onSurfaceVariant),
          ),
          const SizedBox(height: 24),
          PrimaryButton(
            label: 'Upgrade to Pro or Elite',
            onPressed: () =>
                Navigator.pushNamed(context, RouteNames.subscriptions),
          ),
        ],
      ),
    );
  }

  Widget _buildApplicationForm(IdentityVerificationStatusSnapshot snap) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppDimensions.gutter),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (snap.status == 'rejected' && snap.rejectionReason != null)
              _banner(
                color: AppColors.error,
                title: 'Previous Application Declined',
                body: snap.rejectionReason!,
              ),
            if (snap.status == 'additional_information_required' &&
                snap.requestedInfoMessage != null)
              _banner(
                color: Colors.amber.shade800,
                title: 'Additional Information Required',
                body: snap.requestedInfoMessage!,
              ),
            Text(
              'Manual Identity Verification',
              style: AppTextStyles.titleMd(color: AppColors.onSurface),
            ),
            const SizedBox(height: 6),
            Text(
              'Your selfie and ID document are stored in private encrypted storage and reviewed only by authorized Trust & Safety reviewers.',
              style: AppTextStyles.bodySm(color: AppColors.onSurfaceVariant),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _nameCtrl,
              decoration: const InputDecoration(
                labelText: 'Full Legal Name (as on ID)',
                border: OutlineInputBorder(),
              ),
              validator: (v) => (v == null || v.trim().length < 2)
                  ? 'Enter your legal name'
                  : null,
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _documentType,
              decoration: const InputDecoration(
                labelText: 'Government ID Type',
                border: OutlineInputBorder(),
              ),
              items: _docTypeLabels.entries
                  .map(
                    (e) => DropdownMenuItem(value: e.key, child: Text(e.value)),
                  )
                  .toList(),
              onChanged: (v) {
                if (v != null) setState(() => _documentType = v);
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _countryCtrl,
              decoration: const InputDecoration(
                labelText: 'Issuing Country',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _submitting ? null : _captureSelfie,
                    icon: Icon(
                      _selfieBytes != null
                          ? Icons.check_circle
                          : Icons.camera_alt,
                    ),
                    label: Text(
                      _selfieBytes != null
                          ? 'Selfie Ready'
                          : 'Take Live Selfie',
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _submitting
                        ? null
                        : () => _pickIdDocument(ImageSource.gallery),
                    icon: Icon(
                      _idDocBytes != null
                          ? Icons.check_circle
                          : Icons.badge_outlined,
                    ),
                    label: Text(
                      _idDocBytes != null ? 'ID Uploaded' : 'Upload Gov ID',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _noteCtrl,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Optional note for reviewer',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            CheckboxListTile(
              value: _consentAccepted,
              onChanged: (v) => setState(() => _consentAccepted = v == true),
              controlAffinity: ListTileControlAffinity.leading,
              title: Text(
                'I consent to VYOM privately storing and reviewing my selfie and ID document strictly for identity verification.',
                style: AppTextStyles.bodySm(color: AppColors.onSurface),
              ),
            ),
            const SizedBox(height: 16),
            PrimaryButton(
              label: _submitting
                  ? 'Submitting...'
                  : (snap.status == 'additional_information_required'
                        ? 'Resubmit Verification'
                        : 'Submit Verification Application'),
              onPressed: _submitting ? null : _submit,
            ),
          ],
        ),
      ),
    );
  }

  Widget _banner({
    required Color color,
    required String title,
    required String body,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: AppTextStyles.titleSm(color: color)),
          const SizedBox(height: 4),
          Text(body, style: AppTextStyles.bodySm(color: AppColors.onSurface)),
        ],
      ),
    );
  }
}
