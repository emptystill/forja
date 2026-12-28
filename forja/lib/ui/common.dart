import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

// ---------- Colores: paleta "Brasa", en modo oscuro y claro ----------

class Palette {
  const Palette({
    required this.brightness,
    required this.bg,
    required this.surface,
    required this.surface2,
    required this.border,
    required this.text,
    required this.muted,
    required this.accent,
    required this.accent2,
    required this.ok,
    required this.warn,
    required this.bad,
    required this.info,
    required this.shadow,
  });
  final Brightness brightness;
  final Color bg, surface, surface2, border, text, muted, accent, accent2, ok, warn, bad, info, shadow;
  bool get dark => brightness == Brightness.dark;

  static const darkPal = Palette(
    brightness: Brightness.dark,
    bg: Color(0xFF121110),
    surface: Color(0xFF1D1B19),
    surface2: Color(0xFF282522),
    border: Color(0x14FFFFFF),
    text: Color(0xFFF5F1EC),
    muted: Color(0xFFA8A29E),
    accent: Color(0xFFFF7A3D),
    accent2: Color(0xFFFFB020),
    ok: Color(0xFF34D399),
    warn: Color(0xFFFBBF24),
    bad: Color(0xFFFB7185),
    info: Color(0xFF60A5FA),
    shadow: Color(0x66000000),
  );

  static const lightPal = Palette(
    brightness: Brightness.light,
    bg: Color(0xFFF7F3EF),
    surface: Color(0xFFFFFFFF),
    surface2: Color(0xFFF1EBE5),
    border: Color(0x141C1917),
    text: Color(0xFF1C1917),
    muted: Color(0xFF78716C),
    accent: Color(0xFFE8551A),
    accent2: Color(0xFFB86E00),
    ok: Color(0xFF059669),
    warn: Color(0xFFB45309),
    bad: Color(0xFFE11D48),
    info: Color(0xFF2563EB),
    shadow: Color(0x1A57361F),
  );
}

/// La paleta en uso; la cambia [ForjaApp] según el modo claro u oscuro.
Palette pal = Palette.darkPal;

Color get kBg => pal.bg;
Color get kSurface => pal.surface;
Color get kSurface2 => pal.surface2;
Color get kBorder => pal.border;
Color get kText => pal.text;
Color get kMuted => pal.muted;
Color get kAccent => pal.accent;
Color get kCyan => pal.accent2; // segundo color de acento (ámbar)
Color get kOk => pal.ok;
Color get kWarn => pal.warn;
Color get kBad => pal.bad;
Color get kInfo => pal.info;

/// Para pistas de barras y anillos, bordes suaves y fondos translúcidos (blanco en oscuro, negro en claro).
Color ink(double alpha) => (pal.dark ? Colors.white : Colors.black).withValues(alpha: alpha);

const kFire = [Color(0xFFFF4D1F), Color(0xFFFF7A2F), Color(0xFFFFB020)];
const kGrad = LinearGradient(colors: kFire, begin: Alignment.topLeft, end: Alignment.bottomRight);
const kGradBtn = LinearGradient(colors: [Color(0xFFFF5A1F), Color(0xFFFF8A2A)], begin: Alignment.topLeft, end: Alignment.bottomRight);
const kGlow = Color(0xFFFF6A2A);
const kFont = 'Jakarta';

ThemeData forjaTheme(Palette p) {
  final scheme = ColorScheme.fromSeed(seedColor: kGlow, brightness: p.brightness).copyWith(
    surface: p.bg,
    primary: p.accent,
    secondary: p.accent2,
    onSurface: p.text,
  );
  return ThemeData(
    colorScheme: scheme,
    brightness: p.brightness,
    fontFamily: kFont,
    scaffoldBackgroundColor: p.bg,
    useMaterial3: true,
    appBarTheme: AppBarTheme(backgroundColor: p.bg, foregroundColor: p.text, elevation: 0, scrolledUnderElevation: 0, centerTitle: false),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: p.surface,
      elevation: 0,
      height: 70,
      indicatorColor: p.accent.withValues(alpha: p.dark ? .2 : .14),
      iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(color: s.contains(WidgetState.selected) ? p.accent : p.muted)),
      labelTextStyle: WidgetStateProperty.resolveWith((s) => TextStyle(
            fontFamily: kFont,
            fontSize: 12,
            fontWeight: s.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w600,
            color: s.contains(WidgetState.selected) ? p.text : p.muted,
          )),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.surface2,
      isDense: true,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: p.border)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: p.border)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: p.accent, width: 1.5)),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: p.dark ? p.surface2 : p.text,
      contentTextStyle: TextStyle(fontFamily: kFont, color: p.dark ? p.text : p.bg, fontWeight: FontWeight.w600),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    dialogTheme: DialogThemeData(backgroundColor: p.surface, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24))),
    bottomSheetTheme: BottomSheetThemeData(backgroundColor: p.surface),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? Colors.white : p.muted),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? p.accent : p.surface2),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: p.accent),
    dividerColor: p.border,
  );
}

