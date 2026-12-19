import 'app_icons.dart';

import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import 'firestore_database.dart';
import 'academy_fees.dart';

String exportMonth(DateTime value) =>
    '${value.year}-${value.month.toString().padLeft(2, '0')}';

List<String> exportMonths(DateTime end, int count) => [
  for (var i = count - 1; i >= 0; i--)
    exportMonth(DateTime(end.year, end.month - i)),
];

Object? _exportValue(Object? value) {
  if (value is Timestamp) return value.toDate().toUtc().toIso8601String();
  if (value is DocumentReference) return value.path;
  if (value is GeoPoint) return '${value.latitude}, ${value.longitude}';
  if (value is Map) {
    return {
      for (final entry in value.entries)
        entry.key.toString(): _exportValue(entry.value),
    };
  }
  if (value is Iterable) return value.map(_exportValue).toList();
  return value;
}

// Inline strings keep user-entered text (including = prefixes) out of formulas.
String _xml(Object? value) => value
    .toString()
    .replaceAll(RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F]'), '')
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;')
    .replaceAll("'", '&apos;');

String _column(int index) {
  var name = '';
  for (var n = index + 1; n > 0; n = (n - 1) ~/ 26) {
    name = String.fromCharCode(65 + (n - 1) % 26) + name;
  }
  return name;
}

/// A real OOXML workbook, with one worksheet per record group.
Uint8List academyWorkbook(Map<String, List<Map<String, dynamic>>> sheets) {
  final zip = Archive();
  void add(String path, String content) =>
      zip.addFile(ArchiveFile.string(path, content));
  const ns = 'http://schemas.openxmlformats.org/spreadsheetml/2006/main';
  const rel =
      'http://schemas.openxmlformats.org/officeDocument/2006/relationships';
  add(
    '_rels/.rels',
    '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="$rel/officeDocument" Target="xl/workbook.xml"/></Relationships>',
  );
  final workbook = StringBuffer(
    '<workbook xmlns="$ns" xmlns:r="$rel"><sheets>',
  );
  final relations = StringBuffer(
    '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">',
  );
  final types = StringBuffer(
    '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>',
  );
  var sheetId = 0;
  for (final sheet in sheets.entries) {
    sheetId++;
    workbook.write(
      '<sheet name="${_xml(sheet.key)}" sheetId="$sheetId" r:id="rId$sheetId"/>',
    );
    relations.write(
      '<Relationship Id="rId$sheetId" Type="$rel/worksheet" Target="worksheets/sheet$sheetId.xml"/>',
    );
    types.write(
      '<Override PartName="/xl/worksheets/sheet$sheetId.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>',
    );
    final headers = <String>{for (final row in sheet.value) ...row.keys}
        .toList();
    if (headers.isEmpty) headers.add('No records');
    final rows = <List<Object?>>[
      headers,
      for (final row in sheet.value) [for (final key in headers) row[key]],
    ];
    final xml = StringBuffer(
      '<worksheet xmlns="$ns"><sheetViews><sheetView workbookViewId="0"><pane ySplit="1" topLeftCell="A2" state="frozen"/></sheetView></sheetViews><sheetData>',
    );
    for (var r = 0; r < rows.length; r++) {
      xml.write('<row r="${r + 1}">');
      for (var c = 0; c < rows[r].length; c++) {
        final value = _exportValue(rows[r][c]);
        final address = '${_column(c)}${r + 1}';
        if (value is num && value.isFinite) {
          xml.write('<c r="$address"><v>$value</v></c>');
        } else {
          final text = value == null
              ? ''
              : value is Map || value is List
              ? jsonEncode(value)
              : value.toString();
          xml.write(
            '<c r="$address" t="inlineStr"><is><t xml:space="preserve">${_xml(text)}</t></is></c>',
          );
        }
      }
      xml.write('</row>');
    }
    xml.write('</sheetData></worksheet>');
    add('xl/worksheets/sheet$sheetId.xml', xml.toString());
  }
  add('xl/workbook.xml', '$workbook</sheets></workbook>');
  add('xl/_rels/workbook.xml.rels', '$relations</Relationships>');
  add('[Content_Types].xml', '$types</Types>');
  return ZipEncoder().encodeBytes(zip);
}

