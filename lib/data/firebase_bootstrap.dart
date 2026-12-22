import 'dart:io' show Platform;

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../core/diag.dart';

/// تهيئة Firebase لمشروع `cheezan-app` (نفس قاعدة بيانات CHIZEN).
///
/// تطبيق المندوب لا يعتمد على google-services.json إطلاقاً؛
/// تُمرَّر الإعدادات صراحةً على أندرويد وويندوز معاً.
abstract final class FirebaseBootstrap {
  static bool ready = false;
  static bool bundled = true;
  static String? error;

  /// ويندوز: قنوات الأحداث (EventChannels) في إضافات Firebase ترسل رسائل من
  /// خيوط غير خيط المنصة، وهو ما يُسقط العملية فوراً بعد نجاح تسجيل الدخول.
  /// لذلك نعطّل قنوات الأحداث على ويندوز ونستخدم بدائل (استقصاء دوري).
  static bool get noEventChannels {
    if (kIsWeb) return false;
    try {
      return Platform.isWindows;
    } catch (_) {
      return false;
    }
  }

  static const FirebaseOptions fallbackOptions = FirebaseOptions(
    apiKey: 'AIzaSyC0Lux7QGw4sBCa69Cw8IDXyNw65I4xxx4',
    appId: '1:217459704853:android:e0072f259c1a368806ba1c',
    messagingSenderId: '217459704853',
    projectId: 'cheezan-app',
    storageBucket: 'cheezan-app.firebasestorage.app',
    authDomain: 'cheezan-app.firebaseapp.com',
    databaseURL: 'https://cheezan-app-default-rtdb.firebaseio.com',
  );

  static Future<bool> init() async {
    try {
      Diag.log('firebase init: start (apps=${Firebase.apps.length})');
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp(options: fallbackOptions);
      }
      try {
        await FirebaseAuth.instance.setPersistence(Persistence.LOCAL);
      } catch (e) {
        Diag.log('auth persistence LOCAL unsupported/default: $e');
      }
      ready = true;
      bundled = true;
      error = null;
      Diag.log('firebase init: ok');
      return true;
    } catch (e) {
      ready = false;
      error = e.toString();
      Diag.log('firebase init: FAILED $e');
      debugPrint('Firebase init failed: $e');
      return false;
    }
  }
}