// ---------- Piezas ----------

/// Tarjeta de la app.
class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.color, this.border, this.gradient, this.onTap});
  final Widget child;
  final EdgeInsets padding;
  final Color? color;
  final Color? border;
  final Gradient? gradient;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final box = Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: gradient == null ? (color ?? kSurface) : null,
        gradient: gradient,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: border ?? (pal.dark ? kBorder : Colors.transparent)),
        boxShadow: pal.dark || gradient != null ? null : [BoxShadow(color: pal.shadow, blurRadius: 18, offset: const Offset(0, 6), spreadRadius: -6)],
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: onTap,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
    return box;
  }
}

class GradButton extends StatelessWidget {
  const GradButton({super.key, required this.label, required this.onPressed, this.icon, this.trailing, this.big = false});
  final String label;
  final IconData? icon;
  final IconData? trailing;
  final VoidCallback? onPressed;
  final bool big;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: onPressed == null ? .5 : 1,
      child: Container(
        decoration: BoxDecoration(
          gradient: kGradBtn,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [BoxShadow(color: kGlow.withValues(alpha: pal.dark ? .45 : .35), blurRadius: 24, offset: const Offset(0, 8), spreadRadius: -8)],
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onPressed == null
                ? null
                : () {
                    HapticFeedback.lightImpact();
                    onPressed!();
                  },
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: big ? 18 : 14, horizontal: 18),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (icon != null) ...[Icon(icon, color: Colors.white, size: big ? 24 : 20), const SizedBox(width: 8)],
                  Flexible(
                    child: Text(label,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: big ? 17 : 15)),
                  ),
                  if (trailing != null) ...[const SizedBox(width: 4), Icon(trailing, color: Colors.white, size: big ? 24 : 20)],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class SoftButton extends StatelessWidget {
  const SoftButton({super.key, required this.label, required this.onPressed, this.icon, this.danger = false});
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final c = danger ? kBad : kText;
    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: icon != null ? Icon(icon, size: 18, color: c) : SizedBox.shrink(),
      label: Text(label, style: TextStyle(color: c, fontWeight: FontWeight.w600)),
      style: OutlinedButton.styleFrom(
        padding: EdgeInsets.symmetric(vertical: 13, horizontal: 14),
        side: BorderSide(color: danger ? kBad.withValues(alpha: .5) : ink(.12)),
        backgroundColor: pal.dark ? ink(.04) : kSurface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }
}

class Tag extends StatelessWidget {
  const Tag(this.text, {super.key, Color? color}) : _color = color; // ignore: prefer_initializing_formals
  final String text;
  final Color? _color;
  Color get color => _color ?? kAccent;
  @override
  Widget build(BuildContext context) => Container(
        padding: EdgeInsets.symmetric(horizontal: 9, vertical: 3),
        decoration: BoxDecoration(color: color.withValues(alpha: .16), borderRadius: BorderRadius.circular(99)),
        child: Text(text, style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w700)),
      );
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(4, 14, 4, 10),
        child: Row(children: [
          Expanded(child: Text(text, style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: kText))),
          ?trailing,
        ]),
      );
}

TextStyle get kMutedSmall => TextStyle(color: kMuted, fontSize: 13, height: 1.4);
TextStyle get kSmall => TextStyle(color: kText, fontSize: 13.5, height: 1.45);
TextStyle get kH3 => TextStyle(color: kText, fontSize: 16.5, fontWeight: FontWeight.w800);

/// Texto con <b>negritas</b> (las recomendaciones vienen así de la lógica).
class RichB extends StatelessWidget {
  const RichB(this.text, {super.key, TextStyle? style, this.textAlign = TextAlign.start}) : _style = style; // ignore: prefer_initializing_formals
  final TextStyle? _style;
  TextStyle get style => _style ?? kSmall;
  final String text;
  final TextAlign textAlign;

  @override
  Widget build(BuildContext context) {
    final spans = <TextSpan>[];
    final re = RegExp(r'<b>(.*?)</b>');
    var i = 0;
    for (final m in re.allMatches(text)) {
      if (m.start > i) spans.add(TextSpan(text: text.substring(i, m.start)));
      spans.add(TextSpan(text: m[1], style: TextStyle(fontWeight: FontWeight.w800)));
      i = m.end;
    }
    if (i < text.length) spans.add(TextSpan(text: text.substring(i)));
    return Text.rich(TextSpan(style: style, children: spans), textAlign: textAlign);
  }
}

