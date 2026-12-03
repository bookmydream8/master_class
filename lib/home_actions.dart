import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

// The triangle hit box keeps a private field so callers can say pointUp.

import 'app_theme.dart';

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

/// Post, Request, and Manage as alternating triangles.
class HomeActionTriangle extends StatelessWidget {
  const HomeActionTriangle({
    super.key,
    required this.onPost,
    required this.onRequest,
    required this.onManage,
  });

  final VoidCallback onPost;
  final VoidCallback onRequest;
  final VoidCallback onManage;

  @override
  Widget build(BuildContext context) {
    final actions = [
      HomeAction(
        label: 'Post',
        icon: Icons.edit_outlined,
        color: const Color(0xFFE4D6FB),
        ink: const Color(0xFF5B21B6),
        pointUp: true,
        onTap: onPost,
      ),
      HomeAction(
        label: 'Request',
        icon: Icons.volunteer_activism_outlined,
        color: const Color(0xFFD3F0E4),
        ink: const Color(0xFF166534),
        pointUp: false,
        onTap: onRequest,
      ),
      HomeAction(
        label: 'Manage',
        icon: Icons.dashboard_outlined,
        color: const Color(0xFFFCE0D4),
        ink: const Color(0xFF9A3412),
        pointUp: true,
        onTap: onManage,
      ),
    ];
    return SizedBox(
      height: 108,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          for (var index = 0; index < actions.length; index++) ...[
            if (index > 0) const SizedBox(width: 8),
            Expanded(child: _TriangleButton(action: actions[index])),
          ],
        ],
      ),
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
