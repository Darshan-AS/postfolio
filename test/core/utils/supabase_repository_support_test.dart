import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:postfolio/core/utils/result.dart';
import 'package:postfolio/core/utils/supabase_error_mapper.dart';
import 'package:postfolio/core/utils/supabase_repository_support.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _TestRepo with SupabaseRepositorySupport {
  _TestRepo(this.supabaseClient, {this.effectiveAgentId});

  @override
  final SupabaseClient supabaseClient;

  @override
  final String? effectiveAgentId;
}

Matcher _isSuccess<T>(Object? valueMatcher) =>
    isA<Success<T, String>>().having((r) => r.value, 'value', valueMatcher);

Matcher _isFailure<T>(Object? errorMatcher) =>
    isA<Failure<T, String>>().having((r) => r.error, 'error', errorMatcher);

void main() {
  group('guardSupabaseCall & guardSupabaseResult', () {
    tearDown(() => SupabaseErrorMapper.onUnexpected = null);

    test('returns Success on normal completion', () async {
      final callResult = await guardSupabaseCall(() async => 42);
      expect(callResult, _isSuccess<int>(42));

      final resResult = await guardSupabaseResult(
        () async => const Success<int, String>(7),
      );
      expect(resResult, _isSuccess<int>(7));
    });

    test(
      'forwards non-null stackTrace to SupabaseErrorMapper on error',
      () async {
        Object? reportedError;
        StackTrace? reportedStack;
        SupabaseErrorMapper.onUnexpected = (error, stackTrace) {
          reportedError = error;
          reportedStack = stackTrace;
        };

        final failure = await guardSupabaseCall<void>(
          () async => throw Exception('boom'),
          fallback: 'custom fallback',
        );

        expect(failure, _isFailure<void>('custom fallback'));
        expect(reportedError, isA<Exception>());
        expect(reportedStack, isNotNull);

        reportedError = null;
        reportedStack = null;

        final resFailure = await guardSupabaseResult<int>(
          () async => throw Exception('result boom'),
          fallback: 'result fallback',
        );

        expect(resFailure, _isFailure<int>('result fallback'));
        expect(reportedError, isA<Exception>());
        expect(reportedStack, isNotNull);
      },
    );
  });

  group('SupabaseResultStreamX', () {
    tearDown(() => SupabaseErrorMapper.onUnexpected = null);

    test(
      'mapToResult maps data, mapper errors, and upstream stream errors with stackTrace',
      () async {
        final reported = <(Object, StackTrace?)>[];
        SupabaseErrorMapper.onUnexpected = (error, stackTrace) {
          reported.add((error, stackTrace));
        };

        final controller = StreamController<int>();
        addTearDown(controller.close);

        final emissions = <Result<int, String>>[];
        final sub = controller.stream
            .mapToResult<int>((n) {
              if (n < 0) throw const FormatException('bad row');
              return Success(n * 10);
            }, fallback: 'stream fallback')
            .listen(emissions.add);
        addTearDown(sub.cancel);

        controller.add(2);
        controller.add(-1);
        controller.addError(
          Exception('realtime disconnected'),
          StackTrace.current,
        );
        controller.add(3);
        await Future<void>.delayed(Duration.zero);

        expect(emissions, [
          _isSuccess<int>(20),
          _isFailure<int>(SupabaseErrorMapper.unreadableDataMessage),
          _isFailure<int>('stream fallback'),
          _isSuccess<int>(30),
        ]);
        expect(reported, hasLength(2));
        expect(reported[0].$1, isA<FormatException>());
        expect(reported[0].$2, isNotNull);
        expect(reported[1].$1, isA<Exception>());
        expect(reported[1].$2, isNotNull);
      },
    );

    test(
      'asyncMapToResult maps data, async errors, and upstream stream errors with stackTrace',
      () async {
        final reported = <(Object, StackTrace?)>[];
        SupabaseErrorMapper.onUnexpected = (error, stackTrace) {
          reported.add((error, stackTrace));
        };

        final controller = StreamController<int>();
        addTearDown(controller.close);

        final emissions = <Result<String, String>>[];
        final sub = controller.stream
            .asyncMapToResult<String>((n) async {
              if (n == 0) throw Exception('async failure');
              return Success('v$n');
            }, fallback: 'async fallback')
            .listen(emissions.add);
        addTearDown(sub.cancel);

        controller.add(1);
        controller.add(0);
        controller.addError(
          const PostgrestException(message: 'denied', code: '42501'),
          StackTrace.current,
        );
        controller.add(2);
        await Future<void>.delayed(Duration.zero);

        expect(emissions, [
          _isSuccess<String>('v1'),
          _isFailure<String>('async fallback'),
          _isFailure<String>(
            'You do not have permission to modify this record.',
          ),
          _isSuccess<String>('v2'),
        ]);
        // 42501 is a known mapped PostgREST code, so only the unexpected async exception reports.
        expect(reported, hasLength(1));
        expect(reported.single.$1, isA<Exception>());
        expect(reported.single.$2, isNotNull);
      },
    );
  });

  group('SupabaseRepositorySupport', () {
    test('resolves agentId, agentIdOrNull, and isActingAsOther', () {
      final client = SupabaseClient(
        'http://127.0.0.1:9',
        'dummy-anon-key',
        authOptions: const AuthClientOptions(
          authFlowType: AuthFlowType.implicit,
        ),
      );
      addTearDown(client.dispose);

      final unauthRepo = _TestRepo(client);
      expect(unauthRepo.agentIdOrNull, isNull);
      expect(unauthRepo.isActingAsOther, isFalse);
      expect(() => unauthRepo.agentId, throwsStateError);

      final actingRepo = _TestRepo(client, effectiveAgentId: 'agent-b');
      expect(actingRepo.agentIdOrNull, 'agent-b');
      expect(actingRepo.agentId, 'agent-b');
      expect(actingRepo.isActingAsOther, isTrue);
    });
  });
}
