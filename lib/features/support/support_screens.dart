import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/errors/app_failure.dart';
import '../../core/format/formatters.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/state_views.dart';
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
    final theme = Theme.of(context);
    String? required(String? v) =>
        (v ?? '').trim().length < 3 ? l10n.supportFieldRequired : null;
    final tickets = ref.watch(ticketsProvider);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.supportTitle)),
      body: ListView(
        padding: const EdgeInsets.all(Spacing.screen),
        children: [
          Text(l10n.supportFaq, style: theme.textTheme.titleLarge),
          for (final (q, a) in [
            (l10n.faqQ1, l10n.faqA1),
            (l10n.faqQ2, l10n.faqA2),
            (l10n.faqQ3, l10n.faqA3),
            (l10n.faqQ4, l10n.faqA4),
          ])
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: Text(q),
              childrenPadding: const EdgeInsets.only(bottom: Spacing.m),
              children: [
                Align(alignment: Alignment.centerLeft, child: Text(a)),
              ],
            ),
          const SizedBox(height: Spacing.xl),
          Text(l10n.supportContact, style: theme.textTheme.titleLarge),
          const SizedBox(height: Spacing.m),
          Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  controller: _subject,
                  maxLength: 120,
                  decoration: InputDecoration(labelText: l10n.supportSubject),
                  validator: required,
                ),
                TextFormField(
                  controller: _message,
                  maxLines: 4,
                  maxLength: 4000,
                  decoration: InputDecoration(labelText: l10n.supportMessage),
                  validator: required,
                ),
                FilledButton(
                  onPressed: _busy ? null : _send,
                  child: Text(l10n.supportSend),
                ),
              ],
            ),
          ),
          const SizedBox(height: Spacing.xl),
          Text(l10n.supportTickets, style: theme.textTheme.titleLarge),
          ...switch (tickets) {
            AsyncData(:final value) when value.isEmpty => [
              Padding(
                padding: const EdgeInsets.only(top: Spacing.s),
                child: Text(l10n.supportNoTickets),
              ),
            ],
            AsyncData(:final value) => [
              for (final t in value)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(t.subject),
                  subtitle: Text(
                    '${_ticketStatus(l10n, t.status)} · ${formatPktDate(t.createdAt)}',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () =>
                      context.push('/support/${t.id}', extra: t.subject),
                ),
            ],
            AsyncError() => [
              ErrorView(onRetry: () => ref.invalidate(ticketsProvider)),
            ],
            _ => [
              const Padding(
                padding: EdgeInsets.all(Spacing.l),
                child: LoadingView(),
              ),
            ],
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
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(widget.subject ?? l10n.supportTitle)),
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
                        margin: const EdgeInsets.only(bottom: Spacing.s),
                        padding: const EdgeInsets.all(Spacing.m),
                        constraints: const BoxConstraints(maxWidth: 320),
                        decoration: BoxDecoration(
                          color: m.fromMe
                              ? scheme.primaryContainer
                              : scheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(m.body),
                            const SizedBox(height: Spacing.xs),
                            Text(
                              formatPktDateTime(m.createdAt),
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(Spacing.s),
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
                  IconButton(
                    tooltip: l10n.supportSend,
                    onPressed: _busy ? null : _send,
                    icon: const Icon(Icons.send),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
