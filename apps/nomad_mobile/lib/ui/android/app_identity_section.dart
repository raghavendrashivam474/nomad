import 'package:flutter/material.dart';
import '../../android_build/app_identity_settings.dart';
import '../../branding/nomad_brand.dart';
import '../../data/repositories/build_settings_repository.dart';

/// UI section for configuring application display name and APK filename.
class AppIdentitySection extends StatefulWidget {
  final AppIdentitySettings initialSettings;
  final BuildSettingsRepository? settingsRepository;
  final ValueChanged<AppIdentitySettings>? onChanged;

  const AppIdentitySection({
    super.key,
    required this.initialSettings,
    this.settingsRepository,
    this.onChanged,
  });

  @override
  State<AppIdentitySection> createState() => _AppIdentitySectionState();
}

class _AppIdentitySectionState extends State<AppIdentitySection> {
  late TextEditingController _displayNameController;
  late TextEditingController _apkFileNameController;
  late bool _isSynced;
  bool _isProgrammaticUpdate = false;
  String? _displayNameError;
  String? _apkFileNameError;

  @override
  void initState() {
    super.initState();
    _isSynced = widget.initialSettings.isSynced;
    _displayNameController = TextEditingController(text: widget.initialSettings.displayName);
    _apkFileNameController = TextEditingController(text: widget.initialSettings.apkFileName);

    _displayNameController.addListener(_onDisplayNameChanged);
    _apkFileNameController.addListener(_onApkFileNameChanged);
  }

  @override
  void dispose() {
    _displayNameController.removeListener(_onDisplayNameChanged);
    _apkFileNameController.removeListener(_onApkFileNameChanged);
    _displayNameController.dispose();
    _apkFileNameController.dispose();
    super.dispose();
  }

  void _onDisplayNameChanged() {
    final text = _displayNameController.text;
    final err = AppIdentitySettings.validateDisplayName(text);
    setState(() {
      _displayNameError = err;
    });

    if (_isSynced && err == null) {
      final normalized = AppIdentitySettings.normalizeToApkFilename(text);
      if (_apkFileNameController.text != normalized) {
        _isProgrammaticUpdate = true;
        _apkFileNameController.text = normalized;
        _isProgrammaticUpdate = false;
      }
    }
    _persistSettings();
  }

  void _onApkFileNameChanged() {
    final text = _apkFileNameController.text;
    final err = AppIdentitySettings.validateApkFileName(text);

    // If change was not initiated by display name sync, disengage sync
    if (!_isProgrammaticUpdate && _isSynced) {
      final expectedNormalized = AppIdentitySettings.normalizeToApkFilename(_displayNameController.text);
      if (text != expectedNormalized) {
        _isSynced = false;
      }
    }

    setState(() {
      _apkFileNameError = err;
    });
    _persistSettings();
  }

  void _onSyncToggled(bool value) {
    setState(() {
      _isSynced = value;
      if (value) {
        _isProgrammaticUpdate = true;
        _apkFileNameController.text = AppIdentitySettings.normalizeToApkFilename(
          _displayNameController.text,
        );
        _isProgrammaticUpdate = false;
      }
    });
    _persistSettings();
  }

  void _persistSettings() {
    if (_displayNameError != null || _apkFileNameError != null) return;

    final updated = AppIdentitySettings(
      projectId: widget.initialSettings.projectId,
      displayName: _displayNameController.text.trim(),
      apkFileName: _apkFileNameController.text.trim(),
      isSynced: _isSynced,
    );

    widget.onChanged?.call(updated);
    widget.settingsRepository?.saveIdentitySettings(updated);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(NomadBrand.space12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withAlpha(50),
        borderRadius: BorderRadius.circular(NomadBrand.radiusMedium),
        border: Border.all(color: theme.colorScheme.outlineVariant.withAlpha(120)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.badge_outlined, size: 20, color: theme.colorScheme.primary),
              const SizedBox(width: 8),
              Text(
                'App Identity',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: theme.colorScheme.onSurface,
                ),
              ),
            ],
          ),
          const SizedBox(height: NomadBrand.space12),
          TextFormField(
            key: const Key('app_identity_display_name_field'),
            controller: _displayNameController,
            decoration: InputDecoration(
              labelText: 'Application Display Name',
              hintText: 'e.g. My Expenses',
              errorText: _displayNameError,
              isDense: true,
              prefixIcon: const Icon(Icons.label_outline, size: 18),
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: NomadBrand.space12),
          TextFormField(
            key: const Key('app_identity_apk_filename_field'),
            controller: _apkFileNameController,
            decoration: InputDecoration(
              labelText: 'APK File Name',
              hintText: 'e.g. MyExpenses.apk',
              errorText: _apkFileNameError,
              isDense: true,
              prefixIcon: const Icon(Icons.android_outlined, size: 18),
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 6),
          Material(
            type: MaterialType.transparency,
            child: SwitchListTile(
              key: const Key('app_identity_sync_switch'),
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: const Text('Keep names synchronized', style: TextStyle(fontSize: 13)),
              subtitle: const Text(
                'Automatically update APK filename when display name changes',
                style: TextStyle(fontSize: 11),
              ),
              value: _isSynced,
              onChanged: _onSyncToggled,
            ),
          ),
        ],
      ),
    );
  }
}
