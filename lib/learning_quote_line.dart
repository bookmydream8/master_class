import 'package:flutter/material.dart';

import 'learning_quotes.dart';

/// One small line of learning quotes. It scrolls right to left, and stays
/// still when animation is disabled or reduced motion is on.
class LearningQuoteLine extends StatefulWidget {
  const LearningQuoteLine({
    super.key,
    this.quotes,
    this.library,
    this.animate,
  });

  /// When set, the line uses these quotes and does not fetch or read a cache.
  final List<LearningQuote>? quotes;
  final QuoteLibrary? library;

  /// Null follows the system reduced-motion setting.
  final bool? animate;

  @override
  State<LearningQuoteLine> createState() => _LearningQuoteLineState();
}

class _LearningQuoteLineState extends State<LearningQuoteLine> {
  List<LearningQuote> quotes = const [];

  @override
  void initState() {
    super.initState();
    quotes = widget.quotes ?? bundledLearningQuotes;
    if (widget.quotes == null) {
      final library = widget.library ?? deviceQuoteLibrary();
      library.load().then((value) {
        if (!mounted || value.isEmpty) return;
        setState(() => quotes = value);
      });
    }
  }

  @override
  void didUpdateWidget(covariant LearningQuoteLine oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.quotes != null) quotes = widget.quotes!;
  }

  @override
  Widget build(BuildContext context) {
    final line = quotes.map((quote) => quote.line).join('    •    ');
    const colors = [Color(0xFF175C9C), Color(0xFF8B2865), Color(0xFF276443), Color(0xFF95521C), Color(0xFF6040A0)];
    final spans = TextSpan(children: [
      for (var i = 0; i < quotes.length; i++) ...[
        if (i > 0) const TextSpan(text: '    •    '),
        TextSpan(text: quotes[i].line, style: TextStyle(color: colors[i % colors.length])),
      ],
    ]);
    final reduce = MediaQuery.disableAnimationsOf(context);
    final animate = widget.animate ?? !reduce;
    final style = Theme.of(context).textTheme.bodySmall?.copyWith(
      fontSize: 12,
      height: 1.2,
      color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.72),
    );
    return Semantics(
      label: 'Learning quotes. $line',
      child: SizedBox(
        height: 18,
        child: animate
            ? _QuoteMarquee(text: spans, style: style)
            : Text.rich(spans, maxLines: 1, overflow: TextOverflow.ellipsis, style: style),
      ),
    );
  }
}

class _QuoteMarquee extends StatefulWidget {
  const _QuoteMarquee({required this.text, required this.style});

  final TextSpan text;
  final TextStyle? style;

  @override
  State<_QuoteMarquee> createState() => _QuoteMarqueeState();
}

class _QuoteMarqueeState extends State<_QuoteMarquee>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 24),
  );

  @override
  void initState() {
    super.initState();
    _controller.repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final painter = TextPainter(
          text: TextSpan(children: [widget.text], style: widget.style),
          textDirection: TextDirection.ltr,
          maxLines: 1,
        )..layout();
        final textWidth = painter.width;
        final gap = 48.0;
        final travel = textWidth + gap;
        final duration = Duration(milliseconds: (travel / 24 * 1000).round().clamp(1000, 86400000));
        if (_controller.duration != duration) {
          _controller.duration = duration;
          _controller.repeat();
        }
        return ClipRect(
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, child) {
              final dx = -travel * _controller.value;
              return Transform.translate(offset: Offset(dx, 0), child: child);
            },
            child: OverflowBox(
              alignment: Alignment.centerLeft,
              minWidth: 0,
              maxWidth: double.infinity,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text.rich(widget.text, maxLines: 1, style: widget.style),
                  SizedBox(width: gap),
                  Text.rich(widget.text, maxLines: 1, style: widget.style),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
