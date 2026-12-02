import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:stollmly_base/stollmly_base.dart' show StollmlyPalette;

import '../app_state.dart';
import '../models.dart';

/// Inherited access to [AppState] for the widget tree.
class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child})
      : super(notifier: state);

  static AppState of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;

  static AppState read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<AppScope>()!.notifier!;
}

/// Returns the Soul Studio palette for the current theme brightness.
StollmlyPalette soulPalette(BuildContext context) {
  final brightness = Theme.of(context).brightness;
  return brightness == Brightness.dark
      ? StollmlyPalette.dark
      : StollmlyPalette.light;
}

/// Convenience to convert a palette ARGB int to [Color].
Color soulColor(int argb) => Color(argb);

/// A glassmorphism panel used across Soul Studio surfaces.
class GlassPanel extends StatelessWidget {
  const GlassPanel({
    super.key,
    required this.child,
    this.padding,
    this.margin,
    this.borderRadius,
    this.blur,
    this.opacity,
    this.borderColor,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final double? borderRadius;
  final double? blur;
  final double? opacity;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    final p = soulPalette(context);
    final r = borderRadius ?? p.radiusLg;
    final b = blur ?? p.glassBlur;
    final o = opacity ?? p.glassAlpha;
    final base = soulColor(p.card);
    return Padding(
      padding: margin ?? EdgeInsets.zero,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(r),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: b, sigmaY: b),
          child: Container(
            padding: padding,
            decoration: BoxDecoration(
              color: base.withValues(alpha: o),
              borderRadius: BorderRadius.circular(r),
              border: Border.all(
                color: borderColor ??
                    soulColor(p.primary).withValues(alpha: 0.18),
              ),
              boxShadow: [
                BoxShadow(
                  color: soulColor(p.primary).withValues(alpha: 0.08),
                  blurRadius: 24,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// Soft gradient background for major surfaces.
class SoulBackdrop extends StatelessWidget {
  const SoulBackdrop({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = soulPalette(context);
    final bg = soulColor(p.background);
    final primary = soulColor(p.primary);
    final secondary = soulColor(p.secondary);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            bg,
            Color.alphaBlend(primary.withValues(alpha: 0.08), bg),
            Color.alphaBlend(secondary.withValues(alpha: 0.10), bg),
          ],
        ),
      ),
      child: child,
    );
  }
}

/// Avatar for a character, with pastel glow and initial/emoji fallback.
class CharacterAvatar extends StatelessWidget {
  const CharacterAvatar(this.character, {super.key, this.radius = 22});

  final Character? character;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final p = soulPalette(context);
    final c = character;
    final color = Color(c?.colorValue ?? p.primary);
    final label = (c == null)
        ? '?'
        : c.avatar.trim().isNotEmpty
            ? c.avatar.trim()
            : (c.name.trim().isNotEmpty ? c.name.trim().characters.first : '?');
    return Container(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.25),
            blurRadius: radius * 0.7,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: CircleAvatar(
        radius: radius,
        backgroundColor: color.withValues(alpha: 0.20),
        child: Text(
          label,
          style: TextStyle(
            fontSize: radius * 0.85,
            fontWeight: FontWeight.w700,
            color: color,
          ),
        ),
      ),
    );
  }
}

/// `*描写*` を斜体・淡色で、台詞を通常色で表示する (アスタリスク記法)。
class RoleplayText extends StatelessWidget {
  const RoleplayText(this.text, {super.key, this.style});

  final String text;
  final TextStyle? style;

  static final _pattern = RegExp(r'\*([^*\n]*)(?:\*|$)', multiLine: true);

  @override
  Widget build(BuildContext context) {
    final p = soulPalette(context);
    final base = (style ?? DefaultTextStyle.of(context).style).copyWith(
      color: (style?.color) ?? soulColor(p.text),
      height: 1.5,
    );
    final narration = base.copyWith(
      fontStyle: FontStyle.italic,
      color: soulColor(p.secondary).withValues(alpha: 0.85),
    );
    final spans = <TextSpan>[];
    var last = 0;
    for (final m in _pattern.allMatches(text)) {
      if (m.start > last) {
        spans.add(TextSpan(text: text.substring(last, m.start)));
      }
      if (m.group(1)!.isNotEmpty) {
        spans.add(TextSpan(text: m.group(1), style: narration));
      }
      last = m.end;
    }
    if (last < text.length) {
      spans.add(TextSpan(text: text.substring(last)));
    }
    return Text.rich(TextSpan(style: base, children: spans));
  }
}

/// Small connection status chip showing active host.
class ConnectionChip extends StatelessWidget {
  const ConnectionChip({super.key, this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = soulPalette(context);
    final state = AppScope.of(context);
    final connected = state.connection == ConnectionStatus.connected;
    final host = state.activeHost;
    final label = connected
        ? (host?.name.isNotEmpty == true ? host!.name : (host?.address ?? '接続中'))
        : '未接続';
    final color = connected ? soulColor(p.secondary) : soulColor(p.text).withValues(alpha: 0.5);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(p.radiusMd),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(p.radiusMd),
            border: Border.all(color: color.withValues(alpha: 0.35)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                connected ? Icons.cloud_done_rounded : Icons.cloud_off_rounded,
                size: 14,
                color: color,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(fontSize: 12, color: color, fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A small pill badge.
class SoulBadge extends StatelessWidget {
  const SoulBadge({
    super.key,
    required this.label,
    this.icon,
    this.color,
  });

  final String label;
  final IconData? icon;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final p = soulPalette(context);
    final c = color ?? soulColor(p.primary);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(p.radiusMd),
        border: Border.all(color: c.withValues(alpha: 0.28)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: c),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: c),
          ),
        ],
      ),
    );
  }
}

/// A soft chip button for compact actions.
class SoulChip extends StatelessWidget {
  const SoulChip({
    super.key,
    required this.label,
    this.icon,
    this.selected = false,
    this.onTap,
  });

