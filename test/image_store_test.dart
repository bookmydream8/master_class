import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:master_class_mc/category_photos.dart';
import 'package:master_class_mc/image_store.dart';

void main() {
  test('compresses a large photo under 150KB and 800px', () {
    final picture = img.Image(width: 1600, height: 1200);
    img.fill(picture, color: img.ColorRgb8(40, 90, 160));
    for (var y = 0; y < picture.height; y += 3) {
      img.drawLine(
        picture,
        x1: 0,
        y1: y,
        x2: picture.width - 1,
        y2: (y * 2) % picture.height,
        color: img.ColorRgb8(220, 80, 40),
      );
    }
    final raw = Uint8List.fromList(img.encodeJpg(picture, quality: 95));
    final small = compressForUpload(raw);
    expect(small.length, lessThanOrEqualTo(maxUploadBytes));
    final decoded = img.decodeJpg(small)!;
    expect(decoded.width, lessThanOrEqualTo(800));
    expect(decoded.height, lessThanOrEqualTo(800));
  });

  test('memory store keeps bytes by id', () async {
    final store = MemoryImageStore();
    final id = await store.save(
      jpeg: Uint8List.fromList([1, 2, 3, 4]),
      ownerUid: 'owner',
    );
    expect(store.owners[id], 'owner');
    expect(await store.load(id), [1, 2, 3, 4]);
    await store.delete(id);
    expect(await store.load(id), isNull);
  });

  test('category photos point at bundled files', () {
    expect(categoryPhotoAsset('yoga'), 'assets/images/yoga.jpg');
    expect(
      categoryPhotoAsset('music', 'Tabla'),
      'assets/images/tabla.jpg',
    );
    expect(isAssetImageRef(assetImageRef('assets/images/yoga.jpg')), isTrue);
    expect(
      assetPathFromRef(assetImageRef('assets/images/yoga.jpg')),
      'assets/images/yoga.jpg',
    );
  });
}
