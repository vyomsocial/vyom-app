import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/buttons/primary_button.dart';
import '../../../core/widgets/cards/vyom_card.dart';
import '../models/support_ticket.dart';
import '../services/support_ticket_service.dart';

class SupportHelpdeskScreen extends StatefulWidget {
  const SupportHelpdeskScreen({super.key, this.loadTickets, this.createTicket});

  final Future<List<SupportTicket>> Function()? loadTickets;
  final Future<void> Function(SupportTicketDraft draft)? createTicket;

  @override
  State<SupportHelpdeskScreen> createState() => _SupportHelpdeskScreenState();
}

class _SupportHelpdeskScreenState extends State<SupportHelpdeskScreen> {
  List<SupportTicket> _tickets = const [];
  bool _loading = true;
  String? _loadError;
  String _ticketFilter = 'all';
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _loadTickets();
  }

  Future<void> _loadTickets() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final tickets =
          await (widget.loadTickets?.call() ??
              SupportTicketService.instance.loadMyTickets());
      if (!mounted) return;
      setState(() => _tickets = tickets);
    } catch (error) {
      if (!mounted) return;
      setState(() => _loadError = _friendlyError(error));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _friendlyError(Object error) {
    if (error is StateError) return error.message;
    if (error is PostgrestException) {
      if (error.code == 'PGRST205' ||
          error.message.contains('support_tickets')) {
        return 'HelpDesk database tables are not deployed on the server yet (run deploy_supabase.ps1). You can still email support directly below.';
      }
      return error.message;
    }
    return 'HelpDesk tickets could not be loaded. Please try again or contact support directly.';
  }

  Future<void> _openNewTicket([String? initialCategory]) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _NewSupportTicketSheet(
        initialCategory: initialCategory,
        onCreate:
            widget.createTicket ?? SupportTicketService.instance.createTicket,
      ),
    );
    if (mounted) await _loadTickets();
  }

  Future<void> _openTicket(SupportTicket ticket) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SupportTicketConversationScreen(ticket: ticket),
      ),
    );
    if (mounted) await _loadTickets();
  }

  Future<void> _launchContact(Uri uri) async {
    try {
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched && mounted) {
        _showMessage('No compatible email or messaging app was found.');
      }
    } catch (error) {
      if (mounted) _showMessage('Could not open the contact app: $error');
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Uri _emailUri(String email) => Uri(
    scheme: 'mailto',
    path: email,
    queryParameters: const {'subject': 'VYOM Support request'},
  );

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final urgentCount = _tickets
        .where((ticket) => ticket.requiresFastTrack)
        .length;
    final openCount = _tickets
        .where((ticket) => ticket.status == 'open')
        .length;
    final inProgressCount = _tickets
        .where((ticket) => ticket.status == 'in_progress')
        .length;
    final resolvedCount = _tickets
        .where((ticket) => ticket.status == 'resolved')
        .length;
    final searchTerm = _searchController.text.trim().toLowerCase();
    final visibleTickets = _tickets
        .where((ticket) {
          final matchesStatus =
              _ticketFilter == 'all' || ticket.status == _ticketFilter;
          final category = SupportTicketCategory.fromValue(ticket.category);
          final searchable =
              '${ticket.subject} ${ticket.message} ${category.label} ${ticket.accountContext}'
                  .toLowerCase();
          return matchesStatus &&
              (searchTerm.isEmpty || searchable.contains(searchTerm));
        })
        .toList(growable: false);

    return Scaffold(
      backgroundColor: colors.surface,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, size: 20),
          tooltip: 'Back',
          onPressed: () => Navigator.maybePop(context),
        ),
        title: Text(
          'Support & HelpDesk',
          style: AppTextStyles.titleSm(color: colors.onSurface),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: 'Refresh tickets',
            onPressed: _loading ? null : _loadTickets,
            icon: _loading
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadTickets,
        child: ListView(
          padding: const EdgeInsets.all(AppDimensions.gutter),
          children: [
            _HelpDeskHero(
              onCreateTicket: () => _openNewTicket(),
              onOpenChildSafety: () =>
                  _launchContact(_emailUri('ChildSafety@Vyomsocial.com')),
            ),
            const SizedBox(height: 16),
            _sectionTitle(context, 'QUICK SUPPORT CATEGORIES'),
            const SizedBox(height: 8),
            _QuickCategoryStrip(onSelectCategory: _openNewTicket),
            const SizedBox(height: 16),
            _sectionTitle(context, 'FREQUENTLY ASKED QUESTIONS'),
            const SizedBox(height: 8),
            const _FaqAccordionSection(),
            const SizedBox(height: 18),
            _sectionTitle(context, 'YOUR SUPPORT TICKETS'),
            const SizedBox(height: 8),
            if (!_loading && _loadError == null) ...[
              _TicketOverview(
                openCount: openCount,
                inProgressCount: inProgressCount,
                resolvedCount: resolvedCount,
                urgentCount: urgentCount,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _searchController,
                onChanged: (_) => setState(() {}),
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: 'Search your tickets',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: searchTerm.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Clear search',
                          onPressed: () {
                            _searchController.clear();
                            setState(() {});
                          },
                          icon: const Icon(Icons.close_rounded),
                        ),
                  filled: true,
                  fillColor: colors.surfaceContainerLow,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(color: colors.outlineVariant),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(color: colors.outlineVariant),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _ticketFilterChip('all', 'All', _tickets.length),
                    _ticketFilterChip('open', 'Open', openCount),
                    _ticketFilterChip(
                      'in_progress',
                      'In progress',
                      inProgressCount,
                    ),
                    _ticketFilterChip('resolved', 'Resolved', resolvedCount),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 28),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_loadError != null)
              VyomCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _loadError!,
                      style: AppTextStyles.bodySm(color: colors.error),
                    ),
                    const SizedBox(height: 8),
                    TextButton.icon(
                      onPressed: _loadTickets,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Try again'),
                    ),
                  ],
                ),
              )
            else if (visibleTickets.isEmpty)
              VyomCard(
                child: Column(
                  children: [
                    Icon(
                      searchTerm.isNotEmpty || _ticketFilter != 'all'
                          ? Icons.search_off_rounded
                          : Icons.inbox_outlined,
                      size: 30,
                      color: colors.primary,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _tickets.isEmpty
                          ? 'No tickets yet'
                          : 'No tickets match these filters',
                      style: AppTextStyles.bodySm(color: colors.onSurface)
                          .copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _tickets.isEmpty
                          ? 'Create a ticket to keep your support conversation in one place.'
                          : 'Try another search or clear the selected filters.',
                      textAlign: TextAlign.center,
                      style: AppTextStyles.bodySm(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    if (_tickets.isNotEmpty &&
                        (searchTerm.isNotEmpty || _ticketFilter != 'all')) ...[
                      const SizedBox(height: 6),
                      TextButton(
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _ticketFilter = 'all');
                        },
                        child: const Text('Clear filters'),
                      ),
                    ],
                  ],
                ),
              )
            else ...[
              if (urgentCount > 0) ...[
                _PriorityBanner(count: urgentCount),
                const SizedBox(height: 10),
              ],
              ...visibleTickets.map(
                (ticket) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _TicketCard(
                    ticket: ticket,
                    onTap: () => _openTicket(ticket),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 18),
            _sectionTitle(context, 'CONTACT VYOM DIRECTLY'),
            const SizedBox(height: 8),
            _ContactCard(
              icon: Icons.support_agent_rounded,
              title: 'General support',
              subtitle: 'Account access, product help, and technical issues',
              actionLabel: 'Support@Vyomsocial.com',
              onTap: () => _launchContact(_emailUri('Support@Vyomsocial.com')),
            ),
            _ContactCard(
              icon: Icons.gavel_rounded,
              title: 'Complaints & grievances',
              subtitle: 'Formal complaints and grievance escalation',
              actionLabel: 'complaint@vyomsocial.com',
              onTap: () =>
                  _launchContact(_emailUri('complaint@vyomsocial.com')),
            ),
            _ContactCard(
              icon: Icons.shield_rounded,
              title: 'Child safety',
              subtitle: 'Urgent concerns involving anyone under 18',
              actionLabel: 'ChildSafety@Vyomsocial.com',
              urgent: true,
              onTap: () =>
                  _launchContact(_emailUri('ChildSafety@Vyomsocial.com')),
            ),
            _ContactCard(
              icon: Icons.campaign_outlined,
              title: 'Advertising & partnerships',
              subtitle: 'Campaigns and business enquiries',
              actionLabel: 'Advertise@Vyomsocial.com',
              onTap: () =>
                  _launchContact(_emailUri('Advertise@Vyomsocial.com')),
            ),
            _ContactCard(
              icon: Icons.chat_rounded,
              title: 'WhatsApp support',
              subtitle: 'Message the VYOM support number',
              actionLabel: '+91 95017 62829',
              onTap: () => _launchContact(
                Uri.https('wa.me', '/919501762829', {
                  'text': 'Hello VYOM Support',
                }),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Do not share passwords, one-time codes, payment details, exact home addresses, or private images in a ticket. Urgent tickets are prioritized for review, but HelpDesk is not an emergency service. If someone is in immediate danger, contact local emergency services.',
              style: AppTextStyles.bodySm(color: colors.onSurfaceVariant),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openNewTicket,
        icon: const Icon(Icons.add_comment_outlined),
        label: const Text('Create ticket'),
      ),
    );
  }

  Widget _sectionTitle(BuildContext context, String title) => Padding(
    padding: const EdgeInsets.fromLTRB(2, 0, 2, 2),
    child: Text(
      title,
      style: AppTextStyles.labelCaps(
        color: Theme.of(context).colorScheme.primary,
      ),
    ),
  );

  Widget _ticketFilterChip(String value, String label, int count) => Padding(
    padding: const EdgeInsets.only(right: 8),
    child: ChoiceChip(
      label: Text('$label $count'),
      selected: _ticketFilter == value,
      onSelected: (_) => setState(() => _ticketFilter = value),
    ),
  );
}

