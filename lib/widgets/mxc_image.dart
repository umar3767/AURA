// SPDX-FileCopyrightText: 2019-Present Christian Kußowski
// SPDX-FileCopyrightText: 2019-Present Contributors to FluffyChat
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:fluffychat/config/themes.dart';
import 'package:fluffychat/utils/client_download_content_extension.dart';
import 'package:fluffychat/utils/matrix_sdk_extensions/matrix_file_extension.dart';
import 'package:fluffychat/widgets/matrix.dart';
import 'package:fluffychat/widgets/spatial/spatial_motion.dart';
import 'package:fluffychat/widgets/thumbnail_store.dart';
import 'package:lottie/lottie.dart';
import 'package:material_ui/material_ui.dart';
import 'package:matrix/matrix.dart';

class MxcImage extends StatefulWidget {
  final Uri? uri;
  final Event? event;
  final double? width;
  final double? height;
  final BoxFit? fit;
  final bool isThumbnail;
  final bool animated;
  final Duration retryDuration;
  final Duration animationDuration;
  final Curve animationCurve;
  final ThumbnailMethod thumbnailMethod;
  final Widget Function(BuildContext context)? placeholder;
  final String? cacheKey;
  final String? cacheName;
  final Client? client;
  final BorderRadius borderRadius;

  static void clearCache(String cacheName) =>
      _MxcImageState._cache.clear(cacheName);

  const MxcImage({
    this.uri,
    this.event,
    this.width,
    this.height,
    this.fit,
    this.placeholder,
    this.isThumbnail = true,
    this.animated = false,
    this.animationDuration = FluffyThemes.animationDuration,
    this.retryDuration = const Duration(seconds: 2),
    this.animationCurve = FluffyThemes.animationCurve,
    this.thumbnailMethod = ThumbnailMethod.scale,
    this.cacheKey,
    this.client,
    this.borderRadius = BorderRadius.zero,
    this.cacheName,
    super.key,
  });

  @override
  State<MxcImage> createState() => _MxcImageState();
}

class _MxcImageState extends State<MxcImage> {
  static final _cache = ThumbnailStore();
  Uint8List? _imageData;
  Uint8List? _lottie;
  int _request = 0;
  bool _cacheHit = false;

