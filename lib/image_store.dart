import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:image/image.dart' as img;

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

/// Where uploaded photos live. Swap this class for Firebase Storage on Blaze.
abstract class ImageStore {
  Future<String> save({required Uint8List jpeg, required String ownerUid});
  Future<Uint8List?> load(String imageId);
  Future<void> delete(String imageId);
}

/// In-memory stand-in for tests and preview.
class MemoryImageStore implements ImageStore {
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
class FirestoreImageStore implements ImageStore {
  final cache = <String, Uint8List>{};

  @override
  Future<String> save({required Uint8List jpeg, required String ownerUid}) async {
    final prepared = jpeg.length <= maxUploadBytes ? jpeg : compressForUpload(jpeg);
    final encoded = base64Encode(prepared);
    if (encoded.length > maxStoredImageChars) {
      throw StateError('Photo is still too large to store.');
    }
    final id = '${ownerUid}_${DateTime.now().microsecondsSinceEpoch}';
    await firestore.collection('images').doc(id).set({
      'data': encoded,
      'ownerUid': ownerUid,
      'createdAt': FieldValue.serverTimestamp(),
    });
    cache[id] = prepared;
    return id;
  }

  @override
  Future<Uint8List?> load(String imageId) async {
    final cached = cache[imageId];
    if (cached != null) return cached;
    try {
      final snap = await firestore.collection('images').doc(imageId).get();
      final data = snap.data()?['data'];
      if (data is! String || data.isEmpty) return null;
      final bytes = base64Decode(data);
      cache[imageId] = bytes;
      return bytes;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> delete(String imageId) async {
    cache.remove(imageId);
    try {
      await firestore.collection('images').doc(imageId).delete();
    } catch (_) {}
  }
}

ImageStore imageStore = FirestoreImageStore();
