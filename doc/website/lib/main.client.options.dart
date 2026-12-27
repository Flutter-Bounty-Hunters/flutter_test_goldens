// dart format off
// ignore_for_file: type=lint

// GENERATED FILE, DO NOT MODIFY
// Generated with jaspr_builder

import 'package:jaspr/client.dart';

import 'package:jaspr_content/components/_internal/code_block_copy_button.dart'
    deferred as _code_block_copy_button;
import 'package:jaspr_content/components/_internal/zoomable_image.dart'
    deferred as _zoomable_image;
import 'package:jaspr_content/components/github_button.dart'
    deferred as _github_button;
import 'package:jaspr_content/components/sidebar_toggle_button.dart'
    deferred as _sidebar_toggle_button;
import 'package:jaspr_content/components/theme_toggle.dart'
    deferred as _theme_toggle;

/// Default [ClientOptions] for use with your Jaspr project.
///
/// Use this to initialize Jaspr **before** calling [runApp].
///
/// Example:
/// ```dart
/// import 'main.client.options.dart';
///
/// void main() {
///   Jaspr.initializeApp(
///     options: defaultClientOptions,
///   );
///
///   runApp(...);
/// }
/// ```
ClientOptions get defaultClientOptions => ClientOptions(clients: _$clients);

// A top-level function, so hot reload picks up added or removed clients.
Map<String, ClientLoader> _$clients() => {
  'jaspr_content:code_block_copy_button': ClientLoader(
    (p) => _code_block_copy_button.CodeBlockCopyButton(),
    loader: _code_block_copy_button.loadLibrary,
    libraryId: kDebugMode
        ? 'package:jaspr_content/components/_internal/code_block_copy_button.dart'
        : null,
  ),
  'jaspr_content:zoomable_image': ClientLoader(
    (p) => _zoomable_image.ZoomableImage(
      src: p.get<String>('src'),
      alt: p.get<String?>('alt'),
      caption: p.get<String?>('caption'),
    ),
    loader: _zoomable_image.loadLibrary,
    libraryId: kDebugMode
        ? 'package:jaspr_content/components/_internal/zoomable_image.dart'
        : null,
  ),
  'jaspr_content:github_button': ClientLoader(
    (p) => _github_button.GitHubButton(repo: p.get<String>('repo')),
    loader: _github_button.loadLibrary,
    libraryId: kDebugMode
        ? 'package:jaspr_content/components/github_button.dart'
        : null,
  ),
  'jaspr_content:sidebar_toggle_button': ClientLoader(
    (p) => _sidebar_toggle_button.SidebarToggleButton(),
    loader: _sidebar_toggle_button.loadLibrary,
    libraryId: kDebugMode
        ? 'package:jaspr_content/components/sidebar_toggle_button.dart'
        : null,
  ),
  'jaspr_content:theme_toggle': ClientLoader(
    (p) => _theme_toggle.ThemeToggle(),
    loader: _theme_toggle.loadLibrary,
    libraryId: kDebugMode
        ? 'package:jaspr_content/components/theme_toggle.dart'
        : null,
  ),
};
