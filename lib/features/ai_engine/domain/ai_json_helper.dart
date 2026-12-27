import 'dart:convert';

/// Pure-Dart self-healing JSON sanitizer and parser for LLM outputs.
///
/// Strips markdown code fences, extracts the outermost balanced `{...}` or
/// `[...]` block, removes trailing commas outside string literals, and decodes
/// cleanly.
abstract final class AiJsonSanitizer {
  /// Cleans common LLM formatting artifacts around a JSON object or array.
  static String sanitize(String raw) {
    var text = raw.trim();
    if (text.isEmpty) return text;

    text = _stripCodeFences(text).trim();
    final extracted = _extractOutermostJson(text);
    if (extracted != null) {
      text = extracted;
    }
    return _stripTrailingCommas(text).trim();
  }

  /// Parses raw model output into a JSON object (`Map`) or array (`List`).
  static Object parse(String raw) {
    final cleaned = sanitize(raw);
    if (cleaned.isEmpty) {
      throw const FormatException('Empty JSON output.');
    }
    final decoded = jsonDecode(cleaned);
    if (decoded is Map<String, dynamic> || decoded is List<dynamic>) {
      return decoded as Object;
    }
    throw const FormatException('Expected a JSON object or array.');
  }

  static Map<String, dynamic> parseMap(String raw) {
    final decoded = parse(raw);
    if (decoded is Map<String, dynamic>) return decoded;
    throw const FormatException('Expected a JSON object.');
  }

  static List<dynamic> parseList(String raw) {
    final decoded = parse(raw);
    if (decoded is List<dynamic>) return decoded;
    throw const FormatException('Expected a JSON array.');
  }

  static String _stripCodeFences(String text) {
    final fenceMatch = RegExp(r'```(?:json|JSON)?\s*([\s\S]*?)```')
        .firstMatch(text);
    if (fenceMatch != null && fenceMatch.group(1) != null) {
      return fenceMatch.group(1)!;
    }
    if (text.startsWith('```')) {
      return text
          .replaceFirst(RegExp(r'^```(?:json|JSON)?\s*'), '')
          .replaceFirst(RegExp(r'```\s*$'), '');
    }
    return text;
  }

  static String? _extractOutermostJson(String text) {
    var startIndex = -1;
    String? opener;
    String? closer;

    for (var i = 0; i < text.length; i++) {
      final ch = text[i];
      if (ch == '{' || ch == '[') {
        startIndex = i;
        opener = ch;
        closer = ch == '{' ? '}' : ']';
        break;
      }
    }
    if (startIndex < 0 || opener == null || closer == null) return null;

    var depth = 0;
    var inString = false;
    var escaped = false;

    for (var i = startIndex; i < text.length; i++) {
      final ch = text[i];
      if (inString) {
        if (escaped) {
          escaped = false;
        } else if (ch == r'\') {
          escaped = true;
        } else if (ch == '"') {
          inString = false;
        }
        continue;
      }

      if (ch == '"') {
        inString = true;
      } else if (ch == opener) {
        depth++;
      } else if (ch == closer) {
        depth--;
        if (depth == 0) {
          return text.substring(startIndex, i + 1);
        }
      }
    }

    return text.substring(startIndex);
  }

  static String _stripTrailingCommas(String input) {
    final buffer = StringBuffer();
    var inString = false;
    var escaped = false;

    for (var i = 0; i < input.length; i++) {
      final ch = input[i];
      if (inString) {
        buffer.write(ch);
        if (escaped) {
          escaped = false;
        } else if (ch == r'\') {
          escaped = true;
        } else if (ch == '"') {
          inString = false;
        }
        continue;
      }

      if (ch == '"') {
        inString = true;
        buffer.write(ch);
        continue;
      }

      if (ch == ',') {
        var lookahead = i + 1;
        while (lookahead < input.length &&
            (input[lookahead] == ' ' ||
                input[lookahead] == '\t' ||
                input[lookahead] == '\n' ||
                input[lookahead] == '\r')) {
          lookahead++;
        }
        if (lookahead < input.length &&
            (input[lookahead] == '}' || input[lookahead] == ']')) {
          continue;
        }
      }

      buffer.write(ch);
    }

    return buffer.toString();
  }
}
