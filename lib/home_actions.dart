import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

// The triangle hit box keeps a private field so callers can say pointUp.

import 'app_theme.dart';

/// Embossed circle used by Home actions such as Academy.
class EmbossedCircleButton extends StatelessWidget {
  const EmbossedCircleButton({
    super.key,
    required this.label,
    required this.icon,
    required this.color,
    required this.onTap,
    this.tooltip,
  });

  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final button = SizedBox(
      width: 76.8, height: 76.8,
      child: Material(
      color: Colors.transparent,
      shape: const CircleBorder(),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Container(
          width: 76.8,
          height: 76.8,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white.withValues(alpha: .72)),
            boxShadow: const [
              BoxShadow(
                color: Color(0x2E1A1A1A),
                offset: Offset(4, 5),
                blurRadius: 9,
              ),
              BoxShadow(
                color: Colors.white70,
                offset: Offset(-3, -3),
                blurRadius: 7,
              ),
            ],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: Colors.black, size: 26),
              const SizedBox(height: 4),
              Text(
                label,
                maxLines: 2,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: Colors.black,
                  fontWeight: FontWeight.w800,
                  fontSize: 9.5,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
    );
    if (tooltip == null) return button;
    return Tooltip(message: tooltip!, child: button);
  }
}

class HomeAction {
  const HomeAction({
    required this.label,
    required this.icon,
    required this.color,
    required this.ink,
    required this.pointUp,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final Color color;
  final Color ink;
  final bool pointUp;
  final VoidCallback onTap;
}

/// Home destinations in a compact triangle layout.
class HomeActionTriangle extends StatelessWidget {
  const HomeActionTriangle({
    super.key,
    required this.onClasses,
    required this.onCompetitions,
    required this.onEvents,
  });

  final VoidCallback onClasses;
  final VoidCallback onCompetitions;
  final VoidCallback onEvents;

  @override
  Widget build(BuildContext context) {
    final actions = [
      HomeAction(
        label: 'Classes',
        icon: Icons.auto_stories_rounded,
        color: const Color(0xFF2476D3),
        ink: Colors.white,
        pointUp: true,
        onTap: onClasses,
      ),
      HomeAction(
        label: 'Competitions',
        icon: Icons.emoji_events_rounded,
        color: const Color(0xFFD38B34),
        ink: Colors.white,
        pointUp: false,
        onTap: onCompetitions,
      ),
      HomeAction(
        label: 'Events',
        icon: Icons.event_rounded,
        color: const Color(0xFFB65884),
        ink: Colors.white,
        pointUp: true,
        onTap: onEvents,
      ),
    ];
    Widget circle(HomeAction action) => Material(
      color: Colors.transparent,
      shape: const CircleBorder(),
      child: InkWell(
        onTap: action.onTap,
        customBorder: const CircleBorder(),
        child: Container(
          width: 96,
          height: 96,
          decoration: BoxDecoration(
            color: action.color,
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white.withValues(alpha: .72)),
            boxShadow: [
              BoxShadow(
                color: action.ink.withValues(alpha: .18),
                offset: const Offset(4, 5),
                blurRadius: 9,
              ),
              const BoxShadow(
                color: Colors.white70,
                offset: Offset(-3, -3),
                blurRadius: 7,
              ),
            ],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: .7),
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: action.ink.withValues(alpha: .12),
                      offset: const Offset(1, 2),
                      blurRadius: 3,
                    ),
                  ],
                ),
                child: Icon(action.icon, color: Colors.black, size: 23),
              ),
              const SizedBox(height: 5),
              Text(
                action.label,
                maxLines: 2,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: Colors.black,
                  fontWeight: FontWeight.w800,
                  fontSize: 10,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            circle(actions[0]),
            const SizedBox(width: 32),
            circle(actions[1]),
          ],
        ),
        Transform.translate(
          offset: const Offset(0, -8),
          child: circle(actions[2]),
        ),
      ],
    );
  }
}

class _TriangleButton extends StatefulWidget {
  const _TriangleButton({required this.action});

  final HomeAction action;

  @override
  State<_TriangleButton> createState() => _TriangleButtonState();
}

class _TriangleButtonState extends State<_TriangleButton> {
  bool pressed = false;