class _TicketOverview extends StatelessWidget {
  const _TicketOverview({
    required this.openCount,
    required this.inProgressCount,
    required this.resolvedCount,
    required this.urgentCount,
  });

  final int openCount;
  final int inProgressCount;
  final int resolvedCount;
  final int urgentCount;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: LinearGradient(
          colors: [colors.surfaceContainerHigh, colors.surfaceContainerLow],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Row(
        children: [
          Expanded(
            child: _TicketMetric(
              label: 'Open',
              count: openCount,
              icon: Icons.mark_email_unread_outlined,
            ),
          ),
          Expanded(
            child: _TicketMetric(
              label: 'In progress',
              count: inProgressCount,
              icon: Icons.more_time_rounded,
            ),
          ),
          Expanded(
            child: _TicketMetric(
              label: 'Resolved',
              count: resolvedCount,
              icon: Icons.task_alt_rounded,
            ),
          ),
          if (urgentCount > 0) ...[
            const SizedBox(width: 8),
            Tooltip(
              message: '$urgentCount priority safety ticket(s)',
              child: Icon(
                Icons.shield_rounded,
                color: colors.error,
                semanticLabel: '$urgentCount priority safety tickets',
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _TicketMetric extends StatelessWidget {
  const _TicketMetric({
    required this.label,
    required this.count,
    required this.icon,
  });

  final String label;
  final int count;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 17, color: colors.primary),
        const SizedBox(height: 5),
        Text('$count', style: AppTextStyles.titleSm(color: colors.onSurface)),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTextStyles.bodySm(color: colors.onSurfaceVariant),
        ),
      ],
    );
  }
}

class _HelpDeskHero extends StatelessWidget {
  const _HelpDeskHero({
    required this.onCreateTicket,
    required this.onOpenChildSafety,
  });

  final VoidCallback onCreateTicket;
  final VoidCallback onOpenChildSafety;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          colors: [Color(0xFF326DBB), Color(0xFF1E4D8C)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x28326DBB),
            blurRadius: 18,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.25),
                  ),
                ),
                child: const Icon(
                  Icons.support_agent_rounded,
                  color: Colors.white,
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'We’re here to help',
                      style: AppTextStyles.headlineSm(color: Colors.white),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'VYOM Priority HelpDesk',
                      style: AppTextStyles.labelSm(
                        color: Colors.white.withValues(alpha: 0.8),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Choose a category, send a secure ticket, and keep the conversation in one place.',
            style: AppTextStyles.bodySm(
              color: Colors.white.withValues(alpha: 0.9),
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: onCreateTicket,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: const Color(0xFF326DBB),
                elevation: 0,
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: const Icon(Icons.add_comment_outlined, size: 19),
              label: const Text(
                'Start a support ticket',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ),
          const SizedBox(height: 6),
          TextButton.icon(
            onPressed: onOpenChildSafety,
            style: TextButton.styleFrom(foregroundColor: Colors.white),
            icon: const Icon(Icons.shield_outlined, size: 18),
            label: const Text('Urgent child-safety concern? Contact our team'),
          ),
        ],
      ),
    );
  }
}

