import 'dart:io';
import 'package:flutter/material.dart';

/// Returns an AssetImage for local bundled assets (`assets/...`),
/// FileImage for device gallery/camera files, or NetworkImage for URLs.
ImageProvider appImageProvider(String path) {
  if (path.startsWith('http://') || path.startsWith('https://')) {
    return NetworkImage(path);
  }
  if (path.startsWith('assets/')) {
    return AssetImage(path);
  }
  return FileImage(File(path));
}

/// Renders a local asset, device gallery file, or remote URL with a guaranteed fallback.
Widget appImage(
  String path, {
  BoxFit fit = BoxFit.cover,
  double? width,
  double? height,
  Widget? fallback,
}) {
  final fb = fallback ??
      Container(
        width: width,
        height: height,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF0C4A8A), Color(0xFF2196F3)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: const Center(
          child: Icon(Icons.handyman_rounded, color: Colors.white54, size: 36),
        ),
      );

  if (path.startsWith('http://') || path.startsWith('https://')) {
    return Image.network(
      path,
      fit: fit,
      width: width,
      height: height,
      errorBuilder: (_, __, ___) => fb,
    );
  }
  if (path.startsWith('assets/')) {
    return Image.asset(
      path,
      fit: fit,
      width: width,
      height: height,
      errorBuilder: (_, __, ___) => fb,
    );
  }
  return Image.file(
    File(path),
    fit: fit,
    width: width,
    height: height,
    errorBuilder: (_, __, ___) => fb,
  );
}
