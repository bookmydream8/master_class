import 'app_icons.dart';
import 'app_surfaces.dart';

import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'firestore_database.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'academy_shortcut.dart';
import 'app_footer.dart';
import 'app_theme.dart';
import 'foreign_languages.dart';
import 'class_reminders.dart';
import 'card_thumb.dart';
import 'catalogue_pages.dart';
import 'city_areas.dart';
import 'home_directory_tabs.dart';
import 'home_class_banner.dart';
import 'listing_visibility.dart';
import 'home_catalogue.dart';
import 'home_illustrations.dart';
import 'home_search_page.dart';
import 'profile_photo.dart';
import 'spark_pages.dart';
import 'language_section.dart';
import 'notification_inbox.dart';
import 'wishlist.dart';
import 'masters_page.dart';
import 'member_id.dart';
import 'master_class_app.dart' show showPostSheet;
import 'request_board.dart';
import 'seed/bangalore_demo.dart';
import 'madhura_detail.dart' show MasterClassDetailPage, showMasterClassDetails;
import 'auth_profile.dart' show ProfilePage, requireLogin;
import 'community_posts.dart'
    show CommunityActivity, CommunityDetailPage, openCommunityPost;

const cream = Color(0xFFF7F1E6),
    paper = Color(0xFFFFFCF6),
    ink = Color(0xFF42352B),
    muted = Color(0xFF806F61),
    border = Color(0xFFE6D8C8),
    clay = Color(0xFFB9654A),
    gold = Color(0xFFE8AD42),
    mildBlue = Color(0xFFDDF3F2),
    mildBlueInk = Color(0xFF0B6B73);
const categories = <String, List<String>>{
  'Music': [
    'Flute',
    'Guitar',
    'Tabla',
    'Dance',
    'Sitar',
    'Violin',
    'Veena',
    'Keyboard',
    'Vocal — Carnatic',
    'Vocal — Hindustani',
    'Drums',
    'Mridangam',
  ],
  'Language': [
    'Kannada',
    'Hindi',
    'Tamil',
    'Telugu',
    'Malayalam',
    'Marathi',
    'Bengali',
    'Gujarati',
    'Punjabi',
    'Odia',
    'Assamese',
    'Urdu',
    'Sanskrit',
    'Konkani',
    'English',
  ],
  'Yoga': [
    'Hatha Yoga',
    'Vinyasa Yoga',
    'Pranayama',
    'Yoga for beginners',
    'Yoga therapy',
  ],
  'Meditation': [
    'Mindfulness meditation',
    'Guided meditation',
    'Breath meditation',
    'Stress relief',
    'Sound meditation',
  ],
  'Bhagavat Geeta': [
    'Introduction',
    'Chapter-wise study',
    'Bhakti Yoga',
    'Karma Yoga',
    'Jnana Yoga',
  ],
  'Workshop': [
    'Creative workshop',
    'Career workshop',
    'Skill-building workshop',
    'Weekend workshop',
  ],
  'Arts': [
    'Drawing',
    'Painting',
    'Crafts',
    'Photography',
    'Theatre',
    'Calligraphy',
  ],
  'Adult': [
    'Career development',
    'Financial literacy',
    'Parenting',
    'Wellness',
    'Life skills',
  ],
  'Sports': [
    'Cricket',
    'Football',
    'Badminton',
    'Swimming',
    'Tennis',
    'Basketball',
    'Martial arts',
    'Fitness',
  ],
  'Foreign Languages': [
    'English',
    'Hindi',
    'French',
    'German',
    'Spanish',
    'Japanese',
    'Korean',
    'Mandarin',
    'Mandarin Chinese',
    'Italian',
    'Arabic',
    'Russian',
    'Portuguese',
    'Sanskrit',
  ],
  'Curriculum': [
    'CBSE',
    'ICSE',
    'State Board',
    'IB',
    'Maths',
    'Science',
    'Olympiad',
    'Competitive Exams',
  ],
  'Trading / Stock': [
    'Equities',
    'Options',
    'Futures',
    'Technical Analysis',
    'Mutual Funds',
    'Crypto',
  ],
  'AI Tools': [
    'Prompting',
    'ChatGPT',
    'Image Generation',
    'Automation',
    'Data & Analytics',
    'AI for Business',
  ],
};
const categoryIds = <String, String>{
  'Music': 'music',
  'Language': 'language',
  'Foreign Languages': 'foreign_languages',
  'Yoga': 'yoga',
  'Meditation': 'meditation',
  'Bhagavat Geeta': 'bhagavat_geeta',
  'Workshop': 'workshop',
  'Arts': 'arts',
  'Adult': 'adult',
  'Sports': 'sports',
  'Curriculum': 'curriculum',
  'Trading / Stock': 'trading',
  'Custom': 'custom',
  'AI Tools': 'ai_tools',
};
const cities = <String>[
  'Agra',
  'Ahmedabad',
  'Ajmer',
  'Allahabad',
  'Amritsar',
  'Aurangabad',
  'Bangalore',
  'Bhopal',
  'Bhubaneswar',
  'Chandigarh',
  'Chennai',
  'Coimbatore',
  'Dehradun',
  'Delhi',
  'Faridabad',
  'Ghaziabad',
  'Goa',
  'Gurugram',
  'Guwahati',
  'Gwalior',
  'Hubli',
  'Hyderabad',
  'Indore',
  'Jaipur',
  'Jalandhar',
  'Jammu',
  'Jamshedpur',
  'Kanpur',
  'Kolkata',
  'Kochi',
  'Kozhikode',
  'Lucknow',
  'Ludhiana',
  'Madurai',
  'Mangalore',
  'Meerut',
  'Mumbai',
  'Mysore',
  'Nagpur',
  'Nashik',
  'Noida',
  'Patna',
  'Pune',
  'Raipur',
  'Rajkot',
  'Ranchi',
  'Srinagar',
  'Surat',
  'Thane',
  'Thiruvananthapuram',
  'Udaipur',
  'Vadodara',
  'Varanasi',
  'Vijayawada',
  'Visakhapatnam',
];
const formats = <String, String>{
  'physical': 'Physical class',
  'online': 'Online class',
  'competition': 'Competition',
  'event': 'Event',
  'class_request': 'Class request',
  'demo_poll': 'Demo vote',
};

String listingFormat(Map<String, dynamic> data) =>
    data['listing_kind'] == 'class_request'
    ? 'class_request'
    : data['listing_kind'] == 'demo_poll'
    ? 'demo_poll'
    : switch ((data['listing_type'] ?? data['type'] ?? '').toString()) {
        'offline_class' => 'physical',
        'online_class' => 'online',
        final value => value,
      };
String listingPrice(Map<String, dynamic> data) =>
    data['listing_kind'] == 'class_request'
    ? 'Interest'
    : data['listing_kind'] == 'demo_poll'
    ? 'Vote'
    : data['is_free'] == true ||
          data['priceType'] == 'free' ||
          data['price'] == null
    ? 'Free'
    : '₹${data['price']}';

