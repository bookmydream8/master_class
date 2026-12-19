import 'app_icons.dart';

import 'package:flutter/material.dart';

import 'academy_staff.dart';
import 'add_teacher.dart';
import 'app_theme.dart';
import 'firestore_database.dart';
import 'pinned_logo_header.dart';
import 'roster_import.dart';
import 'academy_fees.dart';

class MagicRosterPage extends StatefulWidget {
  const MagicRosterPage({
    super.key,
    required this.academyId,
    this.branchId = '',
    this.branchName = '',
  });

  final String academyId;
  final String branchId;
  final String branchName;

  @override
  State<MagicRosterPage> createState() => _MagicRosterPageState();
}

class _MagicRosterPageState extends State<MagicRosterPage> {
  final ids = TextEditingController();
  final applySalary = TextEditingController();
  final applyGrade = TextEditingController();
  var teachers = true;
  var looking = false;
  var saving = false;
  var generation = 0;
  late String applyBranch = widget.branchId;
  List<AcademyBranchChoice> branches = const [];
  List<({String id, String name, String teacherUid})> batches = const [];
  List<RosterLine> lines = const [];

  @override
  void initState() {
    super.initState();
    _loadPlaces();
  }

  @override
  void dispose() {
    ids.dispose();
    applySalary.dispose();
    applyGrade.dispose();
    super.dispose();
  }

  Future<void> _loadPlaces() async {
    try {
      final places = await firestore
          .collection('academies')
          .doc(widget.academyId)
          .collection('branches')
          .get();
      final groups = await firestore
          .collection('academies')
          .doc(widget.academyId)
          .collection('batches')
          .get();
      if (!mounted) return;
      setState(() {
        branches = [
          for (final doc in places.docs)
            AcademyBranchChoice(
              id: doc.id,
              name: (doc.data()['name'] ?? 'Branch').toString(),
            ),
        ];
        batches = [
          for (final doc in groups.docs)
            (
              id: doc.id,
              name: (doc.data()['name'] ?? 'Batch').toString(),
              teacherUid: (doc.data()['teacherUid'] ?? '').toString(),
            ),
        ];
      });
    } catch (_) {
      _message('Could not load branches. Check your connection and try again.');
    }
  }

