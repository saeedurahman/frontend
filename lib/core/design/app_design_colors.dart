import 'package:flutter/material.dart';

/// Semantic colour palette for Pak Khata mobile UI.
///
/// Strict rules (MOBILE_APP.md A2 + M0 approval conditions):
/// - Warm neutral canvas (`#F6F7F5`) + pure white cards (`#FFFFFF`) with `1px` border.
/// - Primary green (`#0F6B3A`) ONLY for primary actions (cart bar, primary buttons)
///   and positive money; header logo tile and active bottom-nav pill use neutral/light tints.
/// - Mint (`#8DF5AC`) used at most once per screen and never alongside another mint element.
/// - Aging colours: 0-30 green, 31-60 amber, 61-90 orange, 90+ red; blue is info-only.
abstract final class AppDesignColors {
  // ── Light Surfaces & Neutrals ────────────────────────────────────────
  static const Color canvas = Color(0xFFF6F7F5);
  static const Color surfaceCard = Color(0xFFFFFFFF);
  static const Color surfaceWell = Color(0xFFF0F2EE);
  static const Color borderSubtle = Color(0xFFE3E6E1);
  static const Color outline = Color(0xFF8A948E);

  static const Color textPrimary = Color(0xFF14201A);
  static const Color textSecondary = Color(0xFF5B6760);
  static const Color textTertiary = Color(0xFF6B7670);

  static const Color inverseSurface = Color(0xFF1E2822);
  static const Color inverseOnSurface = Color(0xFFF6F7F5);
  static const Color scrim = Color(0x6614201A);

  // ── Brand & Single Mint Accent ───────────────────────────────────────
  static const Color primary = Color(0xFF0F6B3A);
  static const Color primaryPressed = Color(0xFF0B5530);
  static const Color primaryTint = Color(0xFFE6F2EB);
  static const Color onPrimary = Color(0xFFFFFFFF);
  static const Color mintAccent = Color(0xFF8DF5AC);

  // ── Semantic Money & Status ──────────────────────────────────────────
  static const Color jama = Color(0xFF178A4C);
  static const Color jamaTint = Color(0xFFE8F6EE);

  static const Color udhaar = Color(0xFFC0392B);
  static const Color udhaarTint = Color(0xFFFBEBE9);

  static const Color warning = Color(0xFFD98A00);
  static const Color warningText = Color(0xFF8A5300);
  static const Color warningBorder = Color(0xFFF0CC7A);
  static const Color warningTint = Color(0xFFFFF4DB);

  static const Color aging61to90 = Color(0xFFE67E22);
  static const Color aging61to90Tint = Color(0xFFFEF0E4);

  static const Color info = Color(0xFF2F5D8C);
  static const Color infoTint = Color(0xFFE9F0F8);

  // ── Dark Surface Tokens (M8 readiness) ───────────────────────────────
  static const Color darkCanvas = Color(0xFF101713);
  static const Color darkSurfaceCard = Color(0xFF18221C);
  static const Color darkSurfaceWell = Color(0xFF222E27);
  static const Color darkBorderSubtle = Color(0xFF2D3B33);
  static const Color darkTextPrimary = Color(0xFFEFF3F0);
  static const Color darkTextSecondary = Color(0xFFA7B4AC);
  static const Color darkPrimary = Color(0xFF279B5B);

  // ── Restrained Product Fallback Tile Swatches ────────────────────────
  // Deterministic very light tints keyed by product id or category so the
  // same product keeps the exact same colour on every screen.
  static const List<({Color bg, Color fg})> initialsSwatches = [
    (bg: Color(0xFFF1F5F2), fg: Color(0xFF3E5247)),
    (bg: Color(0xFFF1F4F8), fg: Color(0xFF39506B)),
    (bg: Color(0xFFF7F3EC), fg: Color(0xFF6E5535)),
    (bg: Color(0xFFF3F1F7), fg: Color(0xFF534A75)),
    (bg: Color(0xFFF4F5F0), fg: Color(0xFF4B5744)),
  ];

  static ({Color bg, Color fg}) initialsSwatchFor(String seed) {
    // FNV-1a 32-bit hash for stable cross-run deterministic assignment.
    var hash = 0x811c9dc5;
    for (final code in seed.codeUnits) {
      hash ^= code;
      hash = (hash * 0x01000193) & 0x7fffffff;
    }
    return initialsSwatches[hash % initialsSwatches.length];
  }
}
