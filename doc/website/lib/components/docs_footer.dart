import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_content/theme.dart';

/// Footer displayed below documentation page content.
class DocsFooter extends StatelessComponent {
  const DocsFooter({super.key});

  @override
  Component build(BuildContext context) {
    return footer(classes: 'docs-footer not-content', [
      div(classes: 'docs-footer-links', [
        a(
          href: 'https://pub.dev/packages/flutter_test_goldens',
          target: Target.blank,
          attributes: const {'rel': 'noopener noreferrer'},
          [Component.text('pub.dev')],
        ),
        span(classes: 'docs-footer-separator', [Component.text('•')]),
        a(
          href: 'https://github.com/Flutter-Bounty-Hunters/flutter_test_goldens',
          target: Target.blank,
          attributes: const {'rel': 'noopener noreferrer'},
          [Component.text('GitHub')],
        ),
        span(classes: 'docs-footer-separator', [Component.text('•')]),
        a(
          href: 'https://flutterbountyhunters.com',
          target: Target.blank,
          attributes: const {'rel': 'noopener noreferrer'},
          [Component.text('Flutter Bounty Hunters')],
        ),
      ]),
    ]);
  }

  @css
  static List<StyleRule> get styles => [
    css('.docs-footer', [
      css('&').styles(
        display: Display.flex,
        padding: Padding.only(top: 2.rem, bottom: 3.rem),
        margin: Margin.only(top: 3.rem),
        border: Border.only(
          top: BorderSide(width: 1.px, color: ContentColors.hr),
        ),
        flexDirection: FlexDirection.column,
        alignItems: AlignItems.center,
        gap: Gap.row(0.75.rem),
        textAlign: TextAlign.center,
      ),
      css('.docs-footer-links', [
        css('&').styles(
          display: Display.flex,
          flexWrap: FlexWrap.wrap,
          justifyContent: JustifyContent.center,
          alignItems: AlignItems.center,
          gap: Gap.column(0.75.rem),
          fontSize: 0.875.rem,
        ),
        css('a', [
          css('&').styles(
            opacity: 0.75,
            textDecoration: TextDecoration.none,
          ),
          css('&:hover').styles(
            opacity: 1,
            color: ContentColors.primary,
          ),
        ]),
      ]),
      css('.docs-footer-separator').styles(opacity: 0.4),
    ]),
  ];
}