  void _message(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<({Set<String> mcIds, Set<String> uids})> _keys() async {
    final snap = await firestore
        .collection('academies')
        .doc(widget.academyId)
        .collection(teachers ? 'teachers' : 'students')
        .get();
    return rosterKeysFromDocs([
      for (final doc in snap.docs) {...doc.data(), 'id': doc.id},
    ], teachers: teachers);
  }

  Future<void> _lookup() async {
    final pasted = splitMcIdText(ids.text);
    if (pasted.isEmpty) {
      _message('Enter at least one MC ID.');
      return;
    }
    final codes = uniqueValidMcIds(ids.text);
    if (codes.length > rosterLookupLimit) {
      _message('Enter up to $rosterLookupLimit MC IDs at a time.');
      return;
    }
    setState(() => looking = true);
    try {
      final hits = await Future.wait(
        codes.map((code) async {
          try {
            final person = await masterByMemberId(code);
            if (person == null) return null;
            return MapEntry(code, MemberHit(name: person.name, uid: person.id));
          } catch (_) {
            return null;
          }
        }),
      );
      final directory = {
        for (final hit in hits)
          if (hit != null) hit.key: hit.value,
      };
      final existing = await _keys();
      final slots = classifyMcIdInput(
        ids.text,
        directory: directory,
        academyMcIds: existing.mcIds,
        academyUids: existing.uids,
      );
      if (!mounted) return;
      setState(() {
        lines = applyRosterFields(
          linesFromSlots(slots),
          branchId: widget.branchId,
          branchName: widget.branchName,
        );
        generation += 1;
      });
    } catch (_) {
      _message(
        'Could not look up those MC IDs. Check your connection and try again.',
      );
    } finally {
      if (mounted) setState(() => looking = false);
    }
  }

  void _applyAll() {
    final salaryText = applySalary.text.trim();
    final gradeText = applyGrade.text.trim();
    final branch = branches.where((item) => item.id == applyBranch);
    setState(() {
      lines = applyRosterFields(
        lines,
        branchId: applyBranch.isEmpty ? null : applyBranch,
        branchName: applyBranch.isEmpty || branch.isEmpty
            ? null
            : branch.first.name,
        salary: teachers && salaryText.isNotEmpty
            ? int.tryParse(salaryText) ?? 0
            : null,
        gradeLevel: !teachers && gradeText.isNotEmpty ? gradeText : null,
      );
      generation += 1;
    });
  }

  Future<void> _save() async {
    final savable = [
      for (final line in lines)
        if (canSaveRosterLine(line, teachers: teachers)) line,
    ];
    final skipped = lines.length - savable.length;
    if (savable.isEmpty) {
      _message(
        'Nothing to add. Rows marked not found, duplicate, or already in the academy were skipped.',
      );
      return;
    }
    setState(() => saving = true);
    try {
      final batch = firestore.batch();
      final root = firestore.collection('academies').doc(widget.academyId);
      for (final line in savable) {
        if (teachers) {
          batch.set(
            root.collection('teachers').doc(line.slot.uid),
            teacherRosterWrite(line),
          );
        } else {
          addStudentWithMonthlyFee(
            batch,
            root,
            root.collection('students').doc(line.slot.code),
            studentRosterWrite(line),
          );
        }
      }
      await batch.commit();
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: const Text('Saved'),
          content: Text(
            rosterSaveSummary(added: savable.length, skipped: skipped),
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(dialog),
              child: const Text('OK'),
            ),
          ],
        ),
      );
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      _message('Could not save. Check your connection and try again.');
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final colors = AppPalette.of(context);
    return PinnedLogoPage(
      showFooter: false,
      children: [
        Text('Magic create', style: text.headlineSmall),
        const SizedBox(height: 4),
        Text(
          'Paste several MC IDs, separated by commas, spaces, or new lines.',
          style: text.bodyMedium?.copyWith(color: colors.muted),
        ),
        const SizedBox(height: 12),
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: true, label: Text('Teachers')),
            ButtonSegment(value: false, label: Text('Students')),
          ],
          selected: {teachers},
          onSelectionChanged: looking || saving
              ? null
              : (value) => setState(() {
                  teachers = value.first;
                  lines = const [];
                }),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: ids,
          minLines: 3,
          maxLines: 6,
          decoration: const InputDecoration(
            prefixIcon: Icon(AppIcons.memberId),
            labelText: 'MC IDs',
            alignLabelWithHint: true,
          ),
        ),
        const SizedBox(height: 8),
        FilledButton(
          onPressed: looking || saving ? null : _lookup,
          child: Text(looking ? 'Looking up…' : 'Look up'),
        ),
        if (lines.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text('Preview', style: text.titleMedium),
          const SizedBox(height: 8),
          _ApplyBar(
            teachers: teachers,
            branches: branches,
            branchId: applyBranch,
            salary: applySalary,
            grade: applyGrade,
            onBranch: (value) => setState(() => applyBranch = value),
            onApply: lines.any((line) => line.slot.status == McIdStatus.found)
                ? _applyAll
                : null,
          ),
          const SizedBox(height: 8),
          _RosterTable(
            key: ValueKey('$teachers-$generation'),
            teachers: teachers,
            lines: lines,
            branches: branches,
            batches: batches,
            onChanged: (index, line) => lines[index] = line,
            onHours: (index) async {
              final next = await showDialog<Map<String, int>>(
                context: context,
                builder: (_) => HoursDialog(hours: lines[index].hours),
              );
              if (next == null) return;
              setState(() {
                lines[index] = lines[index].copyWith(hours: next);
                generation += 1;
              });
            },
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: saving ? null : _save,
            child: Text(saving ? 'Saving…' : 'Save'),
          ),
        ],
      ],
    );
  }
}

class RosterPersonPage extends StatefulWidget {
  const RosterPersonPage({
    super.key,
    required this.academyId,
    required this.teachers,
    this.branchId = '',
    this.branchName = '',
  });

  final String academyId;
  final bool teachers;
  final String branchId;
  final String branchName;

  @override
  State<RosterPersonPage> createState() => _RosterPersonPageState();
}

class _RosterPersonPageState extends State<RosterPersonPage> {
  final mcId = TextEditingController();
  final name = TextEditingController();
  final salary = TextEditingController();
  final grade = TextEditingController();
  final fee = TextEditingController();
  final paid = TextEditingController();
  late String branchId = widget.branchId;
  String batchId = '';
  var period = 'month';
  Map<String, int> hours = const {};
  McIdSlot? slot;
  var looking = false;
  var saving = false;
  List<AcademyBranchChoice> branches = const [];
  List<({String id, String name, String teacherUid})> batches = const [];

