import 'package:flutter/material.dart';

const Color kPrimaryWhite = Color(0xFFFFFFFF);
const Color kAccentDarkBlue = Color(0xFF0B1D3A);
const Color kAccentDarkBlueSoft = Color(0xFF16305C);
const Color kBgTop = Color(0xFFEAF0FB);
const Color kBgBottom = Color(0xFFDCE6F7);
const Color kSuccessGreen = Color(0xFF1F9D66);
const Color kFailRed = Color(0xFFD64545);
const Color kPendingAmber = Color(0xFFC98A1B);

// Dark-mode palette.
const Color kBgTopDark = Color(0xFF07152B);
const Color kBgBottomDark = Color(0xFF0E2547);
const Color kSurfaceDark = Color(0xFF16305C);
const Color kTextLight = kAccentDarkBlue;
const Color kTextDark = Color(0xFFEDF2FB);
const Color kTextSoftDark = Color(0xFFB9C7DE);
const Color kTextFaintDark = Color(0xFF8CA0BF);
/// Vivid interactive accent that stays visible on the dark navy background
/// (FABs, primary buttons, selected chips, send button).
const Color kAccentBright = Color(0xFF4F8CFF);

const List<Color> kAvatarPalette = [
  kAccentDarkBlue,
  kAccentDarkBlueSoft,
  Color(0xFF2E5C8A),
  Color(0xFF4A7FB5),
  Color(0xFF7396B8),
];

extension ColorOpacityX on Color {
  /// Short-hand for `withValues(alpha:)` (withOpacity is deprecated).
  Color o(double opacity) => withValues(alpha: opacity);
}
