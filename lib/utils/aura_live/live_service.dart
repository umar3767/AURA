// SPDX-License-Identifier: AGPL-3.0-or-later
import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:fluffychat/config/setting_keys.dart';
import 'package:flutter/foundation.dart';
import 'package:matrix/matrix.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'live_frames.dart';
import 'live_peer.dart';

enum LiveState { off, waiting, connecting, active, unavailable }

typedef PeerFactory =
    LivePeer Function(
      void Function(),
      void Function(String, bool),
      void Function(),
    );

/// One foreground view per Matrix client. No signal handler when opted out.
class LiveService extends ChangeNotifier {
  LiveService(this.client, this.store, {this.factory = LivePeer.new});
  final Client client;
  final SharedPreferences store;
  final PeerFactory factory;
  final preview = ValueNotifier<Preview>(noPreview);
  static const event = 'im.aura.live.signal.v1';
  static final _nonce = RegExp(r'^[a-f0-9]{32}$');
  final _seen = <String, int>{};
  final _attempts = <int>[];
  final _signals = <int>[];
  final _clock = Stopwatch()..start();
  int get _now => DateTime.now().millisecondsSinceEpoch;
  Object? _owner;
  Room? _room;
  bool Function()? _visible;
  bool _disposed = false, _offline = false;
  int _generation = 0;
  StreamSubscription<ToDeviceEvent>? _events;
  StreamSubscription<SyncUpdate>? _sync;
  StreamSubscription<SyncStatusUpdate>? _status;
  _Exchange? _session;
  LiveState _state = LiveState.off;
  String? _failedRoom;
  LiveState state(Room room) => identical(_room, room)
      ? _state
      : consent(room) == 0
      ? LiveState.off
      : _failedRoom == room.id
      ? LiveState.unavailable
      : LiveState.waiting;
  int activeModes(Room room) =>
      state(room) == LiveState.active ? _session?.both ?? 0 : 0;
  bool owns(Object owner) => identical(_owner, owner);
  void _set(LiveState s) {
    if (s == LiveState.unavailable) _failedRoom = _room?.id;
    if (s == LiveState.active && _failedRoom == _room?.id) _failedRoom = null;
    _state = s;
    if (!_disposed) notifyListeners();
  }

  String _key(Room room) =>
      'live.v1.${jsonEncode([client.userID, client.deviceID, client.identityKey, room.id, room.directChatMatrixID])}';
  String _device(DeviceKeys d) =>
      jsonEncode([d.deviceId, d.curve25519Key, d.ed25519Key]);
  int consent(Room room) {
    final value = store.getString(_key(room));
    return value == null || value.isEmpty ? 0 : int.tryParse(value[0]) ?? 0;
  }

  bool _base(Room r) {
    final peer = r.directChatMatrixID;
    return !_disposed &&
        identical(r.client, client) &&
        client.isLogged() &&
        client.encryptionEnabled &&
        client.deviceID != null &&
        client.identityKey.isNotEmpty &&
        peer != null &&
        peer != client.userID &&
        !client.ignoredUsers.contains(peer) &&
        r.membership == Membership.join &&
        r.encrypted &&
        !r.partial &&
        r.joinRules != JoinRules.public &&
        r.summary.mJoinedMemberCount == 2 &&
        r.summary.mInvitedMemberCount == 0 &&
        AppSettings.sendTypingNotifications.value;
  }

  DeviceKeys? _trusted(Room room) {
    if (!_base(room)) return null;
    final peer = room.directChatMatrixID!;
    final members = room.getParticipants();
    if (members.length != 2 ||
        !members.every((u) => u.membership == Membership.join) ||
        !members.any((u) => u.id == client.userID) ||
        !members.any((u) => u.id == peer)) {
      return null;
    }
    final list = client.userDeviceKeys[peer];
    if (list == null || list.outdated) return null;
    DeviceKeys? match;
    for (final d in list.deviceKeys.values) {
      if (!d.verified || !d.isValid || d.userId != peer) continue;
      if (match != null) return null;
      match = d;
    }
    return match;
  }