  void _resolve() {
    final request = ++_request;
    final key = widget.cacheKey;
    _imageData = key == null ? null : _cache.read(widget.cacheName, key);
    _cacheHit = _imageData != null;
    _lottie = _imageData == null ? null : _ungzipLottie(_imageData!);
    if (_imageData == null && (widget.uri != null || widget.event != null)) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _tryLoad(request));
    }
  }

  void _display(Uint8List data) {
    final key = widget.cacheKey;
    if (key != null) _cache.put(widget.cacheName, key, data);
    setState(() {
      _imageData = data;
      _lottie = _ungzipLottie(data);
    });
  }

  Future<void> _load(int request) async {
    if (!mounted || request != _request) return;
    final client =
        widget.client ?? widget.event?.room.client ?? Matrix.of(context).client;
    if (!client.isLogged()) return;

    final uri = widget.uri;
    final event = widget.event;

    if (uri != null && uri.scheme == 'mxc') {
      final devicePixelRatio = MediaQuery.devicePixelRatioOf(context);
      final width = widget.width;
      final realWidth = width == null ? null : width * devicePixelRatio;
      final height = widget.height;
      final realHeight = height == null ? null : height * devicePixelRatio;

      final remoteData = await client.downloadMxcCached(
        uri,
        width: realWidth,
        height: realHeight,
        thumbnailMethod: widget.thumbnailMethod,
        isThumbnail: widget.isThumbnail,
        animated: widget.animated,
      );
      if (!mounted || request != _request) return;
      _display(remoteData);
    }

    if (event != null) {
      final useThumbnail = widget.isThumbnail && event.hasThumbnail;
      if (!useThumbnail &&
          !{
            MessageTypes.Image,
            MessageTypes.Sticker,
          }.contains(event.messageType)) {
        Logs().e('Event of type ${event.messageType} has no thumbnail!');
      }
      final data = await event.downloadAndDecryptAttachment(
        getThumbnail: useThumbnail,
      );
      if (data.detectFileType is MatrixImageFile) {
        if (!mounted || request != _request) return;
        _display(data.bytes);
        return;
      }
    }
  }

  Future<void> _tryLoad(int request) async {
    if (_imageData != null) {
      return;
    }
    try {
      await _load(request);
    } on IOException catch (_) {
      if (!mounted) return;
      await Future.delayed(widget.retryDuration);
      if (mounted && request == _request) _tryLoad(request);
    } on MatrixException catch (e) {
      Logs().d('Unable to load image', e);
    }
  }

  @override
  void initState() {
    super.initState();
    _resolve();
  }

  @override
  void didUpdateWidget(MxcImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.cacheKey != widget.cacheKey ||
        oldWidget.cacheName != widget.cacheName ||
        oldWidget.uri != widget.uri ||
        oldWidget.client != widget.client ||
        oldWidget.isThumbnail != widget.isThumbnail ||
        (widget.cacheKey == null &&
            oldWidget.event?.eventId != widget.event?.eventId)) {
      _resolve();
    }
  }

  ImageProvider _provider(BuildContext context, Uint8List data) {
    final original = MemoryImage(data);
    final w = widget.width;
    final h = widget.height;
    if (!widget.isThumbnail ||
        w == null ||
        h == null ||
        !w.isFinite ||
        !h.isFinite ||
        w <= 0 ||
        h <= 0) {
      return original;
    }
    final scale = MediaQuery.devicePixelRatioOf(context);
    return ResizeImage(
      original,
      width: (w * scale).ceil(),
      height: (h * scale).ceil(),
      policy: ResizeImagePolicy.fit,
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = _imageData;
    final hasData = data != null && data.isNotEmpty;
    final ungzippedLottieData = _lottie;

    Widget errorFallback(
      BuildContext context,
      Object error,
      StackTrace? stackTrace,
    ) {
      Logs().d('Unable to render mxc image', error, stackTrace);
      return SizedBox(
        width: widget.width,
        height: widget.height,
        child: Material(
          color: Theme.of(context).colorScheme.surfaceContainer,
          child: Icon(
            Icons.broken_image_outlined,
            size: min(widget.height ?? 64, 64),
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
      );
    }

    final imageChild = data == null
        ? _MxcImagePlaceholder(
            width: widget.width,
            height: widget.height,
            placeholder: widget.placeholder,
          )
        : (ungzippedLottieData != null
              ? Lottie.memory(
                  ungzippedLottieData,
                  animate: !SpatialMotion.reduced(context),
                  width: widget.width,
                  height: widget.height,
                  fit: widget.fit,
                  errorBuilder: errorFallback,
                )
              : Image(
                  image: _provider(context, data),
                  width: widget.width,
                  height: widget.height,
                  fit: widget.fit,
                  filterQuality: widget.isThumbnail
                      ? FilterQuality.low
                      : FilterQuality.medium,
                  errorBuilder: errorFallback,
                ));

    final clipped = ClipRRect(
      borderRadius: widget.borderRadius,
      child: imageChild,
    );
    if (!hasData || SpatialMotion.reduced(context) || _cacheHit) return clipped;
    return TweenAnimationBuilder<double>(
      key: ValueKey(_request),
      tween: Tween(begin: 0, end: 1),
      duration: widget.animationDuration,
      curve: widget.animationCurve,
      child: clipped,
      builder: (_, value, child) => Opacity(opacity: value, child: child),
    );
  }
}

class _MxcImagePlaceholder extends StatelessWidget {
  final double? width;
  final double? height;
  final Widget Function(BuildContext context)? placeholder;

  const _MxcImagePlaceholder({
    required this.width,
    required this.height,
    required this.placeholder,
  });

  @override
  Widget build(BuildContext context) {
    return placeholder?.call(context) ??
        Container(
          width: width,
          height: height,
          alignment: Alignment.center,
          child: const CircularProgressIndicator.adaptive(strokeWidth: 2),
        );
  }
}

Uint8List? _ungzipLottie(Uint8List data) {
  // early return if the data is not gzipped
  if (data.length < 2 || data.first != 0x1f || data[1] != 0x8b) {
    return null;
  }

  // try decoding json
  try {
    final decompressed = GZipDecoder().decodeBytes(data);
    final jsonStr = utf8.decode(decompressed);
    final json = jsonDecode(jsonStr);
    if (json is Map && json.containsKey('v')) {
      return Uint8List.fromList(utf8.encode(jsonStr));
    }
  } catch (_) {
    return null;
  }

  return null;
}
