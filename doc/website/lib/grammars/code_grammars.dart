/// TextMate JSON grammar for highlighting YAML fenced code blocks.
const kYamlGrammar = r'''{
  "name": "YAML",
  "scopeName": "source.yaml",
  "patterns": [
    {
      "name": "comment.line.number-sign.yaml",
      "match": "#.*$"
    },
    {
      "name": "string.quoted.double.yaml",
      "match": "\"([^\"\\\\]|\\\\.)*\""
    },
    {
      "name": "string.quoted.single.yaml",
      "match": "'([^'\\\\]|\\\\.)*'"
    },
    {
      "match": "^(\\s*-?\\s*)([A-Za-z0-9_.-]+)(\\s*:)",
      "captures": {
        "2": { "name": "entity.name.tag.yaml" },
        "3": { "name": "punctuation.separator.key-value.yaml" }
      }
    },
    {
      "name": "constant.language.boolean.yaml",
      "match": "\\b(true|false|null|yes|no)\\b"
    },
    {
      "name": "constant.numeric.yaml",
      "match": "\\b[0-9]+(\\.[0-9]+)?\\b"
    }
  ]
}''';

/// Minimal TextMate JSON grammar for plain-text code blocks without a language tag.
const kPlaintextGrammar = r'''{
  "name": "Plain Text",
  "scopeName": "text.plain",
  "patterns": []
}''';
