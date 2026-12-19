import 'app_surfaces.dart';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'app_theme.dart';
import 'firestore_database.dart';
import 'masters_page.dart';

final mcIdLookup = RegExp(r'^MC\d{6,}$');

class TeacherPick {
  const TeacherPick({
    required this.uid,
    required this.name,
    this.mcId = '',
    this.salary = 0,
    this.branchId = '',
    this.branchName = '',
    this.hours = const {},
  });

  final String uid;
  final String name;
  final String mcId;
  final int salary;
  final String branchId;
  final String branchName;
  final Map<String, int> hours;
}

class AcademyBranchChoice {
  const AcademyBranchChoice({required this.id, required this.name});

  final String id;
  final String name;
}

/// Active teacher documents block a second add. A missing or left record does not.
bool teacherRecordBlocksAdd(
  Map<String, dynamic>? data, {
  required bool exists,
}) {
  if (!exists || data == null) return false;
  final status = (data['status'] ?? 'active').toString();
  return status != 'left';
}

/// Name search uses the same master filter as the Masters page.
List<PublicMaster> mastersForTeacherSearch(
  List<PublicMaster> all,
  String query,
) {
  return filterMasters(all, query: query);
}

Map<String, dynamic> teacherActivationMap(TeacherPick pick) => {
  'userId': pick.uid,
  'name': pick.name.trim().isEmpty ? 'Teacher' : pick.name.trim(),
  'status': 'active',
  'salaryAmount': pick.salary < 0 ? 0 : pick.salary,
  'mcId': pick.mcId,
  'branchId': pick.branchId,
  'branchName': pick.branchName,
  if (pick.hours.isNotEmpty) 'hours': pick.hours,
};

/// Writes the active teacher row. Returns a short message when the person is already active.
Future<String?> activateAcademyTeacher({
  required String academyId,
  required TeacherPick pick,
}) async {
  final ref = firestore
      .collection('academies')
      .doc(academyId)
      .collection('teachers')
      .doc(pick.uid);
  final existing = await ref.get();
  if (teacherRecordBlocksAdd(existing.data(), exists: existing.exists)) {
    return 'This master is already a teacher here.';
  }
  await ref.set(teacherActivationMap(pick));
  return null;
}

Future<PublicMaster?> masterByMemberId(String mcId) async {
  final code = mcId.trim().toUpperCase();
  if (!mcIdLookup.hasMatch(code)) return null;
  final doc = await firestore.collection('memberIds').doc(code).get();
  final data = doc.data();
  final uid = (data?['uid'] ?? '').toString();
  if (!doc.exists || uid.isEmpty) return null;
  return PublicMaster(
    id: uid,
    name: (data?['name'] ?? 'Master').toString(),
    categoryId: '',
    skills: const [],
    city: '',
    mcId: code,
  );
}

class AddTeacherPage extends StatefulWidget {
  const AddTeacherPage({super.key, required this.academyId});

  final String academyId;

  @override
  State<AddTeacherPage> createState() => _AddTeacherPageState();
}

class _AddTeacherPageState extends State<AddTeacherPage> {
  List<PublicMaster> masters = const [];
  List<AcademyBranchChoice> branches = const [];
  String? loadError;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final cards = await firestore
          .collection('master_profiles')
          .limit(200)
          .get();
      final places = await firestore
          .collection('academies')
          .doc(widget.academyId)
          .collection('branches')
          .get();
      if (!mounted) return;
      setState(() {
        masters = [
          for (final doc in cards.docs) publicMasterFromMap(doc.id, doc.data()),
        ];
        branches = [
          for (final doc in places.docs)
            AcademyBranchChoice(
              id: doc.id,
              name: (doc.data()['name'] ?? 'Branch').toString(),
            ),
        ];
      });
    } catch (_) {
      if (mounted) {
        setState(
          () => loadError =
              'Could not load masters. Check your connection and try again.',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppPageBar(title: const Text('Add teacher')),
      body: loadError != null
          ? Padding(padding: const EdgeInsets.all(16), child: Text(loadError!))
          : AddTeacherForm(
              masters: masters,
              branches: branches,
              lookupMcId: masterByMemberId,
              onSave: (pick) async {
                try {
                  final blocked = await activateAcademyTeacher(
                    academyId: widget.academyId,
                    pick: pick,
                  );
                  if (!context.mounted) return;
                  if (blocked != null) {
                    ScaffoldMessenger.of(context)
                        .showSnackBar(SnackBar(content: Text(blocked)));
                    return;
                  }
                  Navigator.of(context).pop();
                } catch (_) {
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Could not add the teacher. Check your connection and try again.',
                      ),
                    ),
                  );
                }
              },
            ),
    );
  }
}

