import 'package:flutter/material.dart';
import 'theme.dart';

/// Duolingo-style 3D push button: colored face + darker bottom edge,
/// compresses on press.
class DuoButton extends StatefulWidget {
  final Widget child;
  final VoidCallback? onPressed;
  final Color color;
  final Color? shadowColor;
  final double height;
  final EdgeInsetsGeometry padding;
  final bool expand;

  const DuoButton({
    super.key,
    required this.child,
    required this.onPressed,
    this.color = AppTheme.green,
    this.shadowColor,
    this.height = 52,
    this.padding = const EdgeInsets.symmetric(horizontal: 20),
    this.expand = true,
  });

  @override
  State<DuoButton> createState() => _DuoButtonState();
}

class _DuoButtonState extends State<DuoButton> {
  bool _down = false;
  static const _depth = 4.0;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    final face =
        enabled ? widget.color : AppTheme.surfaceAlt;
    final edge = enabled
        ? (widget.shadowColor ?? _darken(widget.color))
        : AppTheme.border;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: enabled ? (_) => setState(() => _down = true) : null,
      onTapCancel: enabled ? () => setState(() => _down = false) : null,
      onTapUp: enabled ? (_) => setState(() => _down = false) : null,
      onTap: widget.onPressed,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 70),
        transform: Matrix4.translationValues(0, _down ? _depth : 0, 0),
        child: Container(
          height: widget.height,
          width: widget.expand ? double.infinity : null,
          margin: const EdgeInsets.only(bottom: _depth),
          padding: widget.padding,
          decoration: BoxDecoration(
            color: face,
            borderRadius: BorderRadius.circular(14),
            border: Border(
              bottom:
                  BorderSide(color: edge, width: _down ? 0 : _depth),
            ),
          ),
          child: Center(child: widget.child),
        ),
      ),
    );
  }

  static Color _darken(Color c) =>
      Color.lerp(c, Colors.black, 0.18)!;
}

/// Compact icon+number counter used in app bars.
class StatPill extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final VoidCallback? onTap;

  const StatPill(
      {super.key,
      required this.icon,
      required this.color,
      required this.label,
      this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(right: 6),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppTheme.border),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, color: color, size: 17),
          const SizedBox(width: 4),
          Text(label,
              style: TextStyle(
                  fontWeight: FontWeight.w800, fontSize: 13)),
        ]),
      ),
    );
  }
}

/// Consistent section heading.
class SectionTitle extends StatelessWidget {
  final String text;
  final Widget? trailing;
  const SectionTitle(this.text, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10, top: 4),
        child: Row(children: [
          Text(text,
              style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.2)),
          const Spacer(),
          ?trailing,
        ]),
      );
}

/// Centered empty-state: icon + title + subtitle.
class EmptyState extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  const EmptyState(
      {super.key,
      required this.icon,
      required this.color,
      required this.title,
      required this.subtitle});

  @override
  Widget build(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 56, color: color),
          ),
          const SizedBox(height: 16),
          Text(title,
              style: TextStyle(
                  fontSize: 20, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text(subtitle,
              textAlign: TextAlign.center,
              style: TextStyle(
                  color: AppTheme.textMuted, height: 1.4)),
        ],
      );
}
