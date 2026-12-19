import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:master_class_mc/academy_export.dart';

void main() {
  testWidgets(
    'export offers a month and multi-month range before reading data',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: AcademyExportButton(academyId: 'example')),
        ),
      );
      await tester.tap(find.text('Export Excel'));
      await tester.pumpAndSettle();
      expect(find.text('Ending month'), findsOneWidget);
      expect(find.text('One month'), findsOneWidget);
      await tester.tap(find.text('One month'));
      await tester.pumpAndSettle();
      expect(find.text('Last 3 months'), findsOneWidget);
      await tester.tap(find.text('Last 3 months'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.text('Export Academy to Excel'), findsNothing);
    },
  );
  test('month range crosses years and handles short months', () {
    expect(exportMonths(DateTime(2026, 3, 31), 4), [
      '2025-12',
      '2026-01',
      '2026-02',
      '2026-03',
    ]);
    expect(exportMonths(DateTime(2026, 2, 28), 1), ['2026-02']);
  });

  test('workbook preserves records, numeric finance and safe text', () {
    final bytes = academyWorkbook({
      'Academy': [
        {'name': 'Arts & <Music>', 'code': '0001', 'note': '=1+1'},
      ],
      'Finance': [
        {
          'paid': 1500.5,
          'date': Timestamp.fromDate(DateTime.utc(2026, 2, 5)),
          'hours': {'Mon': 2},
        },
      ],
      'Empty': [],
    });
    final files = ZipDecoder().decodeBytes(bytes);
    String read(String path) => utf8.decode(files.findFile(path)!.content);
    expect(read('xl/workbook.xml'), contains('name="Finance"'));
    expect(read('[Content_Types].xml'), contains('/xl/worksheets/sheet3.xml'));
    final academy = read('xl/worksheets/sheet1.xml');
    expect(academy, contains('Arts &amp; &lt;Music&gt;'));
    expect(academy, contains('>0001</t>'));
    expect(academy, contains('>=1+1</t>'));
    expect(academy, isNot(contains('<f>')));
    final finance = read('xl/worksheets/sheet2.xml');
    expect(finance, contains('<v>1500.5</v>'));
    expect(finance, contains('2026-02-05T00:00:00.000'));
    expect(finance, contains('&quot;Mon&quot;:2'));
    expect(read('xl/worksheets/sheet3.xml'), contains('No records'));
  });
}
