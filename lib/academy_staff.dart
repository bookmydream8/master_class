import 'app_icons.dart';

import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'app_theme.dart';
import 'attendance_place.dart';
import 'class_groups.dart';
import 'firestore_database.dart';
import 'image_store.dart';
import 'photo_field.dart';
import 'pinned_logo_header.dart';

class BranchDraft {
  const BranchDraft({
    required this.name,
    this.address = '',
    this.locationUrl = '',
    this.city = '',
    this.lat,
    this.lng,
    this.accuracy,
    this.teacherIds = const [],
    this.teacherNames = const [],
    this.classIds = const [],
    this.classNames = const [],
    this.imageRef = '',
    this.areas = const [],
  });

  final String name;
  final String address;
  final String locationUrl;
  final String city;
  final double? lat;
  final double? lng;
  final double? accuracy;
  final List<String> teacherIds;
  final List<String> teacherNames;
  final List<String> classIds;
  final List<String> classNames;
  final String imageRef;
  final List<String> areas;

  Map<String, dynamic> toMap() => {
    'name': name,
    'address': address,
    'location_url': locationUrl,
    'city': city,
    if (lat != null) 'lat': lat,
    if (lng != null) 'lng': lng,
    if (accuracy != null) 'accuracy': accuracy,
    'teacherIds': teacherIds,
    'teacherNames': teacherNames,
    'classIds': classIds,
    'classNames': classNames,
    if (imageRef.isNotEmpty) 'image_ref': imageRef,
    if (areas.isNotEmpty) 'areas': areas,
  };
}

class AssignChoice {
  const AssignChoice(this.id, this.label);
  final String id;
  final String label;
}

class TeacherRow {
  const TeacherRow({
    required this.id,
    required this.mcId,
    required this.name,
    this.salaryAmount = 0,
    this.branchId = '',
    this.branchName = '',
    this.phone = '',
    this.userId = '',
    this.hours = const {},
  });

  final String id;
  final String mcId;
  final String name;
  final int salaryAmount;
  final String branchId;
  final String branchName;
  final String phone;
  final String userId;

  /// Weekday key (`mon` … `sun`) to fixed hours for that day.
  final Map<String, int> hours;

  TeacherRow copyWith({
    String? mcId,
    String? name,
    int? salaryAmount,
    String? branchId,
    String? branchName,
    String? phone,
    String? userId,
    Map<String, int>? hours,
  }) => TeacherRow(
    id: id,
    mcId: mcId ?? this.mcId,
    name: name ?? this.name,
    salaryAmount: salaryAmount ?? this.salaryAmount,
    branchId: branchId ?? this.branchId,
    branchName: branchName ?? this.branchName,
    phone: phone ?? this.phone,
    userId: userId ?? this.userId,
    hours: hours ?? this.hours,
  );

  Map<String, dynamic> toMap() => {
    'mcId': mcId,
    'name': name,
    'salaryAmount': salaryAmount,
    'branchId': branchId,
    'branchName': branchName,
    'phone': phone,
    'userId': userId,
    'hours': hours,
  };
}

const weekdayKeys = ['mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun'];

const weekdayShort = {
  'mon': 'Mon',
  'tue': 'Tue',
  'wed': 'Wed',
  'thu': 'Thu',
  'fri': 'Fri',
  'sat': 'Sat',
  'sun': 'Sun',
};

String weekdayKey(DateTime time) => weekdayKeys[time.weekday - 1];

Map<String, int> hoursFrom(Object? raw) {
  if (raw is! Map) return {};
  final hours = <String, int>{};
  for (final entry in raw.entries) {
    final key = entry.key.toString();
    final value = entry.value;
    if (!weekdayKeys.contains(key) || value is! num) continue;
    final hoursValue = value.toInt();
    if (hoursValue >= 1 && hoursValue <= 12) hours[key] = hoursValue;
  }
  return hours;
}

String scheduleSummary(Map<String, int> hours) {
  final parts = [
    for (final key in weekdayKeys)
      if (hours[key] != null) '${weekdayShort[key]} ${hours[key]}',
  ];
  return parts.isEmpty ? 'No work days' : parts.join(', ');
}

class TeacherCheckIn {
  const TeacherCheckIn({
    required this.id,
    required this.rowId,
    required this.teacherUid,
    required this.name,
    required this.kind,
    required this.at,
    required this.month,
    this.branchId = '',
    this.branchName = '',
    this.address = '',
    this.lat,
    this.lng,
    this.accuracy,
  });

  final String id;
  final String rowId;
  final String teacherUid;
  final String name;
  final String kind;
  final DateTime at;
  final String month;
  final String branchId;
  final String branchName;
  final String address;
  final double? lat;
  final double? lng;
  final double? accuracy;
}

const checkInWindow = Duration(minutes: 2);

/// Next `MC-0001` style id, skipping codes already used.
String nextTeacherCode(Iterable<String> existing) {
  var max = 0;
  final pattern = RegExp(r'^MC-(\d+)$');
  for (final code in existing) {
    final match = pattern.firstMatch(code.trim());
    if (match == null) continue;
    final value = int.tryParse(match.group(1)!) ?? 0;
    if (value > max) max = value;
  }
  final next = max + 1;
  return 'MC-${next.toString().padLeft(4, '0')}';
}

List<TeacherRow> prefillTeacherRows(
  List<TeacherRow> saved,
  List<TeacherRow> teachers,
) {
  if (saved.isNotEmpty) return saved;
  final used = <String>{};
  return [
    for (final teacher in teachers)
      () {
        final code = teacher.mcId.isNotEmpty && !used.contains(teacher.mcId)
            ? teacher.mcId
            : nextTeacherCode(used);
        used.add(code);
        return teacher.copyWith(mcId: code);
      }(),
  ];
}

