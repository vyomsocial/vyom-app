import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/services/database_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/cards/vyom_card.dart';

class TrustedContactsScreen extends StatefulWidget {
  const TrustedContactsScreen({super.key});

  @override
  State<TrustedContactsScreen> createState() => _TrustedContactsScreenState();
}

class _TrustedContactsScreenState extends State<TrustedContactsScreen> {
  final List<Map<String, dynamic>> _contacts = [];
  bool _isLoading = true;
  bool _isSaving = false;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _loadContacts();
  }

  Future<void> _loadContacts() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });
    try {
      final contacts = await DatabaseService.instance.fetchTrustedContacts();
      if (!mounted) return;
      setState(() {
        _contacts
          ..clear()
          ..addAll(contacts);
      });
    } catch (error) {
      debugPrint('Could not load trusted contacts: $error');
      if (mounted) {
        setState(
          () => _loadError =
              'Could not load your contacts. Check your connection and retry.',
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _showAddModal() async {
    final formKey = GlobalKey<FormState>();
    final nameController = TextEditingController();
    final phoneController = TextEditingController();
    var relationship = 'Friend';

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (modalContext) => StatefulBuilder(
        builder: (context, setModalState) => Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom,
          ),
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: const BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
            ),
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Add trusted contact',
                    style: AppTextStyles.headlineSm(color: AppColors.onSurface),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: nameController,
                    maxLength: 80,
                    decoration: const InputDecoration(labelText: 'Name'),
                    validator: (value) => value == null || value.trim().isEmpty
                        ? 'Enter a contact name'
                        : null,
                  ),
                  TextFormField(
                    controller: phoneController,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Phone number',
                      hintText: 'Include country code if needed',
                    ),
                    validator: (value) {
                      final digits =
                          value?.replaceAll(RegExp(r'[^0-9]'), '') ?? '';
                      return digits.length < 7 || digits.length > 15
                          ? 'Enter a valid phone number'
                          : null;
                    },
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: relationship,
                    decoration: const InputDecoration(
                      labelText: 'Relationship',
                    ),
                    items: const [
                      DropdownMenuItem(value: 'Friend', child: Text('Friend')),
                      DropdownMenuItem(value: 'Family', child: Text('Family')),
                      DropdownMenuItem(
                        value: 'Partner',
                        child: Text('Partner'),
                      ),
                      DropdownMenuItem(value: 'Other', child: Text('Other')),
                    ],
                    onChanged: (value) {
                      if (value != null) {
                        setModalState(() => relationship = value);
                      }
                    },
                  ),
                  const SizedBox(height: 18),
                  FilledButton.icon(
                    icon: _isSaving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.check),
                    label: Text(_isSaving ? 'Saving…' : 'Save contact'),
                    onPressed: _isSaving
                        ? null
                        : () async {
                            if (_contacts.length >= 3) {
                              Navigator.pop(modalContext);
                              _showMessage('You can save up to 3 contacts.');
                              return;
                            }
                            if (formKey.currentState?.validate() != true) {
                              return;
                            }
                            setModalState(() => _isSaving = true);
                            final saved = await DatabaseService.instance
                                .addTrustedContact(
                                  name: nameController.text,
                                  phone: phoneController.text,
                                  relationship: relationship,
                                );
                            if (!mounted) return;
                            if (!modalContext.mounted) {
                              setState(() => _isSaving = false);
                              return;
                            }
                            setModalState(() => _isSaving = false);
                            if (!saved) {
                              _showMessage(
                                'Could not save this contact. It may already exist or the connection may be unavailable.',
                              );
                              return;
                            }
                            Navigator.pop(modalContext);
                            await _loadContacts();
                            _showMessage('Trusted contact saved.');
                          },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    nameController.dispose();
    phoneController.dispose();
  }

  Future<void> _removeContact(Map<String, dynamic> contact) async {
    final id = contact['id']?.toString();
    if (id == null || id.isEmpty) {
      _showMessage('This contact cannot be removed right now.');
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove trusted contact?'),
        content: Text('Remove ${contact['name'] ?? 'this contact'}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    final removed = await DatabaseService.instance.removeTrustedContact(id);
    if (!mounted) return;
    if (!removed) {
      _showMessage('Could not remove this contact. Please retry.');
      return;
    }
    await _loadContacts();
    _showMessage('Trusted contact removed.');
  }

  Future<void> _openContact(String scheme, String phone, {String? body}) async {
    final uri = Uri(
      scheme: scheme,
      path: phone,
      queryParameters: body == null ? null : {'body': body},
    );
    try {
      if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        _showMessage('Could not open the phone app.');
      }
    } catch (error) {
      debugPrint('Could not open trusted contact action: $error');
      _showMessage('Could not open the phone app.');
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final isSignedIn = DatabaseService.instance.currentUserId != null;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, size: 20),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: Text(
          'Trusted Contacts',
          style: AppTextStyles.titleSm(color: AppColors.onSurface),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.person_add_alt, color: AppColors.primary),
            onPressed: isSignedIn && _contacts.length < 3 && !_isLoading
                ? _showAddModal
                : null,
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadContacts,
        child: ListView(
          padding: const EdgeInsets.all(AppDimensions.gutter),
          children: [
            _buildNotice(),
            const SizedBox(height: 16),
            Text(
              'SAVED CONTACTS (${_contacts.length}/3)',
              style: AppTextStyles.labelCaps(color: AppColors.primary),
            ),
            const SizedBox(height: 8),
            if (!isSignedIn)
              _buildMessageCard(
                'Sign in to manage trusted contacts.',
                Icons.lock_outline,
              )
            else if (_isLoading)
              const Padding(
                padding: EdgeInsets.all(28),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_loadError != null)
              _buildRetryCard()
            else if (_contacts.isEmpty)
              _buildMessageCard(
                'No trusted contacts saved yet. Add someone you can call or message if you need support.',
                Icons.person_add_alt,
              )
            else
              ..._contacts.map(_buildContactCard),
            if (isSignedIn && _contacts.length < 3 && !_isLoading)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: OutlinedButton.icon(
                  onPressed: _showAddModal,
                  icon: const Icon(Icons.add),
                  label: const Text('Add contact'),
                ),
              ),
            if (_contacts.length >= 3)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  'You have reached the 3-contact limit.',
                  style: AppTextStyles.labelSm(
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildNotice() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerHigh.withValues(alpha: 0.6),
        borderRadius: AppDimensions.roundedDefault,
        border: Border.all(color: AppColors.outlineVariant, width: 0.8),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline, size: 20, color: AppColors.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Contacts are saved to your account for quick manual calls or SMS. VYOM does not automatically message them or share your location.',
              style: AppTextStyles.labelSm(color: AppColors.onSurfaceVariant),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMessageCard(String message, IconData icon) {
    return VyomCard(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Icon(icon, color: AppColors.primary),
            const SizedBox(width: 12),
            Expanded(child: Text(message)),
          ],
        ),
      ),
    );
  }

  Widget _buildRetryCard() {
    return VyomCard(
      child: Column(
        children: [
          _buildMessageCard(_loadError!, Icons.error_outline),
          TextButton.icon(
            onPressed: _loadContacts,
            icon: const Icon(Icons.refresh),
            label: const Text('Retry'),
          ),
        ],
      ),
    );
  }

  Widget _buildContactCard(Map<String, dynamic> contact) {
    final name = contact['name']?.toString() ?? 'Contact';
    final relationship =
        contact['relationship']?.toString() ?? 'Trusted contact';
    final phone = contact['phone']?.toString() ?? '';
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: VyomCard(
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: const BoxDecoration(
                color: AppColors.primaryFixed,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.contact_phone,
                color: AppColors.primary,
                size: 22,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: AppTextStyles.titleSm(color: AppColors.onSurface)
                        .copyWith(fontSize: 15),
                  ),
                  Text(
                    '$relationship • $phone',
                    style: AppTextStyles.labelSm(
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Call $name',
              icon: const Icon(Icons.call_outlined, color: AppColors.primary),
              onPressed: phone.isEmpty
                  ? null
                  : () => _openContact('tel', phone),
            ),
            IconButton(
              tooltip: 'Text $name',
              icon: const Icon(Icons.sms_outlined, color: AppColors.primary),
              onPressed: phone.isEmpty
                  ? null
                  : () => _openContact(
                      'sms',
                      phone,
                      body: 'I may need support. Please check in with me.',
                    ),
            ),
            IconButton(
              tooltip: 'Remove $name',
              icon: const Icon(Icons.delete_outline, color: AppColors.outline),
              onPressed: () => _removeContact(contact),
            ),
          ],
        ),
      ),
    );
  }
}
