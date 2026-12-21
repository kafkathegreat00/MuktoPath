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

  test('slugifyInterest makes Medium tag slugs', () {
    expect(slugifyInterest('Machine Learning'), 'machine-learning');
    expect(slugifyInterest('  UI / UX! '), 'ui-ux');
  });

  testWidgets('Discover shows cached feed at narrow width', (t) async {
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
    await t.pump(const Duration(milliseconds: 600));
    expect(find.text('Discover'), findsOneWidget);
    expect(find.textContaining('very long Medium story'), findsOneWidget);
    expect(find.textContaining('FLUTTER'), findsWidgets);
    // Feed first: no interest picker inline, search bar present.
    expect(find.text('Technology'), findsNothing);
    expect(find.text('Search Medium stories…'), findsOneWidget);
    // Picker lives behind the Tune feed button on its own page.
    await t.tap(find.text('Tune feed'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    expect(find.text('Tune your feed'), findsOneWidget);
    expect(find.text('Technology'), findsOneWidget);
    await t.scrollUntilVisible(find.text('Add'), 200);
    expect(find.text('Add'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
