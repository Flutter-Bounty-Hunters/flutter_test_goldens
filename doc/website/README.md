# Flutter Test Goldens Documentation Website

This website is built with [Jaspr](https://jaspr.site) and `jaspr_content` in static site generation mode.

## Local Development

Install the Jaspr CLI and run the local dev server:

```bash
dart pub global activate jaspr_cli 0.24.0-beta.3
dart pub get
jaspr serve
```

## Static Build

Generate the static site into `build/jaspr/`:

```bash
jaspr build
```
