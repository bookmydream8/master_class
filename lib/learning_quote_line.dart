import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import 'learning_quotes.dart';

/// Indian wisdom cards. Home uses curated quotes instead of a generic API feed.
class LearningQuoteLine extends StatefulWidget {
  const LearningQuoteLine({super.key, this.quotes, this.library, this.animate});
  final List<LearningQuote>? quotes;
  final QuoteLibrary? library;
  final bool? animate;
  @override
  State<LearningQuoteLine> createState() => _LearningQuoteLineState();
}

class _LearningQuoteLineState extends State<LearningQuoteLine> {
  late List<LearningQuote> quotes = widget.quotes ?? bundledLearningQuotes;
  final random = Random();
  Timer? timer;
  int index = 0;
  bool rotate = false;

  @override
  void initState() {
    super.initState();
    if (widget.quotes == null && quotes.isNotEmpty) {
      index = random.nextInt(quotes.length);
    }
    if (widget.quotes == null && widget.library != null) {
      widget.library!.load().then((value) {
        if (mounted && value.isNotEmpty) {
          setState(() {
            quotes = value;
            index = 0;
          });
        }
      });
    }
  }

  void configureTimer() {
    final enabled =
        (widget.animate ?? true) && !MediaQuery.disableAnimationsOf(context);
    if (rotate == enabled && timer != null) return;
    rotate = enabled;
    timer?.cancel();
    timer = null;
    if (enabled) {
      timer = Timer.periodic(const Duration(seconds: 12), (_) {
        if (mounted && quotes.length > 1) {
          setState(
            () => index = widget.quotes != null
                ? (index + 1) % quotes.length
                : nextLearningQuoteIndex(quotes, index, random),
          );
        }
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    configureTimer();
  }

  @override
  void didUpdateWidget(covariant LearningQuoteLine oldWidget) {
    super.didUpdateWidget(oldWidget);
    quotes = widget.quotes ?? quotes;
    if (index >= quotes.length) index = 0;
    configureTimer();
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (quotes.isEmpty) return const SizedBox.shrink();
    const palettes = [
      [Color(0xFFF3D080), Color(0xFFF2C17C), Color(0xFFF0B799)],
      [Color(0xFFF1B58E), Color(0xFFF2CB8B), Color(0xFFF5D9A6)],
      [Color(0xFFF1CC74), Color(0xFFF0B97C), Color(0xFFEDB09B)],
    ];
    const inks = [Color(0xFF67431F), Color(0xFF713E25), Color(0xFF654C1C)];
    final quote = quotes[index];
    return Semantics(
      label: quote.line,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: const Color(0xFFD58A32)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x12885322),
              blurRadius: 10,
              offset: Offset(0, 4),
            ),
          ],
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: palettes[index % palettes.length]
                .map(
                  (color) => Color.lerp(color, const Color(0xFF995A23), .06)!,
                )
                .toList(),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              quote.text,
              key: const Key('wisdom-quote'),
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                height: 1.5,
                fontWeight: FontWeight.w600,
                color: inks[index % inks.length],
              ),
            ),
            const SizedBox(height: 6),
            Text(
              quote.author,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.labelSmall
                  ?.copyWith(height: 1.4, color: inks[index % inks.length]),
            ),
          ],
        ),
      ),
    );
  }
}