  @override
  void initState() {
    super.initState();
    _loadPlaces();
  }

  @override
  void dispose() {
    mcId.dispose();
    name.dispose();
    salary.dispose();
    grade.dispose();
    fee.dispose();
    paid.dispose();
    super.dispose();
  }

  Future<void> _loadPlaces() async {
    try {
      final places = await firestore
          .collection('academies')
          .doc(widget.academyId)
          .collection('branches')
          .get();
      final groups = await firestore
          .collection('academies')
          .doc(widget.academyId)
          .collection('batches')
          .get();
      if (!mounted) return;
      setState(() {
        branches = [
          for (final doc in places.docs)
            AcademyBranchChoice(
              id: doc.id,
              name: (doc.data()['name'] ?? 'Branch').toString(),
            ),
        ];
        if (branchId.isNotEmpty &&
            branches.every((item) => item.id != branchId)) {
          branches = [
            AcademyBranchChoice(
              id: branchId,
              name: widget.branchName.isEmpty ? 'Branch' : widget.branchName,
            ),
            ...branches,
          ];
        }
        batches = [
          for (final doc in groups.docs)
            (
              id: doc.id,
              name: (doc.data()['name'] ?? 'Batch').toString(),
              teacherUid: (doc.data()['teacherUid'] ?? '').toString(),
            ),
        ];
      });
    } catch (_) {
      _message('Could not load branches. Check your connection and try again.');
    }
  }

