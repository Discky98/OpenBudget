import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

const purple = Color(0xff4938ad),
    gold = Color(0xffffce52),
    ink = Color(0xff19172f);
const muted = Color(0xff69687e);
const display = TextStyle(
  fontFamily: 'Manrope',
  fontWeight: FontWeight.w800,
  letterSpacing: -.8,
  color: ink,
);
ThemeData get budgetTheme {
  final scheme = ColorScheme.fromSeed(seedColor: purple).copyWith(
    primary: purple,
    onSurface: ink,
    surface: Colors.white,
    outlineVariant: const Color(0xffe9e8ef),
  );
  const border = OutlineInputBorder(
    borderRadius: BorderRadius.all(Radius.circular(17)),
    borderSide: BorderSide(color: Color(0xffe6e5ed)),
  );
  return ThemeData(
    fontFamily: 'DM Sans',
    colorScheme: scheme,
    scaffoldBackgroundColor: const Color(0xfff6f6fa),
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      foregroundColor: ink,
      titleTextStyle: display.copyWith(fontSize: 22),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 52),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        textStyle: const TextStyle(
          fontFamily: 'DM Sans',
          fontWeight: FontWeight.w700,
          fontSize: 15,
        ),
      ),
    ),
    inputDecorationTheme: const InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      border: border,
      enabledBorder: border,
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(17)),
        borderSide: BorderSide(color: purple, width: 1.5),
      ),
    ),
    chipTheme: const ChipThemeData(
      side: BorderSide.none,
      backgroundColor: Colors.white,
      selectedColor: Color(0xffe5e0ff),
      shape: StadiumBorder(),
      labelStyle: TextStyle(color: ink, fontWeight: FontWeight.w600),
    ),
    listTileTheme: const ListTileThemeData(
      titleTextStyle: TextStyle(
        fontFamily: 'DM Sans',
        color: ink,
        fontWeight: FontWeight.w700,
        fontSize: 16,
      ),
      subtitleTextStyle: TextStyle(
        fontFamily: 'DM Sans',
        color: muted,
        fontSize: 13,
        height: 1.55,
      ),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      margin: const EdgeInsets.symmetric(vertical: 5),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 74,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          fontFamily: 'DM Sans',
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: states.contains(WidgetState.selected) ? ink : muted,
        ),
      ),
    ),
  );
}

class Velvet extends StatelessWidget {
  final Widget child;
  final bool header;
  const Velvet({super.key, required this.child, this.header = false});
  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: SystemUiOverlayStyle.light,
    child: ClipRRect(
      borderRadius: header
          ? const BorderRadius.vertical(bottom: Radius.circular(34))
          : BorderRadius.circular(26),
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xff0c0927), Color(0xff261b68), Color(0xff5944c5)],
            stops: [0, .57, 1],
          ),
        ),
        child: CustomPaint(
          painter: const _Arcs(),
          child: DefaultTextStyle(
            style: const TextStyle(
              fontFamily: 'DM Sans',
              fontSize: 14,
              color: Colors.white,
            ),
            child: child,
          ),
        ),
      ),
    ),
  );
}

class _Arcs extends CustomPainter {
  const _Arcs();
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (int i = 0; i < 16; i++) {
      p.color = Colors.white.withAlpha(27 - i);
      canvas.drawCircle(Offset(size.width * 1.07, -24), 82 + i * 13, p);
    }
    p.color = gold.withAlpha(210);
    canvas.drawCircle(
      Offset(size.width - 32, 80),
      3,
      p..style = PaintingStyle.fill,
    );
  }

  @override
  bool shouldRepaint(_Arcs oldDelegate) => false;
}
