import 'dart:convert';
import 'dart:math';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class LearningQuote {
  const LearningQuote({required this.text, required this.author, this.topic = 'learning'});

  final String text;
  final String author;
  final String topic;

  String get line => '$text by $author';

  Map<String, String> toJson() => {'text': text, 'author': author, 'topic': topic};

  static LearningQuote? fromJson(Object? value) {
    if (value is! Map) return null;
    final text = (value['text'] ?? value['q'] ?? '').toString().trim();
    final author = (value['author'] ?? value['a'] ?? '').toString().trim();
    if (text.isEmpty) return null;
    return LearningQuote(
      text: text,
      author: author.isEmpty ? 'Unknown' : author,
      topic: (value['topic'] ?? 'learning').toString(),
    );
  }
}

const quoteCacheTtl = Duration(days: 1);
const quoteFetchTimeout = Duration(seconds: 4);
const _cacheKey = 'learning_quotes_v1';
const _cacheAtKey = 'learning_quotes_v1_at';

/// ZenQuotes random set. No key. The app falls back when this is unreachable.
const zenQuotesUri = 'https://zenquotes.io/api/quotes';

List<LearningQuote> parseZenQuotes(String body) {
  final data = jsonDecode(body);
  if (data is! List) return const [];
  final quotes = <LearningQuote>[];
  for (final item in data) {
    final quote = LearningQuote.fromJson(item);
    if (quote != null) quotes.add(quote);
  }
  return quotes;
}

/// Short original paraphrases, with verse references, for Indian wisdom cards.
/// Sources: holy-bhagavad-gita.org (2.47, 4.38, 4.39, 6.5, 6.26),
/// thekural.org/chapter/40 (391, 396, 400), dhammapada.com/translation (25).
const bundledLearningQuotes = <LearningQuote>[
  // Original reflections, labelled as such instead of attributing them to people.
  LearningQuote(text: 'A good question can open a new world.', author: 'Curiosity · original reflection', topic: 'curiosity'),
  LearningQuote(text: 'Small steps, repeated, become lasting progress.', author: 'Growth · original reflection', topic: 'growth'),
  LearningQuote(text: 'A little kindness can change another person’s day.', author: 'Kindness · original reflection', topic: 'kindness'),
  LearningQuote(text: 'Make room for a new idea before judging it.', author: 'Creativity · original reflection', topic: 'creativity'),
  LearningQuote(text: 'Listen to understand, then speak with care.', author: 'Communication · original reflection', topic: 'communication'),
  LearningQuote(text: 'Rest gives tomorrow’s effort a stronger start.', author: 'Balance · original reflection', topic: 'balance'),
  LearningQuote(text: 'Practice turns a difficult step into a familiar one.', author: 'Practice · original reflection', topic: 'practice'),
  LearningQuote(text: 'Courage can begin with one honest attempt.', author: 'Courage · original reflection', topic: 'courage'),
  LearningQuote(text: 'Share what you know; learn what others can teach.', author: 'Community · original reflection', topic: 'community'),
  LearningQuote(text: 'Notice one good thing in an ordinary day.', author: 'Gratitude · original reflection', topic: 'gratitude'),
  LearningQuote(text: 'An error becomes useful when you learn from it.', author: 'Learning · original reflection', topic: 'learning'),
  LearningQuote(text: 'Give your attention to the step you can take now.', author: 'Focus · original reflection', topic: 'focus'),
  LearningQuote(text: 'Your next attempt can be wiser than your last.', author: 'Resilience · original reflection', topic: 'resilience'),
  LearningQuote(text: 'Different minds can build something new together.', author: 'Teamwork · original reflection', topic: 'teamwork'),
  LearningQuote(text: 'Leave a little time to wonder and explore.', author: 'Discovery · original reflection', topic: 'discovery'),
  LearningQuote(text: 'Patient care helps both skills and friendships grow.', author: 'Patience · original reflection', topic: 'patience'),
  LearningQuote(text: 'Let knowledge cleanse and illuminate your life.', author: 'Bhagavad Gita 4.38 · paraphrase', topic: 'scripture'),
  LearningQuote(text: 'Act with care, without clinging to the reward.', author: 'Bhagavad Gita 2.47 · paraphrase', topic: 'scripture'),
  LearningQuote(text: 'Dedication and self-discipline lead to wisdom.', author: 'Bhagavad Gita 4.39 · paraphrase', topic: 'scripture'),
  LearningQuote(text: 'Lift yourself through a well-guided mind.', author: 'Bhagavad Gita 6.5 · paraphrase', topic: 'scripture'),
  LearningQuote(text: 'When the mind wanders, gently bring it back.', author: 'Bhagavad Gita 6.26 · paraphrase', topic: 'scripture'),
  LearningQuote(text: 'Learn thoroughly, then live what you have learned.', author: 'Tirukkural 391 · paraphrase', topic: 'scripture'),
  LearningQuote(text: 'Wisdom deepens as learning deepens.', author: 'Tirukkural 396 · paraphrase', topic: 'scripture'),
  LearningQuote(text: 'Learning is wealth that cannot be destroyed.', author: 'Tirukkural 400 · paraphrase', topic: 'scripture'),
  LearningQuote(text: 'Diligence and awareness help wisdom flourish.', author: 'Dhammapada 25 · paraphrase', topic: 'scripture'),
];