bool checkInTooSoon(DateTime? last, DateTime now) {
  if (last == null) return false;
  final gap = now.difference(last);
  return !gap.isNegative && gap < checkInWindow;
}

int checkInBucket(DateTime time) =>
    time.toUtc().millisecondsSinceEpoch ~/ 120000;

String checkInDocId(String uid, DateTime time, String kind) =>
    '${uid}_${checkInBucket(time)}_$kind';

String monthKeyOf(DateTime time) =>
    '${time.year}-${time.month.toString().padLeft(2, '0')}';

String _previousMonth(String month) {
  final parts = month.split('-');
  if (parts.length != 2) return month;
  var year = int.tryParse(parts[0]) ?? 2026;
  var value = (int.tryParse(parts[1]) ?? 1) - 1;
  if (value < 1) {
    value = 12;
    year -= 1;
  }
  return '$year-${value.toString().padLeft(2, '0')}';
}

int monthlyCheckIns(List<TeacherCheckIn> items, String rowId, String month) =>
    items
        .where(
          (item) =>
              item.rowId == rowId && item.month == month && item.kind == 'in',
        )
        .length;

class MonthWork {
  const MonthWork({
    required this.daysLogged,
    required this.hours,
    required this.expected,
    required this.offDays,
  });

  final int daysLogged;
  final int hours;
  final int expected;
  final int offDays;
}

class DayCredit {
  const DayCredit({
    required this.hours,
    required this.assigned,
    required this.counted,
  });

  final int hours;
  final bool assigned;
  final bool counted;
}

String _dayKey(DateTime time) =>
    '${time.year}-${time.month.toString().padLeft(2, '0')}-${time.day.toString().padLeft(2, '0')}';

int expectedHours(Map<String, int> schedule, String month) {
  final parts = month.split('-');
  if (parts.length != 2) return 0;
  final year = int.tryParse(parts[0]);
  final value = int.tryParse(parts[1]);
  if (year == null || value == null || value < 1 || value > 12) return 0;
  final last = DateTime(year, value + 1, 0).day;
  var total = 0;
  for (var day = 1; day <= last; day++) {
    total += schedule[weekdayKey(DateTime(year, value, day))] ?? 0;
  }
  return total;
}

/// Check-ins on an assigned day credit that day's hours once. Other days credit 0.
MonthWork monthWork(
  Map<String, int> schedule,
  List<TeacherCheckIn> items,
  String rowId,
  String month,
) {
  final seen = <String>{};
  var hours = 0;
  var offDays = 0;
  for (final item in items) {
    if (item.rowId != rowId || item.month != month || item.kind != 'in') {
      continue;
    }
    final key = _dayKey(item.at);
    if (!seen.add(key)) continue;
    final assigned = schedule[weekdayKey(item.at)];
    if (assigned == null) {
      offDays += 1;
    } else {
      hours += assigned;
    }
  }
  return MonthWork(
    daysLogged: seen.length,
    hours: hours,
    expected: expectedHours(schedule, month),
    offDays: offDays,
  );
}

DayCredit creditFor(
  Map<String, int> schedule,
  TeacherCheckIn item,
  List<TeacherCheckIn> sameTeacher,
) {
  final earlier = sameTeacher
      .where(
        (other) =>
            other.kind == 'in' &&
            other.rowId == item.rowId &&
            _dayKey(other.at) == _dayKey(item.at) &&
            other.at.isBefore(item.at),
      )
      .isNotEmpty;
  final assignedHours = schedule[weekdayKey(item.at)];
  final assigned = assignedHours != null;
  return DayCredit(
    hours: !earlier && assigned ? assignedHours : 0,
    assigned: assigned,
    counted: !earlier && assigned,
  );
}

TeacherCheckIn? latestCheckIn(List<TeacherCheckIn> items, String rowId) {
  TeacherCheckIn? latest;
  for (final item in items) {
    if (item.rowId != rowId) continue;
    if (latest == null || item.at.isAfter(latest.at)) latest = item;
  }
  return latest;
}

Uri googleMapsUri(double lat, double lng) =>
    Uri.parse('https://www.google.com/maps/search/?api=1&query=$lat,$lng');

