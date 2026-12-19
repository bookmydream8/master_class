import 'app_icons.dart';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'academy_staff.dart';
import 'firestore_database.dart';

const branchSupportRoles = {'supervisor': 'Supervisor', 'helper': 'Helper'};

Map<String, dynamic> branchSupportStaffWrite({
  required String role,
  required String name,
  required String branchId,
  required String branchName,
  String phone = '',
  int salary = 0,
  Map<String, int> hours = const {},
}) {
  if (!branchSupportRoles.containsKey(role) ||
      name.trim().isEmpty ||
      name.trim().length > 80 ||
      branchId.isEmpty ||
      phone.trim().length > 20 ||
      salary < 0 ||
      salary > 10000000) {
    throw ArgumentError('Enter valid branch staff details.');
  }
  return {
    'role': role,
    'name': name.trim(),
    'branchId': branchId,
    'branchName': branchName,
    'phone': phone.trim(),
    'salaryAmount': salary,
    'hours': hoursFrom(hours),
  };
}

class BranchSupportStaffDialog extends StatefulWidget {
  const BranchSupportStaffDialog({
    super.key,
    required this.role,
    required this.branchId,
    required this.branchName,
    this.initial,
  });
  final String role, branchId, branchName;
  final Map<String, dynamic>? initial;
  @override
  State<BranchSupportStaffDialog> createState() =>
      _BranchSupportStaffDialogState();
}

class _BranchSupportStaffDialogState extends State<BranchSupportStaffDialog> {
  late final name = TextEditingController(
    text: (widget.initial?['name'] ?? '').toString(),
  );
  late final phone = TextEditingController(
    text: (widget.initial?['phone'] ?? '').toString(),
  );
  late final salary = TextEditingController(
    text: '${widget.initial?['salaryAmount'] ?? 0}',
  );
  late Map<String, int> hours = hoursFrom(widget.initial?['hours']);
  String? error;
  @override
  void dispose() {
    name.dispose();
    phone.dispose();
    salary.dispose();
    super.dispose();
  }

  void save() {
    final amount = int.tryParse(salary.text.trim());
    if (amount == null) {
      setState(() => error = 'Enter a valid salary amount.');
      return;
    }
    try {
      final values = branchSupportStaffWrite(
        role: widget.role,
        name: name.text,
        branchId: widget.branchId,
        branchName: widget.branchName,
        phone: phone.text,
        salary: amount,
        hours: hours,
      );
      Navigator.pop(context, values);
    } on ArgumentError {
      setState(() => error = 'Enter a name and valid phone/salary details.');
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(
      '${widget.initial == null ? 'Add' : 'Update'} ${branchSupportRoles[widget.role]?.toLowerCase() ?? 'staff'}',
    ),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(widget.branchName),
          const Text('No MC ID or app login is needed.'),
          TextField(
            controller: name,
            maxLength: 80,
            decoration: const InputDecoration(
              prefixIcon: Icon(AppIcons.profile),
              labelText: 'Name',
            ),
          ),
          TextField(
            controller: phone,
            maxLength: 20,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(
              prefixIcon: Icon(AppIcons.phone),
              labelText: 'Phone (optional)',
            ),
          ),
          TextField(
            controller: salary,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              prefixIcon: Icon(AppIcons.salary),
              labelText: 'Monthly salary (₹)',
              helperText: 'Leave as 0 if not applicable.',
            ),
          ),
          const SizedBox(height: 8),
          WeekHoursEditor(
            hours: hours,
            onChanged: (value) => setState(() => hours = value),
          ),
          if (error != null)
            Text(
              error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: save,
        child: const AppActionLabel(icon: AppIcons.save, label: 'Save'),
      ),
    ],
  );
}

Future<void> editBranchSupportStaff(
  BuildContext context, {
  required String academyId,
  required String branchId,
  required String branchName,
  required String role,
  DocumentSnapshot<Map<String, dynamic>>? person,
}) async {
  final values = await showDialog<Map<String, dynamic>>(
    context: context,
    builder: (_) => BranchSupportStaffDialog(
      role: role,
      branchId: branchId,
      branchName: branchName,
      initial: person?.data(),
    ),
  );
  if (values == null) return;
  try {
    final group = firestore
        .collection('academies')
        .doc(academyId)
        .collection('branchStaff');
    if (person == null) {
      await group.add(values);
    } else {
      await person.reference.update(values);
    }
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Could not save staff. Check your connection and branch access.',
          ),
        ),
      );
    }
  }
}

