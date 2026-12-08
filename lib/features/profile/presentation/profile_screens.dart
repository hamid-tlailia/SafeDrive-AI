import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/routing/app_scope.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/glow_widgets.dart';
import '../../../shared/widgets/illustrations.dart';
import '../../settings/presentation/settings_screen.dart';
import '../domain/driver_profile.dart';

/// Shared form for onboarding and editing. All fields are validated locally
/// (length, control characters, plausible year, fixed blood-type list).
class ProfileForm extends StatefulWidget {
  const ProfileForm({super.key, this.initial, required this.submitLabel, required this.onSubmit});
  final DriverProfile? initial;
  final String submitLabel;
  final Future<void> Function(DriverProfile) onSubmit;

  @override
  State<ProfileForm> createState() => _ProfileFormState();
}

class _ProfileFormState extends State<ProfileForm> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.initial?.name);
  late final _year = TextEditingController(text: widget.initial?.birthYear?.toString());
  late final _vehicle = TextEditingController(text: widget.initial?.vehicle);
  late final _notes = TextEditingController(text: widget.initial?.medicalNotes);
  late String? _blood = widget.initial?.bloodType;
  late bool _share = widget.initial?.shareInSos ?? false;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _year.dispose();
    _vehicle.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving || !_form.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await widget.onSubmit(DriverProfile(
        name: cleanText(_name.text, DriverProfile.maxName)!,
        birthYear: _year.text.trim().isEmpty ? null : parseBirthYear(_year.text),
        bloodType: _blood,
        vehicle: cleanText(_vehicle.text, DriverProfile.maxVehicle)!,
        medicalNotes: cleanText(_notes.text, DriverProfile.maxNotes)!,
        shareInSos: _share,
      ));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    String? text(String? v, int max, {bool required = false}) {
      final c = cleanText(v ?? '', max);
      if (c == null || (required && c.isEmpty)) return l.profInvalidText;
      return null;
    }

    return Form(
      key: _form,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        TextFormField(
          controller: _name,
          maxLength: DriverProfile.maxName,
          textInputAction: TextInputAction.next,
          decoration: InputDecoration(labelText: l.profName, prefixIcon: const Icon(Icons.person_rounded)),
          validator: (v) => text(v, DriverProfile.maxName, required: true),
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: _year,
          keyboardType: TextInputType.number,
          maxLength: 4,
          textDirection: TextDirection.ltr,
          decoration: InputDecoration(labelText: l.profBirthYear, prefixIcon: const Icon(Icons.cake_rounded)),
          validator: (v) => (v ?? '').trim().isEmpty || parseBirthYear(v!) != null ? null : l.profInvalidYear,
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<String?>(
          initialValue: _blood,
          decoration: InputDecoration(labelText: l.profBloodType, prefixIcon: const Icon(Icons.bloodtype_rounded)),
          items: [
            DropdownMenuItem(value: null, child: Text(l.profNotSet)),
            for (final b in bloodTypes)
              DropdownMenuItem(value: b, child: Text(b, textDirection: TextDirection.ltr)),
          ],
          onChanged: (v) => setState(() => _blood = v),
        ),
        const SizedBox(height: 16),
        TextFormField(
          controller: _vehicle,
          maxLength: DriverProfile.maxVehicle,
          decoration: InputDecoration(labelText: l.profVehicle, prefixIcon: const Icon(Icons.directions_car_rounded)),
          validator: (v) => text(v, DriverProfile.maxVehicle),
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: _notes,
          maxLength: DriverProfile.maxNotes,
          maxLines: 2,
          decoration: InputDecoration(labelText: l.profNotes, prefixIcon: const Icon(Icons.medical_information_rounded)),
          validator: (v) => text(v, DriverProfile.maxNotes),
        ),
        SwitchRow(
          title: l.profShareInSos,
          subtitle: l.profShareInSosHint,
          value: _share,
          onChanged: (v) => setState(() => _share = v),
        ),
        const SizedBox(height: 16),
        GlowButton(
          label: widget.submitLabel,
          color: AppColors.cyan,
          colorEnd: AppColors.blue,
          textColor: AppColors.bgDeep,
          onPressed: _saving ? null : _submit,
        ),
      ]),
    );
  }
}

