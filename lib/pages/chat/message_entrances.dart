// SPDX-License-Identifier: AGPL-3.0-or-later

/// UI-only, scoped to one timeline. An acknowledgement can change the event
/// ID but retains the local transaction. Never infer freshness from timestamps.
class MessageEntrances {
  final _seen = <String>{};
  final _pending = <String>{};

  void inserted({
    required String eventId,
    required String? transactionId,
    required bool localSending,
    required bool liveEdge,
  }) {
    if (!localSending ||
        !liveEdge ||
        transactionId == null ||
        _seen.contains(transactionId) ||
        _seen.contains(eventId)) {
      return;
    }
    _seen.addAll([eventId, transactionId]);
    while (_seen.length > 128) {
      _seen.remove(_seen.first);
    }
    if (_pending.length >= 32) _pending.remove(_pending.first);
    _pending.add(transactionId);
  }

  bool take(String? transactionId) => _pending.remove(transactionId);
  void expire() => _pending.clear();
}
