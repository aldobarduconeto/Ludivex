import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/library_game.dart';
import 'preferences_store.dart';

class CoverCandidate {
  const CoverCandidate({
    required this.title,
    required this.coverUrl,
    required this.source,
    this.thumbUrl,
    this.fallbackUrl,
  });

  final String title;
  final String coverUrl;
  final String source;
  final String? thumbUrl;
  final String? fallbackUrl;

  String get previewUrl => thumbUrl ?? coverUrl;
}

class _CoverCacheEntry {
  const _CoverCacheEntry({
    required this.fetchedAt,
    this.url,
    this.source,
    this.manual = false,
  });

  final String? url;
  final String? source;
  final DateTime fetchedAt;
  final bool manual;

  bool get hasCover => url != null && url!.isNotEmpty;

  bool isFresh(DateTime now) {
    if (manual) return true;
    final maxAge = hasCover
        ? const Duration(days: 30)
        : const Duration(hours: 24);
    return now.difference(fetchedAt) < maxAge;
  }

  Map<String, dynamic> toJson() => {
    if (url != null && url!.isNotEmpty) 'url': url,
    if (source != null && source!.isNotEmpty) 'source': source,
    'at': fetchedAt.millisecondsSinceEpoch,
    if (manual) 'manual': true,
  };

  static _CoverCacheEntry? fromJson(Map<String, dynamic> json) {
    final at = json['at'];
    if (at is! int) return null;
    final rawUrl = json['url'];
    return _CoverCacheEntry(
      url: rawUrl == null ? null : LibraryGame.sanitizeCoverUrl(rawUrl),
      source: json['source'] is String ? json['source'] as String : null,
      fetchedAt: DateTime.fromMillisecondsSinceEpoch(at),
      manual: json['manual'] == true,
    );
  }
}

/// Fetches vertical library box art automatically from public store catalogs
/// (Steam, Epic Games Store and GOG) without any Twitch account or API keys.
class LibraryCoverService extends ChangeNotifier {
  LibraryCoverService({http.Client? client})
    : _client = client ?? http.Client();

  static final instance = LibraryCoverService();
  static const cacheStorageKey = 'library.covers.v1';
  static const _maxCacheEntries = 1000;
  static const _concurrency = 3;

  static final _trademarkPattern = RegExp(r'[™®©]');
  static final _bracketTagPattern = RegExp(
    r'\s*(?:\[[^\]]*\]|\((?:pc|windows|steam|epic|gog|ea|ubisoft|mac|linux|demo|beta|20\d{2}|19\d{2})\))\s*',
    caseSensitive: false,
  );
  static final _editionSuffixPattern = RegExp(
    r'(?:\s*[:\-–—]\s*|\s+)(?:'
    r'definitive edition|game of the year(?: edition)?|goty(?: edition)?|'
    r'complete(?: edition)?|ultimate(?: edition)?|deluxe(?: edition)?|'
    r"director'?s cut|enhanced(?: edition)?|special(?: edition)?|"
    r'gold(?: edition)?|anniversary(?: edition)?|legendary(?: edition)?|'
    r'remastered|hd edition|standard edition|pc edition'
    r')\s*$',
    caseSensitive: false,
  );
  static final _nonGamePattern = RegExp(
    r'(?:^|\b)(?:steamworks common redistributables|steam linux runtime|'
    r'proton\s+\d|proton experimental|directx|visual c\+\+|redistributable|'
    r'dedicated server|benchmark tool)(?:\b|$)',
    caseSensitive: false,
  );

  static const _abbreviations = <String, String>{
    'ac': "Assassin's Creed",
    're': 'Resident Evil',
    'gta': 'Grand Theft Auto',
    'rdr': 'Red Dead Redemption',
    'rdr2': 'Red Dead Redemption 2',
    'cod': 'Call of Duty',
    'tes': 'The Elder Scrolls',
    'lol': 'League of Legends',
    'csgo': 'Counter-Strike: Global Offensive',
    'cs2': 'Counter-Strike 2',
    'bf': 'Battlefield',
    'nfs': 'Need for Speed',
    'mk': 'Mortal Kombat',
    'ff': 'Final Fantasy',
    'gow': 'God of War',
    'tlou': 'The Last of Us',
  };

  final http.Client _client;
  SharedPreferencesAsync? _storage;
  final Map<String, _CoverCacheEntry> _cache = {};
  final Set<String> _inFlight = {};
  Future<void> _writeQueue = Future.value();

