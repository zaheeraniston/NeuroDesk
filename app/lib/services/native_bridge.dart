import 'package:flutter/services.dart';
import '../models/session_models.dart';

class NativeBridge {
  static const MethodChannel _method = MethodChannel('com.neurex.neurodesk/native');
  static const EventChannel _frames = EventChannel('com.neurex.neurodesk/frames');
  static const EventChannel _events = EventChannel('com.neurex.neurodesk/events');

  static Stream<Uint8List>? _frameStream;
  static Stream<String>? _eventStream;

  static Stream<Uint8List> get frameStream {
    _frameStream ??= _frames.receiveBroadcastStream().map((event) => event as Uint8List);
    return _frameStream!;
  }

  static Stream<String> get eventStream {
    _eventStream ??= _events.receiveBroadcastStream().map((event) => event.toString());
    return _eventStream!;
  }

  static Future<Map<String, dynamic>> getDeviceInfo() async {
    try {
      final res = await _method.invokeMapMethod<String, dynamic>('getDeviceInfo');
      return res ?? {};
    } catch (_) {
      return {};
    }
  }

  static Future<NativePermissionState> checkPermissions() async {
    try {
      final res = await _method.invokeMapMethod<String, dynamic>('checkPermissions');
      if (res == null) return const NativePermissionState();
      return NativePermissionState(
        accessibilityEnabled: res['accessibilityEnabled'] == true,
        overlayEnabled: res['overlayEnabled'] == true,
        notificationEnabled: res['notificationEnabled'] == true,
        cameraEnabled: res['cameraEnabled'] == true,
        micEnabled: res['micEnabled'] == true,
        storageEnabled: res['storageEnabled'] == true,
        batteryIgnored: res['batteryIgnored'] == true,
        isCapturing: res['isCapturing'] == true,
      );
    } catch (_) {
      return const NativePermissionState();
    }
  }

  static Future<bool> requestPermission(String permission) async {
    try {
      return await _method.invokeMethod<bool>(
            'requestPermission',
            {'permission': permission},
          ) ??
          false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> requestNotificationPermission() =>
      requestPermission('notification');

  static Future<void> openAccessibilitySettings() async {
    try {
      await _method.invokeMethod('openAccessibilitySettings');
    } catch (_) {}
  }

  static Future<void> openOverlaySettings() async {
    try {
      await _method.invokeMethod('openOverlaySettings');
    } catch (_) {}
  }

  static Future<void> openBatteryOptimizationSettings() async {
    try {
      await _method.invokeMethod('openBatteryOptimizationSettings');
    } catch (_) {}
  }

  static Future<bool> requestScreenCapture() async {
    try {
      return await _method.invokeMethod<bool>('requestScreenCapture') ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> stopScreenCapture() async {
    try {
      await _method.invokeMethod('stopScreenCapture');
    } catch (_) {}
  }

  static Future<void> setStreamQuality(StreamQualityPreset preset) async {
    try {
      await _method.invokeMethod('setStreamQuality', {
        'maxWidth': preset.maxWidth,
        'jpegQuality': preset.jpegQuality,
        'fps': preset.fps,
      });
    } catch (_) {}
  }

  static Future<bool> performControl(Map<String, dynamic> payload) async {
    try {
      return await _method.invokeMethod<bool>('performControl', payload) ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<String?> saveScreenshotToGallery(
    Uint8List bytes, {
    String? filename,
  }) async {
    try {
      return await _method.invokeMethod<String>('saveScreenshotToGallery', {
        'bytes': bytes,
        'filename': filename ?? 'NeuroDesk_${DateTime.now().millisecondsSinceEpoch}.jpg',
      });
    } catch (_) {
      return null;
    }
  }

  static Future<String?> getNeuroDeskDirectory() async {
    try {
      return await _method.invokeMethod<String>('getNeuroDeskDirectory');
    } catch (_) {
      return null;
    }
  }

  static Future<List<String>> pickFiles() async {
    try {
      final res = await _method.invokeListMethod<String>('pickFiles');
      return res ?? [];
    } catch (_) {
      return [];
    }
  }

  static Future<void> setClipboard(String text) async {
    try {
      await _method.invokeMethod('setClipboard', {'text': text});
    } catch (_) {}
  }

  static Future<String> getClipboard() async {
    try {
      return await _method.invokeMethod<String>('getClipboard') ?? '';
    } catch (_) {
      return '';
    }
  }
}
