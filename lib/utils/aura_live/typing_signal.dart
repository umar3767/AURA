// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

/// A single editor owns a native m.typing lease. No text enters this class.
/// Serialize writes so a slow "start" cannot overtake a subsequent "stop".
class TypingSignal {
  TypingSignal(this._write);
  final Future<void> Function(bool) _write;
  Timer? _idle;
  Timer? _renew;
  bool _busy = false;
  bool _active = false;
  bool? _pending;

  void edited() {
    _idle?.cancel();
    _idle = Timer(const Duration(seconds: 2), stop);
    if (_active) return;
    _active = true;
    _renew = Timer.periodic(const Duration(seconds: 20), (_) => _queue(true));
    _queue(true);
  }

  void stop() {
    if (!_active) return;
    _active = false;
    _idle?.cancel();
    _renew?.cancel();
    _queue(false);
  }

  void _queue(bool value) {
    _pending = value;
    if (!_busy) unawaited(_flush());
  }

  Future<void> _flush() async {
    _busy = true;
    try {
      while (_pending != null) {
        final value = _pending!;
        _pending = null;
        try {
          await _write(value);
        } on Exception {
          // Transient activity must never block composition or trigger retries.
        }
      }
    } finally {
      _busy = false;
    }
  }
}