  @override
  Widget build(BuildContext context) {
    final action = widget.action;
    return AnimatedScale(
      scale: pressed ? 0.96 : 1,
      duration: const Duration(milliseconds: 90),
      child: _TriangleHit(
        pointUp: action.pointUp,
        onTapDown: () => setState(() => pressed = true),
        onTapEnd: () => setState(() => pressed = false),
        onTap: action.onTap,
        child: CustomPaint(
          painter: _TrianglePainter(
            color: action.color,
            pointUp: action.pointUp,
          ),
          child: Align(
            alignment: action.pointUp
                ? const Alignment(0, 0.35)
                : const Alignment(0, -0.35),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(action.icon, color: action.ink, size: 22),
                const SizedBox(height: 2),
                Text(
                  action.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: action.ink,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TriangleHit extends SingleChildRenderObjectWidget {
  const _TriangleHit({
    required this.pointUp,
    required this.onTap,
    required this.onTapDown,
    required this.onTapEnd,
    required super.child,
  });

  final bool pointUp;
  final VoidCallback onTap;
  final VoidCallback onTapDown;
  final VoidCallback onTapEnd;

  @override
  RenderProxyBox createRenderObject(BuildContext context) {
    return _RenderTriangleHit(
      pointUp: pointUp,
      onTap: onTap,
      onTapDown: onTapDown,
      onTapEnd: onTapEnd,
    );
  }

  @override
  void updateRenderObject(
    BuildContext context,
    covariant _RenderTriangleHit renderObject,
  ) {
    renderObject
      ..pointUp = pointUp
      ..onTap = onTap
      ..onTapDown = onTapDown
      ..onTapEnd = onTapEnd
      ..markNeedsPaint();
  }
}

class _RenderTriangleHit extends RenderProxyBox {
  _RenderTriangleHit({
    required this.pointUp,
    required this.onTap,
    required this.onTapDown,
    required this.onTapEnd,
  });

  bool pointUp;
  VoidCallback onTap;
  VoidCallback onTapDown;
  VoidCallback onTapEnd;

  Path pathFor(Size box) => trianglePath(box, pointUp);

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (size.isEmpty || !pathFor(size).contains(position)) return false;
    result.add(BoxHitTestEntry(this, position));
    return hitTestChildren(result, position: position) || true;
  }

  @override
  void handleEvent(PointerEvent event, BoxHitTestEntry entry) {
    if (event is PointerDownEvent) onTapDown();
    if (event is PointerUpEvent) {
      onTapEnd();
      onTap();
    }
    if (event is PointerCancelEvent) onTapEnd();
  }
}

Path trianglePath(Size size, bool pointUp) {
  final path = Path();
  const inset = 2.0;
  if (pointUp) {
    path
      ..moveTo(size.width / 2, inset)
      ..lineTo(size.width - inset, size.height - inset)
      ..lineTo(inset, size.height - inset);
  } else {
    path
      ..moveTo(inset, inset)
      ..lineTo(size.width - inset, inset)
      ..lineTo(size.width / 2, size.height - inset);
  }
  path.close();
  return path;
}

class _TrianglePainter extends CustomPainter {
  const _TrianglePainter({required this.color, required this.pointUp});

  final Color color;
  final bool pointUp;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    canvas.drawPath(trianglePath(size, pointUp), paint);
  }

  @override
  bool shouldRepaint(_TrianglePainter oldDelegate) {
    return oldDelegate.color != color || oldDelegate.pointUp != pointUp;
  }
}

Future<void> openPostChooser(
  BuildContext context, {
  required void Function(String format) onFormat,
}) {
  final colors = AppPalette.of(context);
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (sheetContext) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Post', style: Theme.of(sheetContext).textTheme.titleLarge),
            const SizedBox(height: 12),
            for (final entry in const [
              ('physical', 'Post a Class', Icons.school_outlined),
              ('event', 'Post an Event', Icons.event_outlined),
              (
                'competition',
                'Post a Competition',
                Icons.emoji_events_outlined,
              ),
            ])
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: CircleAvatar(
                  backgroundColor: colors.accentSoft,
                  child: Icon(entry.$3, color: colors.onAccentSoft),
                ),
                title: Text(entry.$2),
                onTap: () {
                  Navigator.pop(sheetContext);
                  onFormat(entry.$1);
                },
              ),
          ],
        ),
      ),
    ),
  );
}