  void _message(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  RosterLine _line() {
    final current =
        slot ??
        McIdSlot(
          code: mcId.text.trim().toUpperCase(),
          status: McIdStatus.notFound,
        );
    final branch = branches.where((item) => item.id == branchId);
    final batch = batches.where((item) => item.id == batchId);
    return RosterLine(
      slot: current,
      name: name.text,
      branchId: branchId,
      branchName: branch.isEmpty
          ? (branchId == widget.branchId ? widget.branchName : '')
          : branch.first.name,
      salary: int.tryParse(salary.text.trim()) ?? 0,
      hours: hours,
      batchId: batch.isEmpty ? '' : batch.first.id,
      batchTeacherUid: batch.isEmpty ? '' : batch.first.teacherUid,
      gradeLevel: grade.text,
      fee: int.tryParse(fee.text.trim()) ?? 0,
      feePeriod: period,
      amountPaid: int.tryParse(paid.text.trim()) ?? 0,
    );
  }

  Future<void> _lookup() async {
    final code = mcId.text.trim();
    if (code.isEmpty) {
      setState(
        () => slot = const McIdSlot(code: '', status: McIdStatus.notFound),
      );
      return;
    }
    setState(() => looking = true);
    try {
      final hits = <String, MemberHit>{};
      final normalized = code.toUpperCase();
      if (mcIdLookup.hasMatch(normalized)) {
        final person = await masterByMemberId(normalized);
        if (person != null) {
          hits[normalized] = MemberHit(name: person.name, uid: person.id);
        }
      }
      final snap = await firestore
          .collection('academies')
          .doc(widget.academyId)
          .collection(widget.teachers ? 'teachers' : 'students')
          .get();
      final existing = rosterKeysFromDocs([
        for (final doc in snap.docs) {...doc.data(), 'id': doc.id},
      ], teachers: widget.teachers);
      final slots = classifyMcIdInput(
        code,
        directory: hits,
        academyMcIds: existing.mcIds,
        academyUids: existing.uids,
      );
      if (!mounted) return;
      setState(() {
        slot = slots.isEmpty
            ? const McIdSlot(code: '', status: McIdStatus.notFound)
            : slots.first;
        if (slot!.name.isNotEmpty) name.text = slot!.name;
      });
    } catch (_) {
      _message(
        'Could not look up that MC ID. Check your connection and try again.',
      );
    } finally {
      if (mounted) setState(() => looking = false);
    }
  }

  Future<void> _save() async {
    if (slot == null) await _lookup();
    if (!mounted) return;
    final line = _line();
    final asTeacher =
        widget.teachers &&
        (canSaveRosterLine(line, teachers: true) || canSaveNamedPerson(line));
    final asStudent =
        !widget.teachers &&
        (canSaveRosterLine(line, teachers: false) || canSaveNamedStudent(line));
    if (!asTeacher && !asStudent) {
      _message(
        widget.teachers
            ? 'Enter a name without an MC ID, or look up a registered teacher.'
            : 'Enter a name, or an MC ID that is not already a learner here.',
      );
      return;
    }
    setState(() => saving = true);
    try {
      final root = firestore.collection('academies').doc(widget.academyId);
      if (asTeacher) {
        final teacher = root.collection('teachers');
        final ref = line.slot.uid.isEmpty
            ? teacher.doc()
            : teacher.doc(line.slot.uid);
        await ref.set(teacherRosterWrite(line));
      } else {
        final student = canSaveRosterLine(line, teachers: false)
            ? root.collection('students').doc(line.slot.code)
            : root.collection('students').doc();
        final batch = firestore.batch();
        addStudentWithMonthlyFee(
          batch,
          root,
          student,
          studentRosterWrite(line),
        );
        await batch.commit();
      }
      if (!mounted) return;
      _message('Added 1 person.');
      Navigator.of(context).pop();
    } catch (_) {
      _message(
        'Could not add this person. Check your connection and try again.',
      );
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final colors = AppPalette.of(context);
    final branchIds = branches.map((item) => item.id).toSet();
    final selectedBranch = branchIds.contains(branchId) ? branchId : '';
    final batchIds = batches.map((item) => item.id).toSet();
    final selectedBatch = batchIds.contains(batchId) ? batchId : '';
    return PinnedLogoPage(
      showFooter: false,
      children: [
        Text(
          widget.teachers ? 'Add teacher' : 'Add student',
          style: text.headlineSmall,
        ),
        if (widget.branchName.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              widget.branchName,
              style: text.bodyMedium?.copyWith(color: colors.muted),
            ),
          ),
        const SizedBox(height: 12),
        TextField(
          controller: mcId,
          decoration: const InputDecoration(
            prefixIcon: Icon(AppIcons.memberId),
            labelText: 'MC ID (optional)',
            helperText: 'Leave blank to add a person by name without a login.',
            helperMaxLines: 2,
          ),
          onChanged: (_) {
            if (slot != null) setState(() => slot = null);
          },
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: looking || saving ? null : _lookup,
          child: Text(looking ? 'Looking up…' : 'Look up'),
        ),
        if (slot != null) ...[
          const SizedBox(height: 8),
          Text(mcIdStatusLabel(slot!.status)),
        ],
        const SizedBox(height: 8),
        TextField(
          controller: name,
          decoration: const InputDecoration(
            prefixIcon: Icon(AppIcons.profile),
            labelText: 'Name',
          ),
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          key: ValueKey('person-branch-$selectedBranch-${branches.length}'),
          initialValue: selectedBranch,
          decoration: const InputDecoration(labelText: 'Branch'),
          items: [
            const DropdownMenuItem(value: '', child: Text('No branch')),
            for (final branch in branches)
              DropdownMenuItem(value: branch.id, child: Text(branch.name)),
          ],
          onChanged: (value) => setState(() => branchId = value ?? ''),
        ),
        if (widget.teachers) ...[
          const SizedBox(height: 8),
          TextField(
            controller: salary,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              prefixIcon: Icon(AppIcons.salary),
              labelText: 'Monthly salary (₹)',
            ),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: () async {
              final next = await showDialog<Map<String, int>>(
                context: context,
                builder: (_) => HoursDialog(hours: hours),
              );
              if (next == null) return;
              setState(() => hours = next);
            },
            child: Text(scheduleSummary(hours)),
          ),
        ] else ...[
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            initialValue: selectedBatch,
            decoration: const InputDecoration(labelText: 'Batch'),
            items: [
              const DropdownMenuItem(value: '', child: Text('No batch')),
              for (final batch in batches)
                DropdownMenuItem(value: batch.id, child: Text(batch.name)),
            ],
            onChanged: (value) => setState(() => batchId = value ?? ''),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: grade,
            decoration: const InputDecoration(labelText: 'Grade level'),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: fee,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              prefixIcon: Icon(AppIcons.fees),
              labelText: 'Fee amount (₹)',
            ),
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            initialValue: period == 'course' ? 'course' : 'month',
            decoration: const InputDecoration(labelText: 'Fee'),
            items: const [
              DropdownMenuItem(value: 'month', child: Text('Per month')),
              DropdownMenuItem(
                value: 'course',
                child: Text('One-time course fee'),
              ),
            ],
            onChanged: (value) => setState(() => period = value ?? 'month'),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: paid,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Amount paid (₹)',
              helperText: 'Monthly fees are recorded for the current month.',
            ),
          ),
        ],
        const SizedBox(height: 16),
        FilledButton(
          onPressed: looking || saving ? null : _save,
          child: Text(saving ? 'Saving…' : 'Save'),
        ),
      ],
    );
  }
}