/// Prefer a different topic, including between scripture entries.
int nextLearningQuoteIndex(List<LearningQuote> quotes, int current, Random random) {
  if (quotes.length < 2) return 0;
  final differentTopics = [for (var i = 0; i < quotes.length; i++)
    if (i != current && quotes[i].topic != quotes[current].topic) i];
  final choices = differentTopics.isNotEmpty ? differentTopics :
    [for (var i = 0; i < quotes.length; i++) if (i != current) i];
  return choices[random.nextInt(choices.length)];
}

class CachedQuotes {
  const CachedQuotes({required this.quotes, required this.savedAt});

  final List<LearningQuote> quotes;
  final DateTime savedAt;
}

typedef QuoteFetcher = Future<List<LearningQuote>> Function();
typedef QuoteCacheReader = Future<CachedQuotes?> Function();
typedef QuoteCacheWriter = Future<void> Function(List<LearningQuote> quotes, DateTime savedAt);

class QuoteLibrary {
  QuoteLibrary({
    required this.fetch,
    required this.readCache,
    required this.writeCache,
    DateTime Function()? clock,
    this.fallback = bundledLearningQuotes,
  }) : clock = clock ?? DateTime.now;

  final QuoteFetcher fetch;
  final QuoteCacheReader readCache;
  final QuoteCacheWriter writeCache;
  final DateTime Function() clock;
  final List<LearningQuote> fallback;

  Future<List<LearningQuote>> load() async {
    try {
      final cached = await readCache();
      if (cached != null &&
          cached.quotes.isNotEmpty &&
          clock().difference(cached.savedAt) < quoteCacheTtl) {
        return cached.quotes;
      }
    } catch (_) {}
    try {
      final fresh = await fetch().timeout(quoteFetchTimeout);
      if (fresh.isNotEmpty) {
        try {
          await writeCache(fresh, clock());
        } catch (_) {}
        return fresh;
      }
    } catch (_) {}
    return fallback;
  }
}

Future<List<LearningQuote>> fetchZenQuotes(http.Client client) async {
  final response = await client.get(Uri.parse(zenQuotesUri));
  if (response.statusCode != 200) {
    throw StateError('Quote request failed');
  }
  return parseZenQuotes(response.body);
}

QuoteLibrary deviceQuoteLibrary({http.Client? client}) {
  final httpClient = client ?? http.Client();
  return QuoteLibrary(
    fetch: () => fetchZenQuotes(httpClient),
    readCache: () async {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_cacheKey);
      final at = prefs.getInt(_cacheAtKey);
      if (raw == null || at == null) return null;
      final data = jsonDecode(raw);
      if (data is! List) return null;
      final quotes = data.map(LearningQuote.fromJson).whereType<LearningQuote>().toList();
      return CachedQuotes(
        quotes: quotes,
        savedAt: DateTime.fromMillisecondsSinceEpoch(at),
      );
    },
    writeCache: (quotes, savedAt) async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _cacheKey,
        jsonEncode(quotes.map((quote) => quote.toJson()).toList()),
      );
      await prefs.setInt(_cacheAtKey, savedAt.millisecondsSinceEpoch);
    },
  );
}