class _QuickCategoryStrip extends StatelessWidget {
  const _QuickCategoryStrip({required this.onSelectCategory});

  final ValueChanged<String> onSelectCategory;

  static const _items = [
    (
      label: 'Account & Login',
      value: 'account_login',
      icon: Icons.lock_open_rounded,
    ),
    (
      label: 'Profile Issues',
      value: 'profile_issues',
      icon: Icons.person_outline_rounded,
    ),
    (
      label: 'Payments',
      value: 'payments_subscriptions',
      icon: Icons.workspace_premium_outlined,
    ),
    (
      label: 'Chat & Media',
      value: 'chat_messaging',
      icon: Icons.chat_bubble_outline_rounded,
    ),
    (label: 'Calls', value: 'voice_video_calling', icon: Icons.call_outlined),
    (label: 'Circles', value: 'communities', icon: Icons.groups_outlined),
    (label: 'Technical', value: 'technical', icon: Icons.build_outlined),
    (label: 'Child Safety', value: 'child_safety', icon: Icons.shield_outlined),
  ];

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: _items.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final item = _items[index];
          return ActionChip(
            avatar: Icon(item.icon, size: 16, color: const Color(0xFF326DBB)),
            label: Text(item.label),
            backgroundColor: colors.surfaceContainerLow,
            side: BorderSide(color: colors.outlineVariant),
            labelStyle: AppTextStyles.labelSm(color: colors.onSurface)
                .copyWith(fontWeight: FontWeight.w700),
            onPressed: () => onSelectCategory(item.value),
          );
        },
      ),
    );
  }
}

