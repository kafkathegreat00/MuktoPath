import 'dart:convert';
import 'dart:math' as math;
import 'package:http/http.dart' as http;
import 'package:html/parser.dart' as hp;
import 'package:html/dom.dart' as dom;

class Block {
  final String kind; // p h2 h3 h4 quote li oli pre img caption
  final String text;
  final String? src;
  const Block(this.kind, this.text, [this.src]);
  Map<String, dynamic> toJson() => {'k': kind, 't': text, 's': src};
  factory Block.fromJson(Map<String, dynamic> j) =>
      Block(j['k'] as String, j['t'] as String? ?? '', j['s'] as String?);
}

class Article {
  final String url, title, source;
  final String? subtitle, author, publishedAt, heroImage;
  final int readTime, wordCount;
  final List<Block> blocks;
  const Article(
      {required this.url,
      required this.title,
      required this.source,
      this.subtitle,
      this.author,
      this.publishedAt,
      this.heroImage,
      required this.readTime,
      required this.wordCount,
      required this.blocks});
  Map<String, dynamic> toJson() => {
        'url': url, 'title': title, 'source': source, 'subtitle': subtitle,
        'author': author, 'publishedAt': publishedAt, 'heroImage': heroImage,
        'readTime': readTime, 'wordCount': wordCount,
        'blocks': blocks.map((b) => b.toJson()).toList()
      };
  factory Article.fromJson(Map<String, dynamic> j) => Article(
      url: j['url'], title: j['title'], source: j['source'] ?? 'cache',
      subtitle: j['subtitle'], author: j['author'],
      publishedAt: j['publishedAt'], heroImage: j['heroImage'],
      readTime: j['readTime'] ?? 1, wordCount: j['wordCount'] ?? 0,
      blocks: (j['blocks'] as List)
          .map((b) => Block.fromJson(Map<String, dynamic>.from(b)))
          .toList());
}

const _browser = {
  'User-Agent':
      'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Safari/537.36',
  'Accept': 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
  'Accept-Language': 'en-US,en;q=0.9',
};
const _crawler = {
  'User-Agent': 'Mozilla/5.0 (compatible; Googlebot/2.1; +http://www.google.com/bot.html)',
  'Accept': 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
  'Accept-Language': 'en-US,en;q=0.9',
  'From': 'googlebot(at)googlebot.com',
};

String normalizeUrl(String raw) {
  var s = raw.trim();
  if (!RegExp(r'^https?://', caseSensitive: false).hasMatch(s)) s = 'https://$s';
  final u = Uri.parse(s);
  final host = u.host.toLowerCase();
  final priv = host == 'localhost' ||
      host.endsWith('.local') ||
      RegExp(r'^(127\.|10\.|192\.168\.|169\.254\.|172\.(1[6-9]|2\d|3[01])\.)')
          .hasMatch(host);
  if (priv || host.isEmpty) throw const FormatException('private');
  final q = Map<String, String>.from(u.queryParameters)
    ..removeWhere((k, _) => ['sk', 'sk_user', '_ga', 'source'].contains(k) ||
        k.startsWith('utm_'));
  return Uri(scheme: u.scheme, host: u.host, port: u.hasPort ? u.port : null, path: u.path, queryParameters: q.isEmpty ? null : q).toString();
}

Future<String> _fetch(String url,
    {Map<String, String> headers = _browser, int secs = 15}) async {
  final r = await http
      .get(Uri.parse(url), headers: headers)
      .timeout(Duration(seconds: secs));
  if (r.statusCode != 200) throw Exception('HTTP ${r.statusCode}');
  final body = utf8.decode(r.bodyBytes, allowMalformed: true);
  if (RegExp(r'Just a moment\.\.\.|cf-mitigated|Attention Required')
      .hasMatch(body.substring(0, body.length.clamp(0, 2000)))) {
    throw Exception('Cloudflare challenge');
  }
  return body;
}

int _words(String t) => t.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length;
int _mins(int w) => (w / 220).round().clamp(1, 999);

