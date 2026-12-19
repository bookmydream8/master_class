import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:master_class_mc/member_id.dart';
import 'package:master_class_mc/app_theme.dart';

void main() {
  testWidgets('MC ID is visible and copies when tapped', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copied = (call.arguments as Map)['text'] as String;
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    await tester.pumpWidget(MaterialApp(theme: AppTheme.light(), home: const Scaffold(body: McIdBanner(mcId: 'MC100001'))));
    expect(find.text('YOUR MC ID'), findsOneWidget);
    await tester.tap(find.text('MC100001'));
    await tester.pump();
    expect(copied, 'MC100001');
    expect(find.text('MC ID copied'), findsOneWidget);
  });

  testWidgets('compact header ID fits a narrow space', (tester) async {
    await tester.pumpWidget(MaterialApp(theme: AppTheme.light(), home: const Scaffold(body: SizedBox(width: 90,
      child: FittedBox(fit: BoxFit.scaleDown, child: McIdBanner(mcId: 'MC100001', compact: true)),
    ))));
    expect(find.text('MC100001'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