class _FaqAccordionSection extends StatelessWidget {
  const _FaqAccordionSection();

  static const _faqs = [
    (
      q: 'How do I create or join a Community Circle?',
      a: 'Open the Community tab, tap "Create Circle" to start your own, or tap any Circle card to join immediately (or apply if approval is enabled).',
    ),
    (
      q: 'How do creator profile claims work on VYOM?',
      a: 'All creator profiles, followers, and posts are unified as first-class VYOM accounts and can be claimed after identity verification.',
    ),
    (
      q: 'How does VYOM age eligibility work?',
      a: 'Users under 12 cannot create a VYOM profile. Ages 12–17 can use safeguarded social features, while dating, matchmaking, and dating calls are restricted to adults aged 18 and older.',
    ),
    (
      q: 'How do I report abuse or block someone?',
      a: 'Open any user profile, post, or chat menu and tap Block or Report. Blocked users are prevented from messaging, calling, or viewing your profile.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return VyomCard(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      child: Column(
        children: [
          for (var i = 0; i < _faqs.length; i++) ...[
            ExpansionTile(
              tilePadding: const EdgeInsets.symmetric(horizontal: 10),
              childrenPadding: const EdgeInsets.fromLTRB(10, 0, 10, 12),
              shape: const Border(),
              collapsedShape: const Border(),
              leading: const Icon(
                Icons.help_outline_rounded,
                size: 18,
                color: Color(0xFF326DBB),
              ),
              title: Text(
                _faqs[i].q,
                style: AppTextStyles.bodySm(color: colors.onSurface)
                    .copyWith(fontWeight: FontWeight.w700),
              ),
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    _faqs[i].a,
                    style: AppTextStyles.bodySm(color: colors.onSurfaceVariant),
                  ),
                ),
              ],
            ),
            if (i < _faqs.length - 1)
              Divider(
                height: 1,
                color: colors.outlineVariant.withValues(alpha: 0.6),
              ),
          ],
        ],
      ),
    );
  }
}

