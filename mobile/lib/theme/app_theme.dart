import 'package:material_ui/material_ui.dart';

/// Bảng màu chủ đạo — giao diện "Lam ngọc" (đã duyệt trên canvas thiết kế, 16/12/2026).
///
/// Xanh coban là màu chủ đạo, san hô cho nút hành động, ô logo đỏ son,
/// nền xám xanh rất nhạt, chữ màu mực.
class AppColors {
  AppColors._();

  /// Xanh coban chủ đạo (dải đầu trang Tổng quan, nút chính, liên kết).
  static const Color cobalt = Color(0xFF2340E8);
  static const Color cobaltDark = Color(0xFF1A2FB0);
  static const Color cobaltSoft = Color(0xFF3953F0);
  static const Color cobaltTint = Color(0xFFE3E8FD);
  static const Color cobaltOnDark = Color(0xFF7D90FF);

  /// San hô — nút gửi câu hỏi, nút giữa thanh điều hướng.
  static const Color coral = Color(0xFFFF6B4A);
  static const Color coralSoft = Color(0xFFFFE4DC);

  /// Ô logo cán cân: đỏ son, viền đỏ sáng, biểu tượng màu kem.
  static const Color brandRed = Color(0xFFD42A1F);
  static const Color brandRedEdge = Color(0xFFE85A4F);
  static const Color brandCream = Color(0xFFFFF4E6);

  /// Vàng của dòng phụ dưới tên app (đã làm sẫm để đọc được trên nền trắng).
  static const Color brandGold = Color(0xFF8A6418);
  static const Color brandGoldDark = Color(0xFFE2C285);

  /// Chữ & thanh điều hướng màu mực.
  static const Color ink = Color(0xFF0B1033);
  static const Color navInk = Color(0xFFA3A9CC);

  /// Bề mặt sáng / tối.
  static const Color lightBackground = Color(0xFFF5F6FB);
  static const Color lightSurfaceCard = Color(0xFFFFFFFF);
  static const Color lightSurfaceSoft = Color(0xFFF0F2F8);
  static const Color lightOutline = Color(0xFFD9DEF7);

  static const Color darkBackground = Color(0xFF090D24);
  static const Color darkSurfaceCard = Color(0xFF121838);
  static const Color darkSurfaceSoft = Color(0xFF1A2147);
  static const Color darkOutline = Color(0xFF2A3366);

  // Tên cũ giữ lại để mã khác vẫn biên dịch được; trỏ sang màu mới.
  @Deprecated('Dùng AppColors.cobalt')
  static const Color primaryCrimson = cobalt;
  @Deprecated('Dùng AppColors.cobaltOnDark')
  static const Color primaryCrimsonDark = cobaltOnDark;
  @Deprecated('Dùng AppColors.brandGold')
  static const Color accentGold = brandGold;
  @Deprecated('Dùng AppColors.brandGoldDark')
  static const Color accentGoldDark = brandGoldDark;
}

/// Màu ngữ nghĩa chuyên dụng cho trích dẫn, kiểm định, cảnh báo.
@immutable
class LegalSemanticColors extends ThemeExtension<LegalSemanticColors> {
  final Color verifiedForeground;
  final Color verifiedBackground;
  final Color verifiedBorder;
  final Color warningForeground;
  final Color warningBackground;
  final Color warningBorder;
  final Color quoteBackground;
  final Color quoteBorder;
  final Color aiHeaderBackground;
  final Color aiHeaderForeground;
  final Color goldAccent;

  const LegalSemanticColors({
    required this.verifiedForeground,
    required this.verifiedBackground,
    required this.verifiedBorder,
    required this.warningForeground,
    required this.warningBackground,
    required this.warningBorder,
    required this.quoteBackground,
    required this.quoteBorder,
    required this.aiHeaderBackground,
    required this.aiHeaderForeground,
    required this.goldAccent,
  });