Future<void> openGoogleMaps(double lat, double lng) async {
  final uri = googleMapsUri(lat, lng);
  try {
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {}
}

String branchSubtitle(Map<String, dynamic> data) {
  final teachers = (data['teacherIds'] as List?)?.length ?? 0;
  final classes = (data['classIds'] as List?)?.length ?? 0;
  return [
    (data['address'] ?? '').toString(),
    (data['city'] ?? '').toString(),
    if (data['areas'] is List && (data['areas'] as List).isNotEmpty)
      (data['areas'] as List).join(', '),
    if (teachers > 0) '$teachers teachers',
    if (classes > 0) '$classes classes',
  ].where((part) => part.isNotEmpty).join(' · ');
}

BranchDraft branchDraftFrom(Map<String, dynamic>? data) {
  final source = data ?? const <String, dynamic>{};
  List<String> strings(String key) => [
    for (final item in (source[key] as List? ?? [])) item.toString(),
  ];
  return BranchDraft(
    name: (source['name'] ?? '').toString(),
    address: (source['address'] ?? '').toString(),
    locationUrl: (source['location_url'] ?? source['map_link'] ?? '')
        .toString(),
    city: (source['city'] ?? '').toString(),
    lat: (source['lat'] as num?)?.toDouble(),
    lng: (source['lng'] as num?)?.toDouble(),
    accuracy: (source['accuracy'] as num?)?.toDouble(),
    teacherIds: strings('teacherIds'),
    teacherNames: strings('teacherNames'),
    classIds: strings('classIds'),
    classNames: strings('classNames'),
    imageRef: (source['image_ref'] ?? '').toString(),
    areas: strings('areas'),
  );
}

Future<void> openBranchEditor(
  BuildContext context, {
  required String academyId,
  String? branchId,
  BranchDraft? initial,
  bool canDelete = false,
}) async {
  final teachers = <AssignChoice>[];
  final classes = <AssignChoice>[];
  try {
    final user = signedInOrNull();
    final teacherDocs = await firestore
        .collection('academies')
        .doc(academyId)
        .collection('teachers')
        .limit(40)
        .get();
    for (final doc in teacherDocs.docs) {
      teachers.add(
        AssignChoice(doc.id, (doc.data()['name'] ?? 'Teacher').toString()),
      );
    }
    if (user != null) {
      final listings = await firestore
          .collection('listings')
          .where('creatorId', isEqualTo: user.uid)
          .limit(30)
          .get();
      for (final doc in listings.docs) {
        final kind = (doc.data()['listing_kind'] ?? '').toString();
        if (kind == 'class_request' ||
            kind == 'event' ||
            kind == 'competition') {
          continue;
        }
        classes.add(
          AssignChoice(doc.id, (doc.data()['title'] ?? 'Class').toString()),
        );
      }
    }
  } catch (_) {}
  if (!context.mounted) return;
  await Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => BranchEditorPage(
        academyId: academyId,
        branchId: branchId,
        initial: initial,
        teachers: teachers,
        classes: classes,
        canDelete: canDelete,
      ),
    ),
  );
}

class BranchEditorPage extends StatefulWidget {
  const BranchEditorPage({
    super.key,
    this.academyId,
    this.branchId,
    this.initial,
    this.teachers = const [],
    this.classes = const [],
    this.canDelete = false,
    this.creating = false,
  });

  final String? academyId;
  final String? branchId;
  final BranchDraft? initial;
  final List<AssignChoice> teachers;
  final List<AssignChoice> classes;
  final bool canDelete;
  final bool creating;

  @override
  State<BranchEditorPage> createState() => _BranchEditorPageState();
}

class _BranchEditorPageState extends State<BranchEditorPage> {
  late final name = TextEditingController(text: widget.initial?.name ?? '');
  late final address = TextEditingController(
    text: widget.initial?.address ?? '',
  );
  late final locationUrl = TextEditingController(
    text: widget.initial?.locationUrl ?? '',
  );
  late final city = TextEditingController(text: widget.initial?.city ?? '');
  double? lat;
  double? lng;
  double? accuracy;
  late final teacherIds = {...?widget.initial?.teacherIds};
  late final classIds = {...?widget.initial?.classIds};
  late final areas = {...?widget.initial?.areas};
  Uint8List? photo;
  var locating = false;
  var savingBranch = false;

  @override
  void initState() {
    super.initState();
    lat = widget.initial?.lat;
    lng = widget.initial?.lng;
    accuracy = widget.initial?.accuracy;
  }

  @override
  void dispose() {
    name.dispose();
    address.dispose();
    city.dispose();
    locationUrl.dispose();
    super.dispose();
  }

  BranchDraft draft() {
    final teacherNames = [
      for (final choice in widget.teachers)
        if (teacherIds.contains(choice.id)) choice.label,
    ];
    final classNames = [
      for (final choice in widget.classes)
        if (classIds.contains(choice.id)) choice.label,
    ];
    return BranchDraft(
      name: name.text.trim(),
      address: address.text.trim(),
      locationUrl: locationUrl.text.trim(),
      city: city.text.trim(),
      lat: lat,
      lng: lng,
      accuracy: accuracy,
      teacherIds: teacherIds.toList(),
      teacherNames: teacherNames,
      classIds: classIds.toList(),
      classNames: classNames,
      imageRef: widget.initial?.imageRef ?? '',
      areas: areas.toList()..sort(),
    );
  }