class _ApplyBar extends StatelessWidget {
  const _ApplyBar({
    required this.teachers,
    required this.branches,
    required this.branchId,
    required this.salary,
    required this.grade,
    required this.onBranch,
    required this.onApply,
  });

  final bool teachers;
  final List<AcademyBranchChoice> branches;
  final String branchId;
  final TextEditingController salary;
  final TextEditingController grade;
  final ValueChanged<String> onBranch;
  final VoidCallback? onApply;

  @override
  Widget build(BuildContext context) {
    final colors = AppPalette.of(context);
    final ids = branches.map((item) => item.id).toSet();
    final selected = ids.contains(branchId) ? branchId : '';
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.accentSoft,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              teachers
                  ? 'Apply branch and salary to every found teacher.'
                  : 'Apply branch and grade to every found student.',
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              initialValue: selected,
              decoration: const InputDecoration(labelText: 'Branch'),
              items: [
                const DropdownMenuItem(value: '', child: Text('No branch')),
                for (final branch in branches)
                  DropdownMenuItem(value: branch.id, child: Text(branch.name)),
              ],
              onChanged: (value) => onBranch(value ?? ''),
            ),
            const SizedBox(height: 8),
            if (teachers)
              TextField(
                controller: salary,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  prefixIcon: Icon(AppIcons.salary),
                  labelText: 'Monthly salary (₹)',
                ),
              )
            else
              TextField(
                controller: grade,
                decoration: const InputDecoration(labelText: 'Grade level'),
              ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: onApply,
              child: const Text('Apply to all'),
            ),
          ],
        ),
      ),
    );
  }
}

class _RosterTable extends StatelessWidget {
  const _RosterTable({
    super.key,
    required this.teachers,
    required this.lines,
    required this.branches,
    required this.batches,
    required this.onChanged,
    required this.onHours,
  });

  final bool teachers;
  final List<RosterLine> lines;
  final List<AcademyBranchChoice> branches;
  final List<({String id, String name, String teacherUid})> batches;
  final void Function(int index, RosterLine line) onChanged;
  final void Function(int index) onHours;

