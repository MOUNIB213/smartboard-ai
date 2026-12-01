import 'dart:io';
import 'package:flutter/services.dart';

class DeviceCapabilities {
  final int sdkInt;
  final String manufacturer;
  final String model;
  final bool supportsStylusHint;
  final bool supportsMediaProjection;
  final bool isTablet;

  const DeviceCapabilities({
    this.sdkInt = 33,
    this.manufacturer = 'Android',
    this.model = 'Device',
    this.supportsStylusHint = false,
    this.supportsMediaProjection = false,
    this.isTablet = false,
  });
}

class AndroidNativeBridge {
  static const MethodChannel _channel = MethodChannel('com.smartboard.ai/native');

  static Future<DeviceCapabilities> getDeviceCapabilities() async {
    if (!Platform.isAndroid) {
      return const DeviceCapabilities(
        supportsStylusHint: true,
        supportsMediaProjection: false,
        isTablet: true,
      );
    }
    try {
      final map = await _channel.invokeMapMethod<String, dynamic>('getDeviceCapabilities');
      if (map == null) return const DeviceCapabilities();
      return DeviceCapabilities(
        sdkInt: (map['sdkInt'] as num?)?.toInt() ?? 33,
        manufacturer: map['manufacturer'] as String? ?? 'Android',
        model: map['model'] as String? ?? 'Device',
        supportsStylusHint: map['supportsStylusHint'] as bool? ?? false,
        supportsMediaProjection: map['supportsMediaProjection'] as bool? ?? true,
        isTablet: map['isTablet'] as bool? ?? false,
      );
    } catch (_) {
      return const DeviceCapabilities();
    }
  }

  static Future<Map<String, dynamic>> startScreenRecording({String? outputPath}) async {
    if (!Platform.isAndroid) {
      return {'started': false, 'reason': 'ANDROID_ONLY'};
    }
    try {
      final res = await _channel.invokeMapMethod<String, dynamic>(
        'startScreenRecording',
        {'outputPath': outputPath},
      );
      return res ?? {'started': false};
    } catch (e) {
      return {'started': false, 'reason': e.toString()};
    }
  }

  static Future<String?> stopScreenRecording() async {
    if (!Platform.isAndroid) return null;
    try {
      return await _channel.invokeMethod<String>('stopScreenRecording');
    } catch (_) {
      return null;
    }
  }
}
