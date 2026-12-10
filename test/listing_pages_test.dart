import 'package:flutter_test/flutter_test.dart';
import 'package:master_class_mc/listing_pages.dart';

void main() {
  test('the second page appends without duplicating ids', () {
    final all = [
      for (var index = 0; index < 25; index++) {'id': 'id_$index', 'title': 'Item $index'},
    ];
    final first = pageSlice(all, 0);
    final second = pageSlice(all, first.next);
    final merged = mergeUnique(first.items, second.items, (item) => item['id'].toString());
    expect(first.items, hasLength(20));
    expect(first.hasMore, isTrue);
    expect(second.items, hasLength(5));
    expect(second.hasMore, isFalse);
    expect(merged, hasLength(25));
    expect(merged.map((item) => item['id']).toSet(), hasLength(25));
    final again = mergeUnique(merged, second.items, (item) => item['id'].toString());
    expect(again, hasLength(25));
  });
}
