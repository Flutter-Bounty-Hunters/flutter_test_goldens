import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

/// A navigation link rendered inside the documentation header.
class HeaderLink extends StatelessComponent {
  const HeaderLink({
    required this.label,
    required this.href,
    this.openInNewTab = true,
    super.key,
  });

  final String label;
  final String href;
  final bool openInNewTab;

  @override
  Component build(BuildContext context) {
    return a(
      href: href,
      target: openInNewTab ? Target.blank : null,
      attributes: openInNewTab ? const {'rel': 'noopener noreferrer'} : null,
      classes: 'header-nav-link not-content',
      [Component.text(label)],
    );
  }

  @css
  static List<StyleRule> get styles => [
    css('.header-nav-link', [
      css('&').styles(
        display: Display.inlineFlex,
        padding: Padding.symmetric(horizontal: 0.7.rem, vertical: 0.4.rem),
        radius: BorderRadius.circular(8.px),
        alignItems: AlignItems.center,
        fontSize: 0.875.rem,
        fontWeight: FontWeight.w500,
        textDecoration: TextDecoration.none,
      ),
      css('&:hover').styles(
        backgroundColor: Color('color-mix(in srgb, currentColor 6%, transparent)'),
      ),
      css.media(MediaQuery.all(maxWidth: 639.px), [
        css('&').styles(display: Display.none),
      ]),
    ]),
  ];
}
