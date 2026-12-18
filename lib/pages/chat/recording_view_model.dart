// SPDX-FileCopyrightText: 2019-Present Christian Kußowski
// SPDX-FileCopyrightText: 2019-Present Contributors to FluffyChat
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:fluffychat/config/setting_keys.dart';
import 'package:fluffychat/l10n/l10n.dart';
import 'package:fluffychat/utils/platform_infos.dart';
import 'package:fluffychat/widgets/adaptive_dialogs/show_ok_cancel_alert_dialog.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:matrix/matrix.dart';
import 'package:path/path.dart' as path_lib;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import 'events/audio_player.dart';

class RecordingViewModel extends StatefulWidget {
  final Widget Function(BuildContext, RecordingViewModelState) builder;

  final VoidCallback? onStarted;
  final ValueChanged<bool>? onRecordingChanged;
  final AudioRecorder Function() createRecorder;
  final Future<String> Function(String) recordingPath;

  const RecordingViewModel({
    required this.builder,
    this.onStarted,
    this.onRecordingChanged,
    this.createRecorder = AudioRecorder.new,
    this.recordingPath = _path,
    super.key,
  });

  static Future<String> _path(String name) async {
    if (kIsWeb) return '';
    final tempDir = await getTemporaryDirectory();
    return path_lib.join(tempDir.path, name);
  }

  @override
  RecordingViewModelState createState() => RecordingViewModelState();
}

class RecordingViewModelState extends State<RecordingViewModel> {
  Timer? _recorderSubscription;
  Duration duration = Duration.zero;

  // Permission, allocation and encoder setup are not recording activity.
  bool _reported = false;
  void _publishRecording(bool active) {
    if (active == _reported) return;
    _reported = active;
    widget.onRecordingChanged?.call(active);
  }

  bool _started = false;
  bool _starting = false;
  bool _holdsWakeLock = false;
  bool _changing = false;
  bool get hasRecording => _started;
  bool get isRecording => _started && !isPaused && !_changing;

  AudioRecorder? _audioRecorder;
  final List<double> amplitudeTimeline = [];

  String? fileName;

  bool isPaused = false;

  Future<void> startRecording(Room room) async {
    if (_starting || _audioRecorder != null) return;
    _starting = true;
    try {
      await _start(room);
    } finally {
      _starting = false;
    }
  }

  Future<void> _start(Room room) async {
    room.client.getConfig(); // Preload server file configuration.
    if (PlatformInfos.isAndroid) {
      final info = await DeviceInfoPlugin().androidInfo;
      if (!mounted) return;
      if (info.version.sdkInt < 19) {
        showOkAlertDialog(
          context: context,
          title: L10n.of(context).unsupportedAndroidVersion,
          message: L10n.of(context).unsupportedAndroidVersionLong,
          okLabel: L10n.of(context).close,
        );
        return;
      }
    }
    final audioRecorder = _audioRecorder = widget.createRecorder();
    try {
      final permitted = await audioRecorder.hasPermission();
      if (!mounted || _audioRecorder != audioRecorder) return;
      if (!permitted) {
        _reset();
        return;
      }
      final codec =
          await audioRecorder.isEncoderSupported(AudioEncoder.opus) &&
              !(PlatformInfos.isMacOS || PlatformInfos.isIOS)
          ? AudioEncoder.opus
          : AudioEncoder.aacLc;
      fileName =
          'voice_message_${DateTime.now().millisecondsSinceEpoch}.${codec.fileExtension}';
      if (!mounted || _audioRecorder != audioRecorder) return;
      final path = await widget.recordingPath(fileName!);
      if (!mounted || _audioRecorder != audioRecorder) return;
      _holdsWakeLock = true;
      await WakelockPlus.enable();
      if (!mounted || _audioRecorder != audioRecorder) return;
      await audioRecorder.start(
        RecordConfig(
          bitRate: AppSettings.audioRecordingBitRate.value,
          sampleRate: AppSettings.audioRecordingSamplingRate.value,
          numChannels: AppSettings.audioRecordingNumChannels.value,
          autoGain: AppSettings.audioRecordingAutoGain.value,
          echoCancel: AppSettings.audioRecordingEchoCancel.value,
          noiseSuppress: AppSettings.audioRecordingNoiseSuppress.value,
          encoder: codec,
        ),
        path: path,
      );
      if (!mounted || _audioRecorder != audioRecorder) return;
      setState(() {
        _started = true;
        duration = Duration.zero;
      });
      widget.onStarted?.call();
      _publishRecording(true);
      _subscribe();
    } catch (e, s) {
      Logs().w('Unable to start voice message recording', e, s);
      if (!mounted || _audioRecorder != audioRecorder) return;
      showOkAlertDialog(
        context: context,
        title: L10n.of(context).oopsSomethingWentWrong,
        message: e.toString(),
      );
      setState(_reset);
    }
  }

