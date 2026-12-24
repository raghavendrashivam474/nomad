import 'package:flutter/material.dart';

import '../../android_build/providers/build_provider.dart';
import '../../data/repositories/build_settings_repository.dart';

typedef BuildEnvironmentProbe = Future<BuildCapabilities> Function(
  BuildProviderType type,
);

/// Lets the developer explicitly choose where Android builds run.
///
/// An unavailable saved choice is kept and flagged, never replaced.
class BuildEnvironmentSelector extends StatefulWidget {
  final BuildSettingsRepository repository;
  final BuildEnvironmentProbe probe;
  final ValueChanged<BuildProviderType>? onChanged;

  const BuildEnvironmentSelector({
    super.key,
    required this.repository,
    required this.probe,
    this.onChanged,
  });

  static String labelFor(BuildProviderType type) => switch (type) {
        BuildProviderType.remoteRunner => 'Cloud Builder (Codespaces)',
        BuildProviderType.localServer => 'Local Windows Server',
        BuildProviderType.hostLocal => 'Workstation Host',
        BuildProviderType.onDeviceCompanion => 'On-Device Companion (Termux)',
      };

  @override
  State<BuildEnvironmentSelector> createState() =>
      _BuildEnvironmentSelectorState();
}

class _BuildEnvironmentSelectorState extends State<BuildEnvironmentSelector> {
  static const _order = [
    BuildProviderType.remoteRunner,
    BuildProviderType.localServer,
    BuildProviderType.hostLocal,
    BuildProviderType.onDeviceCompanion,
  ];

  final Map<BuildProviderType, BuildCapabilities> _status = {};
  BuildProviderType? _selected;
  String? _error;
  int _probeRun = 0;

  @override
  void initState() {
    super.initState();
    _loadSelection();
    _probeAll();
  }

  Future<void> _loadSelection() async {
    try {
      final saved = await widget.repository.getSelectedEnvironment();
      if (mounted && _selected == null) setState(() => _selected = saved);
    } catch (e) {
      if (mounted) setState(() => _error = 'Could not load selection: $e');
    }
  }

  void _probeAll() {
    final run = ++_probeRun;
    _status.clear();
    for (final type in _order) {
      _probeOne(type, run);
    }
  }

  Future<void> _probeOne(BuildProviderType type, int run) async {
    BuildCapabilities caps;
    try {
      caps = await widget.probe(type).timeout(const Duration(seconds: 5));
    } catch (e) {
      caps = BuildCapabilities(
        providerType: type,
        providerName: BuildEnvironmentSelector.labelFor(type),
        isAvailable: false,
        unavailableReason: 'Availability check failed: $e',
      );
    }
    if (mounted && run == _probeRun) setState(() => _status[type] = caps);
  }

  Future<void> _select(BuildProviderType type) async {
    try {
      await widget.repository.saveSelectedEnvironment(type);
      if (!mounted) return;
      setState(() {
        _selected = type;
        _error = null;
      });
      widget.onChanged?.call(type);
    } catch (e) {
      if (mounted) setState(() => _error = 'Could not save selection: $e');
    }
  }

  Widget _tile(BuildProviderType type) {
    final caps = _status[type];
    final available = caps?.isAvailable ?? false;
    final subtitle = caps == null
        ? 'Checking...'
        : available
            ? 'Available'
            : 'Unavailable: ${caps.unavailableReason ?? 'Unknown reason'}';
    return ListTile(
      key: ValueKey('build_env_${type.name}'),
      dense: true,
      enabled: available,
      selected: _selected == type,
      leading: Icon(
        _selected == type
            ? Icons.radio_button_checked
            : Icons.radio_button_unchecked,
      ),
      title: Text(BuildEnvironmentSelector.labelFor(type)),
      subtitle: Text(subtitle),
      onTap: available ? () => _select(type) : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final selected = _selected;
    final offline =
        selected != null && _status[selected]?.isAvailable == false;
    return Material(
      type: MaterialType.transparency,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Build Environment',
                  style: theme.textTheme.titleSmall,
                ),
              ),
              IconButton(
                tooltip: 'Recheck availability',
                icon: const Icon(Icons.refresh),
                onPressed: () => setState(_probeAll),
              ),
            ],
          ),
          for (final type in _order) _tile(type),
          if (offline)
            Text(
              'Selected environment is unavailable. Builds will fail until it '
              'is back or you choose another.',
              key: const ValueKey('build_env_warning'),
              style: TextStyle(color: theme.colorScheme.error),
            ),
          if (_error != null)
            Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
        ],
      ),
    );
  }
}