bool isActiveCommunityListing(Map<String, dynamic> data) {
  if (data['requestClosed'] == true) return false;
  final expiry = data['expires_at'];
  return expiry is! Timestamp || expiry.toDate().isAfter(DateTime.now());
}

class MasterClassBoard extends StatefulWidget {
  const MasterClassBoard({
    super.key,
    this.initialTab = 0,
    this.initialFormat,
    this.showFreshOnStart = true,
    this.previewMcId,
  });

  /// Opens Home, Classes, Community, or Profile. Defaults to Home.
  final int initialTab;

  /// When set, opens Classes on this format (online, physical, competition, event).
  final String? initialFormat;

  /// The "just posted" sheet auto-opens on Home unless this is false.
  final bool showFreshOnStart;

  /// Shown in the header when there is no signed-in profile yet.
  final String? previewMcId;

  @override
  State<MasterClassBoard> createState() => _MasterClassBoardState();
}

class _MasterClassBoardState extends State<MasterClassBoard>
    with WidgetsBindingObserver {
  final search = TextEditingController();
  String? category, focus, spokenLanguage;
  bool freeOnly = false;
  String? _browseFormat;
  String city = 'Bangalore';
  String area = '';
  String savedPhysicalCity = 'Bangalore';
  String _homeDirectoryTab = 'Academy';
  String savedPhysicalArea = '';
  String savedEventCity = 'Bangalore';
  final selectedFormats = <String>{'online'};
  static const _pageSize = 30;
  final _listingDocs = <QueryDocumentSnapshot<Map<String, dynamic>>>[];
  DocumentSnapshot<Map<String, dynamic>>? _lastListing;
  DocumentSnapshot<Map<String, dynamic>>? _lastLegacyListing;
  bool _loadingListings = false;
  bool _loadingMore = false;
  bool _pendingListingReset = false;
  bool _hasMoreListings = true;
  String? _listingError;
  late int _tab;
  String _foreignLanguage = 'English';
  StreamSubscription<User?>? _authSub;
  String memberId = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    AppTabs.go = (index) {
      if (mounted) _selectTab(index);
    };
    final requestedTab = widget.initialTab;
    _tab = requestedTab < 0 ? 0 : (requestedTab > 3 ? 3 : requestedTab);
    final format = widget.initialFormat;
    if (format != null) {
      _tab = 1;
      _browseFormat = format;
      selectedFormats
        ..clear()
        ..add(format);
      if (format != 'online') city = savedPhysicalCity;
      _loadListings(reset: true);
    } else if (_tab == 1) {
      _browseFormat = 'online';
      _loadListings(reset: true);
    } else if (_tab == 0 && widget.showFreshOnStart) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _showFreshPosts());
    }
    _loadPreferredCity();
    _refreshMemberId();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      try {
        if (mounted) offerMissingProfilePhoto(context);
        watchNewClassRequests(city: city);
      } catch (_) {}
    });
    WishlistStore.instance.load();
    try {
      _authSub = FirebaseAuth.instance.authStateChanges().listen((user) {
        if (!mounted) return;
        setState(() => memberId = '');
        if (user != null && !user.isAnonymous) {
          _loadPreferredCity();
          offerMissingProfilePhoto(context);
        }
        _refreshMemberId();
        setState(() {});
      }, onError: (_) {});
    } catch (_) {}
  }

  Future<void> _refreshMemberId() async {
    User? user;
    try {
      user = FirebaseAuth.instance.currentUser;
    } catch (_) {
      user = null;
    }
    if (user == null || user.isAnonymous) {
      final preview = widget.previewMcId ?? '';
      if (mounted) setState(() => memberId = preview);
      return;
    }
    try {
      final id = await ensureMemberId(user);
      if (mounted && FirebaseAuth.instance.currentUser?.uid == user.uid) {
        setState(() => memberId = id);
      }
    } catch (_) {
      final preview = widget.previewMcId ?? '';
      if (mounted && preview.isNotEmpty) setState(() => memberId = preview);
    }
  }

  Future<void> _loadPreferredCity() async {
    User? user;
    try {
      user = FirebaseAuth.instance.currentUser;
    } catch (_) {
      user = null;
    }
    if (user == null) return;
    try {
      final data = (await firestore.collection('profiles').doc(user.uid).get())
          .data();
      final value = (data?['preferredPhysicalCity'] ?? data?['city'] ?? '')
          .toString()
          .trim();
      final eventValue = (data?['preferredEventCity'] ?? '').toString().trim();
      final areaValue = (data?['preferredPhysicalArea'] ?? '')
          .toString()
          .trim();
      if (mounted) {
        setState(() {
          if (value.isNotEmpty) savedPhysicalCity = value;
          savedPhysicalArea = areaValue;
          if (data?.containsKey('preferredEventCity') == true) {
            savedEventCity = eventValue;
          }
          if (selectedFormats.contains('event')) {
            city = savedEventCity;
          } else if (selectedFormats.contains('physical') ||
              selectedFormats.contains('competition')) {
            city = savedPhysicalCity;
            area = savedPhysicalArea;
          }
        });
      }
    } catch (_) {}
  }

  Future<void> _rememberPhysicalCity(String value) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || value.isEmpty) return;
    setState(() => savedPhysicalCity = value);
    try {
      await firestore.collection('profiles').doc(user.uid).set({
        'preferredPhysicalCity': value,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (_) {}
  }

  Future<void> _rememberPhysicalArea(String value) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    setState(() => savedPhysicalArea = value);
    try {
      await firestore.collection('profiles').doc(user.uid).set({
        'preferredPhysicalArea': value,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (_) {}
  }

  List<String> _availableAreas() {
    final values =
        _listingDocs
            .where((doc) {
              final data = doc.data();
              return (listingFormat(data) == 'physical' ||
                      listingFormat(data) == 'competition') &&
                  (city.isEmpty ||
                      (data['city'] ?? '').toString().toLowerCase() ==
                          city.toLowerCase());
            })
            .map((doc) => (doc.data()['area'] ?? '').toString().trim())
            .where((value) => value.isNotEmpty)
            .toSet()
            .toList()
          ..sort();
    if (savedPhysicalArea.isNotEmpty && !values.contains(savedPhysicalArea)) {
      values.insert(0, savedPhysicalArea);
    }
    return values;
  }

  Future<void> _rememberEventCity(String value) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    setState(() => savedEventCity = value);
    try {
      await firestore.collection('profiles').doc(user.uid).set({
        'preferredEventCity': value,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      await syncCityTopics(eventCity: value);
    } catch (_) {}
  }

  Future<void> _loadListings({bool reset = false}) async {
    if (_loadingListings || _loadingMore) {
      if (reset) _pendingListingReset = true;
      return;
    }
    if (!reset && !_hasMoreListings) return;
    setState(() {
      if (reset) {
        _loadingListings = true;
        _listingDocs.clear();
        _lastListing = null;
        _lastLegacyListing = null;
        _hasMoreListings = true;
      } else {
        _loadingMore = true;
      }
      _listingError = null;
    });
    try {
      // Events are queried by their own type so they are not buried under
      // the first page of unrelated classes.
      Query<Map<String, dynamic>> activeQuery =
          selectedFormats.length == 1 && selectedFormats.contains('event')
          ? firestore
                .collection('listings')
                .where('listing_type', isEqualTo: 'event')
                .limit(_pageSize)
          : firestore
                .collection('listings')
                .where('expires_at', isGreaterThan: Timestamp.now())
                .orderBy('expires_at')
                .limit(_pageSize);
      if (_lastListing != null) {
        activeQuery = activeQuery.startAfterDocument(_lastListing!);
      }
      Query<Map<String, dynamic>> legacyQuery = firestore
          .collection('listings')
          .orderBy('updatedAt', descending: true)
          .limit(_pageSize);
      if (_lastLegacyListing != null) {
        legacyQuery = legacyQuery.startAfterDocument(_lastLegacyListing!);
      }
      final pages = await Future.wait([activeQuery.get(), legacyQuery.get()]);
      final activePage = pages[0];
      final legacyPage = pages[1];
      if (!mounted) return;
      setState(() {
        _listingDocs.addAll(activePage.docs);
        _listingDocs.addAll(
          legacyPage.docs.where((doc) => doc.data()['expires_at'] == null),
        );
        if (activePage.docs.isNotEmpty) _lastListing = activePage.docs.last;
        if (legacyPage.docs.isNotEmpty) {
          _lastLegacyListing = legacyPage.docs.last;
        }
        _hasMoreListings =
            activePage.docs.length == _pageSize ||
            legacyPage.docs.length == _pageSize;
      });
    } on FirebaseException catch (e) {
      if (mounted) setState(() => _listingError = e.message ?? e.code);
    } finally {
      if (mounted) {
        setState(() {
          _loadingListings = false;
          _loadingMore = false;
        });
        if (_pendingListingReset) {
          _pendingListingReset = false;
          _loadListings(reset: true);
        }
      }
    }
  }

  @override
  void dispose() {
    if (AppTabs.go != null) AppTabs.go = null;
    WidgetsBinding.instance.removeObserver(this);
    _authSub?.cancel();
    search.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      watchNewClassRequests(city: city);
    }
  }

  bool isExpired(Map<String, dynamic> data) {
    final expiresAt = data['expires_at'];
    if (expiresAt is Timestamp) {
      return !expiresAt.toDate().isAfter(DateTime.now());
    }
    final dateText = (data['expiry_date'] ?? data['start_date'] ?? '')
        .toString();
    final date = DateTime.tryParse(dateText);
    if (date == null) return false;
    return !DateTime(
      date.year,
      date.month,
      date.day,
      23,
      59,
      59,
    ).isAfter(DateTime.now());
  }

  bool matches(Map<String, dynamic> d, {bool ignoreFormat = false}) {
    if (!isPubliclyListed(d)) return false;
    final listedCategory = (d['category'] ?? '').toString();
    final listedFocus = (d['subcategory'] ?? '').toString();
    final words =
        '${d['title'] ?? ''} ${d['description'] ?? ''} ${d['topic'] ?? ''} ${d['about_master'] ?? ''} ${d['spoken_languages'] ?? ''} ${d['age_group'] ?? ''} $listedCategory $listedFocus ${formats[listingFormat(d)] ?? ''}'
            .toLowerCase();
    if (category != null) {
      final categoryId = (categoryIds[category] ?? category!).toLowerCase();
      final categoryLabel = category!.toLowerCase();
      final categoryMatches =
          listedCategory.toLowerCase() == categoryId ||
          listedCategory.toLowerCase() == categoryLabel ||
          listedCategory.toLowerCase().contains(categoryLabel) ||
          (listedCategory.isNotEmpty &&
              categoryLabel.contains(listedCategory.toLowerCase())) ||
          (categories[category]?.any(
                (value) => words.contains(value.toLowerCase()),
              ) ??
              false);
      if (!categoryMatches) return false;
    }
    if (focus != null &&
        listedFocus.toLowerCase() != focus!.toLowerCase() &&
        !words.contains(focus!.toLowerCase())) {
      return false;
    }
    if (spokenLanguage != null && !listingMatchesLanguage(d, spokenLanguage!)) {
      return false;
    }
    final format = listingFormat(d);
    if (format == 'class_request') return false;
    if (!ignoreFormat && !selectedFormats.contains(format)) return false;
    if (freeOnly &&
        d['is_free'] != true &&
        d['priceType'] != 'free' &&
        d['price'] != null &&
        d['price'] != 0) {
      return false;
    }
    final place = (d['city'] ?? '').toString();
    final listingArea = (d['area'] ?? '').toString();
    if (city.isNotEmpty &&
        format != 'online' &&
        place.isNotEmpty &&
        place.toLowerCase() != city.toLowerCase()) {
      return false;
    }
    if (area.isNotEmpty &&
        (format == 'physical' || format == 'competition') &&
        listingArea.toLowerCase() != area.toLowerCase()) {
      return false;
    }
    final query = search.text.trim().toLowerCase();
    return query.isEmpty || words.contains(query);
  }

  /// Unfiltered catalogue for Home counts and the demo rail.
  List<Map<String, dynamic>> _homeCatalogue() {
    return _listingDocs
        .where((doc) => !isExpired(doc.data()))
        .map((doc) => {...doc.data(), 'id': doc.id})
        .toList();
  }

  List<Map<String, dynamic>> _homeFeedFrom(
    List<Map<String, dynamic>> catalogue,
  ) => catalogue.where((item) {
    if (!matches(item, ignoreFormat: true)) return false;
    final format = listingFormat(item);
    if (format != 'online' && format != 'physical') return false;
    return true;
  }).toList();

  String _cityLabel() {
    if (city.isEmpty) return 'All cities';
    if (city.toLowerCase() == 'bangalore') return 'Bengaluru';
    return city;
  }

  String _formatLabel() {
    if (selectedFormats.length != 1) return 'Classes';
    return switch (selectedFormats.first) {
      'physical' => 'Physical',
      'competition' => 'Competition',
      'event' => 'Events',
      _ => 'Online',
    };
  }

  void openFormatPicker() => showModalBottomSheet(
    context: context,
    showDragHandle: true,
    builder: (sheetContext) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final entry in const [
              ('online', 'Online'),
              ('physical', 'Physical'),
            ])
              ChoiceChip(
                label: Text(entry.$2),
                selected:
                    selectedFormats.length == 1 &&
                    selectedFormats.contains(entry.$1),
                onSelected: (_) {
                  _selectFormats({entry.$1});
                  if (sheetContext.mounted) Navigator.pop(sheetContext);
                },
              ),
          ],
        ),
      ),
    ),
  );

  List<Map<String, dynamic>> _visibleListings() {
    final live = _listingDocs
        .where((doc) => !isExpired(doc.data()) && matches(doc.data()))
        .map((doc) => {...doc.data(), 'id': doc.id})
        .toList();
    return live;
  }

  Widget _buildListingFeed() {
    final listings = _visibleListings();
    const usingDemo = false;
    final colors = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final heading = spokenLanguage != null
        ? 'Speak $spokenLanguage'
        : category == null
        ? selectedFormats.contains('competition')
              ? 'Competitions'
              : selectedFormats.contains('event')
              ? 'Events'
              : selectedFormats.contains('physical')
              ? 'Physical classes'
              : 'Online classes'
        : category!;
    return RefreshIndicator(
      onRefresh: () => _loadListings(reset: true),
      child: ListView(
        physics: AlwaysScrollableScrollPhysics(
          parent: ScrollConfiguration.of(context).getScrollPhysics(context),
        ),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
        children: [
          Text(
            heading,
            style: text.titleLarge?.copyWith(color: colors.ink),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
          Text(
            !usingDemo && _loadingListings
                ? 'Loading classes…'
                : '${listings.length} ${listings.length == 1 ? 'class' : 'classes'}',
            style: text.bodySmall?.copyWith(color: colors.muted),
          ),
          const SizedBox(height: 12),
          HomeFormatCityBar(
            cityLabel: _cityLabel(),
            formatLabel: _formatLabel(),
            onCity: openCityPicker,
            onFormat: openFormatPicker,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (selectedFormats.contains('physical') ||
                  selectedFormats.contains('competition'))
                OutlinedButton.icon(
                  onPressed: openAreaPicker,
                  icon: const Icon(AppIcons.physical, size: 18),
                  label: Text(area.isEmpty ? 'All areas' : area),
                  style: _filterStyle(context),
                ),
              FilterChip(
                label: const Text('Free only'),
                selected: freeOnly,
                onSelected: (value) => setState(() => freeOnly = value),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (!usingDemo && _listingError != null && listings.isEmpty)
            _Notice(
              'Could not load classes',
              _listingError!,
              actionLabel: 'Try again',
              onPost: () => _loadListings(reset: true),
            )
          else if (!usingDemo && _loadingListings && listings.isEmpty)
            const AppLoading(message: 'Loading classes')
          else if (listings.isEmpty)
            _Notice(
              'Nothing here yet',
              'Try another filter, or be the first to post a class for this focus.',
              onPost: () => openPost(context),
            )
          else
            for (final (index, data) in listings.indexed) ...[
              CourseCard(
                shadeIndex: index,
                data: data,
                onTap: () async {
                  if (await openClass(context, data)) {
                    _loadListings(reset: true);
                  }
                },
              ),
              const SizedBox(height: 14),
            ],
          if (!usingDemo && !_loadingListings && _hasMoreListings) ...[
            const SizedBox(height: 4),
            OutlinedButton(
              onPressed: _loadingMore ? null : _loadListings,
              child: _loadingMore
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Load more classes'),
            ),
          ],
        ],
      ),
    );
  }

  void _selectFormats(Set<String> values) {
    _loadPreferredCity();
    setState(() {
      selectedFormats
        ..clear()
        ..addAll(values);
      if (values.length == 1 && values.contains('online')) {
        city = '';
        area = '';
      } else if (values.contains('physical') ||
          values.contains('competition')) {
        city = savedPhysicalCity;
        area = savedPhysicalArea;
      } else if (values.contains('event')) {
        city = savedEventCity;
        area = '';
      } else {
        city = '';
      }
      focus = null;
    });
  }

  void openCityPicker({bool requireCity = false}) => showModalBottomSheet(
    context: context,
    showDragHandle: true,
    builder: (sheetContext) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Wrap(
          runSpacing: 8,
          children: [
            const _Label('CITY'),
            Wrap(
              spacing: 7,
              runSpacing: 7,
              children: [if (!requireCity) 'All cities', ...cities]
                  .map(
                    (name) => ChoiceChip(
                      label: Text(name),
                      selected: name == 'All cities'
                          ? city.isEmpty
                          : city == name,
                      onSelected: (_) async {
                        final value = name == 'All cities' ? '' : name;
                        setState(() {
                          city = value;
                          area = '';
                        });
                        if (selectedFormats.contains('physical') ||
                            selectedFormats.contains('competition')) {
                          await _rememberPhysicalCity(value);
                          await _rememberPhysicalArea('');
                        } else if (selectedFormats.contains('event')) {
                          await _rememberEventCity(value);
                        }
                        if (sheetContext.mounted) Navigator.pop(sheetContext);
                      },
                    ),
                  )
                  .toList(),
            ),
          ],
        ),
      ),
    ),
  );
  Future<void> openAreaPicker() async {
    final availableAreas = [..._availableAreas()];
    try {
      final shared = await CityAreaDirectory().namesFor(city);
      for (final name in shared) {
        if (!availableAreas.any(
          (area) => area.toLowerCase() == name.toLowerCase(),
        )) {
          availableAreas.add(name);
        }
      }
      availableAreas.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    } catch (_) {}
    if (!mounted) return;
    final selected = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Wrap(
            runSpacing: 8,
            children: [
              const _Label('AREA / LOCALITY'),
              Wrap(
                spacing: 7,
                runSpacing: 7,
                children: [
                  ChoiceChip(
                    label: const Text('All areas'),
                    selected: area.isEmpty,
                    onSelected: (_) => Navigator.pop(sheetContext, ''),
                  ),
                  ...availableAreas.map(
                    (value) => ChoiceChip(
                      label: Text(value),
                      selected: area == value,
                      onSelected: (_) => Navigator.pop(sheetContext, value),
                    ),
                  ),
                  ActionChip(
                    avatar: const Icon(Icons.add, size: 17),
                    label: const Text('Add area'),
                    onPressed: () => Navigator.pop(sheetContext, '_custom'),
                  ),
                ],
              ),
              if (availableAreas.isEmpty)
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text(
                    'No saved areas for this city yet. Add the first one.',
                    style: TextStyle(fontSize: 12, color: muted),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || selected == null) return;
    if (selected == '_custom') {
      final value = await showDialog<String>(
        context: context,
        builder: (_) => const _AreaPrompt(),
      );
      if (!mounted || value == null || value.isEmpty) return;
      setState(() => area = value);
      await _rememberPhysicalArea(value);
      return;
    }
    setState(() => area = selected);
    await _rememberPhysicalArea(selected);
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: _tab == 0
          ? const SystemUiOverlayStyle(
              statusBarColor: AppDesign.tealDark,
              statusBarIconBrightness: Brightness.light,
              statusBarBrightness: Brightness.dark,
            )
          : const SystemUiOverlayStyle(
              statusBarColor: AppDesign.cream,
              statusBarIconBrightness: Brightness.dark,
              statusBarBrightness: Brightness.light,
            ),
      child: Scaffold(
        body: switch (_tab) {
          0 => ColoredBox(
            color: AppDesign.headerBlue,
            child: SafeArea(
              bottom: false,
              child: ColoredBox(
                color: AppDesign.cream,
                child: _buildHome(context),
              ),
            ),
          ),
          1 => SafeArea(bottom: false, child: _buildBrowse(context)),
          2 => SafeArea(bottom: false, child: _buildCommunity(context)),
          _ => _buildProfileTab(context),
        },
        floatingActionButton: _tab == 3
            ? null
            : FloatingActionButton(
                onPressed: () => openPost(context),
                tooltip: 'Create a post',
                child: const Icon(Icons.add),
              ),
        bottomNavigationBar: _homeFooter(context),
      ),
    );
  }

  Widget _buildHome(BuildContext context) {
    final catalogue = _homeCatalogue();
    final feed = _homeFeedFrom(catalogue);
    final theme = Theme.of(context);
    return Theme(
      data: theme.copyWith(
        textTheme: theme.textTheme.apply(
          fontFamily: theme.textTheme.titleSmall?.fontFamily,
        ),
      ),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(2, 0, 2, 100),
        children: [
          HomeClassBanner(
            listings: catalogue,
            header: (active) => _homeHeader(context, banner: active),
            search: (active) => _homeSearch(context, catalogue, banner: active),
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
            child: HomeDirectoryTabs(
              listings: catalogue,
              physicalCity: savedPhysicalCity,
              eventCity: savedEventCity,
              initialTab: _homeDirectoryTab,
              onTabSelected: (tab) => _homeDirectoryTab = tab,
              onOpenListing: (data) => showMasterClassDetails(context, data),
            ),
          ),
          const SizedBox(height: 14),
          _homeDivider(context),
          const SizedBox(height: 16),
          AppSectionSurface(
            rich: true,
            tint: const Color(0xFFFFE2B3),
            shade: const Color(0xFFB3712B),
            emphasized: true,
            padding: const EdgeInsets.all(12),
            child: HomeCompetitionsBand(
              listings: catalogue,
              city: savedPhysicalCity,
              onOpen: (data) => showMasterClassDetails(context, data),
              onViewAll: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => CompetitionsPage(
                    listings: catalogue,
                    initialCity: savedPhysicalCity,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          _homeDivider(context),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.all(12),
            child: LanguageSection(listings: feed, onOpen: _openLanguage),
          ),
          const SizedBox(height: 14),
          _homeDivider(context),
          const SizedBox(height: 18),
          _quickLink(
            context,
            art: 'curriculum',
            title: 'My schedule',
            subtitle: 'This week, with a calendar file to share',
            onTap: () => Navigator.of(
              context,
            ).push(MaterialPageRoute(builder: (_) => const MySchedulePage())),
          ),
          const SizedBox(height: 18),
          _homeDivider(context),
          const SizedBox(height: 18),
          FollowingRail(
            listings: feed,
            onOpen: (data) => showMasterClassDetails(context, data),
          ),
          const SizedBox(height: 18),
          Padding(
            padding: const EdgeInsets.all(12),
            child: ForeignLanguageHomeSection(
              listings: catalogue,
              selected: _foreignLanguage,
              onSelected: (language) =>
                  setState(() => _foreignLanguage = language),
              onOpen: (data) => showMasterClassDetails(context, data),
              onPost: () => openPost(context),
              onViewAll: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => ForeignLanguagePage(
                    language: _foreignLanguage,
                    listings: catalogue,
                    onOpen: (data) => showMasterClassDetails(context, data),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 18),
          _homeDivider(context),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 26, 20, 12),
            child: Column(
              children: [
                const Icon(
                  Icons.auto_stories_rounded,
                  color: AppDesign.headerBlue,
                  size: 28,
                ),
                const SizedBox(height: 10),
                Text(
                  'This is just the beginning of your learning journey.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: AppDesign.tealDark,
                  ),
                ),
                const SizedBox(height: 14),
                Center(
                  child: Image.asset(
                    'logo_jna.png',
                    width: 83,
                    height: 77,
                    fit: BoxFit.contain,
                    semanticLabel: 'Master Class logo',
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Don’t wait—register and join a class today!',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    height: 1.5,
                    color: AppDesign.headerBlue,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _homeHeader(BuildContext context, {bool banner = false}) {
    return Theme(
      data: AppDesign.headerTheme(context).copyWith(
        textTheme: Theme.of(context).textTheme
            .apply(bodyColor: Colors.white, displayColor: Colors.white),
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      child: Container(
        padding: const EdgeInsets.fromLTRB(8, 2, 8, 8),
        decoration: BoxDecoration(
          gradient: banner ? null : AppDesign.headerGradient,
          borderRadius: BorderRadius.circular(26),
          boxShadow: banner
              ? null
              : const [
                  BoxShadow(
                    color: Color(0x20084E49),
                    blurRadius: 12,
                    offset: Offset(0, 4),
                  ),
                ],
        ),
        child: Column(
          children: [
            Stack(
              children: [
                if (memberId.isNotEmpty)
                  Positioned(
                    left: 0,
                    right: 174,
                    top: 2,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: McIdBanner(
                          mcId: memberId,
                          compact: true,
                          compactFontScale: .7,
                        ),
                      ),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.only(top: 24),
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: 'My Schedule',
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const MySchedulePage(),
                          ),
                        ),
                        style: IconButton.styleFrom(
                          backgroundColor: const Color(0xFFFFF4DF),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        icon: const HomeIllustration('curriculum', size: 28),
                      ),
                      Expanded(
                        child: Center(
                          child: Container(
                            width: 70.55,
                            height: 65.45,
                            padding: const EdgeInsets.all(4),
                            decoration: AppDesign.embossed(
                              color: Colors.white,
                              radius: 22,
                            ),
                            child: Image.asset(
                              'logo_jna.png',
                              fit: BoxFit.contain,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 48),
                    ],
                  ),
                ),
                const Positioned(
                  right: 56,
                  top: 46,
                  width: 48,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: HomeHeaderStats(logo: SizedBox.shrink()),
                  ),
                ),
                Positioned(
                  right: 56,
                  top: 0,
                  child: IconButton(
                    tooltip: 'Messages',
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const MessagesPage()),
                    ),
                    icon: Icon(AppIcons.messages, color: AppDesign.tealDark),
                  ),
                ),
                Positioned(
                  right: 0,
                  top: 0,
                  child: IconButton(
                    tooltip: 'Notifications',
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const NotificationInboxPage(),
                      ),
                    ),
                    icon: Icon(
                      AppIcons.notifications,
                      color: AppDesign.tealDark,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            _pinkDivider(context),
          ],
        ),
      ),
    );
  }

  Widget _pinkDivider(BuildContext context) => const SizedBox(
    height: 2,
    child: CustomPaint(painter: _HomePinkDividerPainter()),
  );

  Widget _homeSearch(
    BuildContext context,
    List<Map<String, dynamic>> catalogue, {
    bool banner = false,
  }) {
    final colors = AppPalette.of(context);
    return DecoratedBox(
      decoration: AppDesign.embossed(
        color: const Color(0xFFFFF2DF),
        radius: 24,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(24),
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => HomeSearchPage(
                listings: catalogue,
                onOpen: (data) => showMasterClassDetails(context, data),
              ),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            child: Row(
              children: [
                Icon(Icons.search, color: colors.accent),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Search classes, competitions, events…',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodyMedium
                        ?.copyWith(color: colors.muted),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _homeDivider(BuildContext context) {
    final colors = AppPalette.of(context);
    return SizedBox(
      width: double.infinity,
      height: 2,
      child: ColoredBox(color: colors.line),
    );
  }

  Widget _quickLink(
    BuildContext context, {
    required String art,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    final colors = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    return Material(
      color: colors.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: colors.line),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Ink(
          decoration: BoxDecoration(
            gradient: AppDesign.cardGradient(1),
            borderRadius: BorderRadius.circular(20),
          ),
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              HomeIllustration(art, size: 48),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      style: text.titleSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      subtitle,
                      textAlign: TextAlign.center,
                      style: text.bodySmall?.copyWith(color: colors.muted),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: colors.muted),
            ],
          ),
        ),
      ),
    );
  }

  // ignore: unused_element
  Widget _communityEntry(
    BuildContext context, {
    required String art,
    required String title,
    required String subtitle,
    required String kind,
    required VoidCallback onTap,
  }) {
    final colors = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    return _ActiveListingCount(
      kind: kind,
      builder: (activeCount) => Material(
        color: colors.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: colors.line),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: colors.accentSoft,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: HomeIllustration(art, size: 36),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: text.titleSmall),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: text.bodySmall?.copyWith(color: colors.muted),
                      ),
                    ],
                  ),
                ),
                _CountBadge(count: activeCount),
                Icon(Icons.chevron_right, color: colors.muted),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _openLanguage(String language) {
    _selectFormats({'online', 'physical'});
    setState(() {
      _browseFormat = 'language';
      _tab = 1;
      category = null;
      focus = null;
      freeOnly = false;
      search.clear();
      spokenLanguage = language;
    });
    _loadListings(reset: true);
  }

  void _selectTab(int index) {
    if (index == 2) {
      openMasterListing = showMasterClassDetails;
      Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => const MastersPage()));
      return;
    }
    if (index == 1 && _browseFormat == null) {
      _openBrowse('online');
      return;
    }
    setState(() => _tab = index);
  }

  void _openBrowse(String format, {String? focusCategory}) {
    final changingFormat = _browseFormat != format;
    _selectFormats({format});
    setState(() {
      _browseFormat = format;
      _tab = 1;
      spokenLanguage = null;
      if (changingFormat) {
        category = focusCategory;
        focus = null;
        freeOnly = false;
        search.clear();
      } else if (focusCategory != null) {
        category = focusCategory;
        focus = null;
      }
    });
    _loadListings(reset: true);
  }

  Future<void> _showFreshPosts() async {
    if (!mounted || _tab != 0) return;
    final show = await _claimFreshPostsPrompt();
    if (!mounted || !show || _tab != 0) return;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.52,
        minChildSize: 0.35,
        maxChildSize: 0.92,
        builder: (context, controller) => FreshPostsSheet(
          controller: controller,
          onOpen: (data) {
            Navigator.pop(sheetContext);
            if (!mounted) return;
            showMasterClassDetails(context, data);
          },
        ),
      ),
    );
  }

  /// Shows the sheet on at most three Home opens per calendar day.
  Future<bool> _claimFreshPostsPrompt() async {
    const dayKey = 'fresh_posts_sheet_day';
    const countKey = 'fresh_posts_sheet_count';
    final prefs = await SharedPreferences.getInstance();
    final now = DateTime.now();
    final today =
        '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final storedDay = prefs.getString(dayKey);
    final count = storedDay == today ? (prefs.getInt(countKey) ?? 0) : 0;
    if (count >= 3) return false;
    await prefs.setString(dayKey, today);
    await prefs.setInt(countKey, count + 1);
    return true;
  }

  Widget _buildBrowse(BuildContext context) {
    final colors = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Classes', style: text.headlineSmall),
              const SizedBox(height: 4),
              Text(
                'Browse lessons and nearby sessions.',
                style: text.bodySmall?.copyWith(color: colors.muted),
              ),
              const SizedBox(height: 14),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _Chip(
                      'Online',
                      _browseFormat == 'online',
                      () => _openBrowse('online'),
                    ),
                    _Chip(
                      'Physical',
                      _browseFormat == 'physical',
                      () => _openBrowse('physical'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Semantics(
                label: 'Search classes',
                child: TextField(
                  controller: search,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: 'Search piano, French, yoga…',
                    prefixIcon: Icon(Icons.search, color: colors.muted),
                    suffixIcon: search.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Clear search',
                            onPressed: () => setState(search.clear),
                            icon: const Icon(Icons.close, size: 18),
                          ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 48,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            children: [
              _Chip(
                'All',
                category == null,
                () => setState(() {
                  category = null;
                  focus = null;
                }),
              ),
              ...categories.keys.map(
                (name) => _Chip(
                  name,
                  category == name,
                  () => setState(() {
                    category = name;
                    focus = null;
                  }),
                ),
              ),
            ],
          ),
        ),
        if (category != null && categories[category] != null)
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              children: categories[category]!
                  .map(
                    (value) => _Chip(
                      value,
                      focus == value,
                      () =>
                          setState(() => focus = focus == value ? null : value),
                    ),
                  )
                  .toList(),
            ),
          ),
        Expanded(child: _buildListingFeed()),
      ],
    );
  }

  Widget _buildCommunity(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final colors = AppPalette.of(context);
    return DefaultTabController(
      length: 3,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Community', style: text.headlineSmall),
                const SizedBox(height: 4),
                Text(
                  'Ask for a class, or vote on the next demo.',
                  style: text.bodySmall?.copyWith(color: colors.muted),
                ),
              ],
            ),
          ),
          const TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              Tab(text: 'Online requests'),
              Tab(text: 'Nearby requests'),
              Tab(text: 'Demo votes'),
            ],
          ),
          const Expanded(
            child: TabBarView(
              children: [
                _RequestFeed(mode: 'online'),
                _RequestFeed(mode: 'physical'),
                _DemoFeed(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProfileTab(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.isAnonymous) {
      return SafeArea(
        child: AppEmpty(
          icon: Icons.person_outline,
          title: 'Your profile',
          message: 'Sign in to publish classes, save your city, and see learners who are interested.',
          actionLabel: 'Sign in',
          onAction: () async {
            final ok = await requireLogin(context);
            if (ok && mounted) setState(() => _tab = 3);
          },
        ),
      );
    }
    return const ProfilePage();
  }

  Widget _homeFooter(BuildContext context) {
    return AppFooter(selected: _tab == 2 ? 0 : _tab);
  }
}

Future<void> openRequests(BuildContext context) async {
  await Navigator.of(context)
      .push(MaterialPageRoute(builder: (_) => const _RequestsPage()));
}

class _RequestsPage extends StatelessWidget {
  const _RequestsPage();
  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 2,
    child: Scaffold(
      appBar: AppPageBar(
        title: const Text('Class requests'),
        bottom: const TabBar(
          tabs: [
            Tab(text: 'Online'),
            Tab(text: 'Physical'),
          ],
        ),
      ),
      bottomNavigationBar: const AppFooter(selected: 1),
      body: const TabBarView(
        children: [
          _RequestFeed(mode: 'online'),
          _RequestFeed(mode: 'physical'),
        ],
      ),
    ),
  );
}

class _RequestFeed extends StatelessWidget {
  const _RequestFeed({required this.mode});
  final String mode;
  @override
  Widget build(BuildContext context) =>
      StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: firestore
            .collection('listings')
            .where('listing_kind', isEqualTo: 'class_request')
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const AppEmpty(
              icon: Icons.cloud_off_outlined,
              title: 'Could not load requests',
              message: 'Check your connection and try again in a moment.',
            );
          }
          if (!snapshot.hasData) {
            return const AppLoading(message: 'Loading requests');
          }
          final requests = snapshot.data!.docs
              .where(
                (doc) =>
                    (doc.data()['request_mode'] ?? 'online') == mode &&
                    isActiveCommunityListing(doc.data()),
              )
              .toList();
          if (requests.isEmpty) {
            return AppEmpty(
              icon: AppIcons.messages,
              title: 'No requests yet',
              message: mode == 'physical'
                  ? 'No nearby class requests yet. Ask for one the community can teach in person.'
                  : 'No online class requests yet. Tell masters what you want to learn.',
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
            itemCount: requests.length,
            itemBuilder: (context, index) {
              final doc = requests[index];
              return _Card({...doc.data(), 'id': doc.id});
            },
          );
        },
      );
}