List<Block> htmlToBlocks(String html) {
  final doc = hp.parse(html);
  final out = <Block>[];
  void walk(dom.Element el) {
    for (final n in el.nodes) {
      if (n is! dom.Element) continue;
      final tag = n.localName;
      final text = n.text.trim();
      switch (tag) {
        case 'p':
          if (text.isNotEmpty) out.add(Block('p', text));
          for (final img in n.querySelectorAll('img')) {
            final s = img.attributes['src'];
            if (s != null && s.startsWith('http')) out.add(Block('img', img.attributes['alt'] ?? '', s));
          }
        case 'h1': case 'h2':
          if (text.isNotEmpty) out.add(Block('h2', text));
        case 'h3':
          if (text.isNotEmpty) out.add(Block('h3', text));
        case 'h4': case 'h5': case 'h6':
          if (text.isNotEmpty) out.add(Block('h4', text));
        case 'blockquote':
          if (text.isNotEmpty) out.add(Block('quote', text));
        case 'li':
          if (text.isNotEmpty) {
            out.add(Block(n.parent?.localName == 'ol' ? 'oli' : 'li', text));
          }
        case 'pre':
          if (text.isNotEmpty) out.add(Block('pre', n.text));
        case 'figure':
          final img = n.querySelector('img');
          final s = img?.attributes['src'];
          if (s != null && s.startsWith('http')) {
            out.add(Block('img', img?.attributes['alt'] ?? '', s));
          }
          final cap = n.querySelector('figcaption')?.text.trim() ?? '';
          if (cap.isNotEmpty) out.add(Block('caption', cap));
        case 'img':
          final s = n.attributes['src'];
          if (s != null && s.startsWith('http')) out.add(Block('img', n.attributes['alt'] ?? '', s));
        case 'script': case 'style': case 'nav': case 'footer': case 'header':
        case 'aside': case 'form': case 'button': case 'svg':
          break;
        default:
          walk(n);
      }
    }
  }
  walk(doc.body ?? doc.documentElement!);
  return out;
}

({String title, String? subtitle, String? author, String? hero, String? date})
    _meta(String html) {
  final d = hp.parse(html);
  String? m(String sel, String attr) => d.querySelector(sel)?.attributes[attr];
  return (
    title: m('meta[property="og:title"]', 'content') ??
        d.querySelector('title')?.text.trim() ??
        'Untitled article',
    subtitle: m('meta[property="og:description"]', 'content') ??
        m('meta[name="description"]', 'content'),
    author: m('meta[name="author"]', 'content'),
    hero: m('meta[property="og:image"]', 'content'),
    date: m('meta[property="article:published_time"]', 'content'),
  );
}

Article _fromHtml(String html, String url, String source) {
  final meta = _meta(html);
  final d = hp.parse(html);
  dom.Element? best;
  var bestLen = 0;
  for (final sel in ['article', 'main', '#content']) {
    for (final el in d.querySelectorAll(sel)) {
      if (el.text.trim().length > bestLen) {
        bestLen = el.text.trim().length;
        best = el;
      }
    }
    if (best != null) break;
  }
  if (best != null && bestLen > 200) {
    final blocks = htmlToBlocks(best.innerHtml);
    final w = _words(blocks.map((b) => b.text).join(' '));
    if (w >= 80) {
      return Article(
          url: url, title: meta.title, subtitle: meta.subtitle,
          author: meta.author, publishedAt: meta.date, heroImage: meta.hero,
          source: source, wordCount: w, readTime: _mins(w), blocks: blocks);
    }
  }
  final apollo = _apollo(html, url, source, meta);
  if (apollo != null) return apollo;
  throw Exception('Content too short / paywalled');
}

