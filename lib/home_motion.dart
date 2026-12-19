import 'dart:async';

import 'package:flutter/material.dart';

/// Moves the discovery choices around a two-row perimeter, keeping text upright.
class ClockwiseCircleCarousel extends StatefulWidget {
  const ClockwiseCircleCarousel({super.key, required this.children});

  final List<Widget> children;

  @override
  State<ClockwiseCircleCarousel> createState() =>
      _ClockwiseCircleCarouselState();
}

class _ClockwiseCircleCarouselState extends State<ClockwiseCircleCarousel>
    with WidgetsBindingObserver {
  Timer? _timer;
  int _step = 0;
  DateTime _pausedUntil = DateTime(2000);

  bool _appActive = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _appActive = state == AppLifecycleState.resumed;
    _configureTimer();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _configureTimer();
  }

  void _configureTimer() {
    _timer?.cancel();
    if (!_appActive ||
        MediaQuery.disableAnimationsOf(context) ||
        !TickerMode.of(context)) {
      return;
    }
    _timer = Timer.periodic(const Duration(seconds: 10), (_) {
      if (DateTime.now().isBefore(_pausedUntil)) return;
      setState(() => _step++);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final columns = (widget.children.length / 2).ceil();
    final count = columns * 2;
    const cellHeight = 96.0;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.hasBoundedWidth
            ? constraints.maxWidth
            : columns * 84.0;
        final cellWidth = columns == 0 ? 0.0 : width / columns;
        return Listener(
          onPointerDown: (_) =>
              _pausedUntil = DateTime.now().add(const Duration(seconds: 20)),
          child: SizedBox(
            key: const Key('home-discovery-circles'),
            width: width,
            height: cellHeight * 2,
            child: Stack(
              children: [
                for (var i = 0; i < widget.children.length; i++)
                  AnimatedPositioned(
                    key: ValueKey(i),
                    duration: MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : const Duration(seconds: 4),
                    curve: Curves.easeInOutSine,
                    left: _column(i, columns, count) * cellWidth,
                    top: _slot(i, columns, count) < columns ? 0 : cellHeight,
                    width: cellWidth,
                    height: cellHeight,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.topCenter,
                      child: widget.children[i],
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  int _slot(int index, int columns, int count) =>
      ((index < columns ? index : count - 1 - (index - columns)) + _step) %
      count;

  int _column(int index, int columns, int count) {
    final slot = _slot(index, columns, count);
    return slot < columns ? slot : count - 1 - slot;
  }
}

/// A slow, touch-pausable horizontal rail that reverses at either end.
class AutoLanguageRow extends StatefulWidget {
  const AutoLanguageRow({
    super.key,
    required this.children,
    this.reverseStart = false,
  });

  final List<Widget> children;
  final bool reverseStart;

  @override
  State<AutoLanguageRow> createState() => _AutoLanguageRowState();
}

class _AutoLanguageRowState extends State<AutoLanguageRow>
    with WidgetsBindingObserver {
  final _scroll = ScrollController();
  Timer? _timer;
  late bool _forward = !widget.reverseStart;
  bool _initialized = false;
  bool _touching = false;
  DateTime _pausedUntil = DateTime(2000);

  bool _appActive = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _appActive = state == AppLifecycleState.resumed;
    _configureTimer();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _configureTimer();
  }

  void _configureTimer() {
    _timer?.cancel();
    if (!_appActive ||
        MediaQuery.disableAnimationsOf(context) ||
        !TickerMode.of(context)) {
      return;
    }
    _timer = Timer.periodic(
      const Duration(milliseconds: 40),
      (_) => _advance(),
    );
  }

  void _advance() {
    if (!_scroll.hasClients ||
        _touching ||
        DateTime.now().isBefore(_pausedUntil)) {
      return;
    }
    final max = _scroll.position.maxScrollExtent;
    if (max <= 0) return;
    if (!_initialized) {
      _initialized = true;
      if (widget.reverseStart) _scroll.jumpTo(max);
    }
    final next = (_scroll.offset + (_forward ? .48 : -.48)).clamp(0.0, max);
    _scroll.jumpTo(next);
    if (next >= max) _forward = false;
    if (next <= 0) _forward = true;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: (_) => _touching = true,
    onPointerUp: (_) => _resumeLater(),
    onPointerCancel: (_) => _resumeLater(),
    child: NotificationListener<ScrollNotification>(
      onNotification: (notice) {
        if (notice is ScrollEndNotification && notice.dragDetails != null) {
          _resumeLater();
        }
        return false;
      },
      child: SingleChildScrollView(
        controller: _scroll,
        scrollDirection: Axis.horizontal,
        child: Row(children: widget.children),
      ),
    ),
  );

  void _resumeLater() {
    _touching = false;
    _pausedUntil = DateTime.now().add(const Duration(seconds: 3));
  }
}
