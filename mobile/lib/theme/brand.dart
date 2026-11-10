import 'package:flutter/material.dart';

/// NewLook brand colours (from the app icon: gold on deep purple).
const brandDark = Color(0xFF14021C);
const brandPurple = Color(0xFF46085C);
const brandGold = Color(0xFFE9B96E);
const brandGoldLight = Color(0xFFF7DDA6);

const brandGradient = LinearGradient(
  begin: Alignment.bottomLeft,
  end: Alignment.topRight,
  colors: [brandDark, Color(0xFF2A0638), brandPurple],
);

const logoAsset = 'assets/branding/logo.png';