/// Medium Apollo state graph -> blocks (same approach as website extract.ts)
Article? _apollo(String html, String url, String source, dynamic meta) {
  final idx = html.indexOf('__APOLLO_STATE__');
  if (idx < 0) return null;
  var start = html.indexOf('{', html.indexOf('=', idx));
  if (start < 0) return null;
  var depth = 0;
  var inStr = false, esc = false;
  int? end;
  for (var j = start; j < html.length; j++) {
    final ch = html[j];
    if (inStr) {
      if (esc) {
        esc = false;
      } else if (ch == r'\') {
        esc = true;
      } else if (ch == '"') {
        inStr = false;
      }
      continue;
    }
    if (ch == '"') {
      inStr = true;
    } else if (ch == '{') {
      depth++;
    } else if (ch == '}') {
      if (--depth == 0) {
        end = j;
        break;
      }
    }
  }
  if (end == null) return null;
  dynamic raw;
  try {
    raw = jsonDecode(html.substring(start, end + 1));
  } catch (_) {
    return null;
  }
  final root = (raw is Map && raw['defaultState'] is Map) ? raw['defaultState'] : raw;
  if (root is! Map) return null;
  Map? deref(dynamic v) {
    if (v is Map && v['refType'] == 'REF') {
      final e = root[v['refId']];
      return e is Map ? e : null;
    }
    return v is Map ? v : null;
  }

  List<Map> parasOf(Map post) {
    for (final k in post.keys) {
      if (k == 'paragraphs' || k.toString().startsWith('paragraphs(')) {
        final v = post[k];
        if (v is List) {
          return v.map(deref).whereType<Map>().where((p) => p['text'] is String).toList();
        }
      }
    }
    return [];
  }

  Map? best;
  var bestN = 0;
  root.forEach((k, v) {
    if (k.toString().startsWith('Post:') && v is Map) {
      final n = parasOf(v).length;
      if (n > bestN) {
        bestN = n;
        best = v;
      }
    }
  });
  if (best == null || bestN < 3) return null;
  final blocks = <Block>[];
  for (final p in parasOf(best!)) {
    final type = (p['type'] ?? 'P').toString().toUpperCase();
    final text = (p['text'] ?? '').toString();
    switch (type) {
      case 'ULI':
        if (text.trim().isNotEmpty) blocks.add(Block('li', text));
      case 'OLI':
        if (text.trim().isNotEmpty) blocks.add(Block('oli', text));
      case 'H1': case 'H2':
        if (text.trim().isNotEmpty) blocks.add(Block('h2', text));
      case 'H3':
        if (text.trim().isNotEmpty) blocks.add(Block('h3', text));
      case 'H4':
        if (text.trim().isNotEmpty) blocks.add(Block('h4', text));
      case 'BQS':
        if (text.trim().isNotEmpty) blocks.add(Block('quote', text));
      case 'CODE': case 'PRE':
        if (text.trim().isNotEmpty) blocks.add(Block('pre', text));
      case 'IMG':
        final md = deref(p['metadata']);
        final id = md?['id'];
        if (id is String) {
          blocks.add(Block('img', text, 'https://miro.medium.com/v2/resize:fit:1400/$id'));
          if (text.trim().isNotEmpty) blocks.add(Block('caption', text));
        }
      case 'KP': case 'TITL': case 'IFRAME':
        break;
      default:
        if (text.trim().isNotEmpty) blocks.add(Block('p', text));
    }
  }
  final w = _words(blocks.map((b) => b.text).join(' '));
  if (w < 80) return null;
  final creator = deref(best!['creator']);
  final preview = deref(best!['previewContent']);
  final pimg = deref(best!['previewImage']);
  return Article(
      url: url,
      title: (best!['title'] as String?)?.trim().isNotEmpty == true
          ? best!['title']
          : meta.title,
      subtitle: (preview?['subtitle'] as String?) ?? meta.subtitle,
      author: (creator?['name'] as String?) ?? meta.author,
      publishedAt: best!['firstPublishedAt'] is num
          ? DateTime.fromMillisecondsSinceEpoch(
                  (best!['firstPublishedAt'] as num).toInt())
              .toIso8601String()
          : meta.date,
      heroImage: meta.hero ??
          (pimg?['id'] is String
              ? 'https://miro.medium.com/v2/resize:fit:1400/${pimg!['id']}'
              : null),
      source: source,
      wordCount: w,
      readTime: best!['readingTime'] is num
          ? (best!['readingTime'] as num).round().clamp(1, 999)
          : _mins(w),
      blocks: blocks);
}

// Freedium mirror devalue graph (ported from extract.ts)
dynamic _resolveSlot(List arr, int idx, [int depth = 0]) {
  if (depth > 32 || idx < 0 || idx >= arr.length) return null;
  final v = arr[idx];
  if (v == null || v is! Map && v is! List) return v;
  if (v is List) return v.map((x) => _resolveVal(arr, x, depth + 1)).toList();
  return (v as Map).map((k, val) => MapEntry(k, _resolveVal(arr, val, depth + 1)));
}

