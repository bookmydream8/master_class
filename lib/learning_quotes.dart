import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class LearningQuote {
  const LearningQuote({required this.text, required this.author});

  final String text;
  final String author;

  String get line => '$text by $author';

  Map<String, String> toJson() => {'text': text, 'author': author};

  static LearningQuote? fromJson(Object? value) {
    if (value is! Map) return null;
    final text = (value['text'] ?? value['q'] ?? '').toString().trim();
    final author = (value['author'] ?? value['a'] ?? '').toString().trim();
    if (text.isEmpty) return null;
    return LearningQuote(
      text: text,
      author: author.isEmpty ? 'Unknown' : author,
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

/// About 30 learning lines used offline and when the quote API fails.
const bundledLearningQuotes = <LearningQuote>[
  LearningQuote(text: 'Live as if you were to die tomorrow. Learn as if you were to live forever.', author: 'Mahatma Gandhi'),
  LearningQuote(text: 'The beautiful thing about learning is that nobody can take it away from you.', author: 'B.B. King'),
  LearningQuote(text: 'Tell me and I forget. Teach me and I remember. Involve me and I learn.', author: 'Benjamin Franklin'),
  LearningQuote(text: 'Education is the most powerful weapon which you can use to change the world.', author: 'Nelson Mandela'),
  LearningQuote(text: 'An investment in knowledge pays the best interest.', author: 'Benjamin Franklin'),
  LearningQuote(text: 'The more that you read, the more things you will know.', author: 'Dr. Seuss'),
  LearningQuote(text: 'Learning never exhausts the mind.', author: 'Leonardo da Vinci'),
  LearningQuote(text: 'Develop a passion for learning. If you do, you will never cease to grow.', author: 'Anthony J. D\'Angelo'),
  LearningQuote(text: 'Change is the end result of all true learning.', author: 'Leo Buscaglia'),
  LearningQuote(text: 'I am still learning.', author: 'Michelangelo'),
  LearningQuote(text: 'Study the past if you would define the future.', author: 'Confucius'),
  LearningQuote(text: 'The expert in anything was once a beginner.', author: 'Helen Hayes'),
  LearningQuote(text: 'Wisdom is not a product of schooling but of the lifelong attempt to acquire it.', author: 'Albert Einstein'),
  LearningQuote(text: 'It is what we know already that often prevents us from learning.', author: 'Claude Bernard'),
  LearningQuote(text: 'Anyone who stops learning is old, whether at twenty or eighty.', author: 'Henry Ford'),
  LearningQuote(text: 'Learning is a treasure that will follow its owner everywhere.', author: 'Chinese proverb'),
  LearningQuote(text: 'The capacity to learn is a gift; the ability to learn is a skill; the willingness to learn is a choice.', author: 'Brian Herbert'),
  LearningQuote(text: 'Education is not the filling of a pail, but the lighting of a fire.', author: 'William Butler Yeats'),
  LearningQuote(text: 'A person who never made a mistake never tried anything new.', author: 'Albert Einstein'),
  LearningQuote(text: 'The mind is not a vessel to be filled, but a fire to be kindled.', author: 'Plutarch'),
  LearningQuote(text: 'Practice is the hardest part of learning, and training is the essence of transformation.', author: 'Ann Voskamp'),
  LearningQuote(text: 'You do not learn to walk by following rules. You learn by doing, and by falling over.', author: 'Richard Branson'),
  LearningQuote(text: 'Curiosity is the wick in the candle of learning.', author: 'William Arthur Ward'),
  LearningQuote(text: 'The beautiful part of learning is that no one can take it away from you.', author: 'B.B. King'),
  LearningQuote(text: 'Small daily improvements are the key to staggering long-term results.', author: 'Unknown'),
  LearningQuote(text: 'Learn from yesterday, live for today, hope for tomorrow.', author: 'Albert Einstein'),
  LearningQuote(text: 'A good teacher can inspire hope, ignite the imagination, and instill a love of learning.', author: 'Brad Henry'),
  LearningQuote(text: 'The roots of education are bitter, but the fruit is sweet.', author: 'Aristotle'),
  LearningQuote(text: 'To teach is to learn twice.', author: 'Joseph Joubert'),
  LearningQuote(text: 'What we learn with pleasure we never forget.', author: 'Alfred Mercier'),
];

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
