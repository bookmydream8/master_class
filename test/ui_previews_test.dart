import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:master_class_mc/academy_overview.dart';
import 'package:master_class_mc/academy_staff.dart';
import 'package:master_class_mc/app_footer.dart';
import 'package:master_class_mc/app_icons.dart';
import 'package:master_class_mc/app_surfaces.dart';
import 'package:master_class_mc/app_theme.dart';
import 'package:master_class_mc/category_photos.dart';
import 'package:master_class_mc/home_catalogue.dart';
import 'package:master_class_mc/home_directory_tabs.dart';
import 'package:master_class_mc/learning_quote_line.dart';
import 'package:master_class_mc/language_section.dart';
import 'package:master_class_mc/foreign_languages.dart';
import 'package:master_class_mc/nearby_home.dart';
import 'package:master_class_mc/seed/bangalore_demo.dart';

void main() {
  testWidgets(
    'render visual previews of shared styles and representative screens',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      var theme = AppTheme.light(
        typography: ThemeData(fontFamily: 'UiPreviewSans').textTheme,
      );
      // Local fonts make offline preview rendering readable; device builds retain
      // the app's Plus Jakarta Sans typography through AppTheme.
      final bodyFont = File('C:/Windows/Fonts/segoeui.ttf');
      if (bodyFont.existsSync()) {
        final bytes = ByteData.sublistView(bodyFont.readAsBytesSync());
        final families = {
          'UiPreviewSans',
          for (final style in [
            theme.textTheme.displaySmall,
            theme.textTheme.headlineSmall,
            theme.textTheme.titleLarge,
            theme.textTheme.titleMedium,
            theme.textTheme.titleSmall,
            theme.textTheme.bodyLarge,
            theme.textTheme.bodyMedium,
            theme.textTheme.bodySmall,
            theme.textTheme.labelLarge,
            theme.textTheme.labelMedium,
            theme.textTheme.labelSmall,
          ])
            if (style?.fontFamily != null) style!.fontFamily!,
        };
        for (final family in families) {
          final loader = FontLoader(family)..addFont(Future.value(bytes));
          await loader.load();
        }
        theme = theme.copyWith(
          textTheme: theme.textTheme.apply(fontFamily: 'UiPreviewSans'),
        );
      }
      final iconFont = File(
        'C:/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
      );
      if (iconFont.existsSync()) {
        final loader = FontLoader('MaterialIcons')
          ..addFont(
            Future.value(ByteData.sublistView(iconFont.readAsBytesSync())),
          );
        await loader.load();
      }
      final directory = Directory(
        Platform.environment['UI_PREVIEW_DIR'] ?? '.dart_tool/ui_previews',
      )..createSync(recursive: true);
      final listings = bangaloreDemoListings();

      Future<void> render(String file, Widget page) async {
        await tester.pumpWidget(
          RepaintBoundary(
            key: const Key('ui-preview'),
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: theme,
              home: page,
            ),
          ),
        );
        await tester.pump();
        final context = tester.element(find.byType(Scaffold).first);
        await tester.runAsync(() async {
          for (final asset in {
            'logo_jna.png',
            'assets/images/vocals.jpg',
            'assets/images/guitar.jpg',
            'assets/images/academy.jpg',
            ...categoryPhotoAssets.values,
          }) {
            await precacheImage(AssetImage(asset), context);
          }
        });
        await tester.pump(const Duration(milliseconds: 400));
        expect(tester.takeException(), isNull);
        final boundary = tester.renderObject<RenderRepaintBoundary>(
          find.byKey(const Key('ui-preview')),
        );
        final picture = boundary.toImageSync(pixelRatio: 2);
        await tester.runAsync(() async {
          final data = await picture.toByteData(format: ui.ImageByteFormat.png);
          await File('${directory.path}/$file.png')
              .writeAsBytes(data!.buffer.asUint8List());
        });
        picture.dispose();
      }

      await render(
        'home',
        Scaffold(
          appBar: AppPageBar(
            title: const Text('Master Class'),
            actions: [
              IconButton(onPressed: () {}, icon: const Icon(AppIcons.messages)),
              IconButton(
                onPressed: () {},
                icon: const Icon(AppIcons.notifications),
              ),
            ],
          ),
          bottomNavigationBar: const AppFooter(),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const LearningQuoteLine(animate: false),
              const SizedBox(height: 16),
              AppSectionSurface(
                rich: true,
                padding: const EdgeInsets.all(12),
                child: HomeDirectoryTabs(
                  listings: listings,
                  physicalCity: 'Bangalore',
                  eventCity: 'Bangalore',
                  previewAcademies: sampleNearbyAcademies(),
                  locate: false,
                  onAcademy: () {},
                  onOpenListing: (_) {},
                ),
              ),
            ],
          ),
        ),
      );

      await render(
        'classes',
        Scaffold(
          appBar: const AppPageBar(title: Text('Classes')),
          bottomNavigationBar: const AppFooter(selected: 1),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const TextField(
                decoration: InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: 'Search classes',
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                children: [
                  FilterChip(
                    label: const Text('Online'),
                    selected: true,
                    onSelected: (_) {},
                  ),
                  FilterChip(label: const Text('Physical'), onSelected: (_) {}),
                  FilterChip(label: const Text('City'), onSelected: (_) {}),
                ],
              ),
              const SizedBox(height: 16),
              AppSectionSurface(
                rich: true,
                tint: AppDesign.lemon,
                padding: const EdgeInsets.all(12),
                child: Column(
                  children: [
                    const AppSectionHeader(
                      title: 'Find your next class',
                      subtitle: 'Learn, create and grow together',
                    ),
                    const SizedBox(height: 12),
                    CourseCard(data: listings.first, onTap: () {}),
                  ],
                ),
              ),
            ],
          ),
        ),
      );

      await render(
        'languages',
        Scaffold(
          appBar: const AppPageBar(title: Text('Learn and discover')),
          body: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 12),
            children: [
              AppSectionSurface(
                rich: true,
                tint: const Color(0xFFD9EAF9),
                emphasized: true,
                child: HomeDirectoryTabs(
                  listings: listings,
                  physicalCity: 'Bangalore',
                  eventCity: 'Bangalore',
                  previewAcademies: const [],
                  locate: false,
                  onAcademy: () {},
                  onOpenListing: (_) {},
                ),
              ),
              const SizedBox(height: 14),
              AppSectionSurface(
                rich: true,
                tint: AppDesign.peach,
                child: LanguageSection(listings: listings, onOpen: (_) {}),
              ),
            ],
          ),
        ),
      );

      await render(
        'foreign-languages',
        Scaffold(
          appBar: const AppPageBar(title: Text('Languages')),
          body: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 12),
            children: [
              const LearningQuoteLine(animate: false),
              const SizedBox(height: 14),
              AppSectionSurface(
                rich: true,
                tint: const Color(0xFFE5F2FA),
                child: ForeignLanguageHomeSection(
                  listings: listings,
                  selected: 'English',
                  onSelected: (_) {},
                  onOpen: (_) {},
                  onViewAll: () {},
                ),
              ),
            ],
          ),
        ),
      );

      await render(
        'academies',
        Scaffold(
          appBar: const AppPageBar(title: Text('My Academies')),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              AcademyOverviewCard(
                name: 'Omkar Arts Academy',
                branches: const [
                  AcademyBranchSummary(
                    id: 'north',
                    name: 'North branch',
                    city: 'Bengaluru',
                  ),
                ],
                finance: academyFinanceByBranch(
                  [
                    {'branchId': 'north', 'billed': 12000, 'paid': 9000},
                  ],
                  [
                    {'branchId': 'north', 'total': 8000, 'paid': 6000},
                  ],
                ),
                month: DateTime(2026, 12),
                onUpdate: (_) async {},
                onOpenBranch: (_) {},
                onCreateBranch: () {},
                onOpenAcademy: () {},
                onChooseMonth: () {},
                exportButton: OutlinedButton.icon(
                  onPressed: () {},
                  icon: const Icon(AppIcons.download),
                  label: const Text('Export Excel'),
                ),
              ),
            ],
          ),
        ),
      );

      await render(
        'teachers',
        const TeacherTablePage(
          rows: [
            TeacherRow(
              id: 'teacher',
              mcId: 'MC100001',
              name: 'Meera Rao',
              salaryAmount: 12000,
              branchId: 'north',
              branchName: 'North',
              hours: {'mon': 4, 'wed': 4, 'fri': 4},
            ),
          ],
          checkins: [],
          branches: ['North'],
          month: '2026-12',
        ),
      );
      await tester.pumpWidget(const SizedBox.shrink());
    },
    skip: Platform.environment['UI_PREVIEWS'] != '1',
    timeout: const Timeout(Duration(minutes: 3)),
  );
}
