import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'firestore_database.dart';

const homePageSize = 20;

bool listingFirebaseReady() {
  try {
    return Firebase.apps.isNotEmpty;
  } catch (_) {
    return false;
  }
}

class RemotePage<T> {
  const RemotePage({
    required this.items,
    this.cursor,
    required this.hasMore,
  });

  final List<T> items;
  final DocumentSnapshot<Map<String, dynamic>>? cursor;
  final bool hasMore;
}

/// Next slice of an already ordered list. [start] is the index to resume from.
({List<T> items, int next, bool hasMore}) pageSlice<T>(
  List<T> all,
  int start, {
  int size = homePageSize,
}) {
  if (start >= all.length) {
    return (items: <T>[], next: all.length, hasMore: false);
  }
  final end = start + size > all.length ? all.length : start + size;
  return (items: all.sublist(start, end), next: end, hasMore: end < all.length);
}

List<T> mergeUnique<T>(
  List<T> current,
  List<T> incoming,
  String Function(T item) idOf,
) {
  final seen = <String>{for (final item in current) idOf(item)};
  return [
    ...current,
    for (final item in incoming)
      if (seen.add(idOf(item))) item,
  ];
}

Query<Map<String, dynamic>> listingsByType(String listingType) => firestore
    .collection('listings')
    .where('listing_type', isEqualTo: listingType)
    .orderBy('updatedAt', descending: true);

/// Online classes still inside their public window.
Query<Map<String, dynamic>> onlineListedQuery(DateTime now) => firestore
    .collection('listings')
    .where('listing_type', isEqualTo: 'online')
    .where('listed_until', isGreaterThan: Timestamp.fromDate(now))
    .orderBy('listed_until');

/// Demos still inside their public window, including online demos.
Query<Map<String, dynamic>> demoListedQuery(DateTime now) => firestore
    .collection('listings')
    .where('is_demo', isEqualTo: true)
    .where('listed_until', isGreaterThan: Timestamp.fromDate(now))
    .orderBy('listed_until');

Query<Map<String, dynamic>> requestListingsQuery() => firestore
    .collection('listings')
    .where('listing_kind', isEqualTo: 'class_request')
    .orderBy('updatedAt', descending: true);

Query<Map<String, dynamic>> academiesPageQuery() => firestore
    .collection('academies')
    .orderBy(FieldPath.documentId);

Future<RemotePage<Map<String, dynamic>>> fetchListingPage(
  Query<Map<String, dynamic>> query,
  DocumentSnapshot<Map<String, dynamic>>? cursor, {
  int size = homePageSize,
  bool Function(Map<String, dynamic> item)? include,
}) async {
  var limited = query.limit(size);
  if (cursor != null) limited = limited.startAfterDocument(cursor);
  final snap = await limited.get();
  final items = <Map<String, dynamic>>[];
  for (final doc in snap.docs) {
    final data = {...doc.data(), 'id': doc.id};
    if (include == null || include(data)) items.add(data);
  }
  return RemotePage(
    items: items,
    cursor: snap.docs.isEmpty ? cursor : snap.docs.last,
    hasMore: snap.docs.length == size,
  );
}

/// Shows a page of items and loads the next page when its tail nears the screen.
class PageWindow<T> extends StatefulWidget {
  const PageWindow({
    super.key,
    required this.localItems,
    required this.itemBuilder,
    required this.idOf,
    this.remote = false,
    this.loadRemote,
    this.header,
    this.empty,
    this.pageSize = homePageSize,
  });

  final List<T> localItems;
  final Widget Function(T item) itemBuilder;
  final String Function(T item) idOf;
  final bool remote;
  final Future<RemotePage<T>> Function(
    DocumentSnapshot<Map<String, dynamic>>? cursor,
  )?
  loadRemote;
  final Widget? header;
  final Widget? empty;
  final int pageSize;

  @override
  State<PageWindow<T>> createState() => _PageWindowState<T>();
}

class _PageWindowState<T> extends State<PageWindow<T>> {
  final _tail = GlobalKey();
  List<T> _items = [];
  int _localNext = 0;
  DocumentSnapshot<Map<String, dynamic>>? _cursor;
  var _hasMore = false;
  var _loading = false;
  var _usingRemote = false;
  ScrollPosition? _position;

