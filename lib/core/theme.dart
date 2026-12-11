import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// 뜻이 정해진 색: 좋아요 · 삭제 · 교회 관리자. 화면마다 따로 적지 않고 여기서 쓴다.
class AppColors {
  AppColors._();

  /// 좋아요 · 신규 표시 빨강.
  static const like = Color(0xFFE5484D);

  /// 삭제 · 마감 빨강 (다크 모드는 [dangerDark]).
  static const danger = Color(0xFFD7261E);
  static const dangerDark = Color(0xFFFF6B6B);

  /// 교회 관리자 왕관 금색.
  static const crown = Color(0xFFE0A100);
}

/// 앱 전체의 모서리 둥글기. 아주 약하게(각진 느낌) 둔다 — 둥글게 뭉개서 흔한 느낌이 나지 않게.
class AppRadius {
  AppRadius._();

  /// 버튼·입력창·칩·배지 등 작은 요소.
  static const control = 4.0;

  /// 로그인·회원가입 패널 같은 큰 틀.
  static const panel = 8.0;

  /// 카드·팝업 메뉴.
  static const card = 6.0;

  /// 대화상자.
  static const dialog = 8.0;
}

/// 입력칸 공통 규격: 높이와 칸 사이 간격. 화면마다 따로 정하지 않고 이것을 쓴다.
class AppField {
  AppField._();

  /// 입력칸 최소 높이.
  static const height = 50.0;

  /// 위아래로 이어지는 입력칸 사이 간격.
  static const gap = 8.0;

  /// [gap]만큼 띄우는 빈 칸.
  static const spacer = SizedBox(height: gap);

  /// 입력칸의 모서리: 세 모서리는 둥글고 왼쪽 아래 한 모서리만 작게 각졌다 (말풍선 꼬리처럼).
  /// 모든 입력칸이 이 모양 하나를 쓴다.
  static const radius = BorderRadius.only(
    topLeft: Radius.circular(14),
    topRight: Radius.circular(14),
    bottomRight: Radius.circular(14),
    bottomLeft: Radius.circular(3),
  );

  /// 입력칸 테두리: 가는 선과 [radius] 모서리.
  static OutlineInputBorder border(Color color, {double width = 1}) =>
      OutlineInputBorder(
        borderRadius: radius,
        borderSide: BorderSide(color: color, width: width),
      );
}

/// 면을 살짝 띄우는 부드러운 그림자 (두 겹: 넓고 옅은 것 + 가깝고 또렷한 것).
class AppShadow {
  AppShadow._();

  /// 다크 모드에서는 그림자가 없다: 어두운 배경 위의 검은 그림자는 면 둘레에 얼룩처럼 번져 보인다.
  /// 그 대신 면의 테두리가 경계를 만든다.
  static List<BoxShadow> soft(BuildContext context) {
    if (Theme.of(context).brightness == Brightness.dark) return const [];
    const c = Color(0xFF1A1A1F);
    return [
      BoxShadow(
        color: c.withValues(alpha: 0.07),
        blurRadius: 24,
        offset: const Offset(0, 8),
      ),
      BoxShadow(
        color: c.withValues(alpha: 0.05),
        blurRadius: 4,
        offset: const Offset(0, 1),
      ),
    ];
  }
}

/// 입체감을 주는 도구: 겹친 그림자([raised])와 포인트색 그라데이션([brand]).
class AppDepth {
  AppDepth._();

