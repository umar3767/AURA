// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

/// Encoded bytes only. Flutter owns the decoded image cache. A visible
/// widget holds its own reference so eviction never blanks a visible image.
class ThumbnailStore {
  ThumbnailStore({this.maxBytes = 12 * 1024 * 1024, this.maxEntries = 256});
  final int maxBytes;
  final int maxEntries;
  final _items = <(String?, String), Uint8List>{};
  int _bytes = 0;
  int get bytes => _bytes;

  Uint8List? read(String? scope, String key) {
    final id = (scope, key);
    final data = _items.remove(id);
    if (data != null) _items[id] = data;
    return data;
  }

  void put(String? scope, String key, Uint8List data) {
    final id = (scope, key);
    _bytes -= _items.remove(id)?.lengthInBytes ?? 0;
    if (data.lengthInBytes > maxBytes || data.isEmpty) return;
    _items[id] = data;
    _bytes += data.lengthInBytes;
    while (_bytes > maxBytes || _items.length > maxEntries) {
      _bytes -= _items.remove(_items.keys.first)!.lengthInBytes;
    }
  }

  void clear(String scope) {
    _items.removeWhere((key, data) {
      if (key.$1 != scope) return false;
      _bytes -= data.lengthInBytes;
      return true;
    });
  }
}