Future<void> openDemoClasses(BuildContext context) async {
  await Navigator.of(context)
      .push(MaterialPageRoute(builder: (_) => const _DemoClassesPage()));
}

class _DemoClassesPage extends StatelessWidget {
  const _DemoClassesPage();

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppPageBar(
      title: const Text('Demo classes'),
      actions: [
        TextButton.icon(
          onPressed: () => openCommunityPost(context, 'demo_poll'),
          icon: const Icon(Icons.add, size: 18),
          label: const Text('Post'),
        ),
      ],
    ),
    bottomNavigationBar: const AppFooter(),
    body: const _DemoFeed(),
  );
}

class _DemoFeed extends StatelessWidget {
  const _DemoFeed();

  @override
  Widget build(BuildContext context) =>
      StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: firestore
            .collection('listings')
            .where('listing_kind', isEqualTo: 'demo_poll')
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const AppEmpty(
              icon: Icons.cloud_off_outlined,
              title: 'Could not load demo classes',
              message: 'Check your connection and try again in a moment.',
            );
          }
          if (!snapshot.hasData) {
            return const AppLoading(message: 'Loading demo votes');
          }
          final demos = snapshot.data!.docs
              .where((doc) => isActiveCommunityListing(doc.data()))
              .toList();
          if (demos.isEmpty) {
            return AppEmpty(
              icon: Icons.how_to_vote_outlined,
              title: 'No demo votes yet',
              message:
                  'Propose a demo class and let learners choose what to try.',
              actionLabel: 'Post a demo',
              onAction: () => openCommunityPost(context, 'demo_poll'),
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
            itemCount: demos.length,
            itemBuilder: (context, index) {
              final doc = demos[index];
              return _Card({...doc.data(), 'id': doc.id});
            },
          );
        },
      );
}

