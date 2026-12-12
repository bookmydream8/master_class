import 'package:flutter_test/flutter_test.dart';
import 'package:master_class_mc/masters_page.dart';

void main() {
  test('a master card that includes nearbyAreas is rejected', () {
    final card = masterCardData(
      name: 'Meera Rao',
      pictureUrl: '',
      city: 'Bangalore',
      areas: const ['Indiranagar', 'Jayanagar'],
      categoryId: 'music',
      skills: const ['Music · Guitar', 'Pottery'],
      experience: 'Vocals',
      rating: 4.8,
      verified: false,
      classCount: 2,
    );
    expect(card.containsKey('nearbyAreas'), isFalse);
    expect(card['area'], 'Indiranagar');
    expect(masterCardShapeAllowed(card), isTrue);
    expect(
      masterCardShapeAllowed({...card, 'nearbyAreas': ['Indiranagar']}),
      isFalse,
    );
  });

  test('search matches name, expertise, city, and area without dropping legacy cards', () {
    final listed = publicMasterFromMap('ada', {
      'name': 'Meera Rao',
      'city': 'Bangalore',
      'areas': ['Jayanagar', 'Indiranagar'],
      'categoryId': 'music',
      'skills': ['Music · Guitar', 'Pottery'],
    });
    final legacy = publicMasterFromMap('dev', {
      'name': 'Dev Sharma',
      'city': 'Pune',
      'area': 'Kothrud',
      'categoryId': 'yoga',
      'skills': ['Hatha'],
    });
    expect(filterMasters([listed, legacy], query: 'meera').map((m) => m.id), ['ada']);
    expect(filterMasters([listed, legacy], query: 'POTT').map((m) => m.id), ['ada']);
    expect(filterMasters([listed, legacy], query: 'guitar').map((m) => m.id), ['ada']);
    expect(filterMasters([listed, legacy], query: 'jayan').map((m) => m.id), ['ada']);
    expect(filterMasters([listed, legacy], query: 'koth').map((m) => m.id), ['dev']);
    expect(
      filterMasters([listed, legacy], query: 'meera bangalore').map((m) => m.id),
      ['ada'],
    );
    expect(
      filterMasters(
        [listed, legacy],
        query: 'guitar',
        city: 'Pune',
      ),
      isEmpty,
    );
    expect(
      filterMasters([listed, legacy], query: 'hatha', categoryId: 'yoga')
          .map((m) => m.id),
      ['dev'],
    );
  });

  test('an empty master list explains why instead of staying blank', () {
    expect(
      mastersEmptyReason(
        searching: true,
        query: 'meera',
        loaded: 0,
      ),
      'No discoverable masters yet. Turn on Master in Profile to appear in search.',
    );
    expect(
      mastersEmptyReason(
        loadError: 'Could not load masters: permission-denied',
        searching: true,
        query: 'meera',
        loaded: 0,
      ),
      contains('permission-denied'),
    );
    expect(
      mastersEmptyReason(
        publishError: 'permission-denied',
        searching: false,
        query: '',
        loaded: 0,
      ),
      contains('was not saved'),
    );
    expect(
      mastersEmptyReason(
        searching: true,
        query: 'meera',
        loaded: 4,
      ),
      'No masters match “meera”.',
    );
  });
}
