import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:master_class_mc/app_theme.dart';
import 'package:master_class_mc/learner_table.dart';

ThemeData _shotTheme() {
  const palette = AppPalette.light;
  final base = ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    fontFamily: 'PlusJakartaSans',
    colorScheme: ColorScheme.fromSeed(
      seedColor: const Color(0xFF5B36D6),
      brightness: Brightness.light,
      primary: palette.accent,
      onPrimary: palette.onAccent,
      primaryContainer: palette.accentSoft,
      onPrimaryContainer: palette.onAccentSoft,
      surface: palette.canvas,
      onSurface: palette.ink,
    ),
    scaffoldBackgroundColor: palette.canvas,
    extensions: const [palette],
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(
      bodyColor: palette.ink,
      displayColor: palette.ink,
      fontFamily: 'PlusJakartaSans',
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: palette.card,
      foregroundColor: palette.ink,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: palette.card,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: palette.card,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: palette.line),
      ),
    ),
  );
}

Future<void> _loadShotFonts() async {
  Future<void> load(String family, String path) async {
    final bytes = File(path).readAsBytesSync();
    final loader = FontLoader(family)
      ..addFont(Future.value(ByteData.sublistView(Uint8List.fromList(bytes))));
    await loader.load();
  }

  final home = Platform.environment['HOME'] ?? '';
  await load('PlusJakartaSans', '/tmp/PlusJakartaSans.ttf');
  await load(
    'MaterialIcons',
    '$home/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
  );
}

void main() {
  testWidgets('capture learner table screenshots', (tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await _loadShotFonts();
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    Future<void> save(String name) async {
      await tester.pump();
      final element = tester.element(find.byKey(const Key('learner-shot')));
      var renderObject = element.renderObject!;
      while (!renderObject.isRepaintBoundary) {
        renderObject = renderObject.parent!;
      }
      final boundary = renderObject as RenderRepaintBoundary;
      final image = boundary.toImageSync();
      final bytes = await tester.runAsync(
        () => image.toByteData(format: ui.ImageByteFormat.png),
      );
      final png = bytes!.buffer.asUint8List(
        bytes.offsetInBytes,
        bytes.lengthInBytes,
      );
      final file = File('docs/screenshots/$name');
      file.parent.createSync(recursive: true);
      file.writeAsBytesSync(png, flush: true);
    }

    Future<void> show(Widget home) async {
      await tester.pumpWidget(
        RepaintBoundary(
          key: const Key('learner-shot'),
          child: MaterialApp(theme: _shotTheme(), home: home),
        ),
      );
    }

    await show(
      LearnersMagicScreen(existing: const [], seeds: sampleLearnerSeeds()),
    );
    await tester.runAsync(
      () => precacheImage(
        const AssetImage('logo_jna.png'),
        tester.element(find.byType(LearnersMagicScreen)),
      ),
    );
    await tester.pump();
    await save('learners-magic-create.png');

    await show(
      LearnersTableScreen(tableId: 'preview', preview: sampleLearnerBoard()),
    );
    await save('learners-table.png');

    await tester.tap(find.text('Ananya Rao'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('Edit'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await save('learner-row-edit.png');
    Navigator.of(tester.element(find.byType(LearnerRowForm))).pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    await show(LearnerColumnsScreen(columns: sampleLearnerBoard().columns));
    await tester.pump(const Duration(milliseconds: 100));
    await save('learners-custom-columns.png');

    await tester.tap(find.widgetWithText(FilledButton, 'Add column'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await save('learners-add-column.png');
  }, skip: Platform.environment['LEARNER_SHOTS'] != '1', timeout: const Timeout(Duration(minutes: 2)));
}
