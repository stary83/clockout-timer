import 'package:clockout_timer/domain/timer_math.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('multiplier parsing and formatting', () {
    test('accepts presets and valid custom values', () {
      expect(parseMultiplier('0.5'), 500000);
      expect(parseMultiplier('1'), 1000000);
      expect(parseMultiplier(' 2 '), 2000000);
      expect(parseMultiplier('4'), 4000000);
      expect(parseMultiplier('0.1'), 100000);
      expect(parseMultiplier('10'), 10000000);
      expect(parseMultiplier('1,25'), 1250000);
      expect(parseMultiplier('0.125'), 125000);
      expect(parseMultiplier('3.007'), 3007000);
    });

    test('rejects invalid values', () {
      for (final value in <String>[
        '',
        '0',
        '0.09',
        '10.001',
        '11',
        '-1',
        'abc',
        '1.1234',
        '1e2',
        '1.2.3',
        '.5',
        'NaN',
      ]) {
        expect(
          parseMultiplier(value),
          isNull,
          reason: 'Should reject "$value"',
        );
      }
    });

    test('formats multipliers cleanly', () {
      expect(formatMultiplier(500000), '0.5×');
      expect(formatMultiplier(1000000), '1×');
      expect(formatMultiplier(2000000), '2×');
      expect(formatMultiplier(4000000), '4×');
      expect(formatMultiplier(1250000), '1.25×');
      expect(formatMultiplier(100000), '0.1×');
    });
  });

  group('integer elapsed balance math', () {
    test('0.5x applies one balance-second per two real seconds', () {
      expect(elapsedBalanceMs(1000, 500000), 500);
      expect(elapsedBalanceMs(2000, 500000), 1000);
      expect(elapsedBalanceMs(2500, 500000), 1250);
    });

    test('1x, 2x and 4x scale exactly', () {
      expect(elapsedBalanceMs(15000, 1000000), 15000);
      expect(elapsedBalanceMs(15000, 2000000), 30000);
      expect(elapsedBalanceMs(15000, 4000000), 60000);
    });

    test('does not overflow for very long durations at high multipliers', () {
      final result = elapsedBalanceMs(100000000000000, 10000000);
      expect(result, greaterThan(0));
    });
  });

  group('duration formatting', () {
    test('formats positive, zero and negative values', () {
      expect(formatBalanceMs(0), '00:00:00');
      expect(formatBalanceMs(1000), '00:00:01');
      expect(formatBalanceMs(75 * 60000), '01:15:00');
      expect(formatBalanceMs(100 * 3600 * 1000), '100:00:00');
      expect(formatBalanceMs(-1), '−00:00:01');
      expect(formatBalanceMs(-(12 * 60 + 34) * 1000), '−00:12:34');
    });

    test('rounds magnitude up so 00:00 only appears at exactly zero', () {
      expect(formatBalanceMs(1), '00:00:01');
      expect(formatBalanceMs(999), '00:00:01');
      expect(formatBalanceMs(1000), '00:00:01');
      expect(formatBalanceMs(1001), '00:00:02');
      expect(formatBalanceMs(-1), '−00:00:01');
      expect(formatBalanceMs(-1001), '−00:00:02');
    });
  });
}
