import 'dart:async';

import 'package:flutter/services.dart';

const _methodChannel = MethodChannel('ios-delegate-channel');

Future<bool> isReduceMotionEnabledIOS() async {
  return await _methodChannel.invokeMethod('isReduceMotionEnabled') ?? false;
}

/// Resolve the actual file type so receiving apps can accept images, PDFs, etc.
Future<String> fileTypeIdentifierIOS(String extension) async {
  return await _methodChannel.invokeMethod<String>('fileTypeIdentifier', extension) ?? 'public.data';
}
