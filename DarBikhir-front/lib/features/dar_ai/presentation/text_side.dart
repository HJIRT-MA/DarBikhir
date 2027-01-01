import 'package:flutter/widgets.dart';

final _arabicLetter = RegExp(r'\p{Script=Arabic}', unicode: true);
final _letter = RegExp(r'\p{L}', unicode: true);
final _latinPart = RegExp(
  r"[\p{Script=Latin}\d](?:[\p{Script=Latin}\d .,&'’+/()-]*[\p{Script=Latin}\d)])?",
  unicode: true,
);
final _latinLetter = RegExp(r'\p{Script=Latin}', unicode: true);

/// The app is in French, but a text in Arabic is read from right to left, even when it starts with a French name.
/// An Arabic name inside a French sentence does not turn the sentence around.
TextDirection sideOf(String text) {
  final letters = [for (final match in _letter.allMatches(text)) match[0]!];
  final arabic = letters.where(_arabicLetter.hasMatch).length;
  final isAtAnEnd = letters.isNotEmpty &&
      (_arabicLetter.hasMatch(letters.first) ||
          _arabicLetter.hasMatch(letters.last));
  final isArabic = arabic > 0 &&
      (arabic * 2 >= letters.length ||
          isAtAnEnd && arabic * 5 >= letters.length);
  return isArabic ? TextDirection.rtl : TextDirection.ltr;
}

/// Keeps a French name or an address in one piece inside an Arabic sentence, with its own punctuation.
String readable(String text) => sideOf(text) == TextDirection.ltr
    ? text
    : text.replaceAllMapped(_latinPart, (match) {
        final part = match[0]!;
        return _latinLetter.hasMatch(part) ? '\u2066$part\u2069' : part;
      });
