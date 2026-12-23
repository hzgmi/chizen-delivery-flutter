import 'dart:io';

import 'package:flutter/foundation.dart';

/// سجل تشخيصي فوري لنسخة ويندوز.
///
/// يُكتب كل سطر إلى القرص مباشرةً (append + flush) حتى تبقى آخر رسالة موجودة
/// لو أن التطبيق انهار في الطبقة الأصلية (native) دون أي فرصة لعرض خطأ.
///
/// الملف: `%LOCALAPPDATA%\CHIZENDelivery\diag.log`
abstract final class Diag {
  static File? _file;
  static String? _path;
  static bool _failed = false;

  static bool get enabled {
    if (kIsWeb) return false;
    try {
      return Platform.isWindows;
    } catch (_) {
      return false;
    }
  }

  static String? get path => _path;

  static void init([String tag = 'app']) {
    if (!enabled || _file != null || _failed) return;
    try {
      final base = Platform.environment['LOCALAPPDATA'] ??
          Platform.environment['APPDATA'] ??
          Directory.systemTemp.path;
      final dir = Directory('$base${Platform.pathSeparator}CHIZENDelivery');
      if (!dir.existsSync()) dir.createSync(recursive: true);
      final file = File('${dir.path}${Platform.pathSeparator}diag.log');
      if (file.existsSync() && file.lengthSync() > 512 * 1024) {
        try {
          final old = File('${dir.path}${Platform.pathSeparator}diag.old.log');
          if (old.existsSync()) old.deleteSync();
          file.renameSync(old.path);
        } catch (_) {
          try {
            file.deleteSync();
          } catch (_) {}
        }
      }
      _file = file;
      _path = file.path;
      log('===== start $tag =====');
    } catch (_) {
      _failed = true;
      _file = null;
    }
  }

  static void log(String message) {
    if (!enabled) return;
    if (_file == null) {
      init();
      if (_file == null) return;
    }
    try {
      final now = DateTime.now();
      final t = '${now.hour.toString().padLeft(2, '0')}:'
          '${now.minute.toString().padLeft(2, '0')}:'
          '${now.second.toString().padLeft(2, '0')}.'
          '${now.millisecond.toString().padLeft(3, '0')}';
      _file!.writeAsStringSync(
        '$t [$pid] $message\n',
        mode: FileMode.append,
        flush: true,
      );
    } catch (_) {
      _failed = true;
    }
  }

  /// يسجّل في ملف التشخيص على ويندوز وفي سجل `debugPrint` على كل المنصات
  /// (يظهر في logcat على أندرويد عند بناء نسخة تصحيحية/تشخيصية).
  static void trace(String message) {
    log(message);
    debugPrint('[CHIZEN-DLV] $message');
  }
}