dynamic _resolveVal(List arr, dynamic val, int depth) {
  if (val is int) {
    if (val < 0) return null;
    return val < arr.length ? _resolveSlot(arr, val, depth) : val;
  }
  if (val is Map) {
    if (depth > 32) return null;
    return val.map((k, v) => MapEntry(k, _resolveVal(arr, v, depth + 1)));
  }
  if (val is List) return val.map((x) => _resolveVal(arr, x, depth + 1)).toList();
  return val;
}

String _longestHtml(dynamic node, [Set? seen]) {
  var best = '';
  seen ??= {};
  void visit(dynamic v) {
    if (v is String) {
      if (v.contains('<p') && v.length > best.length) best = v;
      return;
    }
    if (v == null || seen!.contains(v)) return;
    if (v is List) {
      seen.add(v);
      v.forEach(visit);
    } else if (v is Map) {
      seen.add(v);
      v.values.forEach(visit);
    }
  }

  visit(node);
  return best;
}

Map? _findMeta(dynamic node, [Set? seen]) {
  seen ??= {};
  if (node is List) {
    for (final i in node) {
      final f = _findMeta(i, seen);
      if (f != null) return f;
    }
    return null;
  }
  if (node is Map) {
    if (node['title'] is String &&
        (node['authors'] is List || node['subtitle'] is String)) return node;
    if (seen.contains(node)) return null;
    seen.add(node);
    for (final v in node.values) {
      final f = _findMeta(v, seen);
      if (f != null) return f;
    }
  }
  return null;
}

Future<Article> _mirror(String url) async {
  try {
    final body = await _fetch('https://freedium-mirror.cfd/$url/__data.json', secs: 25);
    final root = jsonDecode(body);
    List? data;
    for (final n in (root['nodes'] as List? ?? [])) {
      if (n is Map && n['data'] is List && (n['data'] as List).length > 3) {
        data = n['data'];
        break;
      }
    }
    if (data == null) throw Exception('mirror empty');
    final resolved = _resolveSlot(data, 0);
    final frag = _longestHtml(resolved);
    if (frag.length < 200) throw Exception('mirror no fragment');
    final blocks = htmlToBlocks(frag);
    final w = _words(blocks.map((b) => b.text).join(' '));
    if (w < 80) throw Exception('mirror too short');
    final meta = _findMeta(resolved) ?? {};
    final authors = meta['authors'] is List ? meta['authors'] as List : [];
    final a0 = authors.isNotEmpty && authors[0] is Map ? authors[0] as Map : {};
    String? miro(dynamic p) {
      if (p is! String || p.isEmpty) return null;
      if (p.startsWith('http')) return p;
      return 'https://miro.medium.com/v2/resize:fit:1400/${p.split('/').where((s) => s.isNotEmpty).last}';
    }

    return Article(
        url: url,
        title: meta['title'] as String? ?? 'Untitled article',
        subtitle: meta['subtitle'] as String?,
        author: a0['name'] as String?,
        publishedAt: meta['publishedAt'] as String?,
        heroImage: miro(meta['postImage']) ?? miro(meta['postImageZoom']),
        source: 'freedium-mirror',
        wordCount: w,
        readTime: _mins(w),
        blocks: blocks);
  } catch (_) {
    final html = await _fetch('https://freedium-mirror.cfd/$url', secs: 25);
    return _fromHtml(html, url, 'freedium-mirror');
  }
}

/// Same chain as website: crawler -> freedium-mirror -> direct -> freedium.
/// On phone there is no CORS, so direct fetch works without a server.
Future<Article> fetchArticle(String rawUrl,
    {void Function(String route)? onRoute}) async {
  final url = normalizeUrl(rawUrl);
  final errors = <String>[];
  final chain = <(String, Future<Article> Function())>[
    ('crawler', () async => _fromHtml(await _fetch(url, headers: _crawler, secs: 12), url, 'crawler')),
    ('freedium-mirror', () => _mirror(url)),
    ('direct', () async => _fromHtml(await _fetch(url, secs: 12), url, 'direct')),
    ('freedium', () async => _fromHtml(
        await _fetch('https://freedium.cfd/$url', secs: 8), url, 'freedium')),
  ];
  for (final (name, run) in chain) {
    onRoute?.call(name);
    try {
      return await run();
    } catch (e) {
      errors.add('$name: $e');
    }
  }
  throw Exception(
      'Every route is blocked right now (paywall protection or rate limit). Try again in a minute.\n${errors.join('\n')}');
}

