// SPDX-License-Identifier: AGPL-3.0-or-later
import 'dart:async';

import 'package:fluffychat/config/setting_keys.dart';
import 'package:matrix/matrix.dart';

import 'typing_signal.dart';

/// Native Matrix signals only. CachedPresence.neverSeen looks like offline,
/// and the SDK's persisted snapshots have no observation timestamp. Neither
/// may be used to infer that someone is currently online or offline.
class ActivityFeed {
  ActivityFeed(
    this.client, {
    int Function()? elapsed,
    bool foreground = true,
    Future<GetPresenceResponse> Function(UserId)? requestPresence,
  }) : _requestPresence = requestPresence ?? client.getPresence,
       _elapsed = elapsed ?? _clock,
       _foreground = foreground,
       _connected = client.onSyncStatus.value?.status != SyncStatus.error {
    _sync = client.onSync.stream.listen(_onSync);
    _presence = client.onPresenceChanged.stream.listen(_onPresence);
    _status = client.onSyncStatus.stream.listen((event) {
      if (event.status == SyncStatus.error) {
        _connected = false;
        _reset();
      } else if (event.status == SyncStatus.processing ||
          event.status == SyncStatus.finished) {
        // The SDK emits presence before onSync during the first recovery sync.
        _connected = true;
      }
    });
  }
  static final _watch = Stopwatch()..start();
  static int _clock() => _watch.elapsedMilliseconds;
  final int Function() _elapsed;
  final Client client;
  final Future<GetPresenceResponse> Function(UserId) _requestPresence;
  late final StreamSubscription<SyncUpdate> _sync;
  late final StreamSubscription<CachedPresence> _presence;
  late final StreamSubscription<SyncStatusUpdate> _status;
  bool _foreground;
  bool _connected;
  bool _closed = false;
  bool get _active =>
      !_closed && _foreground && _connected && client.isLogged();
  final _changes = StreamController<Set<String>>.broadcast();
  // One monotonic deadline timer per client, independent of visible row count.
  final _users = <String, ({CachedPresence value, int until})>{};
  final _rooms = <String, ({List<UserId> ids, int until})>{};
  final _pending = <String, Object>{};
  Timer? _timer;
  int? _next;

  Room? _editor;
  TypingSignal? _outgoing;

  void edited(Room room) {
    if (!_canType(room)) {
      stopTyping(room);
      return;
    }
    if (!identical(room, _editor)) {
      stopTyping();
      _editor = room;
      _outgoing = TypingSignal((active) async {
        if (!client.isLogged() ||
            (active && (!identical(_editor, room) || !_canType(room)))) {
          return;
        }
        await room.setTyping(active, timeout: active ? 30000 : null);
      });
    }
    _outgoing!.edited();
  }

  bool _canType(Room room) =>
      _active &&
      identical(client, room.client) &&
      AppSettings.sendTypingNotifications.value &&
      room.membership == Membership.join &&
      !client.ignoredUsers.contains(room.directChatMatrixID);

  void stopTyping([Room? room]) {
    if (room != null && !identical(_editor, room)) return;
    _outgoing?.stop();
  }

  set foreground(bool value) {
    if (value == _foreground) return;
    _foreground = value;
    if (!value) _reset();
  }

  Stream<Set<String>> watch(String key) =>
      _changes.stream.where((keys) => keys.contains(key));
  CachedPresence? presence(String id) {
    final current = _users[id];
    if (!_active ||
        current == null ||
        current.until <= _elapsed() ||
        client.ignoredUsers.contains(id)) {
      return null;
    }
    return current.value;
  }

  List<User> typing(Room room) {
    final current = _rooms[room.id];
    if (!_active ||
        !identical(client, room.client) ||
        current == null ||
        current.until <= _elapsed() ||
        room.membership != Membership.join) {
      return const [];
    }
    final peer = room.directChatMatrixID;
    final blocked = client.ignoredUsers;
    return [
      for (final id in current.ids)
        if (id != client.userID &&
            !blocked.contains(id) &&
            (peer == null || id == peer))
          // The SDK's unsafeGetUserFromMemoryOrFallback starts a network
          // request on misses. Typing must never trigger member lookups.
          room.getState(EventTypes.RoomMember, id)?.asUser(room) ??
              User(id, room: room),
    ];
  }

