/// The entrypoint for the **client** environment.
///
/// Hydrates interactive `@client` components such as the theme toggle,
/// code block copy buttons, zoomable images, sidebar toggle, and GitHub stats.
library;

import 'package:jaspr/client.dart';

import 'main.client.options.dart';

void main() {
  Jaspr.initializeApp(
    options: defaultClientOptions,
  );

  runApp(
    const ClientApp(),
  );
}