  @override
  Widget build(BuildContext context) {
    final colors = AppPalette.of(context);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        headingRowColor: WidgetStatePropertyAll(colors.accentSoft),
        dataRowMinHeight: 88,
        dataRowMaxHeight: 148,
        columns: [
          const DataColumn(label: Text('MC ID')),
          const DataColumn(label: Text('Name')),
          const DataColumn(label: Text('Status')),
          const DataColumn(label: Text('Branch')),
          if (teachers) const DataColumn(label: Text('Salary')),
          if (teachers) const DataColumn(label: Text('Hours')),
          if (!teachers) const DataColumn(label: Text('Batch')),
          if (!teachers) const DataColumn(label: Text('Grade')),
          if (!teachers) const DataColumn(label: Text('Fee')),
          if (!teachers) const DataColumn(label: Text('Paid')),
        ],
        rows: [
          for (var index = 0; index < lines.length; index++)
            _row(context, index, lines[index]),
        ],
      ),
    );
  }

  DataRow _row(BuildContext context, int index, RosterLine line) {
    final colors = AppPalette.of(context);
    final editable = line.slot.status == McIdStatus.found;
    final branchIds = branches.map((item) => item.id).toSet();
    final selectedBranch = branchIds.contains(line.branchId)
        ? line.branchId
        : '';
    final batchIds = batches.map((item) => item.id).toSet();
    final selectedBatch = batchIds.contains(line.batchId) ? line.batchId : '';
    Color statusColor() => switch (line.slot.status) {
      McIdStatus.found => colors.physicalWell,
      McIdStatus.notFound => colors.eventWell,
      McIdStatus.duplicate => colors.competitionWell,
      McIdStatus.alreadyInAcademy => colors.accentSoft,
    };
    return DataRow(
      cells: [
        DataCell(Text(line.slot.code)),
        DataCell(
          SizedBox(
            width: 140,
            child: TextFormField(
              initialValue: line.name,
              enabled: editable,
              decoration: const InputDecoration(isDense: true),
              onChanged: (value) =>
                  onChanged(index, lines[index].copyWith(name: value)),
            ),
          ),
        ),
        DataCell(
          DecoratedBox(
            decoration: BoxDecoration(
              color: statusColor(),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: Text(mcIdStatusLabel(line.slot.status)),
            ),
          ),
        ),
        DataCell(
          SizedBox(
            width: 140,
            child: DropdownButtonFormField<String>(
              initialValue: selectedBranch,
              items: [
                const DropdownMenuItem(value: '', child: Text('No branch')),
                for (final branch in branches)
                  DropdownMenuItem(value: branch.id, child: Text(branch.name)),
              ],
              onChanged: editable
                  ? (value) {
                      final id = value ?? '';
                      final match = branches.where((item) => item.id == id);
                      onChanged(
                        index,
                        lines[index].copyWith(
                          branchId: id,
                          branchName: match.isEmpty ? '' : match.first.name,
                        ),
                      );
                    }
                  : null,
            ),
          ),
        ),
        if (teachers)
          DataCell(
            SizedBox(
              width: 90,
              child: TextFormField(
                initialValue: line.salary == 0 ? '' : '${line.salary}',
                enabled: editable,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(isDense: true),
                onChanged: (value) => onChanged(
                  index,
                  lines[index].copyWith(
                    salary: int.tryParse(value.trim()) ?? 0,
                  ),
                ),
              ),
            ),
          ),
        if (teachers)
          DataCell(
            TextButton(
              onPressed: editable ? () => onHours(index) : null,
              child: Text(scheduleSummary(line.hours)),
            ),
          ),
        if (!teachers)
          DataCell(
            SizedBox(
              width: 140,
              child: DropdownButtonFormField<String>(
                initialValue: selectedBatch,
                items: [
                  const DropdownMenuItem(value: '', child: Text('No batch')),
                  for (final batch in batches)
                    DropdownMenuItem(value: batch.id, child: Text(batch.name)),
                ],
                onChanged: editable
                    ? (value) {
                        final id = value ?? '';
                        final match = batches.where((item) => item.id == id);
                        onChanged(
                          index,
                          lines[index].copyWith(
                            batchId: id,
                            batchTeacherUid: match.isEmpty
                                ? ''
                                : match.first.teacherUid,
                          ),
                        );
                      }
                    : null,
              ),
            ),
          ),
        if (!teachers)
          DataCell(
            SizedBox(
              width: 110,
              child: TextFormField(
                initialValue: line.gradeLevel,
                enabled: editable,
                decoration: const InputDecoration(isDense: true),
                onChanged: (value) =>
                    onChanged(index, lines[index].copyWith(gradeLevel: value)),
              ),
            ),
          ),
        if (!teachers)
          DataCell(
            SizedBox(
              width: 120,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  TextFormField(
                    initialValue: line.fee == 0 ? '' : '${line.fee}',
                    enabled: editable,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      isDense: true,
                      labelText: '₹',
                    ),
                    onChanged: (value) => onChanged(
                      index,
                      lines[index].copyWith(
                        fee: int.tryParse(value.trim()) ?? 0,
                      ),
                    ),
                  ),
                  DropdownButtonFormField<String>(
                    initialValue: line.feePeriod == 'course'
                        ? 'course'
                        : 'month',
                    items: const [
                      DropdownMenuItem(value: 'month', child: Text('Monthly')),
                      DropdownMenuItem(value: 'course', child: Text('Course')),
                    ],
                    onChanged: editable
                        ? (value) => onChanged(
                            index,
                            lines[index].copyWith(feePeriod: value ?? 'month'),
                          )
                        : null,
                  ),
                ],
              ),
            ),
          ),
        if (!teachers)
          DataCell(
            SizedBox(
              width: 80,
              child: TextFormField(
                initialValue: line.amountPaid == 0 ? '' : '${line.amountPaid}',
                enabled: editable,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(isDense: true),
                onChanged: (value) => onChanged(
                  index,
                  lines[index].copyWith(
                    amountPaid: int.tryParse(value.trim()) ?? 0,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class HoursDialog extends StatefulWidget {
  const HoursDialog({super.key, required this.hours});

  final Map<String, int> hours;

  @override
  State<HoursDialog> createState() => _HoursDialogState();
}

class _HoursDialogState extends State<HoursDialog> {
  late Map<String, int> hours = Map<String, int>.from(widget.hours);

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Hours'),
      content: SingleChildScrollView(
        child: WeekHoursEditor(
          hours: hours,
          onChanged: (value) => setState(() => hours = value),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, hours),
          child: const AppActionLabel(icon: AppIcons.save, label: 'Save'),
        ),
      ],
    );
  }
}

Future<void> editAcademyTeacher(
  BuildContext context, {
  required String academyId,
  required String teacherId,
  required Map<String, dynamic> data,
  bool tableRow = false,
}) {
  return showDialog<void>(
    context: context,
    builder: (_) => _EditTeacherDialog(
      academyId: academyId,
      teacherId: teacherId,
      tableRow: tableRow,
      data: data,
    ),
  );
}

class _EditTeacherDialog extends StatefulWidget {
  const _EditTeacherDialog({
    required this.academyId,
    required this.teacherId,
    required this.data,
    this.tableRow = false,
  });

  final String academyId;
  final String teacherId;
  final bool tableRow;
  final Map<String, dynamic> data;

  @override
  State<_EditTeacherDialog> createState() => _EditTeacherDialogState();
}

class _EditTeacherDialogState extends State<_EditTeacherDialog> {
  late final salary = TextEditingController(
    text: '${(widget.data['salaryAmount'] as num?)?.toInt() ?? 0}',
  );
  late String branchId = (widget.data['branchId'] ?? '').toString();
  late Map<String, int> hours = hoursFrom(widget.data['hours']);
  List<AcademyBranchChoice> branches = const [];
  var saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    salary.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final places = await firestore
          .collection('academies')
          .doc(widget.academyId)
          .collection('branches')
          .get();
      if (!mounted) return;
      setState(() {
        branches = [
          for (final doc in places.docs)
            AcademyBranchChoice(
              id: doc.id,
              name: (doc.data()['name'] ?? 'Branch').toString(),
            ),
        ];
      });
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Could not load branches. Check your connection and try again.',
          ),
        ),
      );
    }
  }

  Future<void> _save() async {
    setState(() => saving = true);
    final match = branches.where((item) => item.id == branchId);
    try {
      await firestore
          .collection('academies')
          .doc(widget.academyId)
          .collection(widget.tableRow ? 'teacherRows' : 'teachers')
          .doc(widget.teacherId)
          .update({
            'salaryAmount': int.tryParse(salary.text.trim()) ?? 0,
            'branchId': match.isEmpty ? '' : match.first.id,
            'branchName': match.isEmpty ? '' : match.first.name,
            'hours': hours,
          });
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Could not save the teacher. Check your connection and try again.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ids = branches.map((item) => item.id).toSet();
    final selected = ids.contains(branchId) ? branchId : '';
    final name = (widget.data['name'] ?? 'Teacher').toString();
    return AlertDialog(
      title: Text('Edit $name'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<String>(
              key: ValueKey('edit-teacher-$selected-${branches.length}'),
              initialValue: selected,
              decoration: const InputDecoration(labelText: 'Branch'),
              items: [
                const DropdownMenuItem(value: '', child: Text('No branch')),
                for (final branch in branches)
                  DropdownMenuItem(value: branch.id, child: Text(branch.name)),
              ],
              onChanged: (value) => setState(() => branchId = value ?? ''),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: salary,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                prefixIcon: Icon(AppIcons.salary),
                labelText: 'Monthly salary (₹)',
              ),
            ),
            const SizedBox(height: 8),
            WeekHoursEditor(
              hours: hours,
              onChanged: (value) => setState(() => hours = value),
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
          onPressed: saving ? null : _save,
          child: Text(saving ? 'Saving…' : 'Save'),
        ),
      ],
    );
  }
}