  // Explicit user surfaces (open profile / thread) only. Never query in lists.
  Future<void> lookup(String user) async {
    if (!_active ||
        user == client.userID ||
        client.ignoredUsers.contains(user) ||
        presence(user) != null ||
        _pending.containsKey(user) ||
        _pending.length >= 8) {
      return;
    }
    final request = Object();
    final started = _elapsed();
    _pending[user] = request;
    try {
      final id = UserId(user);
      // The SDK owns the HTTP timeout. Late responses cannot restore state.
      final result = await _requestPresence(id);
      if (_pending[user] == request && _elapsed() - started <= 8000) {
        _onPresence(CachedPresence.fromPresenceResponse(result, id));
      }
    } catch (_) {
      // A network or privacy failure is unknown. Never synthesize offline.
    } finally {
      if (_pending[user] == request) _pending.remove(user);
    }
  }

  void _onPresence(CachedPresence p) {
    if (!_active ||
        p.userid == client.userID ||
        client.ignoredUsers.contains(p.userid)) {
      return;
    }
    _pending.remove(p.userid);
    final changed = <String>{p.userid};
    _users.remove(p.userid);
    if (_users.length >= 512) {
      changed.add(_users.keys.first);
      _users.remove(_users.keys.first);
    }
    _users[p.userid] = (value: p, until: _elapsed() + 300000);
    _changes.add(changed);
    _schedule();
  }

  void _onSync(SyncUpdate update) {
    if (_closed || !_foreground) return;
    _connected = true;
    if (!_active) return;
    final changed = <String>{};
    if (update.accountData?.any((e) => e.type == 'm.ignored_user_list') ==
        true) {
      _reset();
    }
    for (final id in update.rooms?.leave?.keys ?? const <String>[]) {
      if (_editor?.id == id) stopTyping();
      if (_rooms.remove(id) != null) changed.add(id);
    }
    update.rooms?.join?.forEach((roomId, joined) {
      final events = joined.ephemeral;
      if (events == null) return;
      for (final event in events) {
        if (event.type != 'm.typing') continue;
        final raw = event.content['user_ids'];
        final ids = raw is List
            ? raw
                  .take(256)
                  .whereType<String>()
                  .where(
                    (id) =>
                        id.length <= 255 &&
                        id != client.userID &&
                        UserId(id).isValid,
                  )
                  .take(128)
                  .map(UserId.new)
                  .toSet()
                  .toList()
            : <UserId>[];
        final previous = _rooms.remove(roomId);
        if (ids.isNotEmpty) {
          if (_rooms.length >= 128) {
            changed.add(_rooms.keys.first);
            _rooms.remove(_rooms.keys.first);
          }
          _rooms[roomId] = (ids: ids, until: _elapsed() + 30000);
        }
        if (previous != null || ids.isNotEmpty) changed.add(roomId);
      }
    });
    if (changed.isNotEmpty) {
      _changes.add(changed);
      _schedule();
    }
  }

  void _schedule() {
    // Insertion order within each map is deadline order.
    final user = _users.values.firstOrNull?.until;
    final room = _rooms.values.firstOrNull?.until;
    final next = room == null || (user != null && user < room) ? user : room;
    if (_next == next) return;
    _timer?.cancel();
    _next = next;
    if (next == null) return;
    _timer = Timer(Duration(milliseconds: next - _elapsed()), () {
      _next = null;
      final now = _elapsed();
      final expired = <String>{};
      while (_users.isNotEmpty && _users.values.first.until <= now) {
        expired.add(_users.keys.first);
        _users.remove(_users.keys.first);
      }
      while (_rooms.isNotEmpty && _rooms.values.first.until <= now) {
        expired.add(_rooms.keys.first);
        _rooms.remove(_rooms.keys.first);
      }
      if (expired.isNotEmpty) _changes.add(expired);
      _schedule();
    });
  }

  void _reset() {
    stopTyping();
    _timer?.cancel();
    _next = null;
    _pending.clear();
    if (!_closed && (_rooms.isNotEmpty || _users.isNotEmpty)) {
      _changes.add({..._rooms.keys, ..._users.keys});
    }
    _rooms.clear();
    _users.clear();
  }

  void dispose() {
    _closed = true;
    _reset();
    _editor = null;
    _outgoing = null;
    _status.cancel();
    _presence.cancel();
    _sync.cancel();
    _changes.close();
  }
}