class PostCreateSheet extends StatelessWidget {
  const PostCreateSheet({
    super.key,
    required this.onClass,
    required this.onRequest,
    required this.onDemo,
    required this.onAcademy,
    this.onSummerCamp,
  });

  final VoidCallback onClass;
  final VoidCallback onRequest;
  final VoidCallback onDemo;
  final VoidCallback onAcademy;
  final VoidCallback? onSummerCamp;

  @override
  Widget build(BuildContext context) {
    final colors = AppPalette.of(context);
    Widget leading(IconData icon) => CircleAvatar(
      backgroundColor: colors.accentSoft,
      child: Icon(icon, color: colors.onAccentSoft),
    );
    return SafeArea(
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                child: Text(
                  'Create',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              ListTile(
                leading: leading(AppIcons.teacher),
                title: const Text('Post a class or event'),
                subtitle: const Text('Share a lesson, competition, or event'),
                onTap: onClass,
              ),
              ListTile(
                leading: leading(AppIcons.summerCamp),
                title: const Text('Summer camp'),
                subtitle: const Text('Post a summer camp class or event'),
                onTap: onSummerCamp,
              ),
              ListTile(
                leading: leading(AppIcons.request),
                title: const Text('Request a class'),
                subtitle: const Text('Other learners can show interest'),
                onTap: onRequest,
              ),
              ListTile(
                leading: leading(AppIcons.demo),
                title: const Text('Demo Class'),
                subtitle: const Text('Master propose a demo class'),
                onTap: onDemo,
              ),
              ListTile(
                leading: leading(AppIcons.academy),
                title: const Text('Create academy'),
                subtitle: const Text('Open your academy, or start one'),
                onTap: onAcademy,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> openPost(BuildContext context) async {
  if (!await requireLogin(context) || !context.mounted) return;
  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (sheetContext) => PostCreateSheet(
      onSummerCamp: () {
        Navigator.pop(sheetContext);
        showPostSheet(context, initialSummerCamp: true);
      },
      onClass: () {
        Navigator.pop(sheetContext);
        showPostSheet(context);
      },
      onRequest: () {
        Navigator.pop(sheetContext);
        openCommunityPost(context, 'class_request');
      },
      onDemo: () {
        Navigator.pop(sheetContext);
        showPostSheet(context, initialDemo: true);
      },
      onAcademy: () {
        Navigator.pop(sheetContext);
        openAcademyShortcut(context);
      },
    ),
  );
}

class _AreaPrompt extends StatefulWidget {
  const _AreaPrompt();

  @override
  State<_AreaPrompt> createState() => _AreaPromptState();
}

class _AreaPromptState extends State<_AreaPrompt> {
  final controller = TextEditingController();

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Add area / locality'),
      content: TextField(
        controller: controller,
        autofocus: true,
        textCapitalization: TextCapitalization.words,
        maxLength: 100,
        decoration: const InputDecoration(hintText: 'e.g. Indiranagar'),
        onSubmitted: (text) => Navigator.pop(context, text.trim()),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, controller.text.trim()),
          child: const Text('Use area'),
        ),
      ],
    );
  }
}

