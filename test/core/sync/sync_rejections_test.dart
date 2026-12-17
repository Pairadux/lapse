import 'package:flutter_test/flutter_test.dart';
import 'package:lapse/core/sync/sync_rejections.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

PostgrestException _pg(String code, String message) =>
    PostgrestException(message: message, code: code);

void main() {
  group('isRowRejection', () {
    test('treats constraint and RLS violations as rejections', () {
      expect(
        isRowRejection(
          _pg('23514', 'violates check constraint "chk_back_length"'),
        ),
        isTrue,
      );
      expect(isRowRejection(_pg('22001', 'value too long')), isTrue);
      expect(
        isRowRejection(
          _pg(
            '42501',
            'new row violates row-level security policy for table "cards"',
          ),
        ),
        isTrue,
      );
    });

    test('treats auth and network failures as retryable', () {
      expect(
        isRowRejection(_pg('42501', 'permission denied for table cards')),
        isFalse,
        reason: 'an unauthenticated request fails for every row',
      );
      expect(isRowRejection(_pg('PGRST301', 'JWT expired')), isFalse);
      expect(isRowRejection(Exception('Network error')), isFalse);
    });
  });

  group('describeRejection', () {
    test('explains known constraints', () {
      expect(
        describeRejection(
          _pg(
            '23514',
            'new row for relation "cards" violates check constraint '
                '"chk_front_not_empty"',
          ),
        ),
        'The front is empty',
      );
    });

    test('explains account limits', () {
      expect(
        describeRejection(
          _pg('23514', 'Row limit exceeded: maximum 100 allowed per user'),
        ),
        'Account limit reached: maximum 100 allowed per user',
      );
    });

    test('falls back to the server message', () {
      expect(describeRejection(_pg('23000', 'something new')), 'something new');
    });
  });
}
