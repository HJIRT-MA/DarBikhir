import 'package:flutter/widgets.dart';

final _firstLetter = RegExp(r'\p{L}', unicode: true);
final _arabic = RegExp(r'\p{Script=Arabic}', unicode: true);

/// The app is in French, but a text in Arabic is read from right to left.
TextDirection sideOf(String text) {
  final first = _firstLetter.firstMatch(text)?.group(0);
  return first != null && _arabic.hasMatch(first)
      ? TextDirection.rtl
      : TextDirection.ltr;
}