  Future<void> _locate() async {
    setState(() => locating = true);
    try {
      final place = await captureAttendancePlace();
      if (!mounted) return;
      setState(() {
        lat = place.lat;
        lng = place.lng;
        accuracy = place.accuracy;
        if (place.address.isNotEmpty && place.address != 'Location denied') {
          address.text = place.address;
        }
      });
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Location is not available on this device.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => locating = false);
    }
  }

  Future<void> _save() async {
    if (savingBranch) return;
    final link = locationUrl.text.trim();
    final uri = Uri.tryParse(link);
    if (link.isNotEmpty &&
        (uri == null ||
            !['http', 'https'].contains(uri.scheme) ||
            uri.host.isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Enter a valid http or https location URL.'),
        ),
      );
      return;
    }
    final saved = draft();
    if (saved.name.isEmpty) return;
    final academyId = widget.academyId;
    if (academyId == null) {
      Navigator.pop(context, saved);
      return;
    }
    setState(() => savingBranch = true);
    try {
      final ref = firestore
          .collection('academies')
          .doc(academyId)
          .collection('branches');
      final docRef = widget.branchId == null
          ? ref.doc()
          : ref.doc(widget.branchId);
      await docRef.set({
        ...saved.toMap(),
        if (areas.isNotEmpty) 'areas': (areas.toList()..sort()),
      }, SetOptions(merge: true));
      final user = FirebaseAuth.instance.currentUser;
      if (photo != null && user != null) {
        try {
          final stored = await imageStore.saveWithThumbnail(
            jpeg: photo!,
            ownerUid: user.uid,
          );
          await docRef.update({'image_ref': stored.imageId});
        } catch (_) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Branch saved. The photo could not be stored.'),
              ),
            );
          }
        }
      }
      final teachers = firestore
          .collection('academies')
          .doc(academyId)
          .collection('teachers');
      for (final id in saved.teacherIds) {
        await teachers.doc(id).set({
          'branchId': docRef.id,
          'branchName': saved.name,
        }, SetOptions(merge: true));
      }
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Branch saved.')));
        Navigator.pop(context, saved);
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save branch: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => savingBranch = false);
    }
  }

  Future<void> _delete() async {
    final academyId = widget.academyId;
    final branchId = widget.branchId;
    if (academyId == null || branchId == null) {
      Navigator.pop(context);
      return;
    }
    try {
      await firestore
          .collection('academies')
          .doc(academyId)
          .collection('branches')
          .doc(branchId)
          .delete();
      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not delete branch: $error')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final colors = AppPalette.of(context);
    final located = lat != null && lng != null;
    return PinnedLogoPage(
      showFooter: false,
      children: [
        Text(
          widget.creating || widget.initial == null
              ? 'New branch'
              : 'Edit branch',
          style: text.headlineSmall,
        ),
        const SizedBox(height: 12),
        TextField(
          controller: name,
          maxLength: 120,
          decoration: const InputDecoration(
            prefixIcon: Icon(AppIcons.branch),
            labelText: 'Branch name',
          ),
          onChanged: (_) => setState(() {}),
        ),
        TextField(
          controller: address,
          maxLength: 200,
          decoration: const InputDecoration(labelText: 'Address'),
        ),
        TextField(
          controller: city,
          maxLength: 80,
          decoration: const InputDecoration(labelText: 'City'),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: locationUrl,
          keyboardType: TextInputType.url,
          maxLength: 1000,
          decoration: const InputDecoration(
            labelText: 'Location URL (optional)',
            hintText: 'https://maps.google.com/...',
          ),
        ),
        const SizedBox(height: 8),
        PhotoPickerField(onChanged: (bytes) => photo = bytes),
        Text(
          'Optional photo. Shown for this branch.',
          style: text.bodySmall?.copyWith(color: colors.muted),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: locating ? null : _locate,
          icon: const Icon(Icons.my_location),
          label: Text(locating ? 'Finding location…' : 'Use current location'),
        ),
        if (located)
          Text(
            'Location ${lat!.toStringAsFixed(4)}, ${lng!.toStringAsFixed(4)}',
            style: text.bodySmall?.copyWith(color: colors.muted),
          ),
        if (widget.teachers.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text('Teachers', style: text.titleSmall),
          for (final choice in widget.teachers)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: teacherIds.contains(choice.id),
              title: Text(
                choice.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              onChanged: (value) => setState(() {
                if (value == true) {
                  teacherIds.add(choice.id);
                } else {
                  teacherIds.remove(choice.id);
                }
              }),
            ),
        ],
        if (widget.classes.isNotEmpty) ...[
          Text('Classes', style: text.titleSmall),
          for (final choice in widget.classes)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: classIds.contains(choice.id),
              title: Text(
                choice.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              onChanged: (value) => setState(() {
                if (value == true) {
                  classIds.add(choice.id);
                } else {
                  classIds.remove(choice.id);
                }
              }),
            ),
        ],
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: savingBranch || name.text.trim().isEmpty ? null : _save,
            child: Text(savingBranch ? 'Saving branch…' : 'Save branch'),
          ),
        ),
        if (widget.canDelete)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: _delete,
              child: const Text('Delete branch'),
            ),
          ),
      ],
    );
  }
}

class BranchListPreview extends StatelessWidget {
  const BranchListPreview({super.key, required this.branches});

  final List<BranchDraft> branches;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return PinnedLogoPage(
      children: [
        Text('Branches', style: text.headlineSmall),
        const SizedBox(height: 8),
        for (final branch in branches)
          Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              leading: const Icon(AppIcons.city),
              title: Text(branch.name),
              subtitle: Text(
                [
                  branch.address,
                  branch.city,
                  if (branch.teacherNames.isNotEmpty)
                    '${branch.teacherNames.length} teachers',
                  if (branch.classNames.isNotEmpty)
                    '${branch.classNames.length} classes',
                ].where((part) => part.isNotEmpty).join(' · '),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: const Icon(Icons.chevron_right),
            ),
          ),
      ],
    );
  }
}

class TeacherCheckInPage extends StatefulWidget {
  const TeacherCheckInPage({
    super.key,
    this.academyId,
    this.teachers = const [],
    this.branches = const [],
    this.recorded,
    this.viewerUid = 'teacher',
  });

  final String? academyId;
  final List<TeacherRow> teachers;
  final List<BranchDraft> branches;
  final TeacherCheckIn? recorded;
  final String viewerUid;

  @override
  State<TeacherCheckInPage> createState() => _TeacherCheckInPageState();
}

class _TeacherCheckInPageState extends State<TeacherCheckInPage> {
  TeacherCheckIn? recorded;
  String? branchId;
  var saving = false;
  late List<TeacherRow> teachers = [...widget.teachers];
  late List<BranchDraft> branches = [...widget.branches];

  @override
  void initState() {
    super.initState();
    recorded = widget.recorded;
    branchId = branches.isEmpty ? null : branches.first.name;
    if (widget.academyId != null && widget.teachers.isEmpty) {
      _load();
    }
  }