Future<void> editAcademyStudent(
  BuildContext context, {
  required String academyId,
  required String studentId,
  required Map<String, dynamic> data,
}) {
  return showDialog<void>(
    context: context,
    builder: (_) => _EditStudentDialog(
      academyId: academyId,
      studentId: studentId,
      data: data,
    ),
  );
}

class _EditStudentDialog extends StatefulWidget {
  const _EditStudentDialog({
    required this.academyId,
    required this.studentId,
    required this.data,
  });

  final String academyId;
  final String studentId;
  final Map<String, dynamic> data;

  @override
  State<_EditStudentDialog> createState() => _EditStudentDialogState();
}

class _EditStudentDialogState extends State<_EditStudentDialog> {
  late final grade = TextEditingController(
    text: (widget.data['gradeLevel'] ?? '').toString(),
  );
  late final fee = TextEditingController(
    text: '${(widget.data['unitAmount'] as num?)?.toInt() ?? 0}',
  );
  late final paid = TextEditingController(
    text: '${(widget.data['amountPaid'] as num?)?.toInt() ?? 0}',
  );
  late String branchId = (widget.data['branchId'] ?? '').toString();
  late String batchId = (widget.data['batchId'] ?? '').toString();
  late String period = (widget.data['feePeriod'] ?? 'month').toString();
  List<AcademyBranchChoice> branches = const [];
  List<({String id, String name, String teacherUid})> batches = const [];
  var saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    grade.dispose();
    fee.dispose();
    paid.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final places = await firestore
          .collection('academies')
          .doc(widget.academyId)
          .collection('branches')
          .get();
      final groups = await firestore
          .collection('academies')
          .doc(widget.academyId)
          .collection('batches')
          .get();
      if (!mounted) return;
      setState(() {
        branches = [
          for (final doc in places.docs)
            AcademyBranchChoice(
              id: doc.id,
              name: (doc.data()['name'] ?? 'Branch').toString(),
            ),
        ];
        batches = [
          for (final doc in groups.docs)
            (
              id: doc.id,
              name: (doc.data()['name'] ?? 'Batch').toString(),
              teacherUid: (doc.data()['teacherUid'] ?? '').toString(),
            ),
        ];
      });
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Could not load branches. Check your connection and try again.',
          ),
        ),
      );
    }
  }

  Future<void> _save() async {
    setState(() => saving = true);
    final branch = branches.where((item) => item.id == branchId);
    final batch = batches.where((item) => item.id == batchId);
    final level = grade.text.trim();
    try {
      await firestore
          .collection('academies')
          .doc(widget.academyId)
          .collection('students')
          .doc(widget.studentId)
          .update({
            'gradeLevel': level.length > 40 ? level.substring(0, 40) : level,
            'branchId': branch.isEmpty ? '' : branch.first.id,
            'branchName': branch.isEmpty ? '' : branch.first.name,
            'batchId': batch.isEmpty ? '' : batch.first.id,
            'batchTeacherUid': batch.isEmpty ? '' : batch.first.teacherUid,
            'unitAmount': int.tryParse(fee.text.trim()) ?? 0,
            'feePeriod': period == 'course' ? 'course' : 'month',
          });
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Could not save the learner. Check your connection and try again.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final branchIds = branches.map((item) => item.id).toSet();
    final selectedBranch = branchIds.contains(branchId) ? branchId : '';
    final batchIds = batches.map((item) => item.id).toSet();
    final selectedBatch = batchIds.contains(batchId) ? batchId : '';
    final person = (widget.data['name'] ?? 'Learner').toString();
    return AlertDialog(
      title: Text('Edit $person'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<String>(
              key: ValueKey(
                'edit-student-branch-$selectedBranch-${branches.length}',
              ),
              initialValue: selectedBranch,
              decoration: const InputDecoration(labelText: 'Branch'),
              items: [
                const DropdownMenuItem(value: '', child: Text('No branch')),
                for (final branch in branches)
                  DropdownMenuItem(value: branch.id, child: Text(branch.name)),
              ],
              onChanged: (value) => setState(() => branchId = value ?? ''),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              key: ValueKey(
                'edit-student-batch-$selectedBatch-${batches.length}',
              ),
              initialValue: selectedBatch,
              decoration: const InputDecoration(labelText: 'Batch'),
              items: [
                const DropdownMenuItem(value: '', child: Text('No batch')),
                for (final batch in batches)
                  DropdownMenuItem(value: batch.id, child: Text(batch.name)),
              ],
              onChanged: (value) => setState(() => batchId = value ?? ''),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: grade,
              decoration: const InputDecoration(labelText: 'Grade level'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: fee,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                prefixIcon: Icon(AppIcons.fees),
                labelText: 'Fee amount (₹)',
              ),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              initialValue: period == 'course' ? 'course' : 'month',
              decoration: const InputDecoration(labelText: 'Fee'),
              items: const [
                DropdownMenuItem(value: 'month', child: Text('Per month')),
                DropdownMenuItem(
                  value: 'course',
                  child: Text('One-time course fee'),
                ),
              ],
              onChanged: (value) => setState(() => period = value ?? 'month'),
            ),
            const SizedBox(height: 8),
            const Text(
              'Record payments from Monthly learner fees at branch level.',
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
          onPressed: saving ? null : _save,
          child: Text(saving ? 'Saving…' : 'Save'),
        ),
      ],
    );
  }
}
