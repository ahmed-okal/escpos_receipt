import 'dart:async';

import 'package:escpos_receipt/escpos_receipt.dart';
import 'package:test/test.dart';

class FakePrinter implements PrinterTransport {
  FakePrinter({this.failures = 0, this.delay = Duration.zero});

  int failures;
  final Duration delay;
  int sends = 0;
  List<int>? lastBytes;
  bool closed = false;

  @override
  Future<void> send(List<int> bytes) async {
    sends++;
    lastBytes = bytes;
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    if (failures > 0) {
      failures--;
      throw StateError('paper out');
    }
  }

  @override
  Future<void> close() async {
    closed = true;
  }
}

void main() {
  group('MultiPrinter', () {
    test('prints to every printer and reports success', () async {
      final till = FakePrinter();
      final kitchen = FakePrinter();
      final printer = MultiPrinter()
        ..add('till', till)
        ..add('kitchen', kitchen);

      final report = await printer.printAll([0x41]);

      expect(report.allOk, isTrue);
      expect(report.successCount, 2);
      expect(till.lastBytes, [0x41]);
      expect(kitchen.lastBytes, [0x41]);
    });

    test('retries a printer before giving up', () async {
      final flaky = FakePrinter(failures: 1);
      final printer = MultiPrinter(maxAttempts: 2, retryDelay: Duration.zero)
        ..add('till', flaky);

      final report = await printer.printAll([0x41]);

      expect(report.allOk, isTrue);
      expect(flaky.sends, 2);
      expect(report.results.single.attempts, 2);
    });

    test('one dead printer does not stop the others', () async {
      final dead = FakePrinter(failures: 99);
      final live = FakePrinter();
      final printer = MultiPrinter(maxAttempts: 2, retryDelay: Duration.zero)
        ..add('kitchen', dead)
        ..add('till', live);

      final report = await printer.printAll([0x41]);

      expect(report.allOk, isFalse);
      expect(report.successCount, 1);
      expect(report.failures.single.name, 'kitchen');
      expect(report.failures.single.error, isA<StateError>());
      expect(dead.sends, 2);
      expect(live.sends, 1);
    });

    test('prints in parallel', () async {
      final slowA = FakePrinter(delay: const Duration(milliseconds: 120));
      final slowB = FakePrinter(delay: const Duration(milliseconds: 120));
      final printer = MultiPrinter()
        ..add('a', slowA)
        ..add('b', slowB);

      final started = DateTime.now();
      await printer.printAll([0x41]);
      final elapsed = DateTime.now().difference(started);

      expect(elapsed < const Duration(milliseconds: 220), isTrue);
    });

    test('reports nothing when no printer is registered', () async {
      final report = await MultiPrinter().printAll([0x41]);
      expect(report.results, isEmpty);
      expect(report.allOk, isTrue);
    });

    test('closes every transport', () async {
      final a = FakePrinter();
      final b = FakePrinter();
      final printer = MultiPrinter()
        ..add('a', a)
        ..add('b', b);
      await printer.close();
      expect(a.closed && b.closed, isTrue);
    });
  });
}