class AddTeacherForm extends StatefulWidget {
  const AddTeacherForm({
    super.key,
    required this.masters,
    required this.branches,
    required this.onSave,
    this.lookupMcId,
  });

  final List<PublicMaster> masters;
  final List<AcademyBranchChoice> branches;
  final Future<void> Function(TeacherPick pick) onSave;
  final Future<PublicMaster?> Function(String mcId)? lookupMcId;

  @override
  State<AddTeacherForm> createState() => _AddTeacherFormState();
}

class _AddTeacherFormState extends State<AddTeacherForm> {
  final query = TextEditingController();
  final salary = TextEditingController();
  PublicMaster? selected;
  PublicMaster? lookedUp;
  String branchId = '';
  var hoursEachDay = 1;
  final days = <String>{};
  var saving = false;

  @override
  void dispose() {
    query.dispose();
    salary.dispose();
    super.dispose();
  }

  Future<void> _search(String value) async {
    setState(() {});
    final code = value.trim().toUpperCase();
    if (!mcIdLookup.hasMatch(code) || widget.lookupMcId == null) {
      if (lookedUp != null) setState(() => lookedUp = null);
      return;
    }
    try {
      final found = await widget.lookupMcId!(code);
      if (!mounted) return;
      setState(() => lookedUp = found);
    } catch (_) {
      if (mounted) setState(() => lookedUp = null);
    }
  }

  List<PublicMaster> get matches {
    final found = mastersForTeacherSearch(widget.masters, query.text);
    final extra = lookedUp;
    if (extra == null) return found.take(8).toList();
    if (found.any((master) => master.id == extra.id)) {
      return found.take(8).toList();
    }
    return [extra, ...found.take(7)];
  }

  Map<String, int> get hours {
    if (days.isEmpty) return const {};
    final count = hoursEachDay < 1
        ? 1
        : (hoursEachDay > 12 ? 12 : hoursEachDay);
    return {for (final day in days) day: count};
  }

  Future<void> _save() async {
    final person = selected;
    if (person == null || saving) return;
    setState(() => saving = true);
    final branch = widget.branches.where((item) => item.id == branchId);
    await widget.onSave(
      TeacherPick(
        uid: person.id,
        name: person.name,
        mcId: person.mcId,
        salary: int.tryParse(salary.text.trim()) ?? 0,
        branchId: branch.isEmpty ? '' : branch.first.id,
        branchName: branch.isEmpty ? '' : branch.first.name,
        hours: hours,
      ),
    );
    if (mounted) setState(() => saving = false);
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppPalette.of(context);
    final branchIds = widget.branches.map((item) => item.id).toSet();
    final selectedBranch = branchIds.contains(branchId) ? branchId : '';
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        TextField(
          controller: query,
          decoration: const InputDecoration(
            labelText: 'Master name or MC ID',
            prefixIcon: Icon(Icons.search),
          ),
          onChanged: _search,
        ),
        const SizedBox(height: 8),
        if (query.text.trim().isEmpty)
          Text(
            'Search the master list, or enter an MC ID.',
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: colors.muted),
          )
        else if (matches.isEmpty)
          const Text('No master matches that search.')
        else
          for (final master in matches)
            ListTile(
              contentPadding: EdgeInsets.zero,
              selected: selected?.id == master.id,
              title: Text(master.name),
              subtitle: Text(
                [
                  if (master.mcId.isNotEmpty) master.mcId,
                  if (master.city.isNotEmpty) master.city,
                ].join(' · '),
              ),
              onTap: () => setState(() => selected = master),
            ),
        if (selected != null) ...[
          const SizedBox(height: 8),
          Text('Selected: ${selected!.name}'),
        ],
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          initialValue: selectedBranch,
          items: [
            const DropdownMenuItem(value: '', child: Text('No branch')),
            for (final branch in widget.branches)
              DropdownMenuItem(value: branch.id, child: Text(branch.name)),
          ],
          onChanged: (value) => setState(() => branchId = value ?? ''),
          decoration: const InputDecoration(labelText: 'Branch'),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: salary,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Monthly salary (optional)',
          ),
        ),
        const SizedBox(height: 12),
        Text('Hours', style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            for (final day in const [
              'mon',
              'tue',
              'wed',
              'thu',
              'fri',
              'sat',
              'sun',
            ])
              FilterChip(
                label: Text(day),
                selected: days.contains(day),
                onSelected: (value) => setState(() {
                  if (value) {
                    days.add(day);
                  } else {
                    days.remove(day);
                  }
                }),
              ),
          ],
        ),
        if (days.isNotEmpty) ...[
          const SizedBox(height: 8),
          DropdownButtonFormField<int>(
            initialValue: hoursEachDay,
            items: [
              for (var hour = 1; hour <= 12; hour++)
                DropdownMenuItem(value: hour, child: Text('$hour h')),
            ],
            onChanged: (value) => setState(() => hoursEachDay = value ?? 1),
            decoration: const InputDecoration(
              labelText: 'Hours on each selected day',
            ),
          ),
        ],
        const SizedBox(height: 16),
        FilledButton(
          onPressed: selected == null || saving ? null : _save,
          child: Text(saving ? 'Saving…' : 'Add teacher'),
        ),
      ],
    );
  }
}

