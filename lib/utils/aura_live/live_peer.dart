// SPDX-License-Identifier: AGPL-3.0-or-later
import 'dart:async';
import 'dart:convert';

import 'package:flutter_webrtc/flutter_webrtc.dart';

/// One negotiated SCTP association. Signaling accepts only Olm-authenticated
/// descriptions. WebRTC checks the DTLS certificate against that exact SDP.
class LivePeer {
  LivePeer(this.onOpen, this.onFrame, this.onLost);
  final void Function() onOpen;
  final void Function(String, bool) onFrame;
  final void Function() onLost;
  RTCPeerConnection? _pc;
  RTCDataChannel? _control, _data;
  bool _closed = false, _authenticated = false, _opened = false;
  final _gathered = Completer<void>();

  static String fingerprint(String sdp) {
    if (sdp.length > 12288 || utf8.encode(sdp).length > 12288) {
      throw const FormatException('SDP size');
    }
    final lines = const LineSplitter().convert(sdp);
    final media = lines.where((l) => l.startsWith('m=')).single;
    final key = lines.where((l) => l.startsWith('a=fingerprint:')).single;
    if (!RegExp(
          r'^m=application [0-9]+ UDP/DTLS/SCTP webrtc-datachannel$',
        ).hasMatch(media) ||
        !RegExp(
          r'^a=fingerprint:sha-256 ([0-9a-fA-F]{2}:){31}[0-9a-fA-F]{2}$',
        ).hasMatch(key) ||
        lines.any((l) => l.startsWith('a=crypto:') || l.contains('\x00'))) {
      throw const FormatException('Expected DTLS data only');
    }
    return key.toLowerCase();
  }

  Future<void> start(List<Map<String, dynamic>> servers) async {
    final pc = await createPeerConnection({
      'sdpSemantics': 'unified-plan',
      'iceServers': servers,
      'iceTransportPolicy': servers.isEmpty ? 'all' : 'relay',
    });
    if (_closed) {
      await pc.dispose();
      return;
    }
    _pc = pc;
    pc.onConnectionState = (state) {
      if (!_closed &&
          const {
            RTCPeerConnectionState.RTCPeerConnectionStateFailed,
            RTCPeerConnectionState.RTCPeerConnectionStateDisconnected,
            RTCPeerConnectionState.RTCPeerConnectionStateClosed,
          }.contains(state)) {
        onLost();
      }
    };
    pc.onIceGatheringState = (state) {
      if (state == RTCIceGatheringState.RTCIceGatheringStateComplete &&
          !_gathered.isCompleted) {
        _gathered.complete();
      }
    };
    pc.onDataChannel = (channel) {
      unawaited(channel.close());
      if (!_closed) onLost();
    };
    _control = await _channel(pc, false);
    if (_closed) {
      await _control?.close();
      return;
    }
    _data = await _channel(pc, true);
    if (_closed) await _data?.close();
  }

  Future<RTCDataChannel> _channel(RTCPeerConnection pc, bool draft) async {
    final init = RTCDataChannelInit()
      ..negotiated = true
      ..id = draft ? 2 : 0
      ..ordered = !draft
      ..protocol = 'aura.live.1';
    if (draft) init.maxRetransmits = 0;
    final channel = await pc.createDataChannel(
      draft ? 'draft' : 'control',
      init,
    );
    channel.onDataChannelState = (state) {
      if (_closed) return;
      if (state == RTCDataChannelState.RTCDataChannelClosed ||
          state == RTCDataChannelState.RTCDataChannelClosing) {
        onLost();
      } else {
        _checkOpen();
      }
    };
    channel.onMessage = (message) {
      if (!_closed && _authenticated && !message.isBinary) {
        onFrame(message.text, draft);
      }
    };
    return channel;
  }

  void _checkOpen() {
    if (!_closed &&
        _authenticated &&
        !_opened &&
        _control?.state == RTCDataChannelState.RTCDataChannelOpen &&
        _data?.state == RTCDataChannelState.RTCDataChannelOpen) {
      _opened = true;
      onOpen();
    }
  }

  Future<void> remote(String sdp, {required bool offer}) async {
    final expected = fingerprint(sdp);
    final pc = _pc!;
    if (_closed || _authenticated) throw StateError('Stale negotiation');
    await pc.setRemoteDescription(
      RTCSessionDescription(sdp, offer ? 'offer' : 'answer'),
    );
    final actual = await pc.getRemoteDescription();
    if (_closed || actual == null || fingerprint(actual.sdp!) != expected) {
      throw StateError('Invalid remote fingerprint');
    }
    _authenticated = true;
    _checkOpen();
  }

  Future<String> local({required bool offer}) async {
    final pc = _pc!;
    // Native plugin default constraints request audio AND video.
    final desc = offer ? await pc.createOffer({}) : await pc.createAnswer({});
    fingerprint(desc.sdp!);
    await pc.setLocalDescription(desc);
    await _gathered.future.timeout(
      const Duration(seconds: 4),
      onTimeout: () {},
    );
    if (_closed) throw StateError('Closed');
    final sdp = (await pc.getLocalDescription())!.sdp!;
    fingerprint(sdp);
    if (!sdp.contains('a=candidate:')) throw StateError('No ICE route');
    return sdp;
  }

  bool get congested => (_data?.bufferedAmount ?? 0) > 0;
  Future<void> write(String body, bool draft) async {
    final channel = draft ? _data : _control;
    if (_closed ||
        !_opened ||
        channel == null ||
        (channel.bufferedAmount ?? 0) > 4096) {
      throw StateError('Channel unavailable');
    }
    await channel.send(RTCDataChannelMessage(body));
  }

  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    if (!_gathered.isCompleted) _gathered.complete();
    for (final release in [
      _control?.close,
      _data?.close,
      _pc?.close,
      _pc?.dispose,
    ]) {
      try {
        await release?.call();
      } catch (_) {
        /* Already closed by platform. */
      }
    }
  }
}