  DeviceKeys? _allowed(Room room) {
    final d = _trusted(room);
    if (d == null) return null;
    final modes = consent(room);
    return modes > 0 &&
            modes <= 3 &&
            store.getString(_key(room)) == '$modes${_device(d)}'
        ? d
        : null;
  }

  Future<void> _refresh(Room r) async {
    if (!r.isDirectChat || !r.encrypted || r.membership != Membership.join) {
      return;
    }
    if (r.partial) await r.postLoad();
    if (!_base(r)) return;
    if (!r.participantListComplete) await r.requestParticipants();
    final peer = r.directChatMatrixID;
    if (peer != null && client.userDeviceKeys[peer]?.outdated != false) {
      await client.updateUserDeviceKeys(additionalUsers: {peer});
    }
  }

  final _saving = <String>{};
  Future<bool> setPermission(Room room, int bit, bool enable) async {
    if (bit != shareText && bit != shareRecording) return false;
    final key = _key(room);
    if (_disposed || !_saving.add(key)) return false;
    try {
      final current = consent(room);
      if (!enable && identical(_room, room)) _cancel();
      if (enable) {
        await _refresh(room);
        if (_disposed || key != _key(room)) return false;
      }
      final d = _trusted(room);
      if (enable && d == null) return false;
      // Never transfer a previous grant to another device.
      final flags = enable
          ? ((_allowed(room) == null ? 0 : current) | bit)
          : (current & ~bit);
      final pin = enable ? _device(d!) : store.getString(key)?.substring(1);
      final ok = flags == 0 || pin == null
          ? await store.remove(key)
          : await store.setString(key, '$flags$pin');
      if (_disposed) return false;
      if (!ok && enable) {
        await store.remove(key);
        return false;
      }
      if (_failedRoom == room.id) _failedRoom = null;
      if (identical(room, _room)) _bind();
      notifyListeners();
      return ok;
    } catch (_) {
      return false;
    } finally {
      _saving.remove(key);
    }
  }

  void enter(Room room, Object owner, bool Function() visible) {
    if (_disposed || (owns(owner) && identical(room, _room))) return;
    _cancel();
    _owner = owner;
    _room = room;
    _visible = visible;
    _bind();
  }

  void leave([Object? owner]) {
    if (owner != null && !owns(owner)) return;
    _cancel();
    _owner = null;
    _room = null;
    _visible = null;
  }

  void _cancel() {
    _generation++;
    _events?.cancel();
    _events = null;
    _sync?.cancel();
    _sync = null;
    _status?.cancel();
    _status = null;
    _stop(LiveState.off);
  }

  void _bind() {
    _cancel();
    final r = _room!;
    if (consent(r) == 0) return;
    final generation = _generation;
    _offline = client.onSyncStatus.value?.status == SyncStatus.error;
    _events = client.onToDeviceEvent.stream.listen((e) {
      if (generation == _generation && e.type == event) _receive(r, e);
    });
    _sync = client.onSync.stream.listen((sync) {
      if (generation != _generation) return;
      if (sync.rooms?.leave?.containsKey(r.id) == true) {
        leave();
        return;
      }
      if (_session != null && !_valid(_session!)) _stop(LiveState.unavailable);
    });
    _status = client.onSyncStatus.stream.listen((s) {
      if (generation != _generation) return;
      if (s.status == SyncStatus.error) {
        _offline = true;
        _stop(LiveState.unavailable);
      }
      if (s.status == SyncStatus.finished && _offline) {
        _offline = false;
        wake(_owner!);
      }
    });
    _set(LiveState.waiting);
    unawaited(_prepare(r, generation));
  }

  Future<void> _prepare(Room room, int generation) async {
    try {
      await _refresh(room);
    } catch (_) {
      /* Validate only existing trusted state. */
    }
    if (generation == _generation) wake(_owner!);
  }

  bool get _current => !_disposed && !_offline && _visible?.call() == true;
  bool _valid(_Exchange s) =>
      identical(_session, s) &&
      _current &&
      identical(_allowed(s.room), s.device) &&
      consent(s.room) == s.localModes;