/// Lista con viñetas.
class Bullets extends StatelessWidget {
  const Bullets(this.items, {super.key, TextStyle? style}) : _style = style; // ignore: prefer_initializing_formals
  final TextStyle? _style;
  TextStyle get style => _style ?? kSmall;
  final List<String> items;
  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final t in items)
            Padding(
              padding: const EdgeInsets.only(bottom: 7),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Padding(padding: const EdgeInsets.only(top: 7, right: 9), child: Container(width: 5, height: 5, decoration: BoxDecoration(color: kAccent, shape: BoxShape.circle))),
                Expanded(child: RichB(t, style: style)),
              ]),
            ),
        ],
      );
}

/// Bloque desplegable dentro de una tarjeta.
class Fold extends StatelessWidget {
  const Fold({super.key, required this.title, required this.children, this.initiallyExpanded = false});
  final Widget title;
  final List<Widget> children;
  final bool initiallyExpanded;
  @override
  Widget build(BuildContext context) => Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          title: title,
          initiallyExpanded: initiallyExpanded,
          tilePadding: EdgeInsets.zero,
          childrenPadding: const EdgeInsets.only(bottom: 6),
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          iconColor: kMuted,
          collapsedIconColor: kMuted,
          children: children,
        ),
      );
}

/// Selector de opciones en botones (los "seg" de la web).
class Seg<T> extends StatelessWidget {
  const Seg({super.key, required this.options, required this.value, required this.onChanged, this.isSelected});
  final List<(T, String)> options;
  final T? value;

  /// Para elegir varias opciones a la vez (si no, solo la de [value]).
  final bool Function(T)? isSelected;
  final ValueChanged<T> onChanged;
  @override
  Widget build(BuildContext context) => Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final (v, l) in options)
            if (isSelected?.call(v) ?? v == value) _chip(v, l, true) else _chip(v, l, false),
        ],
      );

  Widget _chip(T v, String l, bool on) => ChoiceChip(
              label: Text(l),
              selected: on,
              onSelected: (_) {
                HapticFeedback.selectionClick();
                onChanged(v);
              },
              showCheckmark: false,
              labelStyle: TextStyle(color: on ? Colors.white : kText, fontWeight: FontWeight.w600),
              selectedColor: kAccent,
              backgroundColor: kSurface2,
              side: BorderSide(color: on ? Colors.transparent : kBorder),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            );
}

class Stat extends StatelessWidget {
  const Stat({super.key, required this.k, required this.v, this.unit, this.sub, this.valueColor});
  final String k, v;
  final String? unit;
  final Widget? sub;
  final Color? valueColor;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: kSurface, borderRadius: BorderRadius.circular(18), border: Border.all(color: kBorder)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(k, style: kMutedSmall),
          const SizedBox(height: 4),
          Text.rich(TextSpan(children: [
            TextSpan(text: v, style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: valueColor ?? kText)),
            if (unit != null) TextSpan(text: ' $unit', style: TextStyle(fontSize: 13, color: kMuted)),
          ])),
          if (sub != null) ...[const SizedBox(height: 4), sub!],
        ]),
      );
}

/// Dos estadísticas por fila.
class StatGrid extends StatelessWidget {
  const StatGrid(this.children, {super.key});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: LayoutBuilder(builder: (c, box) {
          final w = (box.maxWidth - 10) / 2;
          return Wrap(spacing: 10, runSpacing: 10, children: [for (final x in children) SizedBox(width: w, child: x)]);
        }),
      );
}

void toast(BuildContext context, String msg) {
  final m = ScaffoldMessenger.of(context);
  m.hideCurrentSnackBar();
  m.showSnackBar(SnackBar(content: Text(msg), duration: const Duration(milliseconds: 2400)));
}

Future<bool> confirm(BuildContext context, String text, {String ok = 'Sí', String cancel = 'Cancelar', bool danger = false}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      backgroundColor: kSurface,
      content: Text(text, style: const TextStyle(fontSize: 15.5, height: 1.4)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: Text(cancel)),
        FilledButton(
          style: danger ? FilledButton.styleFrom(backgroundColor: kBad) : null,
          onPressed: () => Navigator.pop(c, true),
          child: Text(ok),
        ),
      ],
    ),
  );
  return r == true;
}

/// Abre un enlace (el video del ejercicio) en una pestaña del navegador sobre Forja:
/// con ✕ o atrás se vuelve a la app (la app de YouTube aparte dejaba al usuario allí).
Future<void> openUrl(String url) async {
  final uri = Uri.parse(url);
  try {
    if (await launchUrl(uri, mode: LaunchMode.inAppBrowserView)) return;
  } catch (_) {}
  await launchUrl(uri, mode: LaunchMode.externalApplication);
}

String videoUrlFor(String name) => 'https://www.youtube.com/results?search_query=${Uri.encodeQueryComponent('$name técnica correcta')}';

String cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
