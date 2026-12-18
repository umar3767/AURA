// SPDX-License-Identifier: AGPL-3.0-or-later
import 'dart:async';

import 'package:flutter/widgets.dart';

/// Arm only after the eye label has painted. A private prefix must never
/// become public just because a session arrived or a user appended a letter.
class LiveComposer extends ValueNotifier<bool> {
  LiveComposer(this.controller, this.send, this.allowed) : super(false) {
    _previous = controller.value;
    controller.addListener(_changed);
  }
  final TextEditingController controller;
  final ValueChanged<String> send;
  final bool Function() allowed;
  late TextEditingValue _previous;
  bool _armed = false, _preedit = false;
  int _revision = 0;

  void arm() {
    if (_armed) return;
    _armed = true;
    value = controller.text.isEmpty;
  }

  void disarm() {
    _revision++;
    _preedit = false;
    _armed = false;
    value = false;
  }

  void privateInsertion() {
    hide();
    value = false;
  }

  void hide() {
    _revision++;
    _preedit = false;
    if (_armed) send('');
    value = _armed && controller.text.isEmpty;
  }

  void _changed() {
    final before = _previous;
    final next = _previous = controller.value;
    if (!_armed) return;
    if (next.text.isEmpty) {
      _revision++;
      _preedit = false;
      send('');
      value = true;
      return;
    }
    if (!value) return;
    if (!next.composing.isCollapsed) {
      if (next.text != before.text) {
        if (_bulkInsert(before.text, next.text)) {
          hide();
          return;
        }
        // Only explicit input can authorize a later IME-only commit.
        final revision = ++_revision;
        scheduleMicrotask(() {
          if (_revision == revision) hide();
        });
      }
      return;
    }
    if (next.text == before.text && !_preedit) return;
    // EditableText calls onChanged synchronously after controller listeners.
    // Programmatic restores, clipboard insertions and unrelated edits without
    // that callback must invalidate the entire composition.
    final committed = _preedit && next.text == before.text;
    _preedit = false;
    final revision = ++_revision;
    if (!committed && _bulkInsert(before.text, next.text)) {
      hide();
      return;
    }
    scheduleMicrotask(() {
      if (revision != _revision) return;
      if (committed) {
        userEdit();
      } else {
        hide();
      }
    });
  }

  static bool _bulkInsert(String old, String next) {
    if (next.length <= 1) return false;
    var left = 0;
    while (left < old.length &&
        left < next.length &&
        old.codeUnitAt(left) == next.codeUnitAt(left)) {
      left++;
    }
    var right = 0;
    while (right < old.length - left &&
        right < next.length - left &&
        old.codeUnitAt(old.length - right - 1) ==
            next.codeUnitAt(next.length - right - 1)) {
      right++;
    }
    return next
        .substring(left, next.length - right)
        .characters
        .skip(1)
        .isNotEmpty;
  }

  void userEdit() {
    if (!_armed || !value) return;
    _revision++;
    if (!controller.value.composing.isCollapsed) {
      _preedit = true;
      return;
    }
    final text = controller.text;
    if (!allowed() || text.trimLeft().startsWith('/')) {
      hide();
      return;
    }
    send(text);
  }

  @override
  void dispose() {
    _revision++;
    controller.removeListener(_changed);
    super.dispose();
  }
}