  void wake(Object owner) {
    if (!owns(owner) || _events == null || !_current || _session != null) {
      return;
    }
    final r = _room!;
    final device = _allowed(r);
    final time = _clock.elapsedMilliseconds;
    _attempts.removeWhere((t) => time - t >= 30000);
    if (device == null || _attempts.length >= 6) {
      if (_state != LiveState.unavailable) _set(LiveState.unavailable);
      return;
    }
    _attempts.add(time);
    final secure = Random.secure();
    final id = List.generate(
      16,
      (_) => secure.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    final s = _session = _Exchange(
      r,
      device,
      id,
      consent(r),
      client.userID!.compareTo(device.userId) < 0,
    );
    s.deadline = Timer(const Duration(seconds: 15), () {
      if (identical(_session, s)) {
        _stop(s.remote == null ? LiveState.waiting : LiveState.unavailable);
      }
    });
    _set(LiveState.waiting);
    unawaited(_send(s, 'hello'));
  }

  Future<void> _send(_Exchange s, String kind, [String? sdp]) async {
    if (!_valid(s)) return;
    // Closed set of metadata fields. No generic content or composer input.
    final signal = <String, dynamic>{
      'v': 1,
      'k': kind,
      'room': s.room.id,
      'from': client.deviceID,
      'to': s.device.deviceId,
      'user': s.device.userId,
      'at': _now,
      'nonce': s.local,
      'm': s.localModes,
      if (kind != 'hello') 'echo': s.remote,
      'sdp': ?sdp,
    };
    try {
      await client.sendToDeviceEncrypted(
        [s.device],
        event,
        signal,
        onlyVerified: true,
      );
    } catch (_) {
      _fail(s);
    }
  }

  void _receive(Room room, ToDeviceEvent e) {
    if (!_current || e.sender != room.directChatMatrixID) return;
    final envelope = e.encryptedContent;
    if (envelope == null ||
        envelope['algorithm'] != AlgorithmTypes.olmV1Curve25519AesSha2) {
      return;
    }
    final t = _clock.elapsedMilliseconds;
    _signals.removeWhere((x) => t - x >= 1000);
    if (_signals.length >= 12) return;
    _signals.add(t);
    final d = _allowed(room);
    if (d == null || envelope['sender_key'] != d.curve25519Key) return;
    final p = e.content;
    final k = p['k'], at = p['at'], nonce = p['nonce'], modes = p['m'];
    final hasSdp = k == 'offer' || k == 'answer';
    if (p['v'] != 1 ||
        p['room'] != room.id ||
        p['user'] != client.userID ||
        p['from'] != d.deviceId ||
        p['to'] != client.deviceID ||
        at is! int ||
        _now - at > 10000 ||
        at - _now > 2000 ||
        nonce is! String ||
        !_nonce.hasMatch(nonce) ||
        modes is! int ||
        modes < 1 ||
        modes > 3 ||
        !const {'hello', 'pair', 'accept', 'offer', 'answer'}.contains(k) ||
        p.length !=
            (hasSdp
                ? 11
                : k == 'hello'
                ? 9
                : 10) ||
        (hasSdp &&
            (p['sdp'] is! String || (p['sdp'] as String).length > 12288))) {
      return;
    }
    _seen.removeWhere((_, until) => until <= t);
    if (_seen.containsKey(nonce)) return;
    if (_session == null && k == 'hello') wake(_owner!);
    final s = _session;
    if (s == null ||
        !_valid(s) ||
        (s.remote != null && s.remote != nonce) ||
        (k != 'hello' && p['echo'] != s.local)) {
      return;
    }
    if (s.remote == null) {
      if (k != 'hello' && !(k == 'pair' && !s.leader)) return;
      s.remote = nonce;
      s.remoteModes = modes;
      if (s.both == 0) {
        _stop(LiveState.waiting);
        return;
      }
    }
    if (modes != s.remoteModes || !s.received.add(k as String)) return;
    if (k == 'hello') {
      if (s.leader) {
        unawaited(_send(s, 'pair'));
      } else if (!s.received.contains('pair')) {
        // The other view might have opened after our initial hello.
        unawaited(_send(s, 'hello'));
      }
    } else if (k == 'pair' && !s.leader) {
      unawaited(_send(s, 'accept'));
    } else if (k == 'accept' && s.leader && s.received.contains('hello')) {
      unawaited(_connect(s, null));
    } else if (k == 'offer' && !s.leader && s.received.contains('pair')) {
      unawaited(_connect(s, p['sdp'] as String));
    } else if (k == 'answer' && s.leader && s.offered) {
      unawaited(_answer(s, p['sdp'] as String));
    }
  }

  Future<List<Map<String, dynamic>>> _ice() async {
    try {
      final turn = await client.getTurnServer().timeout(
        const Duration(seconds: 3),
      );
      final urls = turn.uris
          .where((u) => u.scheme == 'turn' || u.scheme == 'turns')
          .take(8)
          .map((u) => u.toString())
          .toList();
      if (turn.ttl >= 30 &&
          urls.isNotEmpty &&
          turn.username.isNotEmpty &&
          turn.password.isNotEmpty) {
        return [
          {
            'urls': urls,
            'username': turn.username,
            'credential': turn.password,
          },
        ];
      }
    } catch (_) {
      /* Direct host ICE was disclosed before opt-in. */
    }
    return [];
  }

  Future<void> _connect(_Exchange s, String? offer) async {
    _set(LiveState.connecting);
    try {
      if (offer != null) LivePeer.fingerprint(offer);
      final servers = await _ice();
      if (!_valid(s)) return;
      final peer = s.peer = factory(
        () => s.frames?.open(),
        (body, data) => s.frames?.receive(body, data),
        () => _fail(s),
      );
      s.frames = LiveFrames(
        s.leader ? s.local + s.remote! : s.remote! + s.local,
        s.both,
        peer,
        () => _valid(s),
        () {
          if (!_valid(s)) {
            _fail(s);
            return;
          }
          s.deadline?.cancel();
          _set(LiveState.active);
        },
        (value) {
          if (_valid(s)) preview.value = value;
        },
        () => _fail(s),
      );
      await peer.start(servers);
      if (!_valid(s)) return;
      if (offer != null) await peer.remote(offer, offer: true);
      if (!_valid(s)) return;
      final desc = await peer.local(offer: offer == null);
      if (!_valid(s)) return;
      s.offered = offer == null;
      await _send(s, offer == null ? 'offer' : 'answer', desc);
    } catch (_) {
      _fail(s);
    }
  }

  Future<void> _answer(_Exchange s, String answer) async {
    try {
      await s.peer!.remote(answer, offer: false);
    } catch (_) {
      _fail(s);
    }
  }

  void _fail(_Exchange s) {
    if (identical(_session, s)) _stop(LiveState.unavailable);
  }

  void _stop(LiveState next) {
    final s = _session;
    _session = null;
    if (s != null) {
      if (s.remote != null) {
        if (_seen.length >= 64) _seen.remove(_seen.keys.first);
        _seen[s.remote!] = _clock.elapsedMilliseconds + 20000;
      }
      s.deadline?.cancel();
      s.frames?.close();
      unawaited(s.peer?.close());
    }
    preview.value = noPreview;
    if (_state != next || s != null) _set(next);
  }

  void edit(Object owner, String text) {
    if (owns(owner)) _session?.frames?.edit(text);
  }

  void recording(Object owner, bool value) {
    if (owns(owner)) _session?.frames?.recording(value);
  }

  @override
  void dispose() {
    _disposed = true;
    leave();
    preview.dispose();
    super.dispose();
  }
}

class _Exchange {
  _Exchange(this.room, this.device, this.local, this.localModes, this.leader);
  final Room room;
  final DeviceKeys device;
  final String local;
  final int localModes;
  final bool leader;
  String? remote;
  int remoteModes = 0;
  int get both => localModes & remoteModes;
  final received = <String>{};
  Timer? deadline;
  LivePeer? peer;
  LiveFrames? frames;
  bool offered = false;
}