class _PriorityBanner extends StatelessWidget {
  const _PriorityBanner({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.errorContainer,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(Icons.priority_high_rounded, color: colors.onErrorContainer),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '$count ticket${count == 1 ? '' : 's'} flagged for priority safety review.',
              style: AppTextStyles.bodySm(color: colors.onErrorContainer),
            ),
          ),
        ],
      ),
    );
  }
}

class _TicketCard extends StatelessWidget {
  const _TicketCard({required this.ticket, required this.onTap});

  final SupportTicket ticket;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final category = SupportTicketCategory.fromValue(ticket.category);
    return Semantics(
      button: true,
      label: 'Open ticket ${ticket.subject}, status ${ticket.status}',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: VyomCard(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: ticket.requiresFastTrack
                    ? colors.errorContainer
                    : colors.primaryContainer,
                foregroundColor: ticket.requiresFastTrack
                    ? colors.onErrorContainer
                    : colors.onPrimaryContainer,
                child: Icon(
                  ticket.requiresFastTrack
                      ? Icons.priority_high_rounded
                      : Icons.support_agent_rounded,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      ticket.subject,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.bodySm(color: colors.onSurface)
                          .copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${category.label} · ${_formatDate(ticket.updatedAt)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.bodySm(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _StatusChip(status: ticket.status),
              const SizedBox(width: 4),
              Icon(Icons.chevron_right_rounded, color: colors.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }

  String _formatDate(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final color = status == 'resolved' ? colors.tertiary : colors.primary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        status.replaceAll('_', ' ').toUpperCase(),
        style: TextStyle(
          color: color,
          fontSize: 9,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _ContactCard extends StatelessWidget {
  const _ContactCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.actionLabel,
    required this.onTap,
    this.urgent = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String actionLabel;
  final VoidCallback onTap;
  final bool urgent;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: colors.surface,
        shape: RoundedRectangleBorder(
          side: BorderSide(color: colors.outlineVariant),
          borderRadius: BorderRadius.circular(16),
        ),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          onTap: onTap,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          leading: CircleAvatar(
            backgroundColor: urgent
                ? colors.errorContainer
                : colors.primaryContainer,
            foregroundColor: urgent
                ? colors.onErrorContainer
                : colors.onPrimaryContainer,
            child: Icon(icon),
          ),
          title: Text(
            title,
            style: AppTextStyles.bodySm(color: colors.onSurface)
                .copyWith(fontWeight: FontWeight.w700),
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Text('$subtitle\n$actionLabel'),
          ),
          isThreeLine: true,
          trailing: Icon(Icons.open_in_new_rounded, color: colors.primary),
        ),
      ),
    );
  }
}

class _NewSupportTicketSheet extends StatefulWidget {
  const _NewSupportTicketSheet({required this.onCreate, this.initialCategory});

  final Future<void> Function(SupportTicketDraft draft) onCreate;
  final String? initialCategory;

  @override
  State<_NewSupportTicketSheet> createState() => _NewSupportTicketSheetState();
}

class _NewSupportTicketSheetState extends State<_NewSupportTicketSheet> {
  final _formKey = GlobalKey<FormState>();
  final _subject = TextEditingController();
  final _message = TextEditingController();
  late String _category =
      widget.initialCategory ?? SupportTicketCategory.general.value;
  String _accountContext = 'personal';
  String _ageBand = 'prefer_not_to_say';
  String _priority = 'normal';
  String? _error;
  bool _submitting = false;

  bool get _fastTrack =>
      _priority == 'urgent' ||
      _ageBand == 'under_18' ||
      _category == SupportTicketCategory.childSafety.value;

  @override
  void dispose() {
    _subject.dispose();
    _message.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await widget.onCreate(
        SupportTicketDraft(
          category: _category,
          accountContext: _accountContext,
          ageBand: _ageBand,
          priority: _fastTrack ? 'urgent' : _priority,
          subject: _subject.text.trim(),
          message: _message.text.trim(),
        ),
      );
      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (mounted) {
        final msg = error.toString().toLowerCase();
        setState(() {
          if (msg.contains('pgrst205') ||
              msg.contains('42p01') ||
              msg.contains('support_tickets')) {
            _error = 'Support ticket database migration is pending deployment on Supabase. Please contact support@vyom.app meanwhile.';
          } else if (error is StateError) {
            _error = error.message;
          } else if (error is ArgumentError) {
            _error =
                error.message?.toString() ??
                'Please check your ticket details.';
          } else {
            _error = 'Ticket could not be submitted: $error';
          }
        });
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.92,
        ),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        ),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 42,
                        height: 4,
                        decoration: BoxDecoration(
                          color: colors.outlineVariant,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      'Create a support ticket',
                      style: AppTextStyles.headlineSm(color: colors.onSurface),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Choose the closest category. Our team will reply in this ticket thread.',
                      style: AppTextStyles.bodySm(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                  children: [
                    DropdownButtonFormField<String>(
                      initialValue: _category,
                      decoration: const InputDecoration(
                        labelText: 'Help category',
                      ),
                      items: SupportTicketCategory.values
                          .map(
                            (category) => DropdownMenuItem(
                              value: category.value,
                              child: Text(category.label),
                            ),
                          )
                          .toList(),
                      onChanged: _submitting
                          ? null
                          : (value) => setState(
                              () => _category =
                                  value ?? SupportTicketCategory.general.value,
                            ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: _accountContext,
                      decoration: const InputDecoration(
                        labelText: 'Which account is this about?',
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 'personal',
                          child: Text('Personal VYOM account'),
                        ),
                        DropdownMenuItem(
                          value: 'creator',
                          child: Text('Creator account or profile'),
                        ),
                        DropdownMenuItem(
                          value: 'not_applicable',
                          child: Text('Not account-related'),
                        ),
                      ],
                      onChanged: _submitting
                          ? null
                          : (value) => setState(
                              () => _accountContext = value ?? 'personal',
                            ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: _priority,
                      decoration: const InputDecoration(labelText: 'Priority'),
                      items: const [
                        DropdownMenuItem(value: 'low', child: Text('Low')),
                        DropdownMenuItem(
                          value: 'normal',
                          child: Text('Normal'),
                        ),
                        DropdownMenuItem(value: 'high', child: Text('High')),
                        DropdownMenuItem(
                          value: 'urgent',
                          child: Text('Urgent'),
                        ),
                      ],
                      onChanged: _submitting
                          ? null
                          : (value) =>
                                setState(() => _priority = value ?? 'normal'),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: _ageBand,
                      decoration: const InputDecoration(
                        labelText: 'Safety priority',
                        helperText: 'Used only to route safety requests; no date of birth is requested.',
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 'prefer_not_to_say',
                          child: Text('Prefer not to say'),
                        ),
                        DropdownMenuItem(
                          value: '18_plus',
                          child: Text('18 or over'),
                        ),
                        DropdownMenuItem(
                          value: 'under_18',
                          child: Text('Under 18'),
                        ),
                      ],
                      onChanged: _submitting
                          ? null
                          : (value) => setState(
                              () => _ageBand = value ?? 'prefer_not_to_say',
                            ),
                    ),
                    if (_category ==
                        SupportTicketCategory.accountClaim.value) ...[
                      const SizedBox(height: 10),
                      _InfoBanner(
                        icon: Icons.verified_user_outlined,
                        message: 'For account claims, describe the username and why you believe the account belongs to you. Never send a password or one-time code.',
                      ),
                    ],
                    if (_fastTrack) ...[
                      const SizedBox(height: 10),
                      _InfoBanner(
                        urgent: true,
                        icon: Icons.shield_outlined,
                        message: 'This ticket will be marked urgent for priority safety review. Do not include passwords, exact addresses, or private images. HelpDesk is not an emergency service.',
                      ),
                    ],
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _subject,
                      maxLength: 140,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        labelText: 'Subject',
                        hintText: 'Briefly describe the issue',
                      ),
                      validator: (value) {
                        final length = value?.trim().length ?? 0;
                        return length < 4 || length > 140
                            ? 'Enter a subject between 4 and 140 characters.'
                            : null;
                      },
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _message,
                      maxLength: 2000,
                      minLines: 4,
                      maxLines: 7,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        labelText: 'Tell us what happened',
                        hintText:
                            'Share only the information needed to help you.',
                        alignLabelWithHint: true,
                      ),
                      validator: (value) {
                        final length = value?.trim().length ?? 0;
                        return length < 10 || length > 2000
                            ? 'Enter 10–2000 characters.'
                            : null;
                      },
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        _error!,
                        style: AppTextStyles.bodySm(color: colors.error),
                      ),
                    ],
                  ],
                ),
              ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                  child: PrimaryButton(
                    text: _submitting ? 'Submitting…' : 'Submit ticket',
                    icon: Icons.send_rounded,
                    onPressed: _submitting ? null : _submit,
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

class _InfoBanner extends StatelessWidget {
  const _InfoBanner({
    required this.icon,
    required this.message,
    this.urgent = false,
  });

  final IconData icon;
  final String message;
  final bool urgent;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final background = urgent
        ? colors.errorContainer
        : colors.secondaryContainer;
    final foreground = urgent
        ? colors.onErrorContainer
        : colors.onSecondaryContainer;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: foreground, size: 20),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              message,
              style: AppTextStyles.bodySm(color: foreground),
            ),
          ),
        ],
      ),
    );
  }
}