Future<bool> openClass(BuildContext context, Map<String, dynamic> data) async {
  if (!await requireLogin(context) || !context.mounted) return false;
  if (data['listing_kind'] == 'class_request' ||
      data['listing_kind'] == 'demo_poll') {
    return await Navigator.of(context).push<bool>(
          MaterialPageRoute(
            builder: (_) => CommunityDetailPage(
              listingId: data['id'].toString(),
              data: data,
            ),
          ),
        ) ??
        false;
  }
  return await Navigator.of(context).push<bool>(
        MaterialPageRoute(builder: (_) => MasterClassDetailPage(data: data)),
      ) ??
      false;
}

ButtonStyle _filterStyle(BuildContext context) {
  final colors = AppPalette.of(context);
  return OutlinedButton.styleFrom(
    backgroundColor: colors.accentSoft,
    foregroundColor: colors.onAccentSoft,
    side: BorderSide(color: colors.line),
    shape: const StadiumBorder(),
    minimumSize: const Size(0, 40),
    textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
  );
}

class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Text(
    text,
    style: Theme.of(context).textTheme.labelSmall?.copyWith(
      color: AppPalette.of(context).muted,
      fontWeight: FontWeight.w700,
      letterSpacing: 1.1,
    ),
  );
}

class _Chip extends StatelessWidget {
  const _Chip(this.text, this.active, this.onTap);
  final String text;
  final bool active;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final colors = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Semantics(
        button: true,
        selected: active,
        label: text,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOut,
            alignment: Alignment.center,
            constraints: const BoxConstraints(minHeight: 40),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: active ? colors.accentSoft : colors.card,
              border: Border.all(color: active ? colors.accent : colors.line),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              text,
              style: TextStyle(
                fontSize: 13,
                color: active ? colors.onAccentSoft : colors.ink,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card(this.data);
  final Map<String, dynamic> data;
  @override
  Widget build(BuildContext context) {
    final format = listingFormat(data);
    final title = (data['title'] ?? 'Untitled class').toString();
    final categoryName =
        categories.keys
            .where((key) => categoryIds[key] == data['category'])
            .firstOrNull ??
        (format == 'class_request'
            ? 'Class request'
            : format == 'demo_poll'
            ? 'Demo vote'
            : 'Class');
    final colors = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Material(
        color: colors.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: colors.line),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => openClass(context, data),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                height: 165,
                width: double.infinity,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ListingBanner(data: data, height: 165),
                    Positioned(
                      left: 12,
                      top: 12,
                      child: _Badge(
                        formats[format] ?? 'Class',
                        colors.card,
                        colors.ink,
                      ),
                    ),
                    Positioned(
                      right: 12,
                      top: 12,
                      child: _Badge(
                        listingPrice(data),
                        colors.accent,
                        colors.onAccent,
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$categoryName${data['subcategory'] == null ? '' : ' · ${data['subcategory']}'}',
                      style: text.bodySmall?.copyWith(color: colors.muted),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: text.titleMedium,
                    ),
                    if (format == 'class_request' || format == 'demo_poll')
                      CommunityActivity(
                        listingId: (data['id'] ?? '').toString(),
                        isPoll: format == 'demo_poll',
                        creatorId: (data['creatorId'] ?? '').toString(),
                        creatorName: (data['creatorName'] ?? 'Member')
                            .toString(),
                      ),
                    const SizedBox(height: 12),
                    Divider(color: colors.line, height: 1),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            (data['start_date'] ?? 'Dates to be announced')
                                .toString(),
                            overflow: TextOverflow.ellipsis,
                            style: text.bodySmall?.copyWith(
                              color: colors.muted,
                            ),
                          ),
                        ),
                        Icon(AppIcons.physical, color: colors.accent, size: 16),
                        const SizedBox(width: 2),
                        Text(
                          format == 'online'
                              ? 'Online'
                              : (data['city'] ?? 'Any city').toString(),
                          style: text.bodySmall?.copyWith(color: colors.ink),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge(this.text, this.background, this.foreground);
  final String text;
  final Color background, foreground;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
    decoration: BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      text,
      style: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        color: foreground,
      ),
    ),
  );
}

