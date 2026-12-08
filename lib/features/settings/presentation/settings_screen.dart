import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_info.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/routing/app_scope.dart';
import '../../../core/routing/routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/glow_widgets.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, this.embedded = false});
  final bool embedded;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final sc = context.scope;
    final body = SafeArea(
      child: ListenableBuilder(
        listenable: sc.app,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          children: [
            ScreenHeader(
              title: l.settingsTitle,
              showBack: !embedded,
              trailing: Icon(Icons.settings_rounded, color: AppColors.cyan, size: 28),
            ),
            const SizedBox(height: 6),
            GlowCard(
              glow: AppColors.cyan,
              padding: const EdgeInsets.all(18),
              child: Row(children: [
                Icon(Icons.verified_user_outlined, color: AppColors.green, size: 58),
                const SizedBox(width: 16),
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text(AppInfo.name,
                      textDirection: TextDirection.ltr,
                      style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
                  Text(l.settingsVersion(AppInfo.version), style: TextStyle(color: AppColors.textMuted)),
                ]),
              ]),
            ),
            const SizedBox(height: 14),
            SettingsTile(
              icon: Icons.person_rounded,
              iconColor: AppColors.orange,
              avatar: true,
              title: l.setContacts,
              subtitle: l.setContactsCount(sc.app.contacts.length),
              route: Routes.contacts,
            ),
            SettingsTile(icon: Icons.sos_rounded, iconColor: AppColors.red, title: l.setEmergency, route: Routes.emergencySettings),
            SettingsTile(icon: Icons.notifications_active_rounded, iconColor: AppColors.amber, title: l.setAlerts, route: Routes.alertSettings),
            SettingsTile(icon: Icons.photo_camera_rounded, iconColor: AppColors.cyan, title: l.setCamera, route: Routes.cameraSettings),
            SettingsTile(icon: Icons.shield_rounded, iconColor: AppColors.blue, title: l.setPrivacy, route: Routes.privacy),
            SettingsTile(icon: Icons.history_rounded, iconColor: AppColors.cyan, title: l.setTrips, route: Routes.trips),
            SettingsTile(icon: Icons.tune_rounded, iconColor: AppColors.turquoise, title: l.setGeneral, route: Routes.general),
            SettingsTile(icon: Icons.info_rounded, iconColor: AppColors.blue, title: l.setAbout, route: Routes.about),
            const SizedBox(height: 14),
            GlowButton(
              label: l.setShare,
              color: AppColors.blue,
              colorEnd: const Color(0xFF1456B8),
              icon: Icons.share_rounded,
              height: 54,
              fontSize: 18,
              onPressed: () => sc.native.shareText(l.shareText),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
    return embedded ? body : Scaffold(body: body);
  }
}

class SettingsTile extends StatelessWidget {
  const SettingsTile({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.route,
    this.onTap,
    Color? iconColor,
    this.avatar = false,
    this.trailing,
  // ignore: prefer_initializing_formals
  }) : _iconColor = iconColor;

  final IconData icon;
  final String title;
  final String? subtitle;
  final String? route;
  final VoidCallback? onTap;
  final Color? _iconColor;
  Color get iconColor => _iconColor ?? AppColors.cyan;
  final bool avatar;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: GlowCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          onTap: onTap ?? (route == null ? null : () => Navigator.of(context).pushNamed(route!)),
          child: Row(children: [
            avatar
                ? CircleAvatar(
                    radius: 20,
                    backgroundColor: iconColor.withValues(alpha: 0.25),
                    child: Icon(icon, color: iconColor),
                  )
                : Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: iconColor.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(icon, color: iconColor, size: 22),
                  ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                if (subtitle != null)
                  Text(subtitle!, style: TextStyle(fontSize: 13, color: AppColors.textMuted)),
              ]),
            ),
            trailing ?? Icon(Icons.chevron_right_rounded, color: AppColors.textFaint),
          ]),
        ),
      );
}

/// Shared scaffold for settings sub-pages.
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key, required this.title, required this.children});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [ScreenHeader(title: title), ...children, const SizedBox(height: 24)],
          ),
        ),
      );
}

class SwitchRow extends StatelessWidget {
  const SwitchRow({super.key, required this.title, required this.value, required this.onChanged, this.subtitle});
  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: GlowCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          child: SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
            subtitle: subtitle == null ? null : Text(subtitle!, style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
            value: value,
            onChanged: onChanged,
          ),
        ),
      );
}