  @override
  void dispose() {
    _reset();
    super.dispose();
  }

  void _subscribe() {
    _recorderSubscription?.cancel();
    _recorderSubscription = Timer.periodic(const Duration(milliseconds: 100), (
      timer,
    ) async {
      final recorder = _audioRecorder;
      if (recorder == null || !isRecording) return;
      Amplitude amplitude;
      try {
        amplitude = await recorder.getAmplitude();
      } on Exception {
        return;
      }
      if (!mounted ||
          recorder != _audioRecorder ||
          !isRecording ||
          !timer.isActive) {
        return;
      }
      var value = 100 + amplitude.current * 2;
      value = value < 1 ? 1 : value;
      amplitudeTimeline.add(value);
      setState(() {
        duration += const Duration(milliseconds: 100);
      });
    });
  }

  void _reset() {
    if (_started) _publishRecording(false);
    final recorder = _audioRecorder;
    if (recorder != null) {
      if (_holdsWakeLock) {
        _holdsWakeLock = false;
        WakelockPlus.disable();
      }
      unawaited(_release(recorder, _started));
    }
    _recorderSubscription?.cancel();
    _audioRecorder = null;
    _started = false;
    _changing = false;

    fileName = null;
    duration = Duration.zero;
    amplitudeTimeline.clear();
    isPaused = false;
  }

  void cancel() {
    setState(_reset);
  }

  Future<void> _release(AudioRecorder recorder, bool stop) async {
    try {
      if (stop) await recorder.stop();
    } on Exception {
      // The platform may have already stopped the session.
    } finally {
      await recorder.dispose();
    }
  }

  Future<void> pause() => _setPaused(true);
  Future<void> resume() => _setPaused(false);

  Future<void> _setPaused(bool paused) async {
    final recorder = _audioRecorder;
    if (recorder == null || !_started || _changing || paused == isPaused) {
      return;
    }
    _changing = true;
    _publishRecording(false);
    _recorderSubscription?.cancel();
    try {
      if (paused) {
        await recorder.pause();
      } else {
        await recorder.resume();
      }
      if (!mounted || recorder != _audioRecorder) return;
      setState(() {
        _changing = false;
        isPaused = paused;
      });
      if (!paused) {
        widget.onStarted?.call();
        _publishRecording(true);
        _subscribe();
      }
    } on Exception {
      if (!mounted || recorder != _audioRecorder) return;
      setState(() {
        _changing = false;
      });
      if (!isPaused) _subscribe();
    }
  }

  Future<void> stopAndSend(
    Future<void> Function(
      String path,
      int duration,
      List<int> waveform,
      String fileName,
    )
    onSend,
  ) async {
    final recorder = _audioRecorder;
    if (recorder == null || !_started || _changing) return;
    _changing = true;
    _publishRecording(false);
    _recorderSubscription?.cancel();
    String? path;
    try {
      path = await recorder.stop();
    } on Exception {
      path = null;
    }
    if (!mounted || recorder != _audioRecorder) return;
    _started = false;
    if (path == null) {
      cancel();
      showOkAlertDialog(
        context: context,
        title: L10n.of(context).oopsSomethingWentWrong,
        message: L10n.of(context).liveRecordingFailed,
      );
      return;
    }
    const waveCount = AudioPlayerWidget.wavesCount;
    final step = amplitudeTimeline.length < waveCount
        ? 1
        : (amplitudeTimeline.length / waveCount).round();
    final waveform = <int>[];
    for (var i = 0; i < amplitudeTimeline.length; i += step) {
      waveform.add((amplitudeTimeline[i] / 100 * 1024).round());
    }

    onSend(path, duration.inMilliseconds, waveform, fileName!);

    cancel();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, this);
}

extension on AudioEncoder {
  String get fileExtension {
    switch (this) {
      case AudioEncoder.aacLc:
      case AudioEncoder.aacEld:
      case AudioEncoder.aacHe:
        return 'm4a';
      case AudioEncoder.opus:
        return 'ogg';
      case AudioEncoder.wav:
        return 'wav';
      case AudioEncoder.amrNb:
      case AudioEncoder.amrWb:
      case AudioEncoder.flac:
      case AudioEncoder.pcm16bits:
        throw UnsupportedError('Not yet used');
    }
  }
}
