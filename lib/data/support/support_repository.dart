import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import '../../core/errors/app_failure.dart';
import '../demo/demo_backend.dart';

enum TicketStatus { open, waitingOnUser, resolved }

TicketStatus _status(String v) => switch (v) {
  'waiting_on_user' => TicketStatus.waitingOnUser,
  'resolved' => TicketStatus.resolved,
  _ => TicketStatus.open,
};

@immutable
class SupportTicket {
  const SupportTicket({
    required this.id,
    required this.subject,
    required this.status,
    required this.createdAt,
  });

  final String id;
  final String subject;
  final TicketStatus status;
  final DateTime createdAt;
}

@immutable
class TicketMessage {
  const TicketMessage({
    required this.body,
    required this.createdAt,
    required this.fromMe,
  });

  final String body;
  final DateTime createdAt;
  final bool fromMe;
}

/// Support tickets: users see and write only their own (RLS).
abstract interface class SupportRepository {
  Future<List<SupportTicket>> tickets();
  Future<String> createTicket({required String subject, required String body});
  Future<List<TicketMessage>> messages(String ticketId);
  Future<void> reply(String ticketId, String body);
}

class SupabaseSupportRepository implements SupportRepository {
  SupabaseSupportRepository(this._client);

  final sb.SupabaseClient _client;

  Future<T> _guard<T>(Future<T> Function() body) async {
    try {
      return await body();
    } catch (error) {
      throw AppFailure.from(error);
    }
  }

  @override
  Future<List<SupportTicket>> tickets() => _guard(() async {
    final rows = await _client
        .from('support_tickets')
        .select('id, subject, status, created_at')
        .order('created_at', ascending: false);
    return [
      for (final r in rows)
        SupportTicket(
          id: r['id'] as String,
          subject: r['subject'] as String,
          status: _status(r['status'] as String),
          createdAt: DateTime.parse(r['created_at'] as String),
        ),
    ];
  });

  @override
  Future<String> createTicket({
    required String subject,
    required String body,
  }) => _guard(() async {
    final ticket = await _client
        .from('support_tickets')
        .insert({'subject': subject.trim()})
        .select('id')
        .single();
    final id = ticket['id'] as String;
    await _client.from('ticket_messages').insert({
      'ticket_id': id,
      'body': body.trim(),
    });
    return id;
  });

  @override
  Future<List<TicketMessage>> messages(String ticketId) => _guard(() async {
    final me = _client.auth.currentUser?.id;
    final rows = await _client
        .from('ticket_messages')
        .select('body, created_at, author_id')
        .eq('ticket_id', ticketId)
        .order('created_at');
    return [
      for (final r in rows)
        TicketMessage(
          body: r['body'] as String,
          createdAt: DateTime.parse(r['created_at'] as String),
          fromMe: r['author_id'] == me,
        ),
    ];
  });

  @override
  Future<void> reply(String ticketId, String body) => _guard(
    () => _client.from('ticket_messages').insert({
      'ticket_id': ticketId,
      'body': body.trim(),
    }),
  );
}

final supportRepositoryProvider = Provider<SupportRepository>(
  (ref) => ref.watch(demoBackendProvider).content,
);
