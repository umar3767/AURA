// SPDX-License-Identifier: AGPL-3.0-or-later
import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show StringCharacters;

import 'live_peer.dart';

const shareText = 1;
const shareRecording = 2;

typedef Preview = ({String text, bool recording});
const noPreview = (text: '', recording: false);

/// The only object that serializes draft text. No Matrix or persistence API.
class LiveFrames {
  LiveFrames(
    this.session,
    this.modes,
    this.peer,
    this.valid,
    this.onReady,
    this.onPreview,
    this.onLost, {
    int Function()? now,
  }) : now = now ?? _utc;
  static int _utc() => DateTime.now().millisecondsSinceEpoch;
  final int Function() now;
  final LivePeer peer;
  final String session;
  final int modes;
  final bool Function() valid;
  final VoidCallback onReady, onLost;
  final ValueChanged<Preview> onPreview;

  bool _closed = false, _local = false, _remote = false;
  bool get active => !_closed && _local && _remote;
  int _seq = 0, _received = 0, _blocked = 0;
  Timer? _expiry, _idle, _pace, _voice;
  String? _pending;
  String _last = '';
  int _pendingAt = 0;
  bool _writing = false, _recording = false;
  final _inputTimes = <int>[], _outputTimes = <int>[];

  static String clipped(String value) {
    final result = StringBuffer();
    var bytes = 0;
    // Avoid walking an arbitrarily long pasted paragraph.
    for (final c in value.characters) {
      if (c.length > 1024 || (bytes += utf8.encode(c).length) > 1024) break;
      result.write(c);
    }
    return result.toString();
  }

  void open() {
    if (_closed || _local || !valid()) return;
    _local = true;
    _emit('ready');
    if (_remote) _activate();
  }

  void _activate() {
    _touch();
    onReady();
  }

  void _touch() {
    _idle?.cancel();
    _idle = Timer(const Duration(seconds: 15), onLost);
  }

  void edit(String text) {
    if (!active || !valid() || modes & shareText == 0 || _recording) return;
    final next = clipped(text);
    if (next == (_pending ?? _last)) return;
    _pending = next;
    _pendingAt = now();
    _drain();
  }

  void recording(bool value) {
    if (!active ||
        !valid() ||
        modes & shareRecording == 0 ||
        _recording == value) {
      return;
    }
    _voice?.cancel();
    _recording = value;
    _pending = '';
    _pendingAt = now();
    _drain();
    if (value) {
      _voice = Timer.periodic(const Duration(seconds: 2), (_) {
        _pending = '';
        _pendingAt = now();
        _drain();
      });
    }
  }

  void _drain() {
    if (!active || _pending == null || _writing || _pace != null) return;
    if (!valid()) {
      onLost();
      return;
    }
    final time = now();
    _outputTimes.removeWhere((t) => time - t >= 1000);
    if ((peer.congested && _pending!.isNotEmpty) || _outputTimes.length >= 5) {
      if (++_blocked >= 8) {
        onLost();
        return;
      }
      _delay(125);
      return;
    }
    _blocked = 0;
    final text = _pending!;
    _pending = null;
    if (time - _pendingAt > 1500 || time < _pendingAt) {
      onLost();
      return;
    }
    _last = text;
    _emit(
      _recording
          ? 'recording'
          : text.isEmpty
          ? 'clear'
          : 'draft',
      text,
    );
    _touch();
    _delay(250);
  }

  void _delay(int ms) {
    _pace = Timer(Duration(milliseconds: ms), () {
      _pace = null;
      _drain();
    });
  }

  void _emit(String kind, [String text = '']) {
    final time = now();
    _outputTimes.add(time);
    final body = jsonEncode({
      'v': 1,
      'id': session,
      'k': kind,
      'n': ++_seq,
      'at': time,
      'ttl': 5000,
      if (kind == 'draft') 'text': text,
    });
    if (utf8.encode(body).length > 4096) {
      onLost();
      return;
    }
    _writing = true;
    peer
        .write(body, kind == 'draft')
        .timeout(const Duration(seconds: 2))
        .then(
          (_) {
            _writing = false;
            _drain();
          },
          onError: (Object _) {
            if (!_closed) onLost();
          },
        );
  }

  void receive(String raw, bool data) {
    if (_closed || !valid()) return;
    final time = now();
    _inputTimes.removeWhere((t) => time - t >= 1000);
    if (_inputTimes.length >= 10 ||
        raw.length > 4096 ||
        utf8.encode(raw).length > 4096) {
      onLost();
      return;
    }
    _inputTimes.add(time);
    Object? value;
    try {
      value = jsonDecode(raw);
    } on FormatException {
      return;
    }
    if (value is! Map<String, dynamic> ||
        value['v'] != 1 ||
        value['id'] != session ||
        value['ttl'] != 5000 ||
        value['n'] is! int ||
        value['at'] is! int) {
      return;
    }
    final kind = value['k'];
    final seq = value['n'] as int;
    final age = time - (value['at'] as int);
    if (seq <= _received ||
        seq > 0x7fffffff ||
        age < -2000 ||
        age >= 5000 ||
        data != (kind == 'draft') ||
        value.length != (data ? 7 : 6)) {
      return;
    }
    if (kind == 'end') {
      onLost();
      return;
    }
    if (kind == 'ready') {
      if (_remote || seq != 1) return;
      _received = seq;
      _remote = true;
      if (_local) _activate();
      return;
    }
    if (!active) return;
    final text = value['text'];
    Preview preview;
    if (kind == 'draft' &&
        modes & shareText != 0 &&
        text is String &&
        text.isNotEmpty &&
        utf8.encode(text).length <= 1024) {
      preview = (text: text, recording: false);
    } else if (kind == 'recording' && modes & shareRecording != 0) {
      preview = (text: '', recording: true);
    } else if (kind == 'clear') {
      preview = noPreview;
    } else {
      return;
    }
    _received = seq;
    _touch();
    _expiry?.cancel();
    if (preview != noPreview) {
      _expiry = Timer(
        Duration(milliseconds: 5000 - age.clamp(0, 4999)),
        () => onPreview(noPreview),
      );
    }
    onPreview(preview);
  }

  void close() {
    if (_closed) return;
    _closed = true;
    _expiry?.cancel();
    _pace?.cancel();
    _idle?.cancel();
    _voice?.cancel();
    _pending = null;
    _last = '';
    if (_local && _outputTimes.where((t) => now() - t < 1000).length < 5) {
      _emit('end');
    }
  }
}
