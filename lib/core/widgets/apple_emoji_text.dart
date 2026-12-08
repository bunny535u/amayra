import 'package:flutter/material.dart';

/// Renders text with authentic Apple iOS emojis via emoji-datasource-apple CDN,
/// falling back gracefully if offline.
class AppleEmojiText extends StatelessWidget {
  final String text;
  final TextStyle? style;
  final TextAlign? textAlign;

  const AppleEmojiText(
    this.text, {
    super.key,
    this.style,
    this.textAlign,
  });

  static final RegExp _emojiRegex = RegExp(
    r'(\u00a9|\u00ae|[\u2000-\u3300]|\ud83c[\ud000-\udfff]|\ud83d[\ud000-\udfff]|\ud83e[\ud000-\udfff])(\ufe0f|\u200d[\u2000-\u3300\ud83c-\ud83e][\ud000-\udfff]?)*',
  );

  String _toCodepoint(String emoji) {
    return emoji.runes
        .where((r) => r != 0xfe0f)
        .map((r) => r.toRadixString(16).toLowerCase())
        .join('-');
  }

  @override
  Widget build(BuildContext context) {
    final effectiveStyle = style ?? DefaultTextStyle.of(context).style;
    final fontSize = effectiveStyle.fontSize ?? 15.0;
    final emojiSize = fontSize * 1.2;

    final matches = _emojiRegex.allMatches(text);
    if (matches.isEmpty) {
      return Text(text, style: effectiveStyle, textAlign: textAlign);
    }

    final spans = <InlineSpan>[];
    int lastEnd = 0;

    for (final match in matches) {
      if (match.start > lastEnd) {
        spans.add(TextSpan(
          text: text.substring(lastEnd, match.start),
          style: effectiveStyle,
        ));
      }
      final emoji = match.group(0)!;
      final cp = _toCodepoint(emoji);
      final url =
          'https://cdn.jsdelivr.net/npm/emoji-datasource-apple@15.1.2/img/apple/64/$cp.png';

      spans.add(
        WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 1),
            child: Image.network(
              url,
              width: emojiSize,
              height: emojiSize,
              errorBuilder: (_, __, ___) => Text(
                emoji,
                style: effectiveStyle.copyWith(fontSize: fontSize),
              ),
            ),
          ),
        ),
      );
      lastEnd = match.end;
    }

    if (lastEnd < text.length) {
      spans.add(TextSpan(
        text: text.substring(lastEnd),
        style: effectiveStyle,
      ));
    }

    return Text.rich(
      TextSpan(children: spans),
      textAlign: textAlign,
    );
  }
}