  @override
  void initState() {
    super.initState();
    if (widget.remote && widget.loadRemote != null) {
      _usingRemote = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => _load());
    } else {
      _applyLocal(reset: true, notify: false);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _attachScroll());
  }

  @override
  void didUpdateWidget(covariant PageWindow<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_usingRemote && oldWidget.localItems != widget.localItems) {
      _applyLocal(reset: true);
    }
  }

  @override
  void dispose() {
    _position?.removeListener(_onScroll);
    super.dispose();
  }

  void _attachScroll() {
    if (!mounted) return;
    final scrollable = Scrollable.maybeOf(context);
    final position = scrollable?.position;
    if (position == _position) {
      _onScroll();
      return;
    }
    _position?.removeListener(_onScroll);
    _position = position;
    _position?.addListener(_onScroll);
    _onScroll();
  }

  void _applyLocal({required bool reset, bool notify = true}) {
    final start = reset ? 0 : _localNext;
    final slice = pageSlice(widget.localItems, start, size: widget.pageSize);
    void assign() {
      _items = reset
          ? slice.items
          : mergeUnique(_items, slice.items, widget.idOf);
      _localNext = slice.next;
      _hasMore = slice.hasMore;
      _loading = false;
    }

    if (notify) {
      setState(assign);
    } else {
      assign();
    }
  }

  bool _tailIsNear() {
    final context = _tail.currentContext;
    if (context == null) return false;
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize || !box.attached) return false;
    final scrollable = Scrollable.maybeOf(this.context);
    final viewport = scrollable?.context.findRenderObject();
    if (viewport is! RenderBox) {
      return true;
    }
    final dy = box.localToGlobal(Offset.zero, ancestor: viewport).dy;
    return dy < viewport.size.height + 280;
  }

  void _onScroll() {
    if (_loading || !_hasMore) return;
    final scrollable = Scrollable.maybeOf(context);
    final position = scrollable?.position;
    final nearEnd = position != null &&
        position.hasContentDimensions &&
        position.maxScrollExtent - position.pixels <= 360;
    if (nearEnd || _tailIsNear()) _load();
  }

  Future<void> _load() async {
    if (_loading) return;
    if (_items.isNotEmpty && !_hasMore) return;
    if (!_usingRemote) {
      if (!_hasMore) return;
      _applyLocal(reset: false);
      WidgetsBinding.instance.addPostFrameCallback((_) => _onScroll());
      return;
    }
    setState(() => _loading = true);
    try {
      var guard = 0;
      final target = _items.length + widget.pageSize;
      while (mounted && guard < 8) {
        guard++;
        final page = await widget.loadRemote!(_cursor);
        if (!mounted) return;
        if (page.items.isEmpty &&
            _items.isEmpty &&
            widget.localItems.isNotEmpty &&
            !page.hasMore) {
          setState(() => _usingRemote = false);
          _applyLocal(reset: true);
          return;
        }
        setState(() {
          _items = mergeUnique(_items, page.items, widget.idOf);
          _cursor = page.cursor;
          _hasMore = page.hasMore;
          _loading = false;
        });
        if (!page.hasMore || _items.length >= target) break;
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _usingRemote = false;
        _loading = false;
      });
      _applyLocal(reset: true);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _onScroll());
  }

  @override
  Widget build(BuildContext context) {
    if (_items.isEmpty && !_loading) {
      return Column(
        children: [
          ?widget.header,
          if (widget.empty != null) widget.empty!,
        ],
      );
    }
    return Column(
      children: [
        ?widget.header,
        for (final item in _items) widget.itemBuilder(item),
        if (_hasMore || _loading)
          _PageTail(
            key: _tail,
            loading: _loading,
            onLaidOut: _onScroll,
          ),
      ],
    );
  }
}

class _PageTail extends StatefulWidget {
  const _PageTail({super.key, required this.loading, required this.onLaidOut});

  final bool loading;
  final VoidCallback onLaidOut;

  @override
  State<_PageTail> createState() => _PageTailState();
}

class _PageTailState extends State<_PageTail> {
  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onLaidOut();
    });
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Center(
        child: widget.loading
            ? const SizedBox(
                key: Key('home-load-more'),
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const SizedBox(key: Key('home-load-more'), height: 22),
      ),
    );
  }
}