  bool _fetching = false;
  int _completedCount = 0;
  int _totalCount = 0;

  bool get fetching => _fetching;
  int get completedCount => _completedCount;
  int get totalCount => _totalCount;

  static String normalizeKey(String title) => title
      .replaceAll(_trademarkPattern, '')
      .toLowerCase()
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  static bool isLikelyNonGameTool(String title) =>
      _nonGamePattern.hasMatch(normalizeKey(title));

  static String cleanTitleForSearch(String raw) {
    var text = raw
        .replaceAll(_trademarkPattern, '')
        .replaceAll(_bracketTagPattern, ' ')
        .replaceAll('_', ' ')
        .replaceAll(RegExp(r'\s+[-–—]\s+'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (text.isEmpty) return raw.trim();

    final parts = text.split(' ');
    final firstLower = parts.first.toLowerCase();
    if (_abbreviations.containsKey(firstLower)) {
      if (parts.length == 1 && firstLower == 'rdr2') {
        text = _abbreviations[firstLower]!;
      } else if (parts.length >= 2) {
        parts[0] = _abbreviations[firstLower]!;
        text = parts.join(' ');
      }
    }
    return text.trim();
  }

  static List<String> searchVariants(String rawTitle) {
    final cleaned = cleanTitleForSearch(rawTitle);
    if (cleaned.isEmpty) return const [];
    final variants = <String>[cleaned];
    final withoutEdition = cleaned
        .replaceFirst(_editionSuffixPattern, '')
        .trim();
    if (withoutEdition.isNotEmpty &&
        withoutEdition.toLowerCase() != cleaned.toLowerCase()) {
      variants.add(withoutEdition);
    }
    return variants;
  }

  static String? steamAppIdFromTarget(String target) {
    final uri = Uri.tryParse(target.trim());
    if (uri == null) return null;
    final segments = uri.pathSegments;
    if (uri.scheme == 'steam' &&
        const {'run', 'rungameid', 'launch', 'install'}.contains(uri.host) &&
        segments.isNotEmpty) {
      return _validSteamId(segments.first);
    }
    if (const {'https', 'http'}.contains(uri.scheme) &&
        const {
          'store.steampowered.com',
          'steamcommunity.com',
        }.contains(uri.host) &&
        segments.length >= 2 &&
        segments.first == 'app') {
      return _validSteamId(segments[1]);
    }
    return null;
  }

  static String? _validSteamId(String value) {
    final id = int.tryParse(value);
    return id != null && id > 0 && id <= 0xffffffff ? id.toString() : null;
  }

  static String steamVerticalCoverUrl(String appId, {bool hd = true}) =>
      'https://shared.fastly.steamstatic.com/store_item_assets/steam/apps/$appId/'
      '${hd ? 'library_600x900_2x.jpg' : 'library_600x900.jpg'}';

  static String steamHeaderUrl(String appId) =>
      'https://shared.fastly.steamstatic.com/store_item_assets/steam/apps/$appId/header.jpg';

  Future<void> load({SharedPreferencesAsync? storage}) async {
    _storage = storage ?? await PreferencesStore.open();
    final rawCache = await _storage!.getString(cacheStorageKey);
    if (rawCache != null && rawCache.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawCache);
        if (decoded is Map) {
          _cache.clear();
          for (final entry in decoded.entries) {
            if (entry.key is String && entry.value is Map) {
              final parsed = _CoverCacheEntry.fromJson(
                Map<String, dynamic>.from(entry.value as Map),
              );
              if (parsed != null) _cache[entry.key as String] = parsed;
            }
          }
        }
      } on Object {
        // Ignore damaged cache snapshots.
      }
    }
    notifyListeners();
  }

  String? coverFor(LibraryGame game) {
    final direct = LibraryGame.sanitizeCoverUrl(game.coverUrl);
    if (direct != null) return direct;
    final entry = _cache[normalizeKey(game.title)];
    return entry?.hasCover == true ? entry!.url : null;
  }

  bool isLoadingCover(LibraryGame game) =>
      _inFlight.contains(normalizeKey(game.title));

  int coveredCount(Iterable<LibraryGame> games) {
    var count = 0;
    for (final game in games) {
      if (coverFor(game) != null) count++;
    }
    return count;
  }

  Future<String> resolveSelectedUrl(CoverCandidate candidate) async {
    if (candidate.source == 'Steam') {
      final appId = _extractSteamAppIdFromAssetUrl(candidate.coverUrl);
      if (appId != null) {
        final verified = await _pickReachableSteamCover(appId);
        if (verified != null) return verified;
      }
    }
    return candidate.coverUrl;
  }