  final String label;
  final IconData? icon;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = soulPalette(context);
    final fg = selected ? soulColor(p.background) : soulColor(p.text);
    final bg = selected
        ? soulColor(p.primary)
        : soulColor(p.card).withValues(alpha: 0.7);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(p.radiusMd),
        child: Ink(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(p.radiusMd),
            border: Border.all(
              color: soulColor(p.primary).withValues(alpha: selected ? 0.0 : 0.25),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 15, color: fg),
                const SizedBox(width: 6),
              ],
              Text(label, style: TextStyle(color: fg, fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Shows a confirmation dialog and returns true when confirmed.
Future<bool> confirm(
  BuildContext context,
  String title,
  String message, {
  String ok = 'OK',
  bool danger = false,
}) async {
  final p = soulPalette(context);
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: soulColor(p.card),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(p.radiusLg),
      ),
      title: Text(title, style: TextStyle(color: soulColor(p.text))),
      content: Text(
        message,
        style: TextStyle(color: soulColor(p.text)),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: Text('キャンセル', style: TextStyle(color: soulColor(p.secondary))),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor:
                danger ? const Color(0xFFE57373) : soulColor(p.primary),
            foregroundColor: soulColor(p.background),
          ),
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(ok),
        ),
      ],
    ),
  );
  return result == true;
}

/// Shows an informational snackbar.
void showInfo(BuildContext context, String message) {
  final p = soulPalette(context);
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      backgroundColor: soulColor(p.card),
      content: Text(message, style: TextStyle(color: soulColor(p.text))),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(p.radiusMd),
        side: BorderSide(color: soulColor(p.secondary).withValues(alpha: 0.35)),
      ),
    ),
  );
}

/// Shows an error snackbar.
void showError(BuildContext context, Object e) {
  final p = soulPalette(context);
  final msg = e.toString().replaceFirst('Exception: ', '');
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      backgroundColor: soulColor(p.card),
      content: Text(msg, style: TextStyle(color: soulColor(p.text))),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(p.radiusMd),
        side: BorderSide(color: soulColor(p.primary).withValues(alpha: 0.35)),
      ),
    ),
  );
}

/// Opens a styled bottom sheet.
Future<T?> showSoulSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
}) {
  final p = soulPalette(context);
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
      child: GlassPanel(
        margin: const EdgeInsets.all(12),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        borderRadius: p.radiusLg,
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 36,
                height: 4,
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: soulColor(p.secondary).withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Flexible(child: builder(ctx)),
            ],
          ),
        ),
      ),
    ),
  );
}

/// A section title used on settings-like surfaces.
class SoulSectionTitle extends StatelessWidget {
  const SoulSectionTitle(this.title, {super.key, this.icon});
  final String title;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final p = soulPalette(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
      child: Row(
        children: [
          if (icon != null) ...[
            Icon(icon, size: 18, color: soulColor(p.primary)),
            const SizedBox(width: 8),
          ],
          Text(
            title,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.4,
              color: soulColor(p.primary),
            ),
          ),
        ],
      ),
    );
  }
}

/// Empty state placeholder.
class SoulEmptyState extends StatelessWidget {
  const SoulEmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.action,
  });

  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final p = soulPalette(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56, color: soulColor(p.secondary).withValues(alpha: 0.7)),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: soulColor(p.text),
              ),
            ),
            if (message != null) ...[
              const SizedBox(height: 8),
              Text(
                message!,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: soulColor(p.text).withValues(alpha: 0.7),
                ),
              ),
            ],
            if (action != null) ...[
              const SizedBox(height: 20),
              action!,
            ],
          ],
        ),
      ),
    );
  }
}

void showInfo(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
}

void showError(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(message), backgroundColor: Theme.of(context).colorScheme.error),
  );
}