  Future<void> _load() async {
    final academyId = widget.academyId;
    if (academyId == null) return;
    try {
      final user = signedInOrNull();
      if (user == null) return;
      final academy = firestore.collection('academies').doc(academyId);
      final ownRow = await academy
          .collection('teacherRows')
          .where('userId', isEqualTo: user.uid)
          .limit(5)
          .get();
      final ownTeacher = await academy
          .collection('teachers')
          .doc(user.uid)
          .get();
      final loaded = <TeacherRow>[
        for (final doc in ownRow.docs)
          TeacherRow(
            id: doc.id,
            mcId: (doc.data()['mcId'] ?? '').toString(),
            name: (doc.data()['name'] ?? 'Teacher').toString(),
            userId: user.uid,
            branchName: (doc.data()['branchName'] ?? '').toString(),
            hours: hoursFrom(doc.data()['hours']),
          ),
      ];
      if (loaded.isEmpty && ownTeacher.exists) {
        final data = ownTeacher.data() ?? {};
        loaded.add(
          TeacherRow(
            id: user.uid,
            mcId: (data['mcId'] ?? '').toString(),
            name: (data['name'] ?? 'You').toString(),
            userId: user.uid,
            branchName: (data['branchName'] ?? '').toString(),
          ),
        );
      }
      if (!mounted) return;
      setState(() {
        teachers = loaded;
        if (loaded.isNotEmpty && loaded.first.branchName.isNotEmpty) {
          branches = [BranchDraft(name: loaded.first.branchName)];
          branchId = loaded.first.branchName;
        }
      });
    } catch (_) {}
  }

  BranchDraft? get branch {
    for (final item in branches) {
      if (item.name == branchId) return item;
    }
    return branches.isEmpty ? null : branches.first;
  }

  Future<void> _stamp(String kind, TeacherRow person) async {
    final now = DateTime.now();
    if (kind == 'in' &&
        recorded != null &&
        recorded!.kind == 'in' &&
        checkInTooSoon(recorded!.at, now)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('You already checked in a moment ago.')),
      );
      return;
    }
    setState(() => saving = true);
    var lat = 12.9352;
    var lng = 77.6245;
    var accuracy = 12.0;
    var address = 'Koramangala, Bengaluru';
    if (widget.academyId != null) {
      try {
        final place = await captureAttendancePlace();
        if (place.lat == null || place.lng == null) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Allow location to check in.')),
            );
          }
          setState(() => saving = false);
          return;
        }
        lat = place.lat!;
        lng = place.lng!;
        accuracy = place.accuracy ?? 0;
        address = place.address;
      } catch (_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Location is not available on this device.'),
            ),
          );
        }
        setState(() => saving = false);
        return;
      }
    }
    final chosen = branch;
    final uid = signedInOrNull()?.uid ?? widget.viewerUid;
    final entry = TeacherCheckIn(
      id: checkInDocId(uid, now, kind),
      rowId: person.id,
      teacherUid: uid,
      name: person.name,
      kind: kind,
      at: now,
      month: monthKeyOf(now),
      branchId: chosen?.name ?? '',
      branchName: chosen?.name ?? '',
      address: address,
      lat: lat,
      lng: lng,
      accuracy: accuracy,
    );
    final academyId = widget.academyId;
    if (academyId != null) {
      try {
        final user = signedInOrNull();
        if (user == null) return;
        await firestore
            .collection('academies')
            .doc(academyId)
            .collection('checkins')
            .doc(entry.id)
            .set({
              'teacherUid': uid,
              'rowId': person.id,
              'name': person.name,
              'branchId': chosen?.name ?? '',
              'branchName': chosen?.name ?? '',
              'kind': kind,
              'at': now.toIso8601String(),
              'month': monthKeyOf(now),
              'address': address,
              'lat': lat,
              'lng': lng,
              'accuracy': accuracy,
            });
      } catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Could not save check-in: $error')),
          );
        }
        setState(() => saving = false);
        return;
      }
    }
    if (mounted) {
      setState(() {
        recorded = entry;
        saving = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final colors = AppPalette.of(context);
    final entry = recorded;
    return PinnedLogoPage(
      showFooter: false,
      children: [
        Text('Check in', style: text.headlineSmall),
        const SizedBox(height: 4),
        Text(
          'Tap your name. The time and this device’s location are saved.',
          style: text.bodySmall?.copyWith(color: colors.muted),
        ),
        const SizedBox(height: 12),
        if (branches.isNotEmpty)
          DropdownButtonFormField<String>(
            initialValue: branch?.name,
            decoration: const InputDecoration(labelText: 'Branch'),
            items: [
              for (final item in branches)
                DropdownMenuItem(value: item.name, child: Text(item.name)),
            ],
            onChanged: (value) => setState(() => branchId = value),
          ),
        const SizedBox(height: 8),
        for (final person in teachers)
          Card(
            child: ListTile(
              title: Text(person.name),
              subtitle: Text(person.mcId),
              trailing: saving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(AppIcons.login),
              onTap: saving ? null : () => _stamp('in', person),
            ),
          ),
        if (entry != null) ...[
          const SizedBox(height: 12),
          Text(
            entry.kind == 'out' ? 'Checked out' : 'Checked in',
            style: text.titleMedium,
          ),
          Text(_clock(entry.at), style: text.bodyMedium),
          Text(
            entry.branchName,
            style: text.bodySmall?.copyWith(color: colors.muted),
          ),
          Text(entry.address, style: text.bodyMedium),
          if (entry.accuracy != null)
            Text(
              'Accuracy ${entry.accuracy!.round()} m',
              style: text.bodySmall?.copyWith(color: colors.muted),
            ),
          if (entry.lat != null && entry.lng != null)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => openGoogleMaps(entry.lat!, entry.lng!),
                icon: const Icon(Icons.map_outlined),
                label: const Text('Open in Google Maps'),
              ),
            ),
          if (entry.kind == 'in')
            OutlinedButton(
              onPressed: saving
                  ? null
                  : () => _stamp(
                      'out',
                      teachers.firstWhere(
                        (row) => row.id == entry.rowId,
                        orElse: () => teachers.first,
                      ),
                    ),
              child: const Text('Check out'),
            ),
        ],
      ],
    );
  }
}

