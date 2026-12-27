/// The entrypoint for the **server** environment.
///
/// The [main] method executes during static site pre-rendering.
/// To run code on the client, check `main.client.dart`.
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr/server.dart';
import 'package:jaspr_content/components/callout.dart';
import 'package:jaspr_content/components/code_block.dart';
import 'package:jaspr_content/components/header.dart';
import 'package:jaspr_content/components/image.dart';
import 'package:jaspr_content/components/sidebar.dart';
import 'package:jaspr_content/components/theme_toggle.dart';
import 'package:jaspr_content/jaspr_content.dart';
import 'package:jaspr_content/theme.dart';

import 'components/docs_footer.dart';
import 'components/github_icon_button.dart';
import 'components/header_link.dart';
import 'grammars/code_grammars.dart';
import 'layouts/goldens_docs_layout.dart';
import 'main.server.options.dart';

void main() {
  Jaspr.initializeApp(
    options: defaultServerOptions,
  );

  runApp(
    ContentApp(
      parsers: [
        MarkdownParser(),
      ],
      extensions: [
        HeadingAnchorsExtension(),
        TableOfContentsExtension(),
      ],
      components: [
        Callout(),
        CodeBlock(
          defaultLanguage: 'plaintext',
          grammars: const {
            'yaml': kYamlGrammar,
            'plaintext': kPlaintextGrammar,
          },
        ),
        Image(zoom: true),
      ],
      layouts: [
        GoldensDocsLayout(
          header: Header(
            title: 'Flutter Test Goldens',
            logo: '/images/branding/logo.png',
            items: [
              const HeaderLink(
                label: 'API Docs',
                href: 'https://pub.dev/documentation/flutter_test_goldens/latest/',
              ),
              const HeaderLink(
                label: 'Sponsor',
                href: 'https://github.com/sponsors/matthew-carroll',
              ),
              const GitHubIconButton(
                href: 'https://github.com/Flutter-Bounty-Hunters/flutter_test_goldens',
              ),
              const ThemeToggle(),
            ],
          ),
          sidebar: Sidebar(
            groups: [
              SidebarGroup(
                links: [
                  SidebarLink(text: 'Welcome', href: '/'),
                  SidebarLink(text: 'Get Started', href: '/get-started'),
                ],
              ),
              SidebarGroup(
                title: 'Create a Test',
                links: [
                  SidebarLink(text: 'Test Runners', href: '/create-a-test/test-runners'),
                ],
              ),
              SidebarGroup(
                title: 'Galleries',
                links: [
                  SidebarLink(text: 'Single Shot', href: '/gallery/single-shot'),
                  SidebarLink(text: 'Gallery', href: '/gallery/gallery'),
                ],
              ),
              SidebarGroup(
                title: 'Timelines',
                links: [
                  SidebarLink(text: 'Animation', href: '/timeline/animation'),
                  SidebarLink(text: 'Interactions', href: '/timeline/interactions'),
                ],
              ),
              SidebarGroup(
                title: 'Golden Scenes',
                links: [
                  SidebarLink(text: 'What is a Golden Scene?', href: '/golden-scenes/what-is-it'),
                  SidebarLink(text: 'Scene Metadata', href: '/golden-scenes/scene-metadata'),
                  SidebarLink(text: 'Golden Camera', href: '/golden-scenes/golden-camera'),
                ],
              ),
              SidebarGroup(
                title: 'Failure Scenes',
                links: [
                  SidebarLink(text: 'What is a Failure Scene?', href: '/failure-scenes/failures'),
                ],
              ),
              SidebarGroup(
                title: 'Running Goldens',
                links: [
                  SidebarLink(text: 'Running on GitHub', href: '/running-goldens/running-on-github'),
                ],
              ),
              SidebarGroup(
                title: 'Reduce Flakiness',
                links: [
                  SidebarLink(text: 'Position and Size', href: '/reduce-flakiness/position-and-size'),
                ],
              ),
              SidebarGroup(
                title: "Flutter's Implementation",
                links: [
                  SidebarLink(text: 'Overview', href: '/flutters-implementation/overview'),
                  SidebarLink(
                    text: 'Write and run a Golden Test',
                    href: '/flutters-implementation/write-and-run-a-test',
                  ),
                  SidebarLink(
                    text: 'Find the golden test directory',
                    href: '/flutters-implementation/find-the-test-directory',
                  ),
                  SidebarLink(text: 'Compare Screenshots', href: '/flutters-implementation/compare-screenshots'),
                  SidebarLink(text: 'Load Fonts and Icons', href: '/flutters-implementation/load-fonts-and-icons'),
                  SidebarLink(text: 'Display Images', href: '/flutters-implementation/display-images'),
                  SidebarLink(text: 'Implementation References', href: '/flutters-implementation/references'),
                ],
              ),
            ],
          ),
          footer: const DocsFooter(),
        ),
      ],
      theme: ContentTheme(
        primary: ThemeColor(ThemeColors.amber.$600, dark: ThemeColors.amber.$400),
        background: ThemeColor(ThemeColors.slate.$50, dark: Color('#0a0e12')),
        colors: [
          ContentColors.quoteBorders.apply(
            ThemeColor(ThemeColors.amber.$500, dark: ThemeColors.amber.$400),
          ),
        ],
      ),
    ),
  );
}