  /// 떠 있는 느낌의 그림자. 넓고 옅은 그림자 위에 가까운 진한 그림자를 겹친다.
  static List<BoxShadow> raised(BuildContext context, {Color? tint}) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final c = tint ?? (dark ? Colors.black : const Color(0xFF1A1A1F));
    return [
      BoxShadow(
        color: c.withValues(alpha: dark ? 0.45 : 0.14),
        blurRadius: 28,
        spreadRadius: -4,
        offset: const Offset(0, 14),
      ),
      BoxShadow(
        color: c.withValues(alpha: dark ? 0.35 : 0.10),
        blurRadius: 8,
        offset: const Offset(0, 3),
      ),
      BoxShadow(
        color: Colors.white.withValues(alpha: dark ? 0.04 : 0.9),
        blurRadius: 2,
        offset: const Offset(0, -1),
      ),
    ];
  }

  /// 네온 그라데이션: 전기 파랑 → 보라 → 핫 마젠타. 앱의 모든 포인트 면(버튼 · 선택 표시 · 머리글)에 쓴다.
  /// 흰 글자가 읽히도록 세 색 모두 충분히 진하고, 어두운 모드에서는 조금 더 밝게 빛난다.
  static LinearGradient brand(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: dark
          ? const [Color(0xFF4F7BFF), Color(0xFF9B5CFF), Color(0xFFFF3FC0)]
          : const [Color(0xFF2F55FF), Color(0xFF7B2DFF), Color(0xFFE8199F)],
      stops: const [0, 0.5, 1],
    );
  }

  /// [brand]를 아주 옅게 깐 밝은 그라데이션: 꼬리표 · 말풍선의 바탕 (스플래시처럼 밝은 면에 색이 은은히 비친다).
  static LinearGradient brandSoft(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final a = dark ? 0.24 : 0.13;
    return LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [for (final c in brand(context).colors) c.withValues(alpha: a)],
      stops: const [0, 0.5, 1],
    );
  }

  /// 네온 빛 번짐 그림자 (그라데이션 면 아래에 깐다).
  static List<BoxShadow> glow(BuildContext context, {double strength = 1}) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return [
      BoxShadow(
        color: const Color(0xFF7B2DFF)
            .withValues(alpha: (dark ? 0.55 : 0.38) * strength),
        blurRadius: 18,
        offset: const Offset(-2, 6),
      ),
      BoxShadow(
        color: const Color(0xFFE8199F)
            .withValues(alpha: (dark ? 0.35 : 0.22) * strength),
        blurRadius: 18,
        offset: const Offset(4, 8),
      ),
    ];
  }
}

