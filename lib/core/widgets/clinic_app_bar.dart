import 'package:flutter/material.dart';

import 'clinic_logo.dart';

/// Slim modern app bar for the home shell.
///
/// Replaces the old tall blue header block: 56 px, theme surface with a
/// hairline divider, the small clinic logo, the clinic name in small muted
/// type, and the current section title in bold — so the header stays
/// visible but leaves the screen to the content.
class ClinicAppBar extends StatelessWidget implements PreferredSizeWidget {
  const ClinicAppBar({
    super.key,
    required this.clinicName,
    required this.sectionTitle,
    this.showOffline = false,
  });

  /// Small clinic name shown above the section title.
  final String clinicName;

  /// Title of the current section (e.g. «نظرة عامة»).
  final String sectionTitle;

  /// Shows a muted offline indicator when Firebase is unavailable.
  final bool showOffline;

  @override
  Size get preferredSize => const Size.fromHeight(56);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AppBar(
      leadingWidth: 54,
      leading: const Padding(
        padding: EdgeInsetsDirectional.only(start: 12),
        child: Center(child: ClinicLogo(size: 34)),
      ),
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            clinicName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: scheme.onSurfaceVariant,
            ),
          ),
          Text(
            sectionTitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: scheme.onSurface,
            ),
          ),
        ],
      ),
      actions: [
        if (showOffline)
          Tooltip(
            message: 'Firebase غير متاح — تُعرض البيانات المحلية',
            child: Padding(
              padding: const EdgeInsetsDirectional.only(end: 12),
              child: Icon(
                Icons.cloud_off_rounded,
                size: 20,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
      ],
      shape: Border(
        bottom: BorderSide(color: scheme.outlineVariant, width: 1),
      ),
    );
  }
}
