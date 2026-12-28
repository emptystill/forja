import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

// ---------- Colores (los de la web) ----------
const kBg = Color(0xFF070A13);
const kSurface = Color(0xFF10142A);
const kSurface2 = Color(0xFF181D36);
const kBorder = Color(0x16FFFFFF);
const kText = Color(0xFFF2F4FF);
const kMuted = Color(0xFF9AA2C3);
const kAccent = Color(0xFFA78BFA);
const kCyan = Color(0xFF22D3EE);
const kOk = Color(0xFF34D399);
const kWarn = Color(0xFFFBBF24);
const kBad = Color(0xFFFB7185);
const kInfo = Color(0xFF60A5FA);
const kGrad = LinearGradient(colors: [Color(0xFFA855F7), Color(0xFF6366F1), Color(0xFF22D3EE)], begin: Alignment.topLeft, end: Alignment.bottomRight);
const kGradBtn = LinearGradient(colors: [Color(0xFFA855F7), Color(0xFF6366F1), Color(0xFF3B82F6)], begin: Alignment.topLeft, end: Alignment.bottomRight);

ThemeData forjaTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF7C5CFF), brightness: Brightness.dark).copyWith(
    surface: kBg,
    primary: kAccent,
    secondary: kCyan,
    onSurface: kText,
  );
  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: kBg,
    useMaterial3: true,
    appBarTheme: const AppBarTheme(backgroundColor: kBg, foregroundColor: kText, elevation: 0, scrolledUnderElevation: 0, centerTitle: false),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: kSurface,
      indicatorColor: kAccent.withValues(alpha: .22),
      labelTextStyle: WidgetStateProperty.all(const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: kSurface2,
      isDense: true,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: kBorder)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: kBorder)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: kAccent, width: 1.5)),
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating, backgroundColor: kSurface2, contentTextStyle: TextStyle(color: kText)),
    dividerColor: kBorder,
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
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: border ?? kBorder),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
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
          boxShadow: [BoxShadow(color: const Color(0xFF7C5CFF).withValues(alpha: .45), blurRadius: 24, offset: const Offset(0, 8), spreadRadius: -8)],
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
      icon: icon != null ? Icon(icon, size: 18, color: c) : const SizedBox.shrink(),
      label: Text(label, style: TextStyle(color: c, fontWeight: FontWeight.w600)),
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 14),
        side: BorderSide(color: danger ? kBad.withValues(alpha: .5) : const Color(0x29FFFFFF)),
        backgroundColor: const Color(0x0DFFFFFF),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }
}

class Tag extends StatelessWidget {
  const Tag(this.text, {super.key, this.color = kAccent});
  final String text;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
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
        padding: const EdgeInsets.fromLTRB(4, 14, 4, 10),
        child: Row(children: [
          Expanded(child: Text(text, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: kText))),
          ?trailing,
        ]),
      );
}

const kMutedSmall = TextStyle(color: kMuted, fontSize: 13, height: 1.4);
const kSmall = TextStyle(color: kText, fontSize: 13.5, height: 1.45);
const kH3 = TextStyle(color: kText, fontSize: 16.5, fontWeight: FontWeight.w800);

/// Texto con <b>negritas</b> (las recomendaciones vienen así de la lógica).
class RichB extends StatelessWidget {
  const RichB(this.text, {super.key, this.style = kSmall, this.textAlign = TextAlign.start});
  final String text;
  final TextStyle style;
  final TextAlign textAlign;

  @override
  Widget build(BuildContext context) {
    final spans = <TextSpan>[];
    final re = RegExp(r'<b>(.*?)</b>');
    var i = 0;
    for (final m in re.allMatches(text)) {
      if (m.start > i) spans.add(TextSpan(text: text.substring(i, m.start)));
      spans.add(TextSpan(text: m[1], style: const TextStyle(fontWeight: FontWeight.w800)));
      i = m.end;
    }
    if (i < text.length) spans.add(TextSpan(text: text.substring(i)));
    return Text.rich(TextSpan(style: style, children: spans), textAlign: textAlign);
  }
}

/// Lista con viñetas.
class Bullets extends StatelessWidget {
  const Bullets(this.items, {super.key, this.style = kSmall});
  final List<String> items;
  final TextStyle style;
  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final t in items)
            Padding(
              padding: const EdgeInsets.only(bottom: 7),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Padding(padding: const EdgeInsets.only(top: 7, right: 9), child: Container(width: 5, height: 5, decoration: const BoxDecoration(color: kAccent, shape: BoxShape.circle))),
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
              selectedColor: const Color(0xFF6D4AFF),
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
            if (unit != null) TextSpan(text: ' $unit', style: const TextStyle(fontSize: 13, color: kMuted)),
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

Future<void> openUrl(String url) => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);

String videoUrlFor(String name) => 'https://www.youtube.com/results?search_query=${Uri.encodeQueryComponent('$name técnica correcta')}';

String cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
