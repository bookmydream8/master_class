import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';

import 'firestore_database.dart';

/// About 150KB. Rules allow a little headroom for base64.
const maxUploadBytes = 150 * 1024;
const maxStoredImageChars = 210000;

/// Shrinks a photo on the device so it can live in a Firestore document.
Uint8List compressForUpload(Uint8List bytes) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) {
    return bytes.length <= maxUploadBytes
        ? bytes
        : bytes.sublist(0, maxUploadBytes);
  }
  var current = decoded;
  if (current.width > 800 || current.height > 800) {
    if (current.width >= current.height) {
      current = img.copyResize(current, width: 800);
    } else {
      current = img.copyResize(current, height: 800);
    }
  }
  var quality = 72;
  var encoded = Uint8List.fromList(img.encodeJpg(current, quality: quality));
  while (encoded.length > maxUploadBytes && quality > 36) {
    quality -= 8;
    encoded = Uint8List.fromList(img.encodeJpg(current, quality: quality));
  }
  if (encoded.length > maxUploadBytes) {
    current = img.copyResize(current, width: 480);
    encoded = Uint8List.fromList(img.encodeJpg(current, quality: 50));
  }
  return encoded;
}

const maxThumbBytes = 20 * 1024;

/// Small card photo. About 300px on the long side and 20KB or less.
Uint8List compressThumbnail(Uint8List bytes) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) {
    return bytes.length <= maxThumbBytes
        ? bytes
        : bytes.sublist(0, maxThumbBytes);
  }
  var current = decoded;
  if (current.width > 300 || current.height > 300) {
    if (current.width >= current.height) {
      current = img.copyResize(current, width: 300);
    } else {
      current = img.copyResize(current, height: 300);
    }
  }
  var quality = 55;
  var encoded = Uint8List.fromList(img.encodeJpg(current, quality: quality));
  while (encoded.length > maxThumbBytes && quality > 20) {
    quality -= 8;
    encoded = Uint8List.fromList(img.encodeJpg(current, quality: quality));
  }
  if (encoded.length > maxThumbBytes) {
    current = img.copyResize(current, width: 160);
    encoded = Uint8List.fromList(img.encodeJpg(current, quality: 28));
  }
  return encoded;
}

/// Bytes kept on the device between app launches. Images are immutable.
abstract class ImageDiskCache {
  Future<Uint8List?> read(String imageId);
  Future<void> write(String imageId, Uint8List bytes);
  Future<void> remove(String imageId);
}

class FileImageDiskCache implements ImageDiskCache {
  FileImageDiskCache(this.directory, {this.maxBytes = 100 * 1024 * 1024});

  final Directory directory;
  final int maxBytes;

  File _file(String imageId) {
    final safe = imageId.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
    return File('${directory.path}/$safe.jpg');
  }

  @override
  Future<Uint8List?> read(String imageId) async {
    final file = _file(imageId);
    if (!file.existsSync()) return null;
    final bytes = await file.readAsBytes();
    try {
      await file.setLastModified(DateTime.now());
    } catch (_) {}
    return bytes;
  }

  @override
  Future<void> write(String imageId, Uint8List bytes) async {
    if (!directory.existsSync()) directory.createSync(recursive: true);
    await _file(imageId).writeAsBytes(bytes, flush: true);
    await _trim();
  }

  @override
  Future<void> remove(String imageId) async {
    final file = _file(imageId);
    if (file.existsSync()) await file.delete();
  }

  Future<void> _trim() async {
    if (!directory.existsSync()) return;
    final files = directory.listSync().whereType<File>().toList();
    var total = files.fold<int>(0, (used, file) => used + file.lengthSync());
    if (total <= maxBytes) return;
    files.sort(
      (a, b) => a.lastModifiedSync().compareTo(b.lastModifiedSync()),
    );
    for (final file in files) {
      if (total <= maxBytes) break;
      final size = file.lengthSync();
      file.deleteSync();
      total -= size;
    }
  }
}

class StoredPhoto {
  const StoredPhoto({required this.imageId, required this.thumbId});

  final String imageId;
  final String thumbId;
}

/// Where uploaded photos live. Swap this class for Firebase Storage on Blaze.
abstract class ImageStore {
  Future<String> save({required Uint8List jpeg, required String ownerUid});
  Future<Uint8List?> load(String imageId);
  Future<void> delete(String imageId);

  /// Full photo plus a card thumbnail, each in its own document.
  Future<StoredPhoto> saveWithThumbnail({
    required Uint8List jpeg,
    required String ownerUid,
  }) async {
    final imageId = await save(
      jpeg: compressForUpload(jpeg),
      ownerUid: ownerUid,
    );
    final thumbId = await save(
      jpeg: compressThumbnail(jpeg),
      ownerUid: ownerUid,
    );
    return StoredPhoto(imageId: imageId, thumbId: thumbId);
  }
}

/// In-memory stand-in for tests and preview.
class MemoryImageStore extends ImageStore {
  final items = <String, Uint8List>{};
  final owners = <String, String>{};

  @override
  Future<String> save({required Uint8List jpeg, required String ownerUid}) async {
    final id = '${ownerUid}_${items.length + 1}';
    items[id] = jpeg;
    owners[id] = ownerUid;
    return id;
  }

  @override
  Future<Uint8List?> load(String imageId) async => items[imageId];

  @override
  Future<void> delete(String imageId) async {
    items.remove(imageId);
    owners.remove(imageId);
  }
}

/// Firestore documents `images/{imageId}` with base64 JPEG data.
class FirestoreImageStore extends ImageStore {
  final cache = <String, Uint8List>{};
  ImageDiskCache? diskCache;
  var _sequence = 0;

  Future<ImageDiskCache?> _disk() async {
    if (diskCache != null) return diskCache;
    try {
      final root = await getTemporaryDirectory();
      final dir = Directory('${root.path}/master_class_images');
      diskCache = FileImageDiskCache(dir);
      return diskCache;
    } catch (_) {
      return null;
    }
  }

  Future<void> _remember(String imageId, Uint8List bytes) async {
    cache[imageId] = bytes;
    await (await _disk())?.write(imageId, bytes);
  }

  @override
  Future<String> save({required Uint8List jpeg, required String ownerUid}) async {
    final prepared = jpeg.length <= maxUploadBytes ? jpeg : compressForUpload(jpeg);
    final encoded = base64Encode(prepared);
    if (encoded.length > maxStoredImageChars) {
      throw StateError('Photo is still too large to store.');
    }
    final id = '${ownerUid}_${DateTime.now().microsecondsSinceEpoch}_${_sequence++}';
    await firestore.collection('images').doc(id).set({
      'data': encoded,
      'ownerUid': ownerUid,
      'createdAt': FieldValue.serverTimestamp(),
    });
    await _remember(id, prepared);
    return id;
  }

  @override
  Future<Uint8List?> load(String imageId) async {
    final cached = cache[imageId];
    if (cached != null) return cached;
    final stored = await (await _disk())?.read(imageId);
    if (stored != null) {
      cache[imageId] = stored;
      return stored;
    }
    try {
      final snap = await firestore.collection('images').doc(imageId).get();
      final data = snap.data()?['data'];
      if (data is! String || data.isEmpty) return null;
      final bytes = base64Decode(data);
      await _remember(imageId, bytes);
      return bytes;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> delete(String imageId) async {
    cache.remove(imageId);
    await (await _disk())?.remove(imageId);
    try {
      await firestore.collection('images').doc(imageId).delete();
    } catch (_) {}
  }
}

ImageStore imageStore = FirestoreImageStore();