  Future<void> setManualCover(
    String title,
    String? url, {
    String? source,
  }) async {
    final key = normalizeKey(title);
    if (key.isEmpty) return;
    final sanitized = LibraryGame.sanitizeCoverUrl(url);
    if (sanitized == null) {
      _cache.remove(key);
    } else {
      _cache[key] = _CoverCacheEntry(
        url: sanitized,
        source: source,
        fetchedAt: DateTime.now(),
        manual: true,
      );
    }
    notifyListeners();
    await _persistCache();
  }

  Future<void> clearCache() async {
    _cache.clear();
    notifyListeners();
    await _persistCache();
  }

  Future<int> fetchMissingCovers(
    Iterable<LibraryGame> games, {
    bool force = false,
  }) async {
    if (_fetching) return 0;
    final now = DateTime.now();
    final pending = <String, LibraryGame>{};
    for (final game in games) {
      if (LibraryGame.sanitizeCoverUrl(game.coverUrl) != null) continue;
      final key = normalizeKey(game.title);
      if (key.isEmpty || isLikelyNonGameTool(game.title)) continue;
      final cached = _cache[key];
      if (cached != null) {
        if (cached.manual) continue;
        if (!force && cached.isFresh(now)) continue;
      }
      pending.putIfAbsent(key, () => game);
    }
    if (pending.isEmpty) return 0;

    _fetching = true;
    _completedCount = 0;
    _totalCount = pending.length;
    _inFlight.addAll(pending.keys);
    notifyListeners();

    var foundCount = 0;
    final queue = pending.entries.toList();
    var cursor = 0;

    Future<void> worker() async {
      while (true) {
        final index = cursor++;
        if (index >= queue.length) return;
        final entry = queue[index];
        try {
          final match = await _resolveGameCover(entry.value);
          if (match != null) {
            _cache[entry.key] = _CoverCacheEntry(
              url: match.coverUrl,
              source: match.source,
              fetchedAt: DateTime.now(),
            );
            foundCount++;
          } else {
            _cache[entry.key] = _CoverCacheEntry(fetchedAt: DateTime.now());
          }
        } catch (_) {
          // Leave uncached on transient network errors so a future open retries.
        } finally {
          _inFlight.remove(entry.key);
          _completedCount++;
          notifyListeners();
        }
      }
    }

    try {
      await Future.wait(
        List.generate(
          queue.length < _concurrency ? queue.length : _concurrency,
          (_) => worker(),
        ),
      );
      await _persistCache();
      return foundCount;
    } finally {
      _fetching = false;
      _inFlight.clear();
      notifyListeners();
    }
  }

  Future<List<CoverCandidate>> searchCovers(String query) async {
    final cleaned = cleanTitleForSearch(query);
    if (cleaned.isEmpty) return const [];

    final batches = await Future.wait([
      _searchSteam(cleaned).catchError((Object _) => const <CoverCandidate>[]),
      _searchEpic(cleaned).catchError((Object _) => const <CoverCandidate>[]),
      _searchGog(cleaned).catchError((Object _) => const <CoverCandidate>[]),
    ]);

    final combined = <CoverCandidate>[];
    final seenUrls = <String>{};
    for (final list in batches) {
      for (final item in list) {
        if (seenUrls.add(item.coverUrl)) {
          combined.add(item);
        }
      }
    }
    combined.sort((a, b) {
      final scoreB = _scoreTitle(cleaned, cleaned, b.title);
      final scoreA = _scoreTitle(cleaned, cleaned, a.title);
      return scoreB.compareTo(scoreA);
    });
    return combined;
  }

