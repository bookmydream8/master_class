import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:master_class_mc/app_theme.dart';
import 'package:master_class_mc/category_photos.dart';
import 'package:master_class_mc/home_directory_tabs.dart';
import 'package:master_class_mc/madhura_post.dart';
import 'package:master_class_mc/manage_posts.dart';
import 'package:master_class_mc/nearby_home.dart';
import 'package:master_class_mc/photo_field.dart';
import 'package:master_class_mc/seed/bangalore_demo.dart';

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
  testWidgets('capture home tab screenshots', (tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await _loadShotFonts();
    await _capture(tester);
  }, skip: Platform.environment['HOME_SHOTS'] != '1', timeout: const Timeout(Duration(minutes: 3)));

  testWidgets('capture a paged tab and a thumbnail card', (tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await _loadShotFonts();
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final listings = [
      for (var index = 0; index < 25; index++)
        {
          'id': 'page_$index',
          'listing_type': 'online',
          'type': 'online_class',
          'title': 'Online class ${index + 1}',
          'category': 'music',
          'creatorName': 'Ada',
          'start_date': '2026-12-10',
          'thumb_ref': 'asset:assets/images/guitar.jpg',
          'image_ref': 'asset:assets/images/vocals.jpg',
        },
    ];
    await tester.pumpWidget(
      RepaintBoundary(
        key: const Key('home-shot'),
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: _shotTheme(),
          home: Scaffold(
            body: ListView(
              children: [
                HomeDirectoryTabs(
                  listings: listings,
                  physicalCity: 'Bangalore',
                  eventCity: 'Bangalore',
                  initialTab: 'Online',
                  locate: false,
                  onOpenListing: (_) {},
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    for (var step = 0; step < 4; step++) {
      final scrollable = tester.state<ScrollableState>(
        find.byType(Scrollable).first,
      );
      scrollable.position.jumpTo(scrollable.position.maxScrollExtent);
      await tester.pump();
    }
    await tester.ensureVisible(find.text('Online class 21'));
    await tester.pump();
    expect(find.text('Online class 21'), findsOneWidget);
    expect(find.text('Online class 1'), findsOneWidget);
    final context = tester.element(find.byType(MaterialApp));
    await tester.runAsync(() async {
      await precacheImage(
        const AssetImage('assets/images/guitar.jpg'),
        context,
      );
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pump();
    expect(find.text('Online class 1'), findsOneWidget);
    final element = tester.element(find.byKey(const Key('home-shot')));
    var renderObject = element.renderObject!;
    while (!renderObject.isRepaintBoundary) {
      renderObject = renderObject.parent!;
    }
    final image = (renderObject as RenderRepaintBoundary).toImageSync();
    final bytes = await tester.runAsync(
      () => image.toByteData(format: ui.ImageByteFormat.png),
    );
    final png = bytes!.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes);
    final file = File('docs/screenshots/home-tab-page-two.png');
    file.parent.createSync(recursive: true);
    file.writeAsBytesSync(png, flush: true);
  }, skip: Platform.environment['HOME_SHOTS'] != '1', timeout: const Timeout(Duration(minutes: 2)));

  testWidgets('capture hide-after-start screenshots', (tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await _loadShotFonts();
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    Future<void> save(String name) async {
      await tester.pump();
      final element = tester.element(find.byKey(const Key('home-shot')));
      var renderObject = element.renderObject!;
      while (!renderObject.isRepaintBoundary) {
        renderObject = renderObject.parent!;
      }
      final image = (renderObject as RenderRepaintBoundary).toImageSync();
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

    await tester.pumpWidget(
      RepaintBoundary(
        key: const Key('home-shot'),
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: _shotTheme(),
          home: Scaffold(
            body: MasterClassPostForm(
              listingId: 'shot-online',
              existing: const {
                'listing_type': 'online',
                'title': 'Hindustani vocals',
                'description': 'A first raag',
                'category': 'music',
                'start_date': '2026-12-20',
                'start_time': '18:00',
                'hide_after_start': true,
                'is_free': true,
                'price': 0,
              },
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    for (
      var step = 0;
      step < 12 &&
          find.text('Hide from listing once class starts').evaluate().isEmpty;
      step++
    ) {
      await tester.drag(find.byType(ListView).first, const Offset(0, -500));
      await tester.pump();
    }
    expect(find.text('Hide from listing once class starts'), findsOneWidget);
    await save('post-hide-after-start.png');

    await tester.pumpWidget(
      RepaintBoundary(
        key: const Key('home-shot'),
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: _shotTheme(),
          home: Scaffold(
            body: ListView(
              padding: const EdgeInsets.all(16),
              children: const [
                Text('Your posts'),
                SizedBox(height: 12),
                ManagedListingCard(
                  id: 'hidden-class',
                  data: {
                    'title': 'Private batch',
                    'listing_type': 'online',
                    'hide_after_start': true,
                    'hidden': true,
                    'start_date': '2026-12-20',
                    'start_time': '18:00',
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Hidden'), findsOneWidget);
    await save('manage-hidden-badge.png');

    await tester.pumpWidget(
      RepaintBoundary(
        key: const Key('home-shot'),
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: _shotTheme(),
          home: Scaffold(
            body: ListView(
              children: [
                HomeDirectoryTabs(
                  listings: [
                    {
                      'id': 'started',
                      'listing_type': 'online',
                      'type': 'online_class',
                      'title': 'Morning raag already started',
                      'category': 'music',
                      'creatorName': 'Meera',
                      'start_date': '2026-12-10',
                      'start_time': '09:00',
                      'hide_after_start': true,
                      'thumb_ref': 'asset:assets/images/vocals.jpg',
                    },
                    {
                      'id': 'later',
                      'listing_type': 'online',
                      'type': 'online_class',
                      'title': 'Evening raag still listed',
                      'category': 'music',
                      'creatorName': 'Meera',
                      'start_date': '2026-12-10',
                      'start_time': '18:00',
                      'hide_after_start': true,
                      'thumb_ref': 'asset:assets/images/guitar.jpg',
                    },
                  ],
                  physicalCity: 'Bangalore',
                  eventCity: 'Bangalore',
                  initialTab: 'Online',
                  locate: false,
                  onOpenListing: (_) {},
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Morning raag already started'), findsNothing);
    expect(find.text('Evening raag still listed'), findsOneWidget);
    final context = tester.element(find.byType(MaterialApp));
    await tester.runAsync(
      () => precacheImage(const AssetImage('assets/images/guitar.jpg'), context),
    );
    await tester.pump();
    await save('online-tab-hides-started.png');
  }, skip: Platform.environment['HOME_SHOTS'] != '1', timeout: const Timeout(Duration(minutes: 2)));
}

Future<void> _capture(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final listings = bangaloreDemoListings();
    final academies = sampleNearbyAcademies();

    Future<void> save(String name) async {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 250)),
      );
      await tester.pump();
      final element = tester.element(find.byKey(const Key('home-shot')));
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
          key: const Key('home-shot'),
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: _shotTheme(),
            home: home,
          ),
        ),
      );
      final context = tester.element(find.byType(MaterialApp));
      await tester.runAsync(() async {
        await precacheImage(const AssetImage('logo_jna.png'), context);
        for (final path in categoryPhotoAssets.values) {
          await precacheImage(AssetImage(path), context);
        }
      });
      await tester.pump();
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    Widget pageFor(String tab) => Scaffold(
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          Center(
            child: Image.asset('logo_jna.png', height: 48, fit: BoxFit.contain),
          ),
          const SizedBox(height: 12),
          HomeDirectoryTabs(
            key: ValueKey('warm-$tab'),
            listings: listings,
            physicalCity: 'Bangalore',
            eventCity: 'Bangalore',
            initialTab: tab,
            locate: false,
            previewAcademies: academies,
            onOpenListing: (_) {},
          ),
        ],
      ),
    );
    await show(pageFor('Online'));

    for (final tab in [
      'Online',
      'Demo',
      'Request',
      'Physical',
      'Academy',
      'Events',
    ]) {
      await show(
        Scaffold(
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: [
              Center(
                child: Image.asset('logo_jna.png', height: 48, fit: BoxFit.contain),
              ),
              const SizedBox(height: 12),
              HomeDirectoryTabs(
                key: ValueKey(tab),
                listings: listings,
                physicalCity: 'Bangalore',
                eventCity: 'Bangalore',
                initialTab: tab,
                locate: false,
                previewAcademies: academies,
                onOpenListing: (_) {},
              ),
              const SizedBox(height: 14),
              const SizedBox(
                width: double.infinity,
                height: 2,
                child: ColoredBox(color: Color(0xFF5B36D6)),
              ),
              const SizedBox(height: 16),
              HomeCompetitionsBand(
                listings: listings,
                city: 'Bangalore',
                onOpen: (_) {},
                onViewAll: () {},
              ),
            ],
          ),
        ),
      );
      await save('home-tab-${tab.toLowerCase()}.png');
    }

    await show(
      NearbyAcademiesPage(
        places: academies,
        city: 'Bangalore',
        origin: const GeoPointKm(12.9716, 77.5946),
      ),
    );
    await save('nearby-academies.png');

    Future<void> form(String title, String blurb, Uint8List bytes, String file) async {
      await show(
        Scaffold(
          body: ListView(
            padding: const EdgeInsets.fromLTRB(18, 24, 18, 24),
            children: [
              Text(title, style: _shotTheme().textTheme.headlineSmall),
              const SizedBox(height: 8),
              Text(blurb),
              const SizedBox(height: 16),
              PhotoPickerField(
                key: ValueKey(title),
                initialBytes: bytes,
                onChanged: (_) {},
              ),
            ],
          ),
        ),
      );
      await save(file);
    }

    final classPhoto = File('assets/images/vocals.jpg').readAsBytesSync();
    final eventPhoto = File('assets/images/dance.jpg').readAsBytesSync();
    final academyPhoto = File('assets/images/academy.jpg').readAsBytesSync();
    await form(
      'Post a class',
      'Camera or gallery. The photo is compressed before it is saved.',
      classPhoto,
      'post-photo-preview.png',
    );
    await form(
      'Post an event',
      'Add a photo for this event.',
      eventPhoto,
      'event-photo-preview.png',
    );
    await form(
      'Create academy',
      'This photo shows on academy cards and nearby posters.',
      academyPhoto,
      'academy-photo-preview.png',
    );
}