Future<String> markTeacherInviteAccepted({
  required String academyId,
  required String inviteId,
  required Map<String, dynamic> invite,
  List<PublicMaster> masters = const [],
}) async {
  final mcId = (invite['inviteMcId'] ?? '').toString().trim().toUpperCase();
  PublicMaster? person;
  if (mcIdLookup.hasMatch(mcId)) {
    try {
      person = await masterByMemberId(mcId);
    } catch (_) {}
  }
  var directory = masters;
  if (person == null && directory.isEmpty) {
    try {
      final cards = await firestore
          .collection('master_profiles')
          .limit(200)
          .get();
      directory = [
        for (final doc in cards.docs) publicMasterFromMap(doc.id, doc.data()),
      ];
    } catch (_) {}
  }
  if (person == null) {
    final name = (invite['teacherName'] ?? '').toString().trim().toLowerCase();
    final named = directory.where(
      (master) => master.name.trim().toLowerCase() == name && name.isNotEmpty,
    );
    if (named.length == 1) person = named.first;
  }
  if (person == null) {
    return 'Could not match this invite to a signed-in master yet.';
  }
  final salary = (invite['salaryAmount'] as num?)?.toInt() ?? 0;
  String? blocked;
  try {
    blocked = await activateAcademyTeacher(
      academyId: academyId,
      pick: TeacherPick(
        uid: person.id,
        name: person.name,
        mcId: person.mcId.isEmpty ? mcId : person.mcId,
        salary: salary,
      ),
    );
  } catch (_) {
    return 'Could not activate this teacher. Check your connection and try again.';
  }
  try {
    await firestore
        .collection('academies')
        .doc(academyId)
        .collection('invites')
        .doc(inviteId)
        .set({
          'status': 'accepted',
          'teacherUid': person.id,
        }, SetOptions(merge: true));
    final email = (invite['inviteEmail'] ?? '').toString().trim().toLowerCase();
    final phone = (invite['invitePhone'] ?? '').toString().trim();
    if (email.isNotEmpty) {
      await firestore
          .collection('academyInvitesByEmail')
          .doc(email)
          .collection('items')
          .doc(academyId)
          .set({
            'status': 'accepted',
            'teacherUid': person.id,
          }, SetOptions(merge: true));
    }
    if (mcIdLookup.hasMatch(mcId)) {
      await firestore
          .collection('academyInvitesByMc')
          .doc(mcId)
          .collection('items')
          .doc(academyId)
          .set({
            'status': 'accepted',
            'teacherUid': person.id,
          }, SetOptions(merge: true));
    }
    if (phone.length >= 5) {
      await firestore
          .collection('academyInvitesByPhone')
          .doc(phone)
          .collection('items')
          .doc(academyId)
          .set({
            'status': 'accepted',
            'teacherUid': person.id,
          }, SetOptions(merge: true));
    }
  } catch (_) {
    return 'The teacher was added, but the invite could not be marked accepted.';
  }
  return blocked ?? '';
}

Future<void> leaveAcademy(BuildContext context, String academyId) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialog) => AlertDialog(
      title: const Text('Leave academy?'),
      content: const Text('You will no longer be a teacher here.'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialog, false),
          child: const Text('Stay'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialog, true),
          child: const Text('Leave'),
        ),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) return;
  try {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    await firestore
        .collection('academies')
        .doc(academyId)
        .collection('teachers')
        .doc(user.uid)
        .delete();
    if (context.mounted) Navigator.of(context).pop();
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Could not leave the academy. Check your connection and try again.',
          ),
        ),
      );
    }
  }
}
