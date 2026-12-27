import 'package:jaspr/dom.dart' hide footer, header;
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_content/jaspr_content.dart';

/// Documentation layout for Flutter Test Goldens, extending [DocsLayout] with
/// favicon links, Open Graph / Twitter social metadata, and layout styles.
class GoldensDocsLayout extends DocsLayout {
  const GoldensDocsLayout({
    super.sidebar,
    super.header,
    super.footer,
  });

  @override
  Iterable<Component> buildHead(Page page) sync* {
    yield* super.buildHead(page);

    final pageData = page.data.page;
    final siteData = page.data.site;

    final siteUrl = (siteData['url'] as String? ?? 'https://fluttergoldens.com').replaceAll(RegExp(r'/$'), '');
    final pageUrl = page.url == '/' ? siteUrl : '$siteUrl${page.url}';
    final pageTitle = pageData['title'] as String? ?? siteData['title'] as String? ?? 'Flutter Test Goldens';
    final description =
        pageData['description'] as String? ??
        siteData['description'] as String? ??
        'The best package for writing golden tests.';
    final defaultSocialImage =
        siteData['socialImage'] as String? ?? 'https://fluttergoldens.com/images/branding/social.png';
    final pageImage = pageData['image'] as String?;
    final resolvedSocialImage = switch (pageImage) {
      final String img when img.startsWith('http://') || img.startsWith('https://') => img,
      final String img when img.startsWith('/') => '$siteUrl$img',
      final String img => '$siteUrl/$img',
      null => defaultSocialImage,
    };
    final twitterSite = siteData['twitterSite'] as String? ?? '@SuprDeclarative';

    // Favicons and web app manifest
    yield link(
      rel: 'icon',
      type: 'image/png',
      href: '/images/favicon/favicon-96x96.png',
      attributes: const {'sizes': '96x96'},
    );
    yield link(rel: 'icon', type: 'image/svg+xml', href: '/images/favicon/favicon.svg');
    yield link(rel: 'shortcut icon', href: '/images/favicon/favicon.ico');
    yield link(
      rel: 'apple-touch-icon',
      href: '/images/favicon/apple-touch-icon.png',
      attributes: const {'sizes': '180x180'},
    );
    yield meta(name: 'apple-mobile-web-app-title', content: 'Flutter Test Goldens');
    yield link(rel: 'manifest', href: '/images/favicon/site.webmanifest');

    // Open Graph metadata (super.buildHead already emits og:title, and emits
    // og:description / og:image when set on the page).
    yield meta(attributes: const {'property': 'og:url'}, content: pageUrl);
    yield meta(attributes: const {'property': 'og:type'}, content: 'website');
    if (pageData['description'] == null) {
      yield meta(name: 'description', content: description);
      yield meta(attributes: const {'property': 'og:description'}, content: description);
    }
    if (pageImage == null) {
      yield meta(attributes: const {'property': 'og:image'}, content: defaultSocialImage);
    }

    // Twitter card metadata
    yield meta(name: 'twitter:card', content: 'summary_large_image');
    yield meta(name: 'twitter:site', content: twitterSite);
    yield meta(name: 'twitter:url', content: pageUrl);
    yield meta(name: 'twitter:title', content: pageTitle);
    yield meta(name: 'twitter:description', content: description);
    yield meta(name: 'twitter:image', content: resolvedSocialImage);

    // Additional styling polish for banner images and header alignment
    yield Style(styles: _extraStyles);
  }

  static List<StyleRule> get _extraStyles => [
    css('.docs .content-header img').styles(
      width: 100.percent,
      maxHeight: 500.px,
      raw: const {
        'object-fit': 'cover',
        'object-position': '50% 0',
      },
    ),
    css('.docs .header-items').styles(
      alignItems: AlignItems.center,
    ),
  ];
}