// ---- Discover feed: Medium tag RSS (medium.com/feed/tag/<slug>) ----
// Public RSS, no account needed. Each interest slug maps to one tag feed;
// the Discover page merges the selected tags into one Medium-like feed.
class FeedItem {
  final String title, url, interest, interestSlug;
  final String? author, image, excerpt;
  final DateTime? publishedAt;
  final List<String> categories;
  const FeedItem({
    required this.title,
    required this.url,
    required this.interest,
    required this.interestSlug,
    this.author,
    this.image,
    this.excerpt,
    this.publishedAt,
    this.categories = const [],
  });
  Map<String, dynamic> toJson() => {
        'title': title, 'url': url, 'interest': interest,
        'interestSlug': interestSlug, 'author': author, 'image': image,
        'excerpt': excerpt,
        'publishedAt': publishedAt?.toIso8601String(),
        'categories': categories,
      };
  factory FeedItem.fromJson(Map<String, dynamic> j) => FeedItem(
        title: j['title'] ?? '',
        url: j['url'] ?? '',
        interest: j['interest'] ?? '',
        interestSlug: j['interestSlug'] ?? '',
        author: j['author'],
        image: j['image'],
        excerpt: j['excerpt'],
        publishedAt: j['publishedAt'] is String
            ? DateTime.tryParse(j['publishedAt'])
            : null,
        categories:
            (j['categories'] as List? ?? []).map((e) => e.toString()).toList(),
      );
}

String _cdata(String s) {
  var t = s.trim();
  final m = RegExp(r'<!\[CDATA\[(.*?)\]\]>', dotAll: true).firstMatch(t);
  if (m != null) t = m.group(1)!.trim();
  return t
      .replaceAll('&amp;', '&')
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', "'")
      .replaceAll('&apos;', "'")
      .replaceAll('&nbsp;', ' ');
}

String? _tag(String item, String tag) {
  final m = RegExp('<$tag>(.*?)</$tag>', dotAll: true).firstMatch(item);
  if (m == null) return null;
  final v = _cdata(m.group(1)!);
  return v.isEmpty ? null : v;
}

DateTime? _rssDate(String? s) {
  if (s == null) return null;
  // RFC 822: Mon, 21 Dec 2026 16:22:51 GMT
  final m = RegExp(
          r'(\d{1,2})\s+(Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Oct|Nov|Dec)\s+(\d{4})\s+(\d{2}):(\d{2}):(\d{2})')
      .firstMatch(s);
  if (m == null) return DateTime.tryParse(s);
  const months = {
    'Jan': 1, 'Feb': 2, 'Mar': 3, 'Apr': 4, 'May': 5, 'Jun': 6,
    'Jul': 7, 'Aug': 8, 'Sep': 9, 'Oct': 10, 'Nov': 11, 'Dec': 12,
  };
  return DateTime.utc(
    int.parse(m.group(3)!), months[m.group(2)!]!, int.parse(m.group(1)!),
    int.parse(m.group(4)!), int.parse(m.group(5)!), int.parse(m.group(6)!),
  );
}

String _stripHtml(String html) {
  var t = html.replaceAll(RegExp(r'<[^>]+>'), ' ');
  t = _cdata(t);
  return t.replaceAll(RegExp(r'\s+'), ' ').trim();
}

List<FeedItem> parseTagFeed(String xml, String interest, String slug) {
  final items = <FeedItem>[];
  for (final m in RegExp(r'<item>(.*?)</item>', dotAll: true).allMatches(xml)) {
    final item = m.group(1)!;
    final title = _tag(item, 'title');
    var link = _tag(item, 'link');
    if (title == null || link == null) continue;
    // Drop RSS tracking query so the reader gets the clean article URL.
    link = link.split('?').first;
    final desc = _tag(item, 'description') ?? '';
    final content = _tag(item, 'content:encoded') ?? '';
    final imgM = RegExp(r'<img[^>]+src="([^"]+)"')
        .firstMatch(content.isNotEmpty ? content : desc);
    var excerpt = _stripHtml(desc);
    if (excerpt.length > 220) excerpt = '${excerpt.substring(0, 220).trim()}…';
    final cats = RegExp(r'<category>(.*?)</category>', dotAll: true)
        .allMatches(item)
        .map((c) => _cdata(c.group(1)!))
        .where((c) => c.isNotEmpty)
        .toList();
    items.add(FeedItem(
      title: title,
      url: link,
      interest: interest,
      interestSlug: slug,
      author: _tag(item, 'dc:creator'),
      image: imgM?.group(1),
      excerpt: excerpt.isEmpty ? null : excerpt,
      publishedAt: _rssDate(_tag(item, 'pubDate')),
      categories: cats,
    ));
  }
  return items;
}