/// First launch: basic information before the app is used.
class OnboardingScreen extends StatelessWidget {
  const OnboardingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final app = context.scope.app;
    return Scaffold(
      body: GlowBackground(
        color: AppColors.blue,
        intensity: 0.18,
        child: SafeArea(
          child: ListView(padding: const EdgeInsets.fromLTRB(20, 24, 20, 24), children: [
            const Center(child: ShieldLogo(size: 84)),
            const SizedBox(height: 14),
            Text(l.onbWelcome,
                textAlign: TextAlign.center, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Text(l.onbSubtitle,
                textAlign: TextAlign.center, style: TextStyle(color: AppColors.textMuted, height: 1.5)),
            const SizedBox(height: 20),
            ProfileForm(submitLabel: l.onbStart, onSubmit: app.saveProfile),
          ]),
        ),
      ),
    );
  }
}

/// Bottom-bar Profile tab: view, edit, share toggle, delete.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final app = context.scope.app;
    return SafeArea(
      child: ListenableBuilder(
        listenable: app,
        builder: (context, _) {
          final p = app.profile;
          return ListView(padding: const EdgeInsets.symmetric(horizontal: 16), children: [
            ScreenHeader(
              title: l.profileTitle,
              showBack: false,
              trailing: Icon(Icons.person_rounded, color: AppColors.cyan, size: 28),
            ),
            const SizedBox(height: 6),
            if (p == null)
              GlowCard(child: ProfileForm(submitLabel: l.save, onSubmit: app.saveProfile))
            else ...[
              GlowCard(
                child: Column(children: [
                  CircleAvatar(
                    radius: 36,
                    backgroundColor: AppColors.cyan.withValues(alpha: 0.15),
                    child: Text(_initials(p.name),
                        style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700, color: AppColors.cyan)),
                  ),
                  const SizedBox(height: 10),
                  Text(p.name, textAlign: TextAlign.center, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 14),
                  _Row(Icons.cake_rounded, l.profAge,
                      p.birthYear == null ? l.profNotSet : '${DateTime.now().year - p.birthYear!}'),
                  _Row(Icons.bloodtype_rounded, l.profBloodType, p.bloodType ?? l.profNotSet, ltr: true),
                  _Row(Icons.directions_car_rounded, l.profVehicle, p.vehicle.isEmpty ? l.profNotSet : p.vehicle),
                  _Row(Icons.medical_information_rounded, l.profNotes, p.medicalNotes.isEmpty ? l.profNotSet : p.medicalNotes),
                ]),
              ),
              const SizedBox(height: 12),
              GlowCard(
                child: SwitchRow(
                  title: l.profShareInSos,
                  subtitle: l.profShareInSosHint,
                  value: p.shareInSos,
                  onChanged: (v) => app.saveProfile(p.copyWith(shareInSos: v)),
                ),
              ),
              const SizedBox(height: 12),
              GlowButton(
                label: l.profEdit,
                color: AppColors.cyan,
                filled: false,
                icon: Icons.edit_rounded,
                onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (ctx) => SettingsPage(title: l.profEdit, children: [
                    ProfileForm(
                      initial: p,
                      submitLabel: l.save,
                      onSubmit: (np) async {
                        await app.saveProfile(np);
                        if (ctx.mounted) Navigator.of(ctx).pop();
                      },
                    ),
                  ]),
                )),
              ),
              const SizedBox(height: 8),
              TextButton.icon(
                icon: Icon(Icons.delete_outline_rounded, color: AppColors.red),
                label: Text(l.profDelete, style: TextStyle(color: AppColors.red)),
                onPressed: () async {
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (d) => AlertDialog(
                      title: Text(l.profDelete),
                      content: Text(l.profDeleteConfirm),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(d, false), child: Text(l.cancel)),
                        TextButton(onPressed: () => Navigator.pop(d, true), child: Text(l.delete)),
                      ],
                    ),
                  );
                  if (ok == true) await app.deleteProfile();
                },
              ),
            ],
            const SizedBox(height: 8),
            Row(children: [
              Icon(Icons.lock_rounded, size: 16, color: AppColors.textFaint),
              const SizedBox(width: 6),
              Expanded(child: Text(l.profPrivacyNote, style: TextStyle(color: AppColors.textFaint, fontSize: 12))),
            ]),
            const SizedBox(height: 90),
          ]);
        },
      ),
    );
  }

  static String _initials(String n) {
    final parts = n.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    return parts.take(2).map((p) => p.characters.first).join();
  }
}

class _Row extends StatelessWidget {
  const _Row(this.icon, this.label, this.value, {this.ltr = false});
  final IconData icon;
  final String label;
  final String value;
  final bool ltr;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.only(top: 2), child: Icon(icon, size: 20, color: AppColors.cyan)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: TextStyle(color: AppColors.textMuted, fontSize: 13)),
              const SizedBox(height: 2),
              Text(value,
                  textDirection: ltr ? TextDirection.ltr : null,
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
            ]),
          ),
        ]),
      );
}
