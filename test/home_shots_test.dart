import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:master_class_mc/app_theme.dart';
import 'package:master_class_mc/catalogue_pages.dart';
import 'package:master_class_mc/home_directory_tabs.dart';
import 'package:master_class_mc/nearby_home.dart';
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
    final thumbs = Directory('/tmp/home-thumbs');
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    server.listen((request) async {
      final name = request.uri.pathSegments.isEmpty
          ? '0.jpg'
          : request.uri.pathSegments.last;
      final file = File('${thumbs.path}/$name');
      final bytes = file.existsSync()
          ? await file.readAsBytes()
          : await File('${thumbs.path}/0.jpg').readAsBytes();
      request.response.headers.contentType = ContentType('image', 'jpeg');
      request.response.add(bytes);
      await request.response.close();
    });
    final base = 'http://127.0.0.1:${server.port}';
    await HttpOverrides.runZoned(
      () async {
        await _capture(tester, base);
      },
      createHttpClient: (context) => _OpenHttp().createHttpClient(context),
    );
  }, skip: Platform.environment['HOME_SHOTS'] != '1', timeout: const Timeout(Duration(minutes: 3)));
}

class _OpenHttp extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    final client = super.createHttpClient(context);
    client.connectionTimeout = const Duration(seconds: 2);
    return client;
  }
}

Future<void> _capture(WidgetTester tester, String base) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final raw = bangaloreDemoListings();
    final listings = [
      for (var index = 0; index < raw.length; index++)
        {...raw[index], 'image_url': '$base/${index % 4}.jpg'},
    ];
    final academies = [
      for (var index = 0; index < sampleNearbyAcademies().length; index++)
        NearbyAcademy(
          id: sampleNearbyAcademies()[index].id,
          name: sampleNearbyAcademies()[index].name,
          branchName: sampleNearbyAcademies()[index].branchName,
          city: sampleNearbyAcademies()[index].city,
          classCount: sampleNearbyAcademies()[index].classCount,
          lat: sampleNearbyAcademies()[index].lat,
          lng: sampleNearbyAcademies()[index].lng,
          rating: sampleNearbyAcademies()[index].rating,
          imageUrl: '$base/${index % 4}.jpg',
        ),
    ];

    Future<void> save(String name) async {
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
      await tester.runAsync(
        () => precacheImage(
          const AssetImage('logo_jna.png'),
          tester.element(find.byType(MaterialApp)),
        ),
      );
      await tester.pump();
      for (var i = 0; i < 6; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 80)),
        );
        await tester.pump();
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
      CompetitionsPage(listings: listings, initialCity: 'Bangalore'),
    );
    await save('competitions-view-all.png');
    await tester.pump(const Duration(seconds: 16));
}
