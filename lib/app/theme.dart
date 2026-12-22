import 'package:flutter/material.dart';

/// ألوان تطبيق المحاسب — نفس هوية CHIZEN (البنفسجي الداكن) مع لمسة ذهبية للمحاسبة.
abstract final class ChzColors {
  static const Color bg = Color(0xFF0A0825);
  static const Color layer = Color(0xFF100C2E);
  static const Color cardTop = Color(0xFF1A1230);
  static const Color cardBottom = Color(0xFF121028);

  static const Color purple = Color(0xFF7C3AED);
  static const Color violet = Color(0xFFA78BFA);
  static const Color violetSoft = Color(0xFFC4B5FD);
  static const Color pink = Color(0xFFEC4899);
  static const Color gold = Color(0xFFF59E0B);
  static const Color goldLight = Color(0xFFFBBF24);

  static const Color green = Color(0xFF22C55E);
  static const Color greenLight = Color(0xFF4ADE80);
  static const Color red = Color(0xFFEF4444);
  static const Color redLight = Color(0xFFF87171);
  static const Color amber = Color(0xFFF59E0B);
  static const Color amberLight = Color(0xFFFBBF24);
  static const Color blue = Color(0xFF3B82F6);
  static const Color blueLight = Color(0xFF60A5FA);
  static const Color cyan = Color(0xFF06B6D4);
  static const Color cyanLight = Color(0xFF22D3EE);
  static const Color teal = Color(0xFF14B8A6);
  static const Color tealLight = Color(0xFF2DD4BF);

  static const Color border = Color(0x3D9B4DFF);
  static const Color borderSoft = Color(0x269B4DFF);
  static const Color fieldFill = Color(0xB30A0825);

  static const LinearGradient brandGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [purple, pink],
  );

  static const LinearGradient goldGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFF59E0B), Color(0xFFD97706)],
  );

  static const LinearGradient greenGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF22C55E), Color(0xFF16A34A)],
  );

  static const LinearGradient redGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFEF4444), Color(0xFFDC2626)],
  );

  static const LinearGradient blueGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF3B82F6), Color(0xFF2563EB)],
  );

  /// تدرّج هوية التوصيل (سماوي → أخضر زمردي)
  static const LinearGradient deliveryGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF06B6D4), Color(0xFF10B981)],
  );

  static const LinearGradient amberGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFF59E0B), Color(0xFFEA580C)],
  );

  static const LinearGradient darkGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [cardTop, cardBottom],
  );

  static const LinearGradient cardGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF16102F), Color(0xFF110D27)],
  );

  static const RadialGradient scaffoldGradient = RadialGradient(
    center: Alignment(0, -0.95),
    radius: 1.25,
    colors: [Color(0x337C3AED), bg],
    stops: [0.0, 0.62],
  );
}

ThemeData buildDeliveryTheme() {
  final base = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    fontFamily: 'Tajawal',
    scaffoldBackgroundColor: ChzColors.bg,
    colorScheme: const ColorScheme.dark(
      primary: ChzColors.purple,
      secondary: ChzColors.gold,
      surface: Color(0xFF14102E),
      onSurface: Colors.white,
      error: ChzColors.red,
    ),
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(
      fontFamily: 'Tajawal',
      bodyColor: Colors.white,
      displayColor: Colors.white,
    ),
    inputDecorationTheme: InputDecorationTheme(
      isDense: true,
      filled: true,
      fillColor: ChzColors.fieldFill,
      hintStyle: TextStyle(
        color: ChzColors.violet.withValues(alpha: 0.55),
        fontSize: 13,
        fontFamily: 'Tajawal',
      ),
      labelStyle: const TextStyle(
        color: ChzColors.violet,
        fontSize: 12,
        fontWeight: FontWeight.w700,
        fontFamily: 'Tajawal',
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: ChzColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: ChzColors.purple, width: 1.4),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: ChzColors.red),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: ChzColors.red, width: 1.4),
      ),
    ),
    snackBarTheme: const SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: Color(0xFF15803D),
      contentTextStyle: TextStyle(
        fontFamily: 'Tajawal',
        fontWeight: FontWeight.w700,
        fontSize: 13,
        color: Colors.white,
      ),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: ChzColors.purple,
    ),
    dividerTheme: const DividerThemeData(
      color: ChzColors.borderSoft,
      thickness: 1,
      space: 1,
    ),
  );
}