Future<List<FeedItem>> fetchTagFeed(String interest, String slug) async {
  // Cache-bust every fetch: a refresh must hit Medium for the newest
  // stories, not a cached RSS copy (CDN or on-device HTTP cache).
  final bust = DateTime.now().microsecondsSinceEpoch;
  final body = await _fetch(
    'https://medium.com/feed/tag/$slug?_=$bust',
    headers: const {
      ..._browser,
      'Cache-Control': 'no-cache, no-store',
      'Pragma': 'no-cache',
    },
    secs: 15,
  );
  final items = parseTagFeed(body, interest, slug);
  if (items.isEmpty) {
    throw Exception('No stories found for "$interest"');
  }
  return items;
}

/// Order a merged feed for one refresh: stories the user has not seen
/// yet come first (newest first, so fresh articles surface), stories
/// already shown/read sink below in a seeded shuffle (slight recency
/// bias) so every refresh rotates different content to the top instead
/// of repeating the same list. The previous top story never stays on
/// top when anything else can take its place.
List<FeedItem> rankDiscoverFeed(
  List<FeedItem> items, {
  Set<String> seenUrls = const {},
  required int seed,
  String? previousTopUrl,
}) {
  int byNewest(FeedItem a, FeedItem b) {
    final da = a.publishedAt, db = b.publishedAt;
    if (da == null && db == null) return 0;
    if (da == null) return 1;
    if (db == null) return -1;
    return db.compareTo(da);
  }

  final unseen = items.where((i) => !seenUrls.contains(i.url)).toList()
    ..sort(byNewest);
  final seen = items.where((i) => seenUrls.contains(i.url)).toList();
  final rnd = math.Random(seed);
  final keys = {for (final i in seen) i.url: rnd.nextDouble()};
  double score(FeedItem i) {
    final ageDays = i.publishedAt == null
        ? 30.0
        : (DateTime.now().difference(i.publishedAt!).inHours / 24)
            .clamp(0, 30)
            .toDouble();
    return keys[i.url]! + ageDays * 0.015;
  }

  seen.sort((a, b) => score(a).compareTo(score(b)));
  final out = [...unseen, ...seen];
  if (out.length > 1 &&
      previousTopUrl != null &&
      out.first.url == previousTopUrl) {
    final idx = out.indexWhere((i) => i.url != previousTopUrl);
    if (idx > 0) {
      final top = out[0];
      out[0] = out[idx];
      out[idx] = top;
    }
  }
  return out;
}

/// Merge several interest tag feeds into one de-duplicated feed.
/// One broken tag does not kill the whole feed; it only fails when every
/// selected interest fails. With a [seed] the feed is ranked for a
/// refresh (unseen/new first, seen rotated below); without one it is
/// plain newest-first.
Future<List<FeedItem>> fetchDiscoverFeed(
  List<({String label, String slug})> interests, {
  Set<String> seenUrls = const {},
  int? seed,
  String? previousTopUrl,
}) async {
  final results = await Future.wait(interests.map((i) async {
    try {
      return await fetchTagFeed(i.label, i.slug);
    } catch (_) {
      return <FeedItem>[];
    }
  }));
  final seen = <String>{};
  final merged = <FeedItem>[];
  for (final list in results) {
    for (final item in list) {
      if (seen.add(item.url)) merged.add(item);
    }
  }
  if (merged.isEmpty) {
    throw Exception(
        'Feed load holo na. Internet check kore abar try koro.');
  }
  if (seed != null) {
    return rankDiscoverFeed(merged,
        seenUrls: seenUrls, seed: seed, previousTopUrl: previousTopUrl);
  }
  merged.sort((a, b) {
    final da = a.publishedAt, db = b.publishedAt;
    if (da == null && db == null) return 0;
    if (da == null) return 1;
    if (db == null) return -1;
    return db.compareTo(da);
  });
  return merged;
}