class BranchSupportStaffSection extends StatefulWidget {
  const BranchSupportStaffSection({
    super.key,
    required this.academyId,
    required this.branchId,
    required this.branchName,
    required this.onPay,
  });
  final String academyId, branchId, branchName;
  final Future<void> Function(String id, Map<String, dynamic> data) onPay;
  @override
  State<BranchSupportStaffSection> createState() =>
      _BranchSupportStaffSectionState();
}

class _BranchSupportStaffSectionState extends State<BranchSupportStaffSection> {
  late final stream = firestore
      .collection('academies')
      .doc(widget.academyId)
      .collection('branchStaff')
      .where('branchId', isEqualTo: widget.branchId)
      .snapshots();
  Future<void> _manage(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> people,
    String action,
  ) async {
    final person = await showDialog<QueryDocumentSnapshot<Map<String, dynamic>>>(
      context: context,
      builder: (dialog) => SimpleDialog(
        title: const Text('Select supervisor / helper'),
        children: [
          for (final doc in people)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(dialog, doc),
              child: Text(
                '${doc.data()['name']} · ${branchSupportRoles[doc.data()['role']]}',
              ),
            ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Cancel'),
          ),
        ],
      ),
    );
    if (person == null || !mounted) return;
    if (action == 'update') {
      await editBranchSupportStaff(
        context,
        academyId: widget.academyId,
        branchId: widget.branchId,
        branchName: widget.branchName,
        role: person.data()['role'].toString(),
        person: person,
      );
    } else if (action == 'pay') {
      await widget.onPay(person.id, {
        ...person.data(),
        'staffRole': person.data()['role'],
      });
    } else {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: Text('Delete ${person.data()['name']}?'),
          content: const Text(
            'Remove this person from the branch. Saved salary records remain.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: const AppActionLabel(
                icon: AppIcons.delete,
                label: 'Delete',
              ),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
      try {
        await person.reference.delete();
      } catch (_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Could not delete staff. Check your connection and branch access.',
              ),
            ),
          );
        }
      }
    }
  }

  @override
  Widget build(
    BuildContext context,
  ) => StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
    stream: stream,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return const Text(
          'Could not load supervisors and helpers. Check branch access and connection.',
        );
      }
      if (!snapshot.hasData) return const LinearProgressIndicator();
      final people = snapshot.data!.docs;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Supervisors & helpers',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          Wrap(
            spacing: 8,
            children: [
              OutlinedButton(
                onPressed: people.isEmpty
                    ? null
                    : () => _manage(people, 'update'),
                child: const AppActionLabel(
                  icon: AppIcons.edit,
                  label: 'Update staff',
                ),
              ),
              OutlinedButton(
                onPressed: people.isEmpty ? null : () => _manage(people, 'pay'),
                child: const AppActionLabel(
                  icon: AppIcons.salary,
                  label: 'Pay staff salary',
                ),
              ),
              OutlinedButton.icon(
                onPressed: people.isEmpty
                    ? null
                    : () => _manage(people, 'delete'),
                icon: const Icon(AppIcons.removePerson),
                label: const Text('Delete supervisor / helper'),
              ),
            ],
          ),
          if (people.isEmpty)
            const Text('No supervisors or helpers added yet.'),
          for (final person in people)
            Card(
              color: const Color(0xFFE9F1E3),
              child: ListTile(
                leading: AppIconBadge(
                  icon: person.data()['role'] == 'supervisor'
                      ? AppIcons.supervisor
                      : AppIcons.helper,
                  tone: person.data()['role'] == 'supervisor'
                      ? AppIconTone.blue
                      : AppIconTone.gold,
                  size: 36,
                ),
                textColor: const Color(0xFF243A26),
                title: Text(
                  '${person.data()['name']} · ${branchSupportRoles[person.data()['role']]}',
                ),
                subtitle: Text(
                  [
                    if ((person.data()['phone'] ?? '').toString().isNotEmpty)
                      person.data()['phone'].toString(),
                    'Salary ₹${person.data()['salaryAmount'] ?? 0}',
                    scheduleSummary(hoursFrom(person.data()['hours'])),
                  ].join(' · '),
                ),
              ),
            ),
        ],
      );
    },
  );
}
