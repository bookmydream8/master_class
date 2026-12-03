import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'class_roster.dart';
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
    this.paid = 0,
    this.due = 0,
    this.attended = 0,
    this.sessions = 0,
    this.nextDue = '',
  });

  final String userId;
  final String name;
  final String contact;
  final String joined;
  final String attendance;
  final List<String> classes;
  final String photo;
  final int paid;
  final int due;
  final int attended;
  final int sessions;
  final String nextDue;

  int get pending => (due - paid).clamp(0, due);

  RosterPerson copyWith({List<String>? classes}) => RosterPerson(
    userId: userId,
    name: name,
    contact: contact,
    joined: joined,
    attendance: attendance,
    classes: classes ?? this.classes,
    photo: photo,
    paid: paid,
    due: due,
    attended: attended,
    sessions: sessions,
    nextDue: nextDue,
  );

  /// Adds another class's fees and sessions for the same learner.
  RosterPerson combined(RosterPerson other, List<String> classNames) =>
      RosterPerson(
        userId: userId,
        name: name,
        contact: contact.isNotEmpty ? contact : other.contact,
        joined: joined.isNotEmpty ? joined : other.joined,
        attendance: attendance,
        classes: classNames,
        photo: photo.isNotEmpty ? photo : other.photo,
        paid: paid + other.paid,
        due: due + other.due,
        attended: attended + other.attended,
        sessions: sessions + other.sessions,
        nextDue: nextDue.isNotEmpty ? nextDue : other.nextDue,
      );
}

class EarningsLine {
  const EarningsLine({
    required this.label,
    required this.collected,
    required this.pending,
  });

  final String label;
  final int collected;
  final int pending;
}

class EarningsSummary {
  const EarningsSummary({
    required this.collected,
    required this.pending,
    this.salaryPaid = 0,
    this.classes = const [],
    this.groups = const [],
  });

  final int collected;
  final int pending;
  final int salaryPaid;
  final List<EarningsLine> classes;
  final List<EarningsLine> groups;
}

int collectedOf(List<RosterPerson> people) =>
    people.fold(0, (total, person) => total + person.paid);

int pendingOf(List<RosterPerson> people) =>
    people.fold(0, (total, person) => total + person.pending);

/// This month's fee collections, pending dues, and optional academy salary.
EarningsSummary summarizeEarnings({
  required Map<String, List<RosterPerson>> classes,
  required Map<String, List<RosterPerson>> groups,
  int salaryPaid = 0,
}) {
  final classLines = [
    for (final entry in classes.entries)
      EarningsLine(
        label: entry.key,
        collected: collectedOf(entry.value),
        pending: pendingOf(entry.value),
      ),
  ];
  final groupLines = [
    for (final entry in groups.entries)
      EarningsLine(
        label: entry.key,
        collected: collectedOf(entry.value),
        pending: pendingOf(entry.value),
      ),
  ];
  return EarningsSummary(
    collected: classLines.fold(0, (total, line) => total + line.collected),
    pending: classLines.fold(0, (total, line) => total + line.pending),
    salaryPaid: salaryPaid,
    classes: classLines,
    groups: groupLines,
  );
}

RosterPerson personFromEnrollment(
  ClassRoster roster,
  ClassEnrollment enrollment,
) {
  final fees = roster.fees.where((fee) => fee.mcId == enrollment.mcId);
  final paid = fees.fold(0, (total, fee) => total + fee.amountPaid);
  final due = fees.fold(0, (total, fee) => total + fee.amountDue);
  final attended = enrollment.attendees.isEmpty
      ? 0
      : roster.attended(enrollment.keyFor(enrollment.attendees.first));
  final pending = (due - paid).clamp(0, due);
  return RosterPerson(
    userId: enrollment.userId,
    name: enrollment.userName.isNotEmpty
        ? enrollment.userName
        : enrollment.attendees.isEmpty
        ? 'Learner'
        : enrollment.attendees.first.name,
    contact: enrollment.attendees
        .map((person) => person.phone)
        .where((phone) => phone.isNotEmpty)
        .join(', '),
    joined: '',
    attendance: '',
    classes: const [],
    paid: paid,
    due: due,
    attended: attended,
    sessions: roster.sessionDates.length,
    nextDue: pending > 0 && roster.feePeriod != 'course'
        ? nextMonthDueLabel(DateTime.now())
        : '',
  );
}

List<RosterPerson> peopleFromRoster(ClassRoster roster) => [
  for (final enrollment in roster.enrollments)
    personFromEnrollment(roster, enrollment),
];

String nextMonthDueLabel(DateTime today) {
  final next = DateTime(today.year, today.month + 1, 1);
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${next.day} ${months[next.month - 1]}';
}

/// One row per learner. Classes they share inside the group are combined.
List<RosterPerson> aggregateLearners(Map<String, List<RosterPerson>> byClass) {
  final merged = <String, RosterPerson>{};
  for (final entry in byClass.entries) {
    for (final person in entry.value) {
      final key = person.userId.isEmpty ? person.name : person.userId;
      final existing = merged[key];
      final names = {...?existing?.classes, entry.key}.toList();
      merged[key] = existing == null
          ? person.copyWith(classes: names)
          : existing.combined(person, names);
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
