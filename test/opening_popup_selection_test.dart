import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:master_class_mc/opening_popup.dart';

void main() {
  final now = DateTime.utc(2026, 12, 16, 6);
  Map<String, dynamic> post(String id, String kind) => {
    'id': id, 'listing_type': kind, 'start_date': '2026-12-20',
  };
  test('prefers one competition and one event without duplicates', () {
    final selected = pickOpeningPosts([
      post('c', 'competition'), post('e', 'event'), post('p', 'physical'),
      post('c', 'competition'),
    ], now: now, random: Random(1));
    expect(selected.map((item) => item['id']), ['c', 'e']);
  });
  test('missing competition falls back to a class or another event', () {
    final selected = pickOpeningPosts([
      post('e', 'event'), post('p', 'physical'), post('o', 'online'),
    ], now: now, random: Random(1));
    expect(selected.length, 2);
    expect(selected.first['id'], 'e');
    expect(selected.map((item) => item['id']).toSet().length, 2);
  });
  test('classes alone work, but hidden expired and out-of-week posts do not', () {
    final selected = pickOpeningPosts([
      post('p', 'physical'), post('o', 'online'),
      {...post('hidden', 'competition'), 'hidden': true},
      {...post('expired', 'event'), 'expires_at': DateTime.utc(2020)},
      {...post('late', 'event'), 'start_date': '2027-01-01'},
      {...post('request', 'physical'), 'listing_kind': 'class_request'},
    ], now: now, random: Random(1));
    expect(selected.map((item) => item['id']).toSet(), {'p', 'o'});
  });
  test('one eligible post appears once and an empty set remains empty', () {
    expect(pickOpeningPosts([post('e', 'event')], now: now).length, 1);
    expect(pickOpeningPosts([], now: now), isEmpty);
  });
}