Map<String, dynamic> _record(DocumentSnapshot<Map<String, dynamic>> doc) => {
  'recordId': doc.id,
  for (final entry in (doc.data() ?? {}).entries)
    if (!const {'image_base64', 'data', 'imageData'}.contains(entry.key))
      entry.key: entry.value,
};

Future<Map<String, List<Map<String, dynamic>>>> loadAcademyExport(
  String academyId,
  List<String> months,
) async {
  final root = firestore.collection('academies').doc(academyId);
  // Server reads prevent an offline cache from appearing to be a full export.
  const server = GetOptions(source: Source.server);
  final academy = await root.get(server);
  if (!academy.exists) throw StateError('Academy no longer exists');
  final sheets = <String, List<Map<String, dynamic>>>{
    'Academy': [_record(academy)],
  };
  const groups = {
    'Branches': 'branches',
    'Owners': 'owners',
    'Teachers': 'teachers',
    'Teacher table': 'teacherRows',
    'Supervisors and helpers': 'branchStaff',
    'Students': 'students',
    'Batches': 'batches',
  };
  await Future.wait(
    groups.entries.map((group) async {
      final docs = await root.collection(group.value).get(server);
      sheets[group.key] = docs.docs.map(_record).toList();
    }),
  );
  // Query each selected month/date range, rather than downloading all history.
  for (final group in {
    'Salaries': 'salaries',
    'Checkins': 'checkins',
    'Attendance': 'attendancePlaces',
    'Learner monthly fees': 'learnerFees',
  }.entries) {
    final field = group.key == 'Attendance' ? 'date' : 'month';
    final end = DateTime.parse('${months.last}-01');
    final next = exportMonth(DateTime(end.year, end.month + 1));
    final docs = await root
        .collection(group.value)
        .where(field, isGreaterThanOrEqualTo: months.first)
        .where(field, isLessThan: next)
        .get(server);
    sheets[group.key] = docs.docs.map(_record).toList();
  }
  sheets['Classes'] = [];
  sheets['Class learners'] = [];
  sheets['Branch members'] = [];
  for (final branch in sheets['Branches']!) {
    final id = branch['recordId'].toString();
    final ref = root.collection('branches').doc(id);
    final members = await ref.collection('members').get(server);
    sheets['Branch members']!.addAll(
      members.docs.map((doc) => {..._record(doc), 'branchId': id}),
    );
    final classes = await ref.collection('classes').get(server);
    for (final item in classes.docs) {
      sheets['Classes']!.add({..._record(item), 'branchId': id});
      final learners = await item.reference.collection('learners').get(server);
      sheets['Class learners']!.addAll(
        learners.docs.map(
          (doc) => {..._record(doc), 'branchId': id, 'classId': item.id},
        ),
      );
    }
  }
  num amount(Map<String, dynamic> row, String field) =>
      row[field] is num ? row[field] as num : 0;
  final students = sheets['Students']!;
  sheets['Fee balances'] = [];
  num feeTotal = 0, feePaid = 0, feePending = 0;
  for (final row in students) {
    final total = studentBilledTotal(row);
    final paid = amount(row, 'amountPaid');
    feeTotal += total;
    feePaid += paid;
    feePending += (total - paid).clamp(0, double.infinity);
    sheets['Fee balances']!.add({
      'recordId': row['recordId'],
      'name': row['name'],
      'mcId': row['mcId'],
      'branchId': row['branchId'],
      'Fees billed to date': total,
      'Fees paid to date': paid,
      'Fees pending': (total - paid).clamp(0, double.infinity),
    });
  }
  sheets['Monthly finance'] = [
    for (final month in months)
      {
        'Month': month,
        'Learner fees billed': sheets['Learner monthly fees']!
            .where((row) => row['month'] == month)
            .fold<num>(0, (total, row) => total + amount(row, 'billed')),
        'Learner fees paid': sheets['Learner monthly fees']!
            .where((row) => row['month'] == month)
            .fold<num>(0, (total, row) => total + amount(row, 'paid')),
        'Learner fees pending': sheets['Learner monthly fees']!
            .where((row) => row['month'] == month)
            .fold<num>(
              0,
              (total, row) =>
                  total +
                  (amount(row, 'billed') - amount(row, 'paid')).clamp(
                    0,
                    double.infinity,
                  ),
            ),
        'Recorded salary total': sheets['Salaries']!
            .where((row) => row['month'] == month)
            .fold<num>(0, (total, row) => total + amount(row, 'total')),
        'Recorded salary paid': sheets['Salaries']!
            .where((row) => row['month'] == month)
            .fold<num>(0, (total, row) => total + amount(row, 'paid')),
      },
  ];
  return {
    'Read me': [
      {'Detail': 'Exported at', 'Value': DateTime.now().toIso8601String()},
      {'Detail': 'Selected months', 'Value': months.join(', ')},
      {
        'Detail': 'Period records',
        'Value': 'Salaries, learner monthly fees, checkins and attendance are limited to selected months. Missing records do not mean nothing was due.',
      },
      {
        'Detail': 'Current snapshot',
        'Value': 'All other sheets contain current records, not historical snapshots. Teacher table and Teachers may describe the same person; do not sum them together.',
      },
      {
        'Detail': 'Finance limitation',
        'Value': 'Monthly learner fees include explicitly recorded months only. Earlier cumulative balances remain unallocated. Expenses and profit are not tracked. Monthly fees retain deleted learners; current student totals cover enrolled students only.',
      },
      {'Detail': 'Current student fees billed', 'Value': feeTotal},
      {'Detail': 'Current student fees paid', 'Value': feePaid},
      {'Detail': 'Current student fees pending', 'Value': feePending},
    ],
    ...sheets,
  };
}

