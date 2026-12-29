/// Reusable Liquid Glass UI primitives for UP Bhulekh Windows.
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:up_bhulekh_windows/theme/app_theme.dart';
import 'package:up_bhulekh_windows/utils/hindi_matcher.dart';
import 'package:up_bhulekh_windows/utils/offline_cache.dart';

class GlassBackdrop extends StatelessWidget {
  final Widget child;
  const GlassBackdrop({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final p = ThemeScope.paletteOf(context);
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [p.bgTop, p.bgMid, p.bgBottom],
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            top: -120,
            left: -80,
            child: _orb(340, p.orb1),
          ),
          Positioned(
            top: 180,
            right: -100,
            child: _orb(380, p.orb2),
          ),
          Positioned(
            bottom: -140,
            left: 160,
            child: _orb(360, p.orb3),
          ),
          child,
        ],
      ),
    );
  }

  Widget _orb(double size, Color color) => IgnorePointer(
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              colors: [color, color.withValues(alpha: 0.0)],
            ),
          ),
        ),
      );
}

class GlassCard extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final double radius;

  const GlassCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(14),
    this.radius = 18,
  });

  @override
  Widget build(BuildContext context) {
    final p = ThemeScope.paletteOf(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(radius),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [p.cardTop, p.cardBottom],
            ),
            border: Border.all(color: p.cardBorderTop.withValues(alpha: 0.55), width: 1),
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onTap,
              mouseCursor: onTap != null ? SystemMouseCursors.click : MouseCursor.defer,
              hoverColor: p.accent.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(radius),
              child: Padding(padding: padding, child: child),
            ),
          ),
        ),
      ),
    );
  }
}

class GlassAppBar extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  final bool showBack;
  final List<Widget> actions;

  const GlassAppBar({
    super.key,
    required this.title,
    this.showBack = true,
    this.actions = const [],
  });

  @override
  Size get preferredSize => const Size.fromHeight(62);

  @override
  Widget build(BuildContext context) {
    final p = ThemeScope.paletteOf(context);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
        child: Container(
          height: 46,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            gradient: LinearGradient(
              colors: [p.bannerTop, p.bannerBottom],
            ),
            border: Border.all(color: p.bannerBorder, width: 1),
          ),
          child: Row(
            children: [
              if (showBack && Navigator.of(context).canPop())
                IconButton(
                  icon: Icon(Icons.arrow_back_rounded, color: p.bannerContent, size: 20),
                  onPressed: () => Navigator.of(context).maybePop(),
                  tooltip: 'वापस',
                ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: p.bannerContent,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              ...actions,
            ],
          ),
        ),
      ),
    );
  }
}

class SelectField extends StatelessWidget {
  final String label;
  final String valueText;
  final bool enabled;
  final VoidCallback onTap;

  const SelectField({
    super.key,
    required this.label,
    required this.valueText,
    required this.onTap,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    final p = ThemeScope.paletteOf(context);
    return Opacity(
      opacity: enabled ? 1.0 : 0.45,
      child: GlassCard(
        radius: 14,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        onTap: enabled ? onTap : null,
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 11,
                      color: p.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    valueText,
                    style: TextStyle(
                      fontSize: 15,
                      color: p.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.arrow_drop_down_rounded, color: p.textSecondary),
          ],
        ),
      ),
    );
  }
}

class LoadingBanner extends StatelessWidget {
  final String text;
  const LoadingBanner({super.key, required this.text});

  @override
  Widget build(BuildContext context) {
    final p = ThemeScope.paletteOf(context);
    return GlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2.2, color: p.accent),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: TextStyle(fontSize: 14, color: p.textPrimary),
            ),
          ),
        ],
      ),
    );
  }
}

Future<T?> showSearchablePicker<T>({
  required BuildContext context,
  required String title,
  required List<T> items,
  required String Function(T item) labelOf,
}) {
  return showDialog<T>(
    context: context,
    builder: (ctx) => _PickerDialog<T>(
      title: title,
      items: items,
      labelOf: labelOf,
    ),
  );
}

class _PickerDialog<T> extends StatefulWidget {
  final String title;
  final List<T> items;
  final String Function(T item) labelOf;