/// 앱의 색 팔레트. 라이트("소프트 인디고")와 다크("딥 인디고") 두 벌이 있고,
/// 화면에서는 `context.palette`로 꺼내 쓴다 (고정 색 대신 이것을 써야 다크 모드를 따라간다).
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.ink,
    required this.muted,
    required this.bg,
    required this.surface,
    required this.border,
    required this.brand,
    required this.onBrand,
    required this.accent,
  });

  /// 본문 글자색.
  final Color ink;

  /// 보조 글자색 (날짜, 설명 등).
  final Color muted;

  /// 페이지 배경.
  final Color bg;

  /// 카드·대화상자·입력창 같은 면.
  final Color surface;

  /// 얇은 테두리와 구분선.
  final Color border;

  /// 주 포인트 색 (인디고).
  final Color brand;

  /// [brand] 위에 올리는 글자색.
  final Color onBrand;

  /// 보조 포인트 색 (코랄). 응원 같은 따뜻한 강조에 쓴다.
  final Color accent;

  /// 라이트: 무채색(회색 · 흰색) 바탕에 흰 카드, 인디고 포인트와 코랄 강조.
  /// 바탕 · 면 · 테두리에는 유채색을 섞지 않는다 (색은 포인트 요소에만 쓴다).
  static const light = AppPalette(
    ink: Color(0xFF18181B),
    // 보조 글자도 회색 없이 글자색(검정)과 같다. 모든 화면의 글씨가 검정으로 보인다.
    muted: Color(0xFF18181B),
    bg: Color(0xFFF4F4F5),
    surface: Color(0xFFFFFFFF),
    border: Color(0xFFE4E4E7),
    brand: Color(0xFF6A2DFF),
    onBrand: Color(0xFFFFFFFF),
    accent: Color(0xFFE8199F),
  );

  /// 다크: 무채색 먹색 바탕에 밝은 인디고와 코랄.
  static const dark = AppPalette(
    ink: Color(0xFFEDEDEF),
    // 어두운 모드에서도 보조 글자는 글자색(밝은색)과 같다.
    muted: Color(0xFFEDEDEF),
    bg: Color(0xFF111113),
    surface: Color(0xFF1C1C1F),
    border: Color(0xFF2E2E33),
    brand: Color(0xFFA37CFF),
    onBrand: Color(0xFF111113),
    accent: Color(0xFFFF4FC3),
  );

  @override
  AppPalette copyWith({
    Color? ink,
    Color? muted,
    Color? bg,
    Color? surface,
    Color? border,
    Color? brand,
    Color? onBrand,
    Color? accent,
  }) => AppPalette(
    ink: ink ?? this.ink,
    muted: muted ?? this.muted,
    bg: bg ?? this.bg,
    surface: surface ?? this.surface,
    border: border ?? this.border,
    brand: brand ?? this.brand,
    onBrand: onBrand ?? this.onBrand,
    accent: accent ?? this.accent,
  );

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    return AppPalette(
      ink: Color.lerp(ink, other.ink, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      bg: Color.lerp(bg, other.bg, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      border: Color.lerp(border, other.border, t)!,
      brand: Color.lerp(brand, other.brand, t)!,
      onBrand: Color.lerp(onBrand, other.onBrand, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
    );
  }
}

extension PaletteContext on BuildContext {
  /// 지금 테마(라이트/다크)의 색 팔레트.
  AppPalette get palette => Theme.of(this).extension<AppPalette>()!;

  /// 카드의 연한 테두리색: 본문 글자색을 아주 옅게 깐 색이라 베이지 바탕 위에서도 또렷하다.
  Color get cardEdge => palette.ink.withValues(
    alpha: Theme.of(this).brightness == Brightness.dark ? 0.28 : 0.22,
  );

  /// 연한 테두리가 있는 각진 카드 모양 (말씀묵상 카드들).
  RoundedRectangleBorder get edgedCardShape => RoundedRectangleBorder(
    borderRadius: BorderRadius.zero,
    side: BorderSide(color: cardEdge),
  );
}

/// 안의 카드(Card)를 모서리 없이 각지게 보이게 한다 (중보기도 · 말씀묵상 글 상세).
Widget squareCards({required Widget child}) => Builder(
  builder: (context) {
    final theme = Theme.of(context);
    return Theme(
      data: theme.copyWith(
        cardTheme: theme.cardTheme.copyWith(
          shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
        ),
      ),
      child: child,
    );
  },
);

/// 길게 읽는 글(묵상 · 기도 · 댓글)의 글자 모양: 줄 간격만 넓힌 기본 글꼴(고딕)이다.
TextStyle readingStyle(BuildContext context) =>
    Theme.of(context).textTheme.bodyLarge?.copyWith(height: 1.85) ??
    const TextStyle();

/// 말씀 본문 전용 글자 모양: 신명조는 앱에서 오직 말씀 본문 한 군데([VerseCard])에만 쓴다.
TextStyle verseTextStyle(BuildContext context) =>
    GoogleFonts.notoSerifKr(textStyle: readingStyle(context));

/// 플랫폼 기본 전환(슬라이드) 대신 웹처럼 부드러운 페이드를 쓴다.
class _FadeTransitions extends PageTransitionsBuilder {
  const _FadeTransitions();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => FadeTransition(opacity: animation, child: child);
}

/// 앱은 어디서도 글씨를 굵게 쓰지 않는다: 모든 글자 모양의 굵기를 보통(w400)으로 맞춘다.
TextTheme _regular(TextTheme t) {
  TextStyle? r(TextStyle? s) => s?.copyWith(fontWeight: FontWeight.w400);
  return t.copyWith(
    displayLarge: r(t.displayLarge),
    displayMedium: r(t.displayMedium),
    displaySmall: r(t.displaySmall),
    headlineLarge: r(t.headlineLarge),
    headlineMedium: r(t.headlineMedium),
    headlineSmall: r(t.headlineSmall),
    titleLarge: r(t.titleLarge),
    titleMedium: r(t.titleMedium),
    titleSmall: r(t.titleSmall),
    bodyLarge: r(t.bodyLarge),
    bodyMedium: r(t.bodyMedium),
    bodySmall: r(t.bodySmall),
    labelLarge: r(t.labelLarge),
    labelMedium: r(t.labelMedium),
    labelSmall: r(t.labelSmall),
  );
}

ThemeData buildTheme(Brightness brightness) {
  final p = brightness == Brightness.dark ? AppPalette.dark : AppPalette.light;
  final scheme =
      ColorScheme.fromSeed(seedColor: p.brand, brightness: brightness).copyWith(
        primary: p.brand,
        onPrimary: p.onBrand,
        surface: p.surface,
        onSurface: p.ink,
        outline: p.border,
        outlineVariant: p.border,
      );
  final radius = BorderRadius.circular(AppRadius.control);
  final shape = RoundedRectangleBorder(borderRadius: radius);

  // 제목은 굵고 촘촘한 산세리프로, 본문과 UI 글자는 그대로 둔다 (긴 글만 [readingStyle]의 명조).
  final base = ThemeData(brightness: brightness).textTheme
      .apply(bodyColor: p.ink, displayColor: p.ink);
  TextStyle? serif(TextStyle? style) =>
      style?.copyWith(fontWeight: FontWeight.w400, letterSpacing: -0.4);
  final textTheme = _regular(
    base.copyWith(
      displayLarge: serif(base.displayLarge),
      displayMedium: serif(base.displayMedium),
      displaySmall: serif(base.displaySmall),
      headlineLarge: serif(base.headlineLarge),
      headlineMedium: serif(base.headlineMedium),
      headlineSmall: serif(base.headlineSmall),
      titleLarge: serif(base.titleLarge),
      titleMedium: base.titleMedium?.copyWith(
        fontWeight: FontWeight.w400,
        height: 1.5,
      ),
      titleSmall: base.titleSmall?.copyWith(height: 1.5),
      // 본문 · 라벨 글자의 행간을 기본보다 넉넉히 둔다.
      bodyLarge: base.bodyLarge?.copyWith(height: 1.6),
      bodyMedium: base.bodyMedium?.copyWith(height: 1.6),
      bodySmall: base.bodySmall?.copyWith(height: 1.55),
      labelLarge: base.labelLarge?.copyWith(height: 1.5),
      labelMedium: base.labelMedium?.copyWith(height: 1.5),
    ),
  );

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    extensions: [p],
    scaffoldBackgroundColor: p.bg,
    fontFamily: 'Pretendard',
    fontFamilyFallback: const [
      'Noto Sans KR',
      'Apple SD Gothic Neo',
      'Malgun Gothic',
      'sans-serif',
    ],
    textTheme: textTheme,
    // 눌렀을 때 물결 대신 hover 색으로 반응한다.
    splashFactory: NoSplash.splashFactory,
    hoverColor: p.brand.withValues(alpha: 0.08),
    highlightColor: Colors.transparent,
    pageTransitionsTheme: PageTransitionsTheme(
      builders: {
        for (final platform in TargetPlatform.values)
          platform: const _FadeTransitions(),
      },
    ),
    dividerTheme: DividerThemeData(color: p.border, space: 1, thickness: 1),
    cardTheme: CardThemeData(
      // 다크 모드에서는 카드 둘레에 그림자를 두지 않는다 (테두리가 경계를 만든다).
      elevation: brightness == Brightness.dark ? 0 : 3,
      shadowColor:
          (brightness == Brightness.dark
                  ? Colors.black
                  : const Color(0xFF1A1A1F))
              .withValues(alpha: 0.12),
      surfaceTintColor: Colors.transparent,
      color: p.surface,
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.card),
        side: BorderSide(color: p.border.withValues(alpha: 0.7)),
      ),
    ),
    // 입력란은 미니멀하게: 카드 바탕색 면에 가는 테두리 하나. 모서리는 세 곳이 둥글고 왼쪽 아래만 각졌다 ([AppField.radius]).
    // 포커스를 받아도 면은 그대로이고 테두리만 강조색으로 또렷해진다.
    // 글자 수 표시는 숨기고, 안내 문구는 각 입력란의 suffixText·hintText 안에 넣는다 (한도는 maxLength가 그대로 막는다).
    inputDecorationTheme: InputDecorationTheme(
      isDense: true,
      filled: true,
      fillColor: p.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      // 모든 입력칸의 최소 높이를 같게 한다 (한 줄 · 드롭다운 · 검색란이 나란히 놓여도 키가 같다).
      constraints: const BoxConstraints(minHeight: AppField.height),
      prefixIconConstraints: const BoxConstraints(minWidth: 40, minHeight: 32),
      suffixIconConstraints: const BoxConstraints(minWidth: 40, minHeight: 32),
      prefixIconColor: WidgetStateColor.resolveWith(
        (states) => states.contains(WidgetState.focused) ? p.brand : p.muted,
      ),
      suffixIconColor: p.muted,
      counterStyle: const TextStyle(fontSize: 0, height: 0),
      border: AppField.border(p.border),
      enabledBorder: AppField.border(p.border),
      disabledBorder: AppField.border(p.border.withValues(alpha: 0.5)),
      focusedBorder: AppField.border(p.brand, width: 1.5),
      errorBorder: AppField.border(scheme.error),
      focusedErrorBorder: AppField.border(scheme.error, width: 1.5),
      suffixStyle: TextStyle(color: p.muted, fontSize: 12),
      // 힌트(예시 글자)는 아주 옅게 해서 입력한 값과 확실히 구별되게 한다.
      hintStyle: TextStyle(color: p.muted.withValues(alpha: 0.45)),
      labelStyle: TextStyle(color: p.muted.withValues(alpha: 0.6)),
      floatingLabelStyle: WidgetStateTextStyle.resolveWith(
        (states) => TextStyle(
          color: states.contains(WidgetState.error)
              ? null
              : (states.contains(WidgetState.focused) ? p.brand : p.muted),
        ),
      ),
    ),
    // 채움 버튼은 네온 그라데이션 면에 빛 번짐을 준다. 눌 수 없을 때는 회색 면.
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: shape,
        minimumSize: const Size(0, 48),
        padding: const EdgeInsets.symmetric(horizontal: 22),
        textStyle: const TextStyle(fontWeight: FontWeight.w400),
        elevation: 0,
        foregroundColor: p.onBrand,
        // 눌리지 않는 버튼은 회색으로 둔다 (보조 글자색이 검정이 되었어도).
        disabledForegroundColor: p.ink.withValues(alpha: 0.38),
        backgroundColor: Colors.transparent,
        shadowColor: Colors.transparent,
        backgroundBuilder: (context, states, child) {
          final disabled = states.contains(WidgetState.disabled);
          final hovered = states.contains(WidgetState.hovered);
          return DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: radius,
              gradient: disabled ? null : AppDepth.brand(context),
              color: disabled ? p.border : null,
              boxShadow: disabled
                  ? null
                  : AppDepth.glow(context, strength: hovered ? 1.3 : 0.8),
            ),
            child: child,
          );
        },
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        shape: shape,
        minimumSize: const Size(0, 48),
        padding: const EdgeInsets.symmetric(horizontal: 22),
        textStyle: const TextStyle(fontWeight: FontWeight.w400),
        side: BorderSide(color: p.border, width: 1.5),
        foregroundColor: p.ink,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        shape: shape,
        minimumSize: const Size(0, 40),
        textStyle: const TextStyle(fontWeight: FontWeight.w400),
        // 글자 버튼은 보라색이 아니라 본문 글자색(검은색)이다.
        foregroundColor: p.ink,
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 12,
      shadowColor: Colors.black.withValues(alpha: 0.25),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.dialog),
      ),
    ),
    chipTheme: ChipThemeData(
      side: BorderSide(color: p.border),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.control),
      ),
      backgroundColor: p.surface,
      selectedColor: p.brand.withValues(alpha: 0.16),
      checkmarkColor: p.brand,
      labelStyle: TextStyle(color: p.ink, fontWeight: FontWeight.w400),
    ),
    // 드롭다운 목록도 입력칸과 같은 모서리·테두리.
    dropdownMenuTheme: DropdownMenuThemeData(
      menuStyle: MenuStyle(
        backgroundColor: WidgetStatePropertyAll(p.surface),
        surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.card),
            side: BorderSide(color: p.border),
          ),
        ),
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: p.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.card),
        side: BorderSide(color: p.border),
      ),
    ),
    // 체크박스: 둥근 네모, 선택하면 달력의 고른 날처럼 잉크색 칸에 반전 체크.
    checkboxTheme: CheckboxThemeData(
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(7)),
      side: WidgetStateBorderSide.resolveWith(
        (states) => BorderSide(
          width: 1.6,
          color: states.contains(WidgetState.selected)
              ? p.ink
              : p.ink.withValues(alpha: 0.35),
        ),
      ),
      fillColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected) ? p.ink : p.surface,
      ),
      checkColor: WidgetStatePropertyAll(p.surface),
    ),
    // 선택 버튼(공개 범위·필터)도 약한 모서리로 맞춘다.
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        shape: WidgetStatePropertyAll(shape),
        side: WidgetStatePropertyAll(BorderSide(color: p.border)),
        backgroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? p.brand.withValues(alpha: 0.14)
              : p.surface,
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? p.brand : p.ink,
        ),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      shape: shape,
      behavior: SnackBarBehavior.floating,
      backgroundColor: p.ink,
      contentTextStyle: TextStyle(color: p.bg),
    ),
    // 모바일 하단 탭: 알약 모양 선택 표시.
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 8,
      shadowColor: Colors.black.withValues(alpha: 0.2),
      height: 68,
      indicatorColor: p.brand.withValues(alpha: 0.16),
      indicatorShape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.control),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          fontSize: 12,
          color: states.contains(WidgetState.selected) ? p.brand : p.muted,
        ),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          color: states.contains(WidgetState.selected) ? p.brand : p.muted,
        ),
      ),
    ),
    // ---- 기본(머티리얼) 모양이 그대로 나오는 곳이 없도록, 나머지 구성요소도 모두 앱의 색 · 모서리로 정한다 ----
    canvasColor: p.surface,
    iconTheme: IconThemeData(color: p.ink),
    // 아이콘 버튼: 옅은 면 + 얇은 테두리로 누를 수 있는 곳임을 드러내고, 올리면 브랜드색 · 누르면 더 진하게 반응한다.
    // 아이콘은 정사각 버튼의 정가운데에 둔다.
    iconButtonTheme: IconButtonThemeData(
      style: ButtonStyle(
        shape: WidgetStatePropertyAll(shape),
        alignment: Alignment.center,
        padding: const WidgetStatePropertyAll(EdgeInsets.zero),
        minimumSize: const WidgetStatePropertyAll(Size.square(40)),
        iconSize: const WidgetStatePropertyAll(20),
        foregroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) {
            return p.ink.withValues(alpha: 0.3);
          }
          if (states.contains(WidgetState.hovered) ||
              states.contains(WidgetState.pressed) ||
              states.contains(WidgetState.focused)) {
            return p.brand;
          }
          return p.ink;
        }),
        backgroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) return Colors.transparent;
          return p.ink.withValues(alpha: 0.045);
        }),
        side: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) {
            return BorderSide(color: p.border.withValues(alpha: 0.4));
          }
          if (states.contains(WidgetState.hovered) ||
              states.contains(WidgetState.focused)) {
            return BorderSide(color: p.brand.withValues(alpha: 0.45));
          }
          return BorderSide(color: p.border);
        }),
        overlayColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.pressed)) {
            return p.brand.withValues(alpha: 0.18);
          }
          if (states.contains(WidgetState.hovered) ||
              states.contains(WidgetState.focused)) {
            return p.brand.withValues(alpha: 0.1);
          }
          return null;
        }),
        mouseCursor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.disabled)
              ? SystemMouseCursors.basic
              : SystemMouseCursors.click,
        ),
      ),
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: p.ink,
        borderRadius: BorderRadius.circular(AppRadius.control),
      ),
      textStyle: TextStyle(color: p.bg, fontSize: 12.5),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      waitDuration: const Duration(milliseconds: 400),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? p.surface
            : p.ink.withValues(alpha: 0.55),
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected) ? p.ink : p.surface,
      ),
      trackOutlineColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? p.ink
            : p.ink.withValues(alpha: 0.35),
      ),
    ),
    radioTheme: RadioThemeData(
      visualDensity: VisualDensity.compact,
      fillColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? p.ink
            : p.ink.withValues(alpha: 0.4),
      ),
    ),
    sliderTheme: SliderThemeData(
      activeTrackColor: p.ink,
      inactiveTrackColor: p.border,
      thumbColor: p.ink,
      overlayColor: p.ink.withValues(alpha: 0.12),
    ),
    listTileTheme: ListTileThemeData(
      iconColor: p.ink,
      textColor: p.ink,
      shape: shape,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
    ),
    expansionTileTheme: ExpansionTileThemeData(
      iconColor: p.ink,
      collapsedIconColor: p.muted,
      textColor: p.ink,
      collapsedTextColor: p.ink,
      shape: const Border(),
      collapsedShape: const Border(),
    ),
    scrollbarTheme: ScrollbarThemeData(
      thumbColor: WidgetStatePropertyAll(p.ink.withValues(alpha: 0.28)),
      radius: const Radius.circular(99),
      thickness: const WidgetStatePropertyAll(6),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: p.ink,
      circularTrackColor: p.border,
      linearTrackColor: p.border,
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: p.ink,
      selectionColor: p.brand.withValues(alpha: 0.22),
      selectionHandleColor: p.ink,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadius.dialog),
        ),
      ),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: p.surface,
      foregroundColor: p.ink,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      iconTheme: IconThemeData(color: p.ink),
      titleTextStyle: TextStyle(
        color: p.ink,
        fontSize: 17,
        fontWeight: FontWeight.w400,
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: p.ink,
      foregroundColor: p.bg,
      elevation: 3,
      shape: shape,
    ),
    badgeTheme: const BadgeThemeData(
      backgroundColor: AppColors.like,
      textColor: Colors.white,
    ),
    datePickerTheme: DatePickerThemeData(
      backgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.dialog),
      ),
    ),
    timePickerTheme: TimePickerThemeData(
      backgroundColor: p.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.dialog),
      ),
    ),
    menuButtonTheme: MenuButtonThemeData(
      style: MenuItemButton.styleFrom(foregroundColor: p.ink, shape: shape),
    ),
    tabBarTheme: TabBarThemeData(
      dividerColor: p.border,
      labelColor: p.brand,
      unselectedLabelColor: p.muted,
      indicatorColor: p.brand,
      tabAlignment: TabAlignment.start,
    ),
  );
}
