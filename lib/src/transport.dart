import 'dart:async';
import 'dart:io';

/// Somewhere bytes can be printed.
///
/// Implement it to print over Bluetooth, USB or a serial port; [TcpPrinter] is
/// the network case that most receipt printers on a shop network use.
abstract class PrinterTransport {
  /// Sends [bytes] to the printer. Throws when the printer cannot be reached.
  Future<void> send(List<int> bytes);

  /// Releases the connection. Called when the caller is done with the printer.
  Future<void> close() async {}
}

/// A printer listening on a TCP port: what most network receipt printers do,
/// port 9100, no handshake, just bytes.
class TcpPrinter implements PrinterTransport {
  TcpPrinter(
    this.host, {
    this.port = 9100,
    this.connectTimeout = const Duration(seconds: 3),
    this.writeTimeout = const Duration(seconds: 5),
  });

  final String host;
  final int port;
  final Duration connectTimeout;
  final Duration writeTimeout;

  @override
  Future<void> send(List<int> bytes) async {
    final socket = await Socket.connect(host, port, timeout: connectTimeout);
    try {
      socket.add(bytes);
      await socket.flush().timeout(writeTimeout);
    } finally {
      socket.destroy();
    }
  }

  @override
  Future<void> close() async {}

  @override
  String toString() => 'TcpPrinter($host:$port)';
}

/// The outcome for one printer.
class PrinterResult {
  const PrinterResult({
    required this.name,
    required this.ok,
    required this.attempts,
    this.error,
  });

  /// The name the printer was registered under.
  final String name;

  /// Whether the printer took the job.
  final bool ok;

  /// How many times the bytes were sent before this result.
  final int attempts;

  /// The last error, when [ok] is false.
  final Object? error;

  @override
  String toString() =>
      ok ? '$name: ok after $attempts attempt(s)' : '$name: failed ($error)';
}

/// The outcome of one print job across every printer.
class PrintReport {
  const PrintReport(this.results);

  /// One result per registered printer.
  final List<PrinterResult> results;

  /// Whether every printer took the job.
  bool get allOk => results.every((r) => r.ok);

  /// How many printers took the job.
  int get successCount => results.where((r) => r.ok).length;

  /// The printers that did not.
  List<PrinterResult> get failures =>
      results.where((r) => !r.ok).toList(growable: false);

  @override
  String toString() => 'PrintReport($successCount/${results.length} ok, '
      'failures: ${failures.map((f) => f.name).join(', ')})';
}

/// Prints one job to several printers, each with its own retries.
///
/// A shop with a kitchen printer and a till printer wants both copies, and
/// wants the job to succeed when one of them is switched off. [printAll] never
/// throws: it reports per printer, so the caller decides whether a partial
/// print is acceptable.
class MultiPrinter {
  MultiPrinter({
    this.maxAttempts = 2,
    this.retryDelay = const Duration(milliseconds: 200),
  }) : assert(maxAttempts > 0);

  /// Attempts per printer, including the first one.
  final int maxAttempts;

  /// How long to wait between attempts.
  final Duration retryDelay;

  final Map<String, PrinterTransport> _printers = {};

  /// Adds or replaces a printer under [name].
  void add(String name, PrinterTransport transport) {
    _printers[name] = transport;
  }

  /// Removes a printer. Its transport is not closed.
  void remove(String name) {
    _printers.remove(name);
  }

  /// The printers currently registered.
  Map<String, PrinterTransport> get printers => Map.unmodifiable(_printers);

  /// Sends [bytes] to every printer, in parallel, and reports each result.
  Future<PrintReport> printAll(List<int> bytes) async {
    final names = _printers.keys.toList(growable: false);
    final results = await Future.wait(
      names.map((name) => _printOne(name, _printers[name]!, bytes)),
    );
    return PrintReport(results);
  }

  /// Closes every transport. Call it when the till shuts down.
  Future<void> close() async {
    for (final transport in _printers.values) {
      await transport.close();
    }
  }

  Future<PrinterResult> _printOne(
    String name,
    PrinterTransport transport,
    List<int> bytes,
  ) async {
    Object? lastError;
    for (var attempt = 1; attempt <= maxAttempts; attempt++) {
      try {
        await transport.send(bytes);
        return PrinterResult(name: name, ok: true, attempts: attempt);
      } catch (error) {
        lastError = error;
        if (attempt < maxAttempts && retryDelay > Duration.zero) {
          await Future<void>.delayed(retryDelay);
        }
      }
    }
    return PrinterResult(
      name: name,
      ok: false,
      attempts: maxAttempts,
      error: lastError,
    );
  }
}
