import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:muktopath/extract.dart';
import 'package:muktopath/main.dart';

void main() {
  test('parseTagFeed reads Medium RSS items', () {
    const xml = '''
<rss><channel>
<item>
<title><![CDATA[Hello &amp; Flutter]]></title>
<link>https://medium.com/@a/hello-123?source=rss------flutter-5</link>
<dc:creator><![CDATA[Salman]]></dc:creator>
<pubDate>Mon, 21 Dec 2026 16:22:51 GMT</pubDate>
<category><![CDATA[flutter]]></category>
<description><![CDATA[<p>First line</p><img src="https://cdn.example.com/x.png">]]></description>
</item>
</channel></rss>''';
    final items = parseTagFeed(xml, 'Flutter', 'flutter');
    expect(items.length, 1);
    expect(items.first.title, 'Hello & Flutter');
    expect(items.first.url, 'https://medium.com/@a/hello-123');
    expect(items.first.author, 'Salman');
    expect(items.first.image, 'https://cdn.example.com/x.png');
    expect(items.first.publishedAt?.year, 2026);
  });

  test('looksLikeLink separates links from search words', () {
    expect(looksLikeLink('https://medium.com/@a/story-123'), isTrue);
    expect(looksLikeLink('medium.com/@a/story-123'), isTrue);
    expect(looksLikeLink('example.com/story-123'), isTrue);
    expect(looksLikeLink('flutter state management'), isFalse);
    expect(looksLikeLink('design'), isFalse);
    expect(looksLikeLink(''), isFalse);
  });

  test('slugifyInterest makes Medium tag slugs', () {
    expect(slugifyInterest('Machine Learning'), 'machine-learning');
    expect(slugifyInterest('  UI / UX! '), 'ui-ux');
  });

  testWidgets('Homepage discover feed at narrow width', (t) async {
    final item = FeedItem(
      title: 'A very long Medium story title that should wrap nicely',
      url: 'https://medium.com/@a/story-1',
      interest: 'Flutter',
      interestSlug: 'flutter',
      author: 'Writer',
      excerpt: 'Short excerpt for the card.',
      publishedAt: DateTime.now().subtract(const Duration(hours: 2)),
    );
    Store.p = Prefs({
      'interests': ['flutter'],
      'discoverCache': [jsonEncode(item.toJson())],
    });
    t.view.physicalSize = const Size(320, 700);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
      home: Scaffold(body: DiscoverPage(onOpen: (_) async {})),
    ));
    // Minimal opening reveal plays, then the motion title sequence.
    await t.pump(const Duration(milliseconds: 1300));
    await t.pump(const Duration(milliseconds: 900));
    expect(find.text('Discover'), findsNothing);
    expect(find.text('Read any'), findsOneWidget);
    expect(find.textContaining('very long Medium story'), findsOneWidget);
    expect(find.textContaining('FLUTTER'), findsWidgets);
    // Feed first: no interest picker inline, and no search bar on
    // the homepage — search lives behind the pill nav icon.
    expect(find.text('Technology'), findsNothing);
    expect(find.text('Search or paste a Medium link'), findsNothing);
    expect(find.byType(TextField), findsNothing);
    // Picker lives behind the Tune feed button on its own page.
    await t.tap(find.byKey(const ValueKey('tuneFeed')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    expect(find.text('Tune your feed'), findsOneWidget);
    expect(find.text('Technology'), findsOneWidget);
    await t.scrollUntilVisible(find.text('Add'), 200);
    expect(find.text('Add'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('Reader jumps to exact highlighted line', (t) async {
    Store.p = Prefs({});
    final blocks = <Block>[
      for (int i = 0; i < 48; i++)
        Block('p', 'Paragraph $i. ' + 'Filler words to make it tall. ' * 8),
      const Block('p', 'Before. THE EXACT HIGHLIGHTED LINE lives here. After.'),
      for (int i = 0; i < 10; i++)
        Block('p', 'Tail $i. ' + 'More filler words here. ' * 8),
    ];
    final a = Article(
        url: 'https://medium.com/@a/jump-1', title: 'Jump test',
        source: 'test', readTime: 5, wordCount: 900, blocks: blocks);
    await t.pumpWidget(MaterialApp(
        home: ReaderPage(article: a,
            jumpText: 'THE EXACT HIGHLIGHTED LINE')));
    await t.pump();
    // jump delay 420ms + scroll animation 560ms
    for (int i = 0; i < 48; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(find.textContaining('THE EXACT HIGHLIGHTED LINE'),
        findsOneWidget);
    final dy = t.getTopLeft(
        find.textContaining('THE EXACT HIGHLIGHTED LINE')).dy;
    expect(dy, lessThan(320));
    expect(t.takeException(), isNull);
  });

  test('rankDiscoverFeed: unseen/new first, seen rotate below', () {
    FeedItem item(String id, int hoursAgo) => FeedItem(
          title: id,
          url: 'https://medium.com/@a/$id',
          interest: 'Flutter',
          interestSlug: 'flutter',
          publishedAt: DateTime.now().subtract(Duration(hours: hoursAgo)),
        );
    final items = [item('old-seen', 5), item('new-unseen', 1),
      item('mid-seen', 3), item('older-unseen', 9)];
    final ranked = rankDiscoverFeed(items,
        seenUrls: {'https://medium.com/@a/old-seen',
          'https://medium.com/@a/mid-seen'},
        seed: 42,
        previousTopUrl: 'https://medium.com/@a/old-seen');
    // Unseen first, newest among them on top; seen sink below.
    expect(ranked[0].url, endsWith('new-unseen'));
    expect(ranked[1].url, endsWith('older-unseen'));
    expect(ranked.sublist(2).map((e) => e.url).toSet(),
        {'https://medium.com/@a/old-seen', 'https://medium.com/@a/mid-seen'});
  });

  test('rankDiscoverFeed: refresh rotates top when all seen', () {
    final items = [
      for (var i = 0; i < 8; i++)
        FeedItem(
          title: 's$i',
          url: 'https://medium.com/@a/s$i',
          interest: 'Flutter',
          interestSlug: 'flutter',
          publishedAt: DateTime.now().subtract(Duration(hours: i)),
        ),
    ];
    final seen = items.map((e) => e.url).toSet();
    final tops = <String>{};
    for (var seed = 1; seed <= 6; seed++) {
      final ranked = rankDiscoverFeed(items,
          seenUrls: seen,
          seed: seed * 7919,
          previousTopUrl: items.first.url);
      expect(ranked.first.url, isNot(items.first.url));
      expect(ranked.length, items.length);
      tops.add(ranked.first.url);
    }
    expect(tops.length, greaterThan(1));
  });

  test('understandSearchQuery: Banglish natural language', () {
    final u = understandSearchQuery('kivabe taka income korbo');
    expect(u.intent, 'how-to');
    expect(u.topics, contains('Money'));
    expect(u.tags.map((t) => t.slug),
        containsAll(['money', 'personal-finance', 'investing']));
    expect(u.keywords, containsAll(['taka', 'income']));
    expect(u.keywords, isNot(contains('kivabe')));
  });

  test('understandSearchQuery: English + topic expansion', () {
    final u = understandSearchQuery('how to stop procrastinating');
    expect(u.intent, 'how-to');
    expect(u.topics, contains('Productivity'));
    expect(u.tags.map((t) => t.slug), contains('productivity'));

    final v = understandSearchQuery('mon kharap lagle ki korbo');
    expect(v.topics, contains('Mental health'));
    expect(v.tags.map((t) => t.slug), contains('mental-health'));

    final w = understandSearchQuery('flutter state management');
    expect(w.topics, contains('Flutter'));
    expect(w.tags.map((t) => t.slug),
        containsAll(['flutter', 'state-management']));
  });

  test('rankSearchResults: relevance beats recency', () {
    FeedItem item(String title, String slug, int hoursAgo,
            {List<String> cats = const []}) =>
        FeedItem(
          title: title,
          url: 'https://medium.com/@a/${title.hashCode}',
          interest: 'Money',
          interestSlug: slug,
          excerpt: 'Some excerpt.',
          categories: cats,
          publishedAt: DateTime.now().subtract(Duration(hours: hoursAgo)),
        );
    final u = understandSearchQuery('kivabe taka income korbo');
    final ranked = rankSearchResults([
      item('Random new story about cats', 'technology', 1),
      item('How to earn income and save money', 'money', 200,
          cats: ['money', 'personal-finance']),
      item('Income ideas', 'money', 50),
    ], u);
    expect(ranked.first.title, 'How to earn income and save money');
    expect(ranked.last.title, 'Random new story about cats');
  });

  testWidgets('Search page: field, examples, understood topics',
      (t) async {
    Store.p = Prefs({});
    t.view.physicalSize = const Size(360, 760);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
      home: Scaffold(body: SearchPage(onOpen: (_) async {})),
    ));
    await t.pump();
    expect(find.text('Search or paste a Medium link'), findsOneWidget);
    expect(find.text('how to earn money online'), findsOneWidget);
    // Tapping an example understands it (network is mocked in tests,
    // so results may be empty, but the understood chips must show).
    await t.tap(find.text('how to earn money online'));
    await t.pump();
    expect(find.text('Understood:'), findsOneWidget);
    expect(find.text('Money'), findsOneWidget);
    await t.pump(const Duration(seconds: 2));
    expect(t.takeException(), isNull);
  });

  testWidgets('Opening splash types Path then opens over nav', (t) async {
    Store.p = Prefs({'interests': ['flutter']});
    t.view.physicalSize = const Size(360, 760);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(const MaterialApp(home: HomePage()));
    await t.pump(const Duration(milliseconds: 700));
    // Letters typed at the middle, splash still covering the nav.
    expect(find.text('P'), findsOneWidget);
    expect(find.text('h'), findsOneWidget);
    await t.pump(const Duration(milliseconds: 2100));
    await t.pump();
    expect(find.text('P'), findsNothing);
    expect(t.takeException(), isNull);
  });
}