  static const LegalSemanticColors light = LegalSemanticColors(
    verifiedForeground: Color(0xFF0E7A50),
    verifiedBackground: Color(0xFFE6F6EE),
    verifiedBorder: Color(0xFFA9DEC4),
    warningForeground: Color(0xFF5A2A1C),
    warningBackground: AppColors.coralSoft,
    warningBorder: Color(0xFFFFC4B3),
    quoteBackground: AppColors.lightBackground,
    quoteBorder: AppColors.cobalt,
    aiHeaderBackground: AppColors.cobaltTint,
    aiHeaderForeground: AppColors.cobaltDark,
    goldAccent: AppColors.brandGold,
  );

  static const LegalSemanticColors dark = LegalSemanticColors(
    verifiedForeground: Color(0xFF6EE7B7),
    verifiedBackground: Color(0xFF0F2A22),
    verifiedBorder: Color(0xFF1F5642),
    warningForeground: Color(0xFFFFD2C4),
    warningBackground: Color(0xFF3A1F1A),
    warningBorder: Color(0xFF6B3426),
    quoteBackground: Color(0xFF0E1430),
    quoteBorder: AppColors.cobaltOnDark,
    aiHeaderBackground: Color(0xFF1A2560),
    aiHeaderForeground: Color(0xFFC9D2FF),
    goldAccent: AppColors.brandGoldDark,
  );

  @override
  LegalSemanticColors copyWith({
    Color? verifiedForeground,
    Color? verifiedBackground,
    Color? verifiedBorder,
    Color? warningForeground,
    Color? warningBackground,
    Color? warningBorder,
    Color? quoteBackground,
    Color? quoteBorder,
    Color? aiHeaderBackground,
    Color? aiHeaderForeground,
    Color? goldAccent,
  }) =>
      LegalSemanticColors(
        verifiedForeground: verifiedForeground ?? this.verifiedForeground,
        verifiedBackground: verifiedBackground ?? this.verifiedBackground,
        verifiedBorder: verifiedBorder ?? this.verifiedBorder,
        warningForeground: warningForeground ?? this.warningForeground,
        warningBackground: warningBackground ?? this.warningBackground,
        warningBorder: warningBorder ?? this.warningBorder,
        quoteBackground: quoteBackground ?? this.quoteBackground,
        quoteBorder: quoteBorder ?? this.quoteBorder,
        aiHeaderBackground: aiHeaderBackground ?? this.aiHeaderBackground,
        aiHeaderForeground: aiHeaderForeground ?? this.aiHeaderForeground,
        goldAccent: goldAccent ?? this.goldAccent,
      );

  @override
  LegalSemanticColors lerp(
    covariant ThemeExtension<LegalSemanticColors>? other,
    double t,
  ) {
    if (other is! LegalSemanticColors) return this;
    return LegalSemanticColors(
      verifiedForeground:
          Color.lerp(verifiedForeground, other.verifiedForeground, t)!,
      verifiedBackground:
          Color.lerp(verifiedBackground, other.verifiedBackground, t)!,
      verifiedBorder: Color.lerp(verifiedBorder, other.verifiedBorder, t)!,
      warningForeground:
          Color.lerp(warningForeground, other.warningForeground, t)!,
      warningBackground:
          Color.lerp(warningBackground, other.warningBackground, t)!,
      warningBorder: Color.lerp(warningBorder, other.warningBorder, t)!,
      quoteBackground: Color.lerp(quoteBackground, other.quoteBackground, t)!,
      quoteBorder: Color.lerp(quoteBorder, other.quoteBorder, t)!,
      aiHeaderBackground:
          Color.lerp(aiHeaderBackground, other.aiHeaderBackground, t)!,
      aiHeaderForeground:
          Color.lerp(aiHeaderForeground, other.aiHeaderForeground, t)!,
      goldAccent: Color.lerp(goldAccent, other.goldAccent, t)!,
    );
  }
}

class AppTheme {
  AppTheme._();

