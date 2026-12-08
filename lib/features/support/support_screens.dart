import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/errors/app_failure.dart';
import '../../core/format/formatters.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/motion.dart';
import '../../core/widgets/state_views.dart';
import '../../core/widgets/zyvo_ui.dart';
import '../../data/support/support_repository.dart';
import '../../l10n/gen/app_localizations.dart';

final ticketsProvider = FutureProvider.autoDispose<List<SupportTicket>>(
  (ref) => ref.watch(supportRepositoryProvider).tickets(),
);

final ticketMessagesProvider = FutureProvider.autoDispose
    .family<List<TicketMessage>, String>(
      (ref, id) => ref.watch(supportRepositoryProvider).messages(id),
    );

String _ticketStatus(AppLocalizations l10n, TicketStatus s) => switch (s) {
  TicketStatus.open => l10n.ticketOpen,
  TicketStatus.waitingOnUser => l10n.ticketWaiting,
  TicketStatus.resolved => l10n.ticketResolved,
};

/// Common questions, a contact form and the user's own requests.
class SupportScreen extends ConsumerStatefulWidget {
  const SupportScreen({super.key});

  @override
  ConsumerState<SupportScreen> createState() => _SupportScreenState();
}

class _SupportScreenState extends ConsumerState<SupportScreen> {
  final _form = GlobalKey<FormState>();
  final _subject = TextEditingController();
  final _message = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _subject.dispose();
    _message.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (!_form.currentState!.validate() || _busy) return;
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      await ref
          .read(supportRepositoryProvider)
          .createTicket(subject: _subject.text, body: _message.text);
      _subject.clear();
      _message.clear();
      ref.invalidate(ticketsProvider);
      messenger.showSnackBar(SnackBar(content: Text(l10n.supportSent)));
    } catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text(AppFailure.from(error).message)),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    String? required(String? v) =>
        (v ?? '').trim().length < 3 ? l10n.supportFieldRequired : null;
    final tickets = ref.watch(ticketsProvider);
    final faqs = [
      (l10n.faqQ1, l10n.faqA1),
      (l10n.faqQ2, l10n.faqA2),
      (l10n.faqQ3, l10n.faqA3),
      (l10n.faqQ4, l10n.faqA4),
    ];

    return Scaffold(
      backgroundColor: ZyvoColors.porcelain,
      appBar: AppBar(
        title: Text(l10n.supportTitle),
        backgroundColor: ZyvoColors.porcelain,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          Spacing.screen,
          Spacing.s,
          Spacing.screen,
          Spacing.xxl,
        ),
        children: [
          Container(
            padding: const EdgeInsets.all(Spacing.l),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.xl),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [ZyvoColors.sage, Color(0xFFEDF4EE)],
              ),
            ),
            child: Row(
              children: [
                const IconBubble(
                  Icons.support_agent_rounded,
                  size: 56,
                  background: ZyvoColors.white,
                ),
                const SizedBox(width: Spacing.m),
                Expanded(
                  child: Text(
                    l10n.supportIntro,
                    style: AppTypography.bodyStrong,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: Spacing.xl),
          Text(l10n.supportFaq, style: AppTypography.section),
          const SizedBox(height: Spacing.m),
          ZyvoCard(
            child: Column(
              children: [
                for (final (i, (q, a)) in faqs.indexed) ...[
                  if (i > 0)
                    const Divider(
                      height: 1,
                      indent: Spacing.l,
                      endIndent: Spacing.l,
                    ),
                  ExpansionTile(
                    tilePadding: const EdgeInsets.symmetric(
                      horizontal: Spacing.l,
                    ),
                    title: Text(q, style: AppTypography.bodyStrong),
                    childrenPadding: const EdgeInsets.fromLTRB(
                      Spacing.l,
                      0,
                      Spacing.l,
                      Spacing.l,
                    ),
                    children: [
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          a,
                          style: AppTypography.support.copyWith(height: 1.5),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: Spacing.xl),
          Text(l10n.supportContact, style: AppTypography.section),
          const SizedBox(height: Spacing.m),
          ZyvoCard(
            padding: const EdgeInsets.all(Spacing.l),
            child: Form(
              key: _form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextFormField(
                    controller: _subject,
                    maxLength: 120,
                    decoration: InputDecoration(
                      labelText: l10n.supportSubject,
                      prefixIcon: const Icon(Icons.subject),
                    ),
                    validator: required,
                  ),
                  const SizedBox(height: Spacing.s),
                  TextFormField(
                    controller: _message,
                    maxLines: 4,
                    maxLength: 4000,
                    decoration: InputDecoration(
                      labelText: l10n.supportMessage,
                      alignLabelWithHint: true,
                    ),
                    validator: required,
                  ),
                  const SizedBox(height: Spacing.s),
                  FilledButton(
                    onPressed: _busy ? null : _send,
                    child: _busy
                        ? const SizedBox.square(
                            dimension: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(l10n.supportSend),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: Spacing.xl),
          Text(l10n.supportTickets, style: AppTypography.section),
          const SizedBox(height: Spacing.m),
          ...switch (tickets) {
            AsyncData(:final value) when value.isEmpty => [
              ZyvoCard(
                padding: const EdgeInsets.all(Spacing.l),
                child: Row(
                  children: [
                    const IconBubble(Icons.forum_outlined, size: 44),
                    const SizedBox(width: Spacing.m),
                    Expanded(
                      child: Text(
                        l10n.supportNoTickets,
                        style: AppTypography.support,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            AsyncData(:final value) => [
              for (final t in value)
                Padding(
                  padding: const EdgeInsets.only(bottom: Spacing.s),
                  child: ZyvoCard(
                    onTap: () =>
                        context.push('/support/${t.id}', extra: t.subject),
                    padding: const EdgeInsets.all(Spacing.l),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(t.subject, style: AppTypography.bodyStrong),
                              const SizedBox(height: Spacing.xs),
                              Row(
                                children: [
                                  StatusPill(
                                    _ticketStatus(l10n, t.status),
                                    tone: switch (t.status) {
                                      TicketStatus.resolved => StatusTone.good,
                                      _ => StatusTone.waiting,
                                    },
                                  ),
                                  const SizedBox(width: Spacing.s),
                                  Text(
                                    formatPktDate(t.createdAt),
                                    style: AppTypography.caption,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const Icon(
                          Icons.chevron_right,
                          color: ZyvoColors.inkSoft,
                        ),
                      ],
                    ),
                  ),
                ),
            ],
            AsyncError() => [
              ErrorView(onRetry: () => ref.invalidate(ticketsProvider)),
            ],
            _ => [const Skeleton(height: 72, radius: AppRadius.l)],
          },
        ],
      ),
    );
  }
}

/// One support request with its messages and a reply box.
class TicketScreen extends ConsumerStatefulWidget {
  const TicketScreen({super.key, required this.id, this.subject});

  final String id;
  final String? subject;

  @override
  ConsumerState<TicketScreen> createState() => _TicketScreenState();
}

class _TicketScreenState extends ConsumerState<TicketScreen> {
  final _reply = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _reply.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_reply.text.trim().isEmpty || _busy) return;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      await ref.read(supportRepositoryProvider).reply(widget.id, _reply.text);
      _reply.clear();
      ref.invalidate(ticketMessagesProvider(widget.id));
    } catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text(AppFailure.from(error).message)),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: ZyvoColors.porcelain,
      appBar: AppBar(
        title: Text(widget.subject ?? l10n.supportTitle),
        backgroundColor: ZyvoColors.porcelain,
      ),
      body: Column(
        children: [
          Expanded(
            child: AsyncValueView<List<TicketMessage>>(
              value: ref.watch(ticketMessagesProvider(widget.id)),
              onRetry: () => ref.invalidate(ticketMessagesProvider(widget.id)),
              data: (messages) => ListView(
                padding: const EdgeInsets.all(Spacing.screen),
                children: [
                  for (final m in messages)
                    Align(
                      alignment: m.fromMe
                          ? Alignment.centerRight
                          : Alignment.centerLeft,
                      child: Container(
                        margin: const EdgeInsets.only(bottom: Spacing.m),
                        padding: const EdgeInsets.all(Spacing.m),
                        constraints: const BoxConstraints(maxWidth: 320),
                        decoration: BoxDecoration(
                          color: m.fromMe
                              ? ZyvoColors.maroon
                              : ZyvoColors.white,
                          borderRadius: BorderRadius.only(
                            topLeft: const Radius.circular(AppRadius.l),
                            topRight: const Radius.circular(AppRadius.l),
                            bottomLeft: Radius.circular(
                              m.fromMe ? AppRadius.l : 4,
                            ),
                            bottomRight: Radius.circular(
                              m.fromMe ? 4 : AppRadius.l,
                            ),
                          ),
                          boxShadow: AppShadows.card,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              m.body,
                              style: AppTypography.body.copyWith(
                                color: m.fromMe
                                    ? ZyvoColors.white
                                    : ZyvoColors.ink,
                              ),
                            ),
                            const SizedBox(height: Spacing.xs),
                            Text(
                              formatPktDateTime(m.createdAt),
                              style: AppTypography.caption.copyWith(
                                color: m.fromMe
                                    ? ZyvoColors.white.withValues(alpha: 0.8)
                                    : ZyvoColors.inkSoft,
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
          Container(
            color: ZyvoColors.white,
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  Spacing.l,
                  Spacing.s,
                  Spacing.s,
                  Spacing.s,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _reply,
                        maxLength: 4000,
                        decoration: InputDecoration(
                          labelText: l10n.supportReply,
                          counterText: '',
                        ),
                      ),
                    ),
                    const SizedBox(width: Spacing.s),
                    IconButton.filled(
                      tooltip: l10n.supportSend,
                      onPressed: _busy ? null : _send,
                      icon: const Icon(Icons.send_rounded),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