class WeekHoursEditor extends StatelessWidget {
  const WeekHoursEditor({
    super.key,
    required this.hours,
    required this.onChanged,
  });

  final Map<String, int> hours;
  final ValueChanged<Map<String, int>> onChanged;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final colors = AppPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: const Color(0xFFD8EDF7),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text('Work Days', style: text.titleSmall),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final key in weekdayKeys)
              FilterChip(
                label: Text(weekdayShort[key]!),
                selected: hours.containsKey(key),
                onSelected: (selected) {
                  final next = Map<String, int>.from(hours);
                  if (selected) {
                    next[key] = hours[key] ?? 2;
                  } else {
                    next.remove(key);
                  }
                  onChanged(next);
                },
              ),
          ],
        ),
        for (final key in weekdayKeys)
          if (hours[key] != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Row(
                children: [
                  SizedBox(width: 42, child: Text(weekdayShort[key]!)),
                  IconButton(
                    tooltip: 'Fewer hours',
                    onPressed: hours[key]! <= 1
                        ? null
                        : () {
                            final next = Map<String, int>.from(hours);
                            next[key] = hours[key]! - 1;
                            onChanged(next);
                          },
                    icon: const Icon(Icons.remove_circle_outline),
                  ),
                  Text('${hours[key]} hrs', style: text.titleSmall),
                  IconButton(
                    tooltip: 'More hours',
                    onPressed: hours[key]! >= 12
                        ? null
                        : () {
                            final next = Map<String, int>.from(hours);
                            next[key] = hours[key]! + 1;
                            onChanged(next);
                          },
                    icon: const Icon(Icons.add_circle_outline),
                  ),
                ],
              ),
            ),
        const SizedBox(height: 4),
        Text(
          scheduleSummary(hours),
          style: text.bodySmall?.copyWith(color: colors.muted),
        ),
      ],
    );
  }
}

class TeacherSchedulePage extends StatefulWidget {
  const TeacherSchedulePage({super.key, required this.teacher});

  final TeacherRow teacher;

  @override
  State<TeacherSchedulePage> createState() => _TeacherSchedulePageState();
}

class _TeacherSchedulePageState extends State<TeacherSchedulePage> {
  late Map<String, int> hours = Map<String, int>.from(widget.teacher.hours);

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final colors = AppPalette.of(context);
    return PinnedLogoPage(
      showFooter: false,
      children: [
        Text('Work Days', style: text.headlineSmall),
        const SizedBox(height: 4),
        Text(
          '${widget.teacher.name} · ${widget.teacher.mcId}',
          style: text.bodyMedium,
        ),
        Text(
          'The owner sets the hours. A check-in credits that day once.',
          style: text.bodySmall?.copyWith(color: colors.muted),
        ),
        const SizedBox(height: 12),
        WeekHoursEditor(
          hours: hours,
          onChanged: (value) => setState(() => hours = value),
        ),
      ],
    );
  }
}

class MagicCreatePage extends StatefulWidget {
  const MagicCreatePage({
    super.key,
    this.academyId,
    required this.rows,
    this.branches = const [],
  });

  final String? academyId;
  final List<TeacherRow> rows;
  final List<String> branches;

  @override
  State<MagicCreatePage> createState() => _MagicCreatePageState();
}

class _MagicCreatePageState extends State<MagicCreatePage> {
  late final List<TeacherRow> rows = [...widget.rows];

  void _add() {
    final code = nextTeacherCode(rows.map((row) => row.mcId));
    setState(() {
      rows.add(
        TeacherRow(
          id: code,
          mcId: code,
          name: '',
          branchName: widget.branches.isEmpty ? '' : widget.branches.first,
        ),
      );
    });
  }