  const _PickerDialog({
    required this.title,
    required this.items,
    required this.labelOf,
  });

  @override
  State<_PickerDialog<T>> createState() => _PickerDialogState<T>();
}

class _PickerDialogState<T> extends State<_PickerDialog<T>> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final p = ThemeScope.paletteOf(context);
    final q = _query.trim();
    final filtered = q.isEmpty
        ? widget.items
        : widget.items
            .where((it) => HindiMatcher.matches(q, widget.labelOf(it)))
            .toList();

    return Dialog(
      backgroundColor: Colors.transparent,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520, maxHeight: 580),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [p.dialogTop, p.dialogBottom],
            ),
            border: Border.all(color: p.cardBorderTop.withValues(alpha: 0.45)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.title,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: p.textPrimary,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.close, color: p.textSecondary),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                autofocus: true,
                onChanged: (v) => setState(() => _query = v),
                decoration: InputDecoration(
                  prefixIcon: Icon(Icons.search, color: p.textSecondary),
                  hintText: 'खोजें (Search)...',
                  isDense: true,
                ),
              ),
              const SizedBox(height: 10),
              Flexible(
                child: filtered.isEmpty
                    ? Center(
                        child: Text(
                          'कोई परिणाम नहीं मिला',
                          style: TextStyle(color: p.textSecondary),
                        ),
                      )
                    : ListView.separated(
                        shrinkWrap: true,
                        itemCount: filtered.length,
                        separatorBuilder: (_, __) =>
                            Divider(height: 1, color: p.fieldBorder.withValues(alpha: 0.4)),
                        itemBuilder: (_, i) {
                          final item = filtered[i];
                          return ListTile(
                            dense: true,
                            title: Text(
                              widget.labelOf(item),
                              style: TextStyle(color: p.textPrimary, fontSize: 14),
                            ),
                            onTap: () => Navigator.of(context).pop(item),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ErrorBanner extends StatelessWidget {
  final String message;
  final VoidCallback? onRetry;

  const ErrorBanner({super.key, required this.message, this.onRetry});

  @override
  Widget build(BuildContext context) {
    final p = ThemeScope.paletteOf(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: p.isDark
            ? const Color(0xFF450A0A).withValues(alpha: 0.7)
            : const Color(0xFFFFEBEE),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: p.isDark ? const Color(0xFFEF9A9A).withValues(alpha: 0.5) : const Color(0xFFE57373),
        ),
      ),
      child: Row(
        children: [
          Icon(
            Icons.error_outline,
            color: p.isDark ? const Color(0xFFEF9A9A) : const Color(0xFFC62828),
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                color: p.isDark ? const Color(0xFFFECACA) : const Color(0xFFB71C1C),
                fontSize: 13,
              ),
            ),
          ),
          if (onRetry != null)
            TextButton(
              onPressed: onRetry,
              child: const Text('फिर से कोशिश'),
            ),
        ],
      ),
    );
  }
}

/// Compact pill indicating data is served from the local offline cache.
class OfflineDataBadge extends StatelessWidget {
  final int savedAtMs;
  final VoidCallback? onRefresh;

  const OfflineDataBadge({
    super.key,
    required this.savedAtMs,
    this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    final p = ThemeScope.paletteOf(context);
    final bg = p.isDark ? const Color(0x2EF59E0B) : const Color(0x1FB45309);
    final border = p.isDark ? const Color(0x73F59E0B) : const Color(0x55B45309);
    final fg = p.isDark ? const Color(0xFFFBBF24) : const Color(0xFFB45309);
    return Wrap(
      spacing: 8,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(50),
            border: Border.all(color: border, width: 0.9),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.offline_pin_rounded, size: 14, color: fg),
              const SizedBox(width: 5),
              Text(
                OfflineCache.offlinePillLabel(savedAtMs),
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: fg,
                ),
              ),
            ],
          ),
        ),
        if (onRefresh != null)
          TextButton.icon(
            onPressed: onRefresh,
            icon: const Icon(Icons.refresh_rounded, size: 15),
            label: const Text('लाइव रिफ्रेश', style: TextStyle(fontSize: 12)),
            style: TextButton.styleFrom(
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            ),
          ),
      ],
    );
  }
}
