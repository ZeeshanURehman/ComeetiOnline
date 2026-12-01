import 'dart:async';

import 'package:comeeti_online/core/errors/app_failure.dart';
import 'package:comeeti_online/core/format/formatters.dart';
import 'package:comeeti_online/data/session/account_status.dart';
import 'package:comeeti_online/data/session/session.dart';
import 'package:comeeti_online/data/session/session_controller.dart';
import 'package:comeeti_online/data/session/session_repository.dart';
import 'package:comeeti_online/data/session/supabase_session_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show AuthException, PostgrestException;

import 'helpers.dart';

class _FakeRepository implements SessionRepository {
  Session? current;
  final controller = StreamController<void>.broadcast();
  int restores = 0;

  @override
  Future<Session?> restore() async {
    restores++;
    return current;
  }

  @override
  Stream<void> get changes => controller.stream;

  @override
  Future<void> signOut() async => current = null;
}

void main() {
  group('normalizePakistaniMobile', () {
    test('accepts the common ways people type a number', () {
      for (final input in [
        '03001234567',
        '0300 1234567',
        '0300-1234567',
        '3001234567',
        '923001234567',
        '+92 300 1234567',
        '+92 (300) 123-4567',
      ]) {
        expect(normalizePakistaniMobile(input), '+923001234567', reason: input);
      }
    });

    test('rejects landlines, foreign and malformed numbers', () {
      for (final input in [
        '',
        '0421234567',
        '+924212345678',
        '+447700900123',
        '0300123456',
        '030012345678',
        'abc',
      ]) {
        expect(normalizePakistaniMobile(input), isNull, reason: input);
      }
    });
  });

  test('maps a profiles row to a session', () {
    final session = sessionFromProfileRow({
      'id': 'u1',
      'full_name': 'Sana Akhtar',
      'whatsapp_e164': '+923001234567',
      'account_status': 'cnic_pending',
    });
    expect(session.userId, 'u1');
    expect(session.firstName, 'Sana');
    expect(session.status, AccountStatus.cnicPending);
  });

  group('AppFailure', () {
    test('shows rule messages written by our database functions', () {
      final f = AppFailure.from(
        const PostgrestException(
          message: 'This competition is full',
          code: 'P0001',
        ),
      );
      expect(f.message, 'This competition is full');
      expect(f.kind, FailureKind.rule);
    });

    test('never shows raw Postgres permission messages', () {
      final f = AppFailure.from(
        const PostgrestException(
          message: 'permission denied for table identity_submissions',
          code: '42501',
        ),
      );
      expect(f.message, isNot(contains('identity_submissions')));
      expect(f.kind, FailureKind.forbidden);
    });

    test('maps auth codes to plain language', () {
      expect(
        AppFailure.from(
          const AuthException('Token has expired', code: 'otp_expired'),
        ).kind,
        FailureKind.invalidCode,
      );
      expect(
        AppFailure.from(
          const AuthException(
            'rate',
            statusCode: '429',
            code: 'over_sms_send_rate_limit',
          ),
        ).kind,
        FailureKind.rateLimited,
      );
    });

    test('unknown errors become the generic message', () {
      expect(
        AppFailure.from(StateError('x')).message,
        AppFailure.generic.message,
      );
    });
  });

  test('session reloads when the repository reports a change', () async {
    final repo = _FakeRepository();
    final container = ProviderContainer(
      overrides: [sessionRepositoryProvider.overrideWithValue(repo)],
    );
    addTearDown(container.dispose);
    final sub = container.listen(sessionControllerProvider, (_, _) {});
    addTearDown(sub.close);

    expect(await container.read(sessionControllerProvider.future), isNull);

    // Staff approve the CNIC on the server; realtime reports a change.
    repo.current = testSession(AccountStatus.approved);
    repo.controller.add(null);
    await Future<void>.delayed(Duration.zero);

    final session = await container.read(sessionControllerProvider.future);
    expect(session?.status, AccountStatus.approved);
    expect(repo.restores, 2);
  });
}
