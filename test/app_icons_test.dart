import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:master_class_mc/app_icons.dart';
import 'package:master_class_mc/app_surfaces.dart';
import 'package:master_class_mc/app_theme.dart';

void main() {
  testWidgets(
    'icon actions wrap on small screens and retain taps and accessible labels',
    (tester) async {
      tester.view.physicalSize = const Size(320, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final semantics = tester.ensureSemantics();
      try {
        var tapped = 0;
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light(),
            home: Scaffold(
              appBar: const AppPageBar(title: Text('Academy summary')),
              body: MediaQuery(
                data: const MediaQueryData(textScaler: TextScaler.linear(1.35)),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: const [
                          AppCountPill(
                            icon: AppIcons.teacher,
                            label: 'Teachers: 12',
                            tone: AppIconTone.teal,
                          ),
                          AppCountPill(
                            icon: AppIcons.learners,
                            label: 'Students: 145',
                            tone: AppIconTone.orange,
                          ),
                          AppCountPill(
                            icon: AppIcons.supervisor,
                            label: 'Supervisors: 2',
                            tone: AppIconTone.blue,
                          ),
                          AppCountPill(
                            icon: AppIcons.helper,
                            label: 'Helpers: 3',
                            tone: AppIconTone.gold,
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      FilledButton(
                        onPressed: () => tapped++,
                        child: const AppActionLabel(
                          icon: AppIcons.removePerson,
                          label: 'Delete teacher / learner',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        expect(find.text('Students: 145'), findsOneWidget);
        final button = tester
            .getSemantics(find.byType(FilledButton))
            .getSemanticsData();
        expect(button.label, contains('Delete teacher / learner'));
        await tester.tap(find.byIcon(AppIcons.removePerson));
        expect(tapped, 1);
        expect(tester.takeException(), isNull);
      } finally {
        semantics.dispose();
      }
    },
  );

  testWidgets(
    'page title badges do not remove the title or route back control',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const Scaffold(
                      appBar: AppPageBar(title: Text('Profile')),
                      body: Text('Profile content'),
                    ),
                  ),
                ),
                child: const Text('Open profile'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open profile'));
      await tester.pumpAndSettle();
      expect(find.text('Profile'), findsOneWidget);
      expect(find.byIcon(AppIcons.profile), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.text('Open profile'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