  Future<CoverCandidate?> _resolveGameCover(LibraryGame game) async {
    // 1. Direct Steam AppID from launch target (fastest & exact).
    final directSteamId = steamAppIdFromTarget(game.target);
    if (directSteamId != null) {
      final url = await _pickReachableSteamCover(directSteamId);
      if (url != null) {
        return CoverCandidate(
          title: game.title,
          coverUrl: url,
          source: 'Steam',
        );
      }
    }

    final variants = searchVariants(game.title);
    if (variants.isEmpty) return null;

    final isEpic = game.source.toLowerCase().contains('epic');
    final isGog = game.source.toLowerCase().contains('gog');

    for (final query in variants) {
      // Order providers by the game's storefront first, then fallbacks.
      final providers = isEpic
          ? [_searchEpic, _searchSteam, _searchGog]
          : isGog
          ? [_searchGog, _searchSteam, _searchEpic]
          : [_searchSteam, _searchEpic, _searchGog];

      for (final provider in providers) {
        List<CoverCandidate> candidates;
        try {
          candidates = await provider(query);
        } catch (_) {
          continue;
        }
        final best = _pickBest(game.title, query, candidates);
        if (best != null) {
          if (best.source == 'Steam') {
            final appId = _extractSteamAppIdFromAssetUrl(best.coverUrl);
            if (appId != null) {
              final verified = await _pickReachableSteamCover(appId);
              if (verified != null) {
                return CoverCandidate(
                  title: best.title,
                  coverUrl: verified,
                  source: 'Steam',
                );
              }
            }
          }
          return best;
        }
      }
    }
    return null;
  }

  Future<String?> _pickReachableSteamCover(String appId) async {
    final candidates = [
      steamVerticalCoverUrl(appId, hd: true),
      steamVerticalCoverUrl(appId, hd: false),
      steamHeaderUrl(appId),
    ];
    for (final url in candidates) {
      try {
        final response = await _client
            .head(Uri.parse(url))
            .timeout(const Duration(seconds: 6));
        if (response.statusCode == 200) return url;
      } catch (_) {
        // Try next candidate.
      }
    }
    return null;
  }

  static String? _extractSteamAppIdFromAssetUrl(String url) {
    final match = RegExp(r'/steam/apps/(\d+)/').firstMatch(url);
    return match?[1];
  }

  Future<List<CoverCandidate>> _searchSteam(String query) async {
    final response = await _client
        .get(
          Uri.https('store.steampowered.com', '/api/storesearch/', {
            'term': query,
            'l': 'english',
            'cc': 'us',
          }),
          headers: const {'Accept': 'application/json'},
        )
        .timeout(const Duration(seconds: 10));
    if (response.statusCode != 200) return const [];

    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    final items = decoded is Map ? decoded['items'] : null;
    if (items is! List) return const [];

    final results = <CoverCandidate>[];
    final seen = <String>{};
    for (final item in items.whereType<Map>()) {
      final id = _validSteamId('${item['id'] ?? ''}');
      final name = item['name']?.toString().trim() ?? '';
      if (id == null || name.isEmpty || !seen.add(id)) continue;
      results.add(
        CoverCandidate(
          title: name,
          coverUrl: steamVerticalCoverUrl(id, hd: true),
          thumbUrl: steamVerticalCoverUrl(id, hd: false),
          fallbackUrl: steamHeaderUrl(id),
          source: 'Steam',
        ),
      );
      if (results.length >= 10) break;
    }
    return results;
  }

  Future<List<CoverCandidate>> _searchEpic(String query) async {
    final response = await _client
        .post(
          Uri.https('api.egdata.app', '/search/v2/search', {
            'country': 'US',
            'locale': 'en-US',
          }),
          headers: const {
            'Accept': 'application/json',
            'Content-Type': 'application/json',
          },
          body: jsonEncode({
            'title': query,
            'page': 1,
            'limit': 10,
          }),
        )
        .timeout(const Duration(seconds: 10));
    if (response.statusCode != 200) return const [];

    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    final offers = decoded is Map ? decoded['offers'] : null;
    if (offers is! List) return const [];

    final results = <CoverCandidate>[];
    for (final item in offers.whereType<Map>()) {
      final title = item['title']?.toString().trim() ?? '';
      if (title.isEmpty) continue;
      final images = item['keyImages'] as List? ?? const [];
      final url = _pickEpicVerticalImage(images);
      if (url == null) continue;
      results.add(
        CoverCandidate(title: title, coverUrl: url, source: 'Epic Games'),
      );
    }
    return results;
  }

  static String? _pickEpicVerticalImage(List<dynamic> images) {
    const preferredTypes = [
      'OfferImageTall',
      'DieselStoreFrontTall',
      'Thumbnail',
      'CodeRedemption_340x440',
      'OfferImageWide',
      'DieselStoreFrontWide',
    ];
    for (final type in preferredTypes) {
      for (final img in images.whereType<Map>()) {
        if (img['type']?.toString() == type) {
          final clean = LibraryGame.sanitizeCoverUrl(img['url']);
          if (clean != null) return clean;
        }
      }
    }
    for (final img in images.whereType<Map>()) {
      final clean = LibraryGame.sanitizeCoverUrl(img['url']);
      if (clean != null) return clean;
    }
    return null;
  }