class AcademyExportButton extends StatefulWidget {
  const AcademyExportButton({super.key, required this.academyId});
  final String academyId;
  @override
  State<AcademyExportButton> createState() => _AcademyExportButtonState();
}

class _AcademyExportButtonState extends State<AcademyExportButton> {
  bool busy = false;
  Future<void> export() async {
    var end = DateTime.now();
    var count = 1;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, update) => AlertDialog(
          title: const Text('Export Academy to Excel'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Ending month'),
                  subtitle: Text(exportMonth(end)),
                  trailing: const Icon(AppIcons.schedule),
                  onTap: () async {
                    final date = await showDatePicker(
                      context: context,
                      initialDate: end,
                      firstDate: DateTime(2000),
                      lastDate: DateTime.now(),
                    );
                    if (date != null) update(() => end = date);
                  },
                ),
                DropdownButtonFormField<int>(
                  initialValue: count,
                  decoration: const InputDecoration(
                    labelText: 'Number of months',
                  ),
                  items: [
                    for (var i = 1; i <= 12; i++)
                      DropdownMenuItem(
                        value: i,
                        child: Text(i == 1 ? 'One month' : 'Last $i months'),
                      ),
                  ],
                  onChanged: (value) => update(() => count = value ?? 1),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Includes monthly salaries and attendance, plus current academy records and fee balances.',
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const AppActionLabel(
                icon: AppIcons.download,
                label: 'Export',
              ),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !mounted) return;
    final render = context.findRenderObject() as RenderBox?;
    final origin = render == null
        ? null
        : render.localToGlobal(Offset.zero) & render.size;
    setState(() => busy = true);
    try {
      final months = exportMonths(end, count);
      final sheets = await loadAcademyExport(widget.academyId, months);
      final bytes = academyWorkbook(sheets);
      if (!mounted) return;
      final filename = 'academy_${months.first}_${months.last}.xlsx';
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(
              bytes,
              mimeType: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
              name: filename,
            ),
          ],
          fileNameOverrides: [filename],
          sharePositionOrigin: origin,
        ),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Could not export Academy. Check your connection and owner access. $error',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    onPressed: busy ? null : export,
    icon: busy
        ? const SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : const Icon(AppIcons.download),
    label: Text(busy ? 'Exporting…' : 'Export Excel'),
  );
}
