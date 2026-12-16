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
    if (widget.quotes == null && quotes.isNotEmpty) index = random.nextInt(quotes.length);
    if (widget.quotes == null && widget.library != null) {
      widget.library!.load().then((value) {
        if (mounted && value.isNotEmpty) setState(() { quotes = value; index = 0; });
      });
    }
  }

  void configureTimer() {
    final enabled = (widget.animate ?? true) && !MediaQuery.disableAnimationsOf(context);
    if (rotate == enabled && timer != null) return;
    rotate = enabled;
    timer?.cancel();
    timer = null;
    if (enabled) {
      timer = Timer.periodic(const Duration(seconds: 12), (_) {
        if (mounted && quotes.length > 1) setState(() => index = widget.quotes != null ? (index + 1) % quotes.length : nextLearningQuoteIndex(quotes, index, random));
      });
    }
  }

  @override
  void didChangeDependencies() { super.didChangeDependencies(); configureTimer(); }
  @override
  void didUpdateWidget(covariant LearningQuoteLine oldWidget) {
    super.didUpdateWidget(oldWidget);
    quotes = widget.quotes ?? quotes;
    if (index >= quotes.length) index = 0;
    configureTimer();
  }
  @override
  void dispose() { timer?.cancel(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    if (quotes.isEmpty) return const SizedBox.shrink();
    const palettes = [
      [Color(0xFFFFE0A3), Color(0xFFFFEBC4), Color(0xFFFFD5B8)],
      [Color(0xFFFFD4AF), Color(0xFFFFE4BD), Color(0xFFFFEAA8)],
      [Color(0xFFFFEDAA), Color(0xFFFFDBA8), Color(0xFFFFD7BD)],
    ];
    const inks = [Color(0xFF67431F), Color(0xFF713E25), Color(0xFF654C1C)];
    final quote = quotes[index];
    return Semantics(label: quote.line, child: Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE6BD7C)),
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: palettes[index % palettes.length]),
      ),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(quote.text, key: const Key('wisdom-quote'), textAlign: TextAlign.center,
          maxLines: 2, overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(height: 1.5, fontWeight: FontWeight.w600, color: inks[index % inks.length])),
        const SizedBox(height: 6),
        Text(quote.author, textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(height: 1.4, color: inks[index % inks.length])),
      ]),
    ));
  }
}
