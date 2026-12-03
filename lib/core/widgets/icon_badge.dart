import 'package:flutter/material.dart';

/// A rounded, softly tinted container for an icon.
///
/// Used for leading icons in list tiles, stat cards, section headers and
/// empty states so icons sit in a consistent modern chip instead of
/// floating bare on the surface.
class IconBadge extends StatelessWidget {
  const IconBadge({
    super.key,
    required this.icon,
    this.color,
    this.backgroundColor,
    this.size = 44,
    this.iconSize = 22,
    this.radius = 14,
  });

  final IconData icon;

  /// Icon color. Defaults to the theme primary.
  final Color? color;

  /// Tile background. Defaults to the primary container tint.
  final Color? backgroundColor;

  /// Tile edge length.
  final double size;

  /// Icon size inside the tile.
  final double iconSize;

  /// Corner radius of the tile.
  final double radius;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final iconColor = color ?? scheme.primary;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: backgroundColor ?? scheme.primaryContainer,
        borderRadius: BorderRadius.circular(radius),
      ),
      child: Icon(icon, color: iconColor, size: iconSize),
    );
  }
}

/// A section header row: tinted icon + bold title + optional trailing
/// action. Used above card groups so every screen reads the same way.
class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.icon,
    required this.title,
    this.trailing,
    this.color,
  });

  final IconData icon;
  final String title;
  final Widget? trailing;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        IconBadge(icon: icon, color: color, size: 36, iconSize: 19, radius: 11),
        const SizedBox(width: 10),
        Expanded(
          child: Text(title, style: Theme.of(context).textTheme.titleMedium),
        ),
        if (trailing != null) trailing!,
      ],
    );
  }
}