  Future<void> _save() async {
    final academyId = widget.academyId;
    if (academyId == null) {
      Navigator.pop(context);
      return;
    }
    try {
      final ref = firestore
          .collection('academies')
          .doc(academyId)
          .collection('teacherRows');
      final branchDocs = await firestore
          .collection('academies')
          .doc(academyId)
          .collection('branches')
          .get();
      final batch = firestore.batch();
      for (final row in rows.where((row) => row.name.trim().isNotEmpty)) {
        final matches = branchDocs.docs
            .where(
              (doc) =>
                  doc.id == row.branchId ||
                  (row.branchName.isNotEmpty &&
                      doc.data()['name'] == row.branchName),
            )
            .toList();
        final branch = matches.length == 1 ? matches.first : null;
        final saved = row.copyWith(
          name: row.name.trim(),
          branchId: branch?.id ?? '',
          branchName: (branch?.data()['name'] ?? '').toString(),
        );
        batch.set(ref.doc(row.id), saved.toMap());
        if (row.userId.isNotEmpty) {
          final person = firestore
              .collection('academies')
              .doc(academyId)
              .collection('teachers')
              .doc(row.userId);
          if ((await person.get()).exists) {
            batch.update(person, {
              'name': saved.name,
              'branchId': saved.branchId,
              'branchName': saved.branchName,
              'salaryAmount': saved.salaryAmount,
              'hours': saved.hours,
            });
          }
        }
      }
      await batch.commit();
      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save teachers: $error')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return PinnedLogoPage(
      showFooter: false,
      children: [
        Text('Magic create', style: text.headlineSmall),
        const SizedBox(height: 4),
        Text('Teacher table', style: text.bodyMedium),
        const SizedBox(height: 12),
        for (var index = 0; index < rows.length; index++)
          Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
              child: Column(
                children: [
                  Row(
                    children: [
                      Text(rows[index].mcId, style: text.titleSmall),
                      const Spacer(),
                      IconButton(
                        tooltip: 'Remove',
                        onPressed: () => setState(() => rows.removeAt(index)),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                  TextFormField(
                    initialValue: rows[index].name,
                    decoration: const InputDecoration(
                      prefixIcon: Icon(AppIcons.profile),
                      labelText: 'Name',
                    ),
                    onChanged: (value) =>
                        rows[index] = rows[index].copyWith(name: value),
                  ),
                  TextFormField(
                    initialValue: rows[index].phone,
                    decoration: const InputDecoration(labelText: 'Phone'),
                    onChanged: (value) =>
                        rows[index] = rows[index].copyWith(phone: value),
                  ),
                  TextFormField(
                    initialValue: rows[index].salaryAmount == 0
                        ? ''
                        : '${rows[index].salaryAmount}',
                    decoration: const InputDecoration(
                      prefixIcon: Icon(AppIcons.salary),
                      labelText: 'Monthly salary (₹)',
                    ),
                    keyboardType: TextInputType.number,
                    onChanged: (value) => rows[index] = rows[index].copyWith(
                      salaryAmount: int.tryParse(value) ?? 0,
                    ),
                  ),
                  if (widget.branches.isNotEmpty)
                    DropdownButtonFormField<String>(
                      initialValue:
                          widget.branches.contains(rows[index].branchName)
                          ? rows[index].branchName
                          : '',
                      decoration: const InputDecoration(labelText: 'Branch'),
                      items: [
                        const DropdownMenuItem(
                          value: '',
                          child: Text('Unassigned'),
                        ),
                        for (final name in widget.branches)
                          DropdownMenuItem(value: name, child: Text(name)),
                      ],
                      onChanged: (value) => setState(() {
                        rows[index] = rows[index].copyWith(
                          branchName: value ?? '',
                          branchId: value ?? '',
                        );
                      }),
                    ),
                  const SizedBox(height: 8),
                  WeekHoursEditor(
                    hours: rows[index].hours,
                    onChanged: (hours) => setState(() {
                      rows[index] = rows[index].copyWith(hours: hours);
                    }),
                  ),
                ],
              ),
            ),
          ),
        OutlinedButton.icon(
          onPressed: _add,
          icon: const Icon(Icons.add),
          label: const Text('Add teacher'),
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: _save,
            child: const Text('Save table'),
          ),
        ),
      ],
    );
  }
}

class TeacherTablePage extends StatelessWidget {
  const TeacherTablePage({
    super.key,
    required this.rows,
    required this.checkins,
    this.branches = const [],
    this.month = '2026-12',
  });

  final List<TeacherRow> rows;
  final List<TeacherCheckIn> checkins;
  final List<String> branches;
  final String month;

  @override
  Widget build(BuildContext context) {
    return _TeacherTableBody(
      rows: rows,
      checkins: checkins,
      branches: branches,
      month: month,
    );
  }
}

class _TeacherTableBody extends StatefulWidget {
  const _TeacherTableBody({
    required this.rows,
    required this.checkins,
    required this.branches,
    required this.month,
  });

  final List<TeacherRow> rows;
  final List<TeacherCheckIn> checkins;
  final List<String> branches;
  final String month;

  @override
  State<_TeacherTableBody> createState() => _TeacherTableBodyState();
}

