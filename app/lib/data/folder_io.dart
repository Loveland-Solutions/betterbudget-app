// The one way the folder cycle reaches the shared folder (ADR 0005, "The phone
// joins as another computer"): a computer through `dart:io` paths, a phone
// through the system's picker. The cycle (`cloud_folder.dart`) and the change
// files (`change_file.dart`) ask only this, so both can run on either.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show debugPrint, visibleForTesting;

import 'cipher.dart';

/// A file in the folder as it stood when it was asked about: what a later
/// look compares to know it changed.
typedef FolderStat = ({DateTime modified, int size});

abstract class FolderIo {
  const FolderIo();

  /// The file [name] in [folder]; null when there is none.
  Future<FolderStat?> stat(String folder, String name);

  /// The names of the files in [folder], none of its sub-folders; empty when
  /// there is no such folder.
  Future<List<String>> names(String folder);

  /// The file's bytes; null when there is none.
  Future<Uint8List?> read(String folder, String name);

  /// [bytes] written as the file [name], over one already there where it is,
  /// not beside it and renamed, so a sync service sees the same file with a
  /// new version and never a second one. Made when there is none.
  Future<void> write(String folder, String name, List<int> bytes);

  /// Removes the file; nothing when there is none.
  Future<void> delete(String folder, String name);
}

/// A folder reached by its path, as a computer does.
class DirectoryFolderIo extends FolderIo {
  const DirectoryFolderIo();

  @override
  Future<FolderStat?> stat(String folder, String name) async {
    final s = File('$folder/$name').statSync();
    if (s.type == FileSystemEntityType.notFound) return null;
    return (modified: s.modified, size: s.size);
  }

  @override
  Future<List<String>> names(String folder) async {
    final dir = Directory(folder);
    if (!dir.existsSync()) return const [];
    return [
      await for (final f in dir.list())
        if (f is File) f.uri.pathSegments.last,
    ];
  }

  @override
  Future<Uint8List?> read(String folder, String name) async {
    final file = File('$folder/$name');
    return file.existsSync() ? file.readAsBytes() : null;
  }

  @override
  Future<void> write(String folder, String name, List<int> bytes) async {
    final out = await File('$folder/$name').open(mode: FileMode.write);
    try {
      await out.writeFrom(bytes);
      await out.flush();
    } finally {
      await out.close();
    }
  }

  @override
  Future<void> delete(String folder, String name) async {
    final file = File('$folder/$name');
    if (file.existsSync()) await file.delete();
  }
}

/// Files read out of the folder, each kept until its bytes change. The folder
/// is looked at every few seconds, and a file is opened from a copy written to
/// this computer's disk: copying every file at every look, changed or not,
/// wrote gigabytes a day (#864).
///
/// By the bytes, not the size and time: a phone's folder may give no time, and
/// a sync service may show a new version's before its contents have come. A
/// change missed that way would stay missed until the file was written again.
class FolderFiles<T> {
  /// [keeps]: the copies stay in their folder, so a start that finds the same
  /// bytes in the shared one writes none of them again (#865).
  FolderFiles({this.keeps = false});
  final bool keeps;

  final _kept = <String, _Kept<T>>{};

  /// How many copies were written, for the tests.
  @visibleForTesting
  int copies = 0;

  /// The file [name] in [folder] as [decode] reads it, from a copy in
  /// [scratch] so nothing is opened inside the folder a sync app is watching;
  /// null when there is none. What was read before is given back while the
  /// file holds the same bytes and [stillGood] says it will do. Throws when it
  /// can't be read.
  Future<T?> read(
    FolderIo io,
    String folder,
    String name, {
    required Directory scratch,
    required T Function(File copy) decode,
    bool Function(T kept)? stillGood,
  }) async {
    final key = '$folder/$name';
    final bytes = await io.read(folder, name);
    if (bytes == null) {
      _kept.remove(key);
      return null;
    }
    if (_kept[key] case final kept? when sameBytes(kept.bytes, bytes)) {
      switch (kept) {
        case _Opened<T>(:final value) when stillGood?.call(value) ?? true:
          return value;
        case _Opened<T>():
          break;
        case _Broken<T>(:final error):
          throw error;
      }
    }
    _kept.remove(key);
    final copy = File('${scratch.path}/$name');
    try {
      if (!keeps ||
          !copy.existsSync() ||
          copy.lengthSync() != bytes.length ||
          !sameBytes(await copy.readAsBytes(), bytes)) {
        await scratch.create(recursive: true);
        copies++;
        await copy.writeAsBytes(bytes);
      }
      final value = decode(copy);
      _kept[key] = _Opened(bytes, value);
      return value;
    } on CipherException catch (e) {
      // The same bytes won't open next time either.
      if (e.notADatabase) _kept[key] = _Broken(bytes, e);
      rethrow;
    } finally {
      if (!keeps && copy.existsSync()) copy.deleteSync();
    }
  }

  /// Deletes the kept copies in [scratch] of files no longer among [names].
  void sweep(Directory scratch, Iterable<String> names) {
    if (!keeps || !scratch.existsSync()) return;
    final there = names.toSet();
    for (final f in scratch.listSync().whereType<File>()) {
      if (there.contains(f.uri.pathSegments.last)) continue;
      try {
        f.deleteSync();
      } on FileSystemException catch (e) {
        debugPrint('An old copy couldn’t be deleted: $e');
      }
    }
  }
}

sealed class _Kept<T> {
  _Kept(this.bytes);
  final Uint8List bytes;
}

class _Opened<T> extends _Kept<T> {
  _Opened(super.bytes, this.value);
  final T value;
}

class _Broken<T> extends _Kept<T> {
  _Broken(super.bytes, this.error);
  final CipherException error;
}

/// Eight bytes at a time: a change file can be tens of megabytes, compared at
/// every look.
bool sameBytes(Uint8List a, Uint8List b) {
  if (a.length != b.length) return false;
  final x = ByteData.sublistView(a), y = ByteData.sublistView(b);
  final whole = a.length - a.length % 8;
  for (var i = 0; i < whole; i += 8) {
    if (x.getUint64(i, Endian.host) != y.getUint64(i, Endian.host)) {
      return false;
    }
  }
  for (var i = whole; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
