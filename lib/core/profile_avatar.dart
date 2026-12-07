import 'dart:convert';

import 'package:flutter/material.dart';

class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({
    super.key,
    this.photoBase64,
    this.radius = 24,
    this.backgroundColor = const Color(0xFFE1ECFA),
    this.iconColor = const Color(0xFF0A4EA2),
  });

  final String? photoBase64;
  final double radius;
  final Color backgroundColor;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    ImageProvider<Object>? imageProvider;
    final encoded = photoBase64?.trim() ?? '';

    if (encoded.isNotEmpty) {
      try {
        imageProvider = MemoryImage(base64Decode(encoded));
      } catch (_) {
        imageProvider = null;
      }
    }

    return CircleAvatar(
      radius: radius,
      backgroundColor: backgroundColor,
      backgroundImage: imageProvider,
      child: imageProvider == null
          ? Icon(Icons.person, size: radius * 1.15, color: iconColor)
          : null,
    );
  }
}