class _Notice extends StatelessWidget {
  const _Notice(
    this.title,
    this.detail, {
    this.actionLabel = 'Post a class',
    this.onPost,
  });
  final String title, detail, actionLabel;
  final VoidCallback? onPost;
  @override
  Widget build(BuildContext context) => AppEmpty(
    title: title,
    message: detail,
    actionLabel: onPost == null ? null : actionLabel,
    onAction: onPost,
  );
}

class _ActiveListingCount extends StatelessWidget {
  const _ActiveListingCount({required this.kind, required this.builder});
  final String kind;
  final Widget Function(int activeCount) builder;

  @override
  Widget build(BuildContext context) =>
      StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: firestore
            .collection('listings')
            .where('listing_kind', isEqualTo: kind)
            .snapshots(),
        builder: (context, snapshot) {
          final count = (snapshot.data?.docs ?? [])
              .where((doc) => isActiveCommunityListing(doc.data()))
              .length;
          return builder(count);
        },
      );
}

class _CountBadge extends StatelessWidget {
  const _CountBadge({required this.count});
  final int count;

  @override
  Widget build(BuildContext context) {
    final colors = AppPalette.of(context);
    return Container(
      margin: const EdgeInsets.only(right: 4),
      constraints: const BoxConstraints(minWidth: 28, minHeight: 24),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: colors.accent,
        borderRadius: BorderRadius.circular(12),
      ),
      alignment: Alignment.center,
      child: Text(
        '$count',
        style: TextStyle(
          color: colors.onAccent,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

void showProfile(BuildContext context) => showModalBottomSheet(
  context: context,
  showDragHandle: true,
  builder: (context) => Padding(
    padding: const EdgeInsets.fromLTRB(24, 8, 24, 28),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Welcome to Master Class',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 8),
        Text(
          'Browse classes and share your knowledge.',
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(color: AppPalette.of(context).muted),
        ),
      ],
    ),
  ),
);

class _HomePinkDividerPainter extends CustomPainter {
  const _HomePinkDividerPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Rect.fromLTWH(-20, 0, size.width + 40, 2),
      Paint()..color = const Color(0xFFE7BB79),
    );
  }

  @override
  bool shouldRepaint(covariant _HomePinkDividerPainter oldDelegate) => false;
}
