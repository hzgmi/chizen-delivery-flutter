import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import '../features/auth/login_screen.dart';
import '../features/shell/delivery_shell.dart';
import '../state/delivery_controller.dart';
import '../widgets/common.dart';
import 'theme.dart';

class ChizenDeliveryApp extends StatefulWidget {
  const ChizenDeliveryApp({super.key});

  @override
  State<ChizenDeliveryApp> createState() => _ChizenDeliveryAppState();
}

class _ChizenDeliveryAppState extends State<ChizenDeliveryApp> {
  late final DeliveryController _controller;

  @override
  void initState() {
    super.initState();
    _controller = DeliveryController();
    _controller.start();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DeliveryScope(
      controller: _controller,
      child: MaterialApp(
        title: 'CHIZEN Delivery',
        debugShowCheckedModeBanner: false,
        theme: buildDeliveryTheme(),
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        scrollBehavior: const _DeliveryScrollBehavior(),
        home: const _RootGate(),
      ),
    );
  }
}

class _DeliveryScrollBehavior extends MaterialScrollBehavior {
  const _DeliveryScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => {
        ...super.dragDevices,
        PointerDeviceKind.mouse,
        PointerDeviceKind.trackpad,
      };
}

class _RootGate extends StatelessWidget {
  const _RootGate();

  @override
  Widget build(BuildContext context) {
    final c = DeliveryScope.of(context);

    if (c.me != null && c.status == DeliveryStatus.ready) {
      return const DeliveryShell();
    }

    if (c.status == DeliveryStatus.failure) {
      return MessageScreen(
        icon: c.me == null ? '⚠️' : '📡',
        title: 'تعذر تحميل البيانات',
        message: c.dataError ?? 'حدث خطأ غير متوقع',
        actionLabel: '🔄 إعادة المحاولة',
        onAction: c.retry,
        secondaryLabel: c.me != null ? 'تسجيل الخروج' : null,
        onSecondary: c.me != null ? c.signOut : null,
      );
    }

    if (c.status == DeliveryStatus.signedOut && c.me == null) {
      return const LoginScreen();
    }

    if (c.status == DeliveryStatus.loading && c.me != null) {
      return const BootScreen(message: 'جاري تحميل مهام التوصيل...');
    }

    return const BootScreen(message: 'جاري تجهيز تطبيق المندوب...');
  }
}