class SupportTicketConversationScreen extends StatefulWidget {
  const SupportTicketConversationScreen({required this.ticket, super.key});

  final SupportTicket ticket;

  @override
  State<SupportTicketConversationScreen> createState() =>
      _SupportTicketConversationScreenState();
}

class _SupportTicketConversationScreenState
    extends State<SupportTicketConversationScreen> {
  final _replyController = TextEditingController();
  List<SupportTicketMessage> _messages = const [];
  bool _loading = true;
  bool _sending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadMessages();
  }

  @override
  void dispose() {
    _replyController.dispose();
    super.dispose();
  }

  Future<void> _loadMessages() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final messages = await SupportTicketService.instance.loadMessages(
        widget.ticket.id,
      );
      if (mounted) setState(() => _messages = messages);
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = 'Ticket replies could not be loaded. Please try again.';
        });
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _sendReply() async {
    final message = _replyController.text.trim();
    if (message.length < 2 || message.length > 2000) {
      setState(() => _error = 'A reply must be between 2 and 2000 characters.');
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await SupportTicketService.instance.reply(widget.ticket.id, message);
      _replyController.clear();
      await _loadMessages();
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = 'Your reply could not be sent. Please try again.';
        });
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final ticket = widget.ticket;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Ticket conversation',
          style: AppTextStyles.titleSm(color: colors.onSurface),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh conversation',
            onPressed: _loading ? null : _loadMessages,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: VyomCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          ticket.subject,
                          style: AppTextStyles.titleSm(color: colors.onSurface),
                        ),
                      ),
                      _StatusChip(status: ticket.status),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${ticket.ticketNumber != null ? '${ticket.ticketNumber} · ' : ''}${SupportTicketCategory.fromValue(ticket.category).label} · ${ticket.requiresFastTrack ? 'Priority safety review' : '${ticket.priority.toUpperCase()} priority'}',
                    style: AppTextStyles.bodySm(color: colors.onSurfaceVariant),
                  ),
                  if (ticket.status == 'resolved') ...[
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: _sending
                            ? null
                            : () async {
                                setState(() {
                                  _sending = true;
                                  _error = null;
                                });
                                try {
                                  await SupportTicketService.instance
                                      .reopenTicket(ticket.id);
                                  if (context.mounted) Navigator.pop(context);
                                } catch (e) {
                                  if (mounted) {
                                    setState(() {
                                      _error = 'Could not reopen ticket: $e';
                                    });
                                  }
                                } finally {
                                  if (mounted) {
                                    setState(() => _sending = false);
                                  }
                                }
                              },
                        icon: const Icon(Icons.replay_rounded, size: 16),
                        label: const Text('Reopen Ticket'),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : ListView(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                    children: [
                      _MessageBubble(
                        message: ticket.message,
                        fromSupport: false,
                        timestamp: ticket.createdAt,
                      ),
                      const SizedBox(height: 10),
                      ..._messages.map(
                        (message) => Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: _MessageBubble(
                            message: message.message,
                            fromSupport: message.senderType == 'admin',
                            timestamp: message.createdAt,
                          ),
                        ),
                      ),
                      if (_error != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _error!,
                                style: AppTextStyles.bodySm(
                                  color: colors.error,
                                ),
                              ),
                              TextButton.icon(
                                onPressed: _loadMessages,
                                icon: const Icon(Icons.refresh_rounded),
                                label: const Text('Refresh replies'),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
          ),
          if (ticket.status != 'resolved')
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _replyController,
                        minLines: 1,
                        maxLines: 4,
                        maxLength: 2000,
                        decoration: const InputDecoration(
                          hintText: 'Write a reply…',
                          counterText: '',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filled(
                      onPressed: _sending ? null : _sendReply,
                      tooltip: 'Send reply',
                      icon: _sending
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.send_rounded),
                    ),
                  ],
                ),
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: Text(
                'This ticket is resolved. Contact support if you still need help.',
                style: AppTextStyles.bodySm(color: colors.onSurfaceVariant),
              ),
            ),
        ],
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({
    required this.message,
    required this.fromSupport,
    required this.timestamp,
  });

  final String message;
  final bool fromSupport;
  final DateTime timestamp;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final alignment = fromSupport
        ? Alignment.centerLeft
        : Alignment.centerRight;
    final background = fromSupport
        ? colors.surfaceContainerHigh
        : colors.primaryContainer;
    final foreground = fromSupport
        ? colors.onSurface
        : colors.onPrimaryContainer;
    return Align(
      alignment: alignment,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.82,
        ),
        child: Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                fromSupport ? 'VYOM Support' : 'You',
                style: AppTextStyles.labelCaps(color: foreground),
              ),
              const SizedBox(height: 6),
              Text(message, style: AppTextStyles.bodySm(color: foreground)),
              const SizedBox(height: 5),
              Text(
                '${timestamp.day.toString().padLeft(2, '0')}/${timestamp.month.toString().padLeft(2, '0')} · ${timestamp.hour.toString().padLeft(2, '0')}:${timestamp.minute.toString().padLeft(2, '0')}',
                style: AppTextStyles.bodySm(
                  color: foreground.withValues(alpha: 0.7),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
