import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'firestore_database.dart';

class RosterPerson {
  const RosterPerson({
    required this.userId,
    required this.name,
    required this.contact,
    required this.joined,
    required this.attendance,
    required this.classes,
    this.photo = '',
  });

  final String userId;
  final String name;
  final String contact;
  final String joined;
  final String attendance;
  final List<String> classes;
  final String photo;

  RosterPerson copyWith({List<String>? classes}) => RosterPerson(
    userId: userId,
    name: name,
    contact: contact,
    joined: joined,
    attendance: attendance,
    classes: classes ?? this.classes,
    photo: photo,
  );
}

/// One row per learner. Classes they share inside the group are combined.
List<RosterPerson> aggregateLearners(Map<String, List<RosterPerson>> byClass) {
  final merged = <String, RosterPerson>{};
  for (final entry in byClass.entries) {
    for (final person in entry.value) {
      final key = person.userId.isEmpty ? person.name : person.userId;
      final existing = merged[key];
      final names = {...?existing?.classes, entry.key}.toList();
      merged[key] = (existing ?? person).copyWith(classes: names);
    }
  }
  final people = merged.values.toList();
  people.sort((a, b) => a.name.compareTo(b.name));
  return people;
}

const groupColours = <String, Color>{
  'lilac': Color(0xFFE4D6FB),
  'mint': Color(0xFFD3F0E4),
  'peach': Color(0xFFFCE0D4),
  'sky': Color(0xFFD3ECF8),
  'rose': Color(0xFFF9D3DC),
  'sand': Color(0xFFF6E7C1),
};

User? signedInOrNull() {
  try {
    return FirebaseAuth.instance.currentUser;
  } catch (_) {
    return null;
  }
}

Future<void> saveClassGroup({
  String? groupId,
  required String name,
  required String description,
  required String color,
  required List<String> classIds,
}) async {
  final user = signedInOrNull();
  if (user == null) return;
  final ref = groupId == null
      ? firestore.collection('groups').doc()
      : firestore.collection('groups').doc(groupId);
  final batch = firestore.batch();
  batch.set(ref, {
    'ownerId': user.uid,
    'name': name.trim(),
    'description': description.trim(),
    'color': color,
    'classIds': classIds,
    'createdAt': FieldValue.serverTimestamp(),
    'updatedAt': FieldValue.serverTimestamp(),
  }, SetOptions(merge: true));
  for (final id in classIds) {
    batch.update(firestore.collection('listings').doc(id), {'groupId': ref.id});
  }
  await batch.commit();
}

Future<void> deleteClassGroup(String groupId, List<String> classIds) async {
  final batch = firestore.batch();
  batch.delete(firestore.collection('groups').doc(groupId));
  for (final id in classIds) {
    batch.update(firestore.collection('listings').doc(id), {'groupId': ''});
  }
  await batch.commit();
}
