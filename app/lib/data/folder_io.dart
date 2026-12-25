// The one way the folder cycle reaches the shared folder (ADR 0005, "The phone
// joins as another computer"): a computer through `dart:io` paths, a phone
// through the system's picker. The cycle (`cloud_folder.dart`) and the change
// files (`change_file.dart`) ask only this, so both can run on either.
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;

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

/// Files read out of the folder, each kept until its size or time moves. The
/// folder is looked at every few seconds, and a file is opened from a copy
/// written to this computer's disk: copying every file at every look, changed
/// or not, wrote gigabytes a day (#864).
class FolderFiles<T> {
  final _read = <String, ({FolderStat stat, T value})>{};

  /// The files that wouldn't open though all their bytes came, by those
  /// bytes. Not by size and time: a file still arriving may show its final
  /// ones before its contents are all there.
  final _broken = <String, ({Digest bytes, CipherException error})>{};

  /// How many copies were written, for the tests.
  @visibleForTesting
  int copies = 0;

  /// The file [name] in [folder] as [decode] reads it, from a copy in
  /// [scratch] so nothing is opened inside the folder a sync app is watching;
  /// null when there is none. What was read before is given back while the
  /// file is the same one and [stillGood] says it will do. Throws when it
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
    final stat = await io.stat(folder, name);
    if (_read[key] case final kept?
        when kept.stat == stat && (stillGood?.call(kept.value) ?? true)) {
      return kept.value;
    }
    _read.remove(key);
    final bytes = await io.read(folder, name);
    if (bytes == null) return null;
    if (_broken[key] case final broken?) {
      if (broken.bytes == sha256.convert(bytes)) throw broken.error;
      _broken.remove(key);
    }
    final copy = File('${scratch.path}/$name');
    final T value;
    try {
      await scratch.create(recursive: true);
      copies++;
      await copy.writeAsBytes(bytes);
      value = decode(copy);
    } on CipherException catch (e) {
      if (e.notADatabase) {
        _broken[key] = (bytes: sha256.convert(bytes), error: e);
      }
      rethrow;
    } finally {
      if (copy.existsSync()) copy.deleteSync();
    }
    // Not one that changed while it was being read: the next look reads it
    // again.
    if (stat != null && await io.stat(folder, name) == stat) {
      _read[key] = (stat: stat, value: value);
    }
    return value;
  }

  /// Forgets everything, so the next look reads every file again.
  void clear() {
    _read.clear();
    _broken.clear();
  }
}