  Future<List<CoverCandidate>> _searchGog(String query) async {
    final response = await _client
        .get(
          Uri.https('catalog.gog.com', '/v1/catalog', {
            'query': 'like:$query',
            'productType': 'in:game,pack',
            'limit': '8',
          }),
          headers: const {'Accept': 'application/json'},
        )
        .timeout(const Duration(seconds: 10));
    if (response.statusCode != 200) return const [];

    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    final products = decoded is Map ? decoded['products'] : null;
    if (products is! List) return const [];

    final results = <CoverCandidate>[];
    for (final item in products.whereType<Map>()) {
      final title = item['title']?.toString().trim() ?? '';
      if (title.isEmpty) continue;
      final rawUrl = item['coverVertical'] ?? item['coverHorizontal'];
      final clean = LibraryGame.sanitizeCoverUrl(rawUrl);
      if (clean == null) continue;
      results.add(CoverCandidate(title: title, coverUrl: clean, source: 'GOG'));
    }
    return results;
  }

  static String _canonical(String input) => input
      .replaceAll(_trademarkPattern, '')
      .toLowerCase()
      .replaceAll(RegExp(r"['’]"), '')
      .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  static Set<String> _tokens(String canonical) =>
      canonical.split(' ').where((t) => t.isNotEmpty).toSet();

  static CoverCandidate? _pickBest(
    String originalTitle,
    String queryTitle,
    List<CoverCandidate> candidates,
  ) {
    if (candidates.isEmpty) return null;
    CoverCandidate? best;
    var bestScore = double.negativeInfinity;
    for (final candidate in candidates) {
      final score = _scoreTitle(originalTitle, queryTitle, candidate.title);
      if (score > bestScore) {
        bestScore = score;
        best = candidate;
      }
    }
    return bestScore >= 180 ? best : null;
  }

  static double _scoreTitle(
    String originalTitle,
    String queryTitle,
    String candidateTitle,
  ) {
    final origCanon = _canonical(originalTitle);
    final queryCanon = _canonical(queryTitle);
    final candCanon = _canonical(candidateTitle);
    if (candCanon.isEmpty) return -1000;

    var score = 0.0;
    if (candCanon == origCanon || candCanon == queryCanon) {
      score += 1000;
    } else if (candCanon.contains(queryCanon) ||
        queryCanon.contains(candCanon)) {
      score += 360;
    }

    final queryTokens = _tokens(queryCanon);
    final candTokens = _tokens(candCanon);
    if (queryTokens.isNotEmpty && candTokens.isNotEmpty) {
      final overlap = queryTokens.intersection(candTokens).length;
      final union = queryTokens.union(candTokens).length;
      score += (overlap / union) * 420;
      if (overlap == queryTokens.length) {
        // Matches e.g. "Jedi Fallen Order" -> "STAR WARS Jedi: Fallen Order".
        score += 320;
      } else if (overlap == 0 &&
          !candCanon.contains(queryCanon) &&
          !queryCanon.contains(candCanon)) {
        score -= 500;
      }
    }

    // Slightly deprioritize soundtracks, demos, artbooks, and packs unless asked.
    final lowerCand = candidateTitle.toLowerCase();
    final lowerQuery = queryTitle.toLowerCase();
    for (final noise in const [
      'soundtrack',
      'ost',
      'artbook',
      'demo',
      'beta',
      'dlc',
      'bundle',
      'season pass',
      'upgrade',
    ]) {
      if (lowerCand.contains(noise) && !lowerQuery.contains(noise)) {
        score -= 160;
      }
    }
    return score;
  }

  Future<void> _persistCache() {
    while (_cache.length > _maxCacheEntries) {
      final oldestKey = _cache.entries
          .where((e) => !e.value.manual)
          .fold<MapEntry<String, _CoverCacheEntry>?>(null, (oldest, current) {
            if (oldest == null) return current;
            return current.value.fetchedAt.isBefore(oldest.value.fetchedAt)
                ? current
                : oldest;
          })
          ?.key;
      if (oldestKey == null) break;
      _cache.remove(oldestKey);
    }
    final payload = jsonEncode({
      for (final entry in _cache.entries) entry.key: entry.value.toJson(),
    });
    final op = _writeQueue.then((_) async {
      final storage = _storage ??= await PreferencesStore.open();
      await PreferencesStore.write(
        () => storage.setString(cacheStorageKey, payload),
      );
    });
    _writeQueue = op.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return _writeQueue;
  }
}