  static ThemeData light() {
    final baseScheme = ColorScheme.fromSeed(
      seedColor: AppColors.cobalt,
      brightness: Brightness.light,
    );
    final colorScheme = baseScheme.copyWith(
      primary: AppColors.cobalt,
      onPrimary: Colors.white,
      primaryContainer: AppColors.cobaltTint,
      onPrimaryContainer: const Color(0xFF0B1A66),
      secondary: AppColors.coral,
      onSecondary: AppColors.ink,
      secondaryContainer: AppColors.coralSoft,
      onSecondaryContainer: const Color(0xFF5A2A1C),
      tertiary: AppColors.brandRed,
      onTertiary: AppColors.brandCream,
      surface: AppColors.lightBackground,
      onSurface: AppColors.ink,
      onSurfaceVariant: const Color(0xFF4B5275),
      surfaceContainerLowest: AppColors.lightSurfaceCard,
      surfaceContainerLow: AppColors.lightSurfaceSoft,
      surfaceContainer: const Color(0xFFE9ECF7),
      surfaceContainerHigh: const Color(0xFFE1E5F2),
      outlineVariant: AppColors.lightOutline,
    );
    return _build(
      colorScheme: colorScheme,
      background: AppColors.lightBackground,
      card: AppColors.lightSurfaceCard,
      semantic: LegalSemanticColors.light,
    );
  }

  static ThemeData dark() {
    final baseScheme = ColorScheme.fromSeed(
      seedColor: AppColors.cobalt,
      brightness: Brightness.dark,
    );
    final colorScheme = baseScheme.copyWith(
      primary: AppColors.cobaltOnDark,
      onPrimary: const Color(0xFF07113F),
      primaryContainer: const Color(0xFF1A2FB0),
      onPrimaryContainer: const Color(0xFFDDE3FF),
      secondary: AppColors.coral,
      onSecondary: AppColors.ink,
      secondaryContainer: const Color(0xFF3A1F1A),
      onSecondaryContainer: const Color(0xFFFFD2C4),
      tertiary: AppColors.brandRed,
      onTertiary: AppColors.brandCream,
      surface: AppColors.darkBackground,
      onSurface: const Color(0xFFEEF0FB),
      onSurfaceVariant: const Color(0xFFB9BFDF),
      surfaceContainerLowest: const Color(0xFF060A1D),
      surfaceContainerLow: AppColors.darkSurfaceCard,
      surfaceContainer: AppColors.darkSurfaceSoft,
      surfaceContainerHigh: const Color(0xFF232B57),
      outlineVariant: AppColors.darkOutline,
    );
    return _build(
      colorScheme: colorScheme,
      background: AppColors.darkBackground,
      card: AppColors.darkSurfaceCard,
      semantic: LegalSemanticColors.dark,
    );
  }

  /// Phần theme dùng chung cho cả hai chế độ.
  static ThemeData _build({
    required ColorScheme colorScheme,
    required Color background,
    required Color card,
    required LegalSemanticColors semantic,
  }) {
    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: background,
      extensions: [semantic],
      appBarTheme: AppBarTheme(
        // Thanh đầu là một khoang riêng: trắng ở chế độ sáng.
        backgroundColor: card,
        foregroundColor: colorScheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: colorScheme.onSurface,
          fontSize: 20,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
      ),
      cardTheme: CardThemeData(
        color: card,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        // Thanh điều hướng màu mực, mục đang chọn nằm trên viên san hô.
        backgroundColor: AppColors.ink,
        indicatorColor: AppColors.coral,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        height: 68,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 11,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? Colors.white : AppColors.navInk,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? AppColors.ink : AppColors.navInk,
          );
        }),
      ),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        side: BorderSide.none,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: card,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(26),
          borderSide: BorderSide(color: colorScheme.outlineVariant, width: 1.5),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(26),
          borderSide: BorderSide(color: colorScheme.outlineVariant, width: 1.5),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(26),
          borderSide: BorderSide(color: colorScheme.primary, width: 2),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: colorScheme.outlineVariant,
        thickness: 1,
      ),
    );
  }
}

/// Extension tiện ích truy cập nhanh [LegalSemanticColors].
extension LegalThemeContext on BuildContext {
  LegalSemanticColors get legalColors =>
      Theme.of(this).extension<LegalSemanticColors>() ??
      (Theme.of(this).brightness == Brightness.dark
          ? LegalSemanticColors.dark
          : LegalSemanticColors.light);
}