class _TeacherTableBodyState extends State<_TeacherTableBody> {
  late String branch = 'All';
  late String month = widget.month;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final shown = widget.rows
        .where((row) => branch == 'All' || row.branchName == branch)
        .toList();
    return PinnedLogoPage(
      showFooter: false,
      children: [
        Text('Teacher table', style: text.headlineSmall),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: DropdownButtonFormField<String>(
                initialValue: branch,
                decoration: const InputDecoration(labelText: 'Branch'),
                items: [
                  const DropdownMenuItem(value: 'All', child: Text('All')),
                  for (final name in widget.branches)
                    DropdownMenuItem(
                      value: name,
                      child: Text(name, overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (value) => setState(() => branch = value ?? 'All'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: DropdownButtonFormField<String>(
                initialValue: month,
                decoration: const InputDecoration(labelText: 'Month'),
                items: [
                  for (final value in [
                    widget.month,
                    _previousMonth(widget.month),
                  ])
                    DropdownMenuItem(value: value, child: Text(value)),
                ],
                onChanged: (value) =>
                    setState(() => month = value ?? widget.month),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        for (final row in shown) _hoursCard(row),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              headingRowColor: const WidgetStatePropertyAll(Color(0xFFC7DFF5)),
              dataRowColor: const WidgetStatePropertyAll(Color(0xFFE6F1FC)),
              columnSpacing: 16,
              horizontalMargin: 12,
              headingTextStyle: text.labelMedium?.copyWith(
                color: const Color(0xFF17324D),
              ),
              dataTextStyle: text.bodyMedium?.copyWith(
                color: const Color(0xFF17324D),
              ),
              columns: const [
                DataColumn(label: Text('MC ID')),
                DataColumn(label: Text('Name')),
                DataColumn(label: Text('Phone')),
                DataColumn(label: Text('Branch')),
                DataColumn(label: Text('Work Days')),
                DataColumn(label: Text('Logged')),
                DataColumn(label: Text('Hours')),
                DataColumn(label: Text('Expected')),
                DataColumn(label: Text('Salary')),
                DataColumn(label: Text('Last check-in')),
                DataColumn(label: Text('Location')),
              ],
              showCheckboxColumn: false,
              rows: [
                for (final row in shown)
                  DataRow(
                    onSelectChanged: (_) => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => TeacherHistoryPage(
                          teacher: row,
                          checkins: widget.checkins
                              .where((item) => item.rowId == row.id)
                              .toList(),
                          month: month,
                        ),
                      ),
                    ),
                    cells: [
                      DataCell(Text(row.mcId)),
                      DataCell(Text(row.name)),
                      DataCell(Text(row.phone)),
                      DataCell(
                        Text(
                          row.branchName.isEmpty
                              ? 'Unassigned'
                              : row.branchName,
                        ),
                      ),
                      DataCell(
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFD8EDF7),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(scheduleSummary(row.hours)),
                        ),
                      ),
                      DataCell(Text('${_work(row).daysLogged}')),
                      DataCell(Text('${_work(row).hours} hrs')),
                      DataCell(Text('${_work(row).expected} hrs')),
                      DataCell(Text('₹${row.salaryAmount}')),
                      DataCell(Text(_lastWhen(row))),
                      DataCell(_locationCell(row)),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  MonthWork _work(TeacherRow row) =>
      monthWork(row.hours, widget.checkins, row.id, month);

  Widget _hoursCard(TeacherRow row) {
    final work = _work(row);
    final off = work.offDays == 0 ? '' : ' · ${work.offDays} off the schedule';
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        title: Text(row.name, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text(
          '${scheduleSummary(row.hours)}\n${work.daysLogged} days · ${work.hours} hrs this month · expected ${work.expected} hrs$off',
        ),
        isThreeLine: true,
        trailing: Text('₹${row.salaryAmount}'),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => TeacherHistoryPage(
              teacher: row,
              checkins: widget.checkins
                  .where((item) => item.rowId == row.id)
                  .toList(),
              month: month,
            ),
          ),
        ),
      ),
    );
  }

  String _lastWhen(TeacherRow row) {
    final last = latestCheckIn(widget.checkins, row.id);
    if (last == null) return '—';
    return _clock(last.at);
  }

  Widget _locationCell(TeacherRow row) {
    final last = latestCheckIn(widget.checkins, row.id);
    if (last?.lat == null || last?.lng == null) return const Text('—');
    return TextButton(
      onPressed: () => openGoogleMaps(last!.lat!, last.lng!),
      child: const Text('Map'),
    );
  }
}

class TeacherHistoryPage extends StatelessWidget {
  const TeacherHistoryPage({
    super.key,
    required this.teacher,
    required this.checkins,
    this.month = '2026-12',
  });

  final TeacherRow teacher;
  final List<TeacherCheckIn> checkins;
  final String month;

  String _creditLabel(TeacherCheckIn item) {
    final credit = creditFor(teacher.hours, item, checkins);
    if (!credit.assigned) return 'Not a working day · 0 hrs';
    if (!credit.counted) return 'Already counted today';
    return '${credit.hours} hrs';
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final colors = AppPalette.of(context);
    final ordered = [...checkins]..sort((a, b) => b.at.compareTo(a.at));
    final inMonth = ordered.where((item) => item.month == month).toList();
    final work = monthWork(teacher.hours, checkins, teacher.id, month);
    return PinnedLogoPage(
      children: [
        Text(teacher.name, style: text.headlineSmall),
        Text(
          '${teacher.mcId} · ${teacher.branchName} · ₹${teacher.salaryAmount} / month',
          style: text.bodyMedium?.copyWith(color: colors.muted),
        ),
        Text(scheduleSummary(teacher.hours), style: text.bodyMedium),
        const SizedBox(height: 8),
        Text(
          '$month · ${work.hours} hrs · expected ${work.expected} hrs · ${work.daysLogged} days',
          style: text.titleSmall,
        ),
        if (work.offDays > 0)
          Text(
            '${work.offDays} check-in day${work.offDays == 1 ? '' : 's'} off the schedule, counted as 0 hrs',
            style: text.bodySmall?.copyWith(color: colors.muted),
          ),
        const SizedBox(height: 12),
        if (inMonth.isEmpty)
          const Text('No check-ins yet.')
        else
          for (final item in inMonth)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                title: Text(
                  '${item.kind == 'out' ? 'Check-out' : 'Check-in'} · ${_clock(item.at)}',
                ),
                subtitle: Text(
                  [
                    if (item.kind == 'in') _creditLabel(item),
                    item.branchName,
                    item.address,
                  ].where((part) => part.isNotEmpty).join(' · '),
                ),
                trailing: item.lat == null
                    ? null
                    : IconButton(
                        tooltip: 'Open in Google Maps',
                        onPressed: () => openGoogleMaps(item.lat!, item.lng!),
                        icon: const Icon(Icons.map_outlined),
                      ),
              ),
            ),
      ],
    );
  }
}

String _clock(DateTime time) {
  final hour = time.hour > 12
      ? time.hour - 12
      : (time.hour == 0 ? 12 : time.hour);
  final suffix = time.hour >= 12 ? 'pm' : 'am';
  final minute = time.minute.toString().padLeft(2, '0');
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
  return '${time.day} ${months[time.month - 1]} · $hour:$minute $suffix';
}
