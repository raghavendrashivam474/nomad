import 'package:flutter/material.dart';
import 'package:nomad_core/nomad_core.dart';
import 'app_identity_section.dart';
import 'build_environment_selector.dart';
import 'build_history_sheet.dart';
import '../../android_build/adb_service.dart';
import '../../android_build/android_build_controller.dart';
import '../../android_build/app_identity_settings.dart';
import '../../android_build/build_result.dart';
import '../../android_build/providers/build_provider.dart';
import '../../android_build/providers/build_orchestrator.dart';
import '../../android_build/build_error_classifier.dart';
import '../../android_build/providers/cloud_build_api_client.dart';
import '../../branding/nomad_brand.dart';
import '../../data/repositories/build_settings_repository.dart';

class BuildDiagnosticsSheet extends StatefulWidget {
  final AndroidBuildController buildController;
  final AdbService? adbService;
  final List<AdbDevice>? initialDevices;
  final EntityId? projectId;
  final String? projectName;
  final BuildSettingsRepository? settingsRepository;

  const BuildDiagnosticsSheet({
    super.key,
    required this.buildController,
    this.adbService,
    this.initialDevices,
    this.projectId,
    this.projectName,
    this.settingsRepository,
  });

  static Future<void> show(
    BuildContext context, {
    required AndroidBuildController buildController,
    AdbService? adbService,
    EntityId? projectId,
    String? projectName,
    BuildSettingsRepository? settingsRepository,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(NomadBrand.radiusLarge)),
      ),
      builder: (ctx) => FractionallySizedBox(
        heightFactor: 0.88,
        child: BuildDiagnosticsSheet(
          buildController: buildController,
          adbService: adbService,
          projectId: projectId,
          projectName: projectName,
          settingsRepository: settingsRepository,
        ),
      ),
    );
  }

  @override
  State<BuildDiagnosticsSheet> createState() => _BuildDiagnosticsSheetState();
}

class _BuildDiagnosticsSheetState extends State<BuildDiagnosticsSheet> {
  AppIdentitySettings? _identitySettings;
  late final BuildSettingsRepository _settingsRepository;
  late final AdbService _adbService;
  List<AdbDevice> _devices = [];
  bool _isLoadingDevices = false;
  bool _isInstalling = false;
  String? _installStatusMessage;
  late final TextEditingController _endpointController;
  late final TextEditingController _tokenController;
  String? _cloudHealthStatus;

  @override
  void initState() {
    super.initState();
    _settingsRepository = widget.settingsRepository ?? BuildSettingsRepository();
    if (widget.projectId != null && widget.projectName != null) {
      _settingsRepository
          .getIdentitySettings(widget.projectId!, defaultProjectName: widget.projectName!)
          .then((s) {
        if (mounted) setState(() => _identitySettings = s);
      });
    }
    _adbService = widget.adbService ?? AdbService();
    _endpointController = TextEditingController(text: CloudBuildConfig.defaultEndpoint.toString());
    _tokenController = TextEditingController(text: CloudBuildConfig.authToken ?? '');
    if (widget.initialDevices != null) {
      _devices = widget.initialDevices!;
    } else {
      _loadDevices();
    }
  }

  @override
  void dispose() {
    _endpointController.dispose();
    super.dispose();
  }

  Future<void> _loadDevices() async {
    setState(() => _isLoadingDevices = true);
    try {
      final list = await _adbService.getConnectedDevices();
      if (mounted) {
        setState(() {
          _devices = list;
          _isLoadingDevices = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoadingDevices = false);
    }
  }

  Future<void> _applyAndTestEndpoint() async {
    final raw = _endpointController.text.trim();
    final rawToken = _tokenController.text.trim();
    if (raw.isEmpty) return;
    try {
      final uri = Uri.parse(raw);
      CloudBuildConfig.defaultEndpoint = uri;
      CloudBuildConfig.authToken = rawToken.isNotEmpty ? rawToken : null;
      final client = CloudBuildApiClient(baseUrl: uri, authToken: CloudBuildConfig.authToken);
      final health = await client.checkHealth(timeout: const Duration(seconds: 4));
      if (mounted) {
        setState(() {
          _cloudHealthStatus = health.isHealthy
              ? 'Connected: Nomad Cloud Builder (healthy)'
              : 'Degraded: ${health.status}';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _cloudHealthStatus = 'Unreachable: $e';
        });
      }
    }
  }

  Future<void> _installToDevice(AdbDevice device) async {
    final apkPath = widget.buildController.lastArtifact?.filePath ??
        widget.buildController.lastResult?.apkPath;
    if (apkPath == null) {
      setState(() => _installStatusMessage = 'No APK available to install');
      return;
    }
    setState(() {
      _isInstalling = true;
      _installStatusMessage = 'Installing to ${device.displayName}...';
    });
    final res = await _adbService.installApk(serial: device.serial, apkPath: apkPath);
    if (mounted) {
      setState(() {
        _isInstalling = false;
        _installStatusMessage = res.isSuccess
            ? 'Installed successfully to ${device.displayName}!'
            : 'Install failed: ${res.errorMessage ?? res.output}';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final result = widget.buildController.lastResult;
    final artifact = widget.buildController.lastArtifact;
    final classified = widget.buildController.classifiedError;
    final status = result?.status ?? BuildStatus.failure;
    final duration = result?.duration ?? Duration.zero;
    final isSuccess = status == BuildStatus.success;
    final statusColor = isSuccess
        ? Colors.green
        : (status == BuildStatus.timeout ? Colors.orange : Colors.red);
    final statusLabel = isSuccess
        ? 'Build Succeeded'
        : (status == BuildStatus.timeout
            ? 'Build Timed Out'
            : (status == BuildStatus.cancelled ? 'Build Cancelled' : 'Build Failed'));

    final theme = Theme.of(context);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: NomadBrand.space16, vertical: NomadBrand.space12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: theme.dividerColor.withAlpha(120),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Row(
              children: [
                Icon(
                  isSuccess
                      ? Icons.check_circle
                      : (status == BuildStatus.timeout ? Icons.timer_off : Icons.error),
                  color: statusColor,
                  size: 28,
                ),
                const SizedBox(width: NomadBrand.space8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        statusLabel,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: statusColor,
                        ),
                      ),
                      Text(
                        'Duration: ${(duration.inMilliseconds / 1000).toStringAsFixed(1)}s'
                        '${artifact != null ? ' • Size: ${artifact.formattedSize}' : ''}',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                if (widget.buildController.activeProjectId != null)
                  IconButton(
                    key: const Key('open_build_history_button'),
                    icon: const Icon(Icons.history),
                    tooltip: 'Build History & Artifacts',
                    onPressed: () {
                      BuildHistorySheet.show(
                        context,
                        projectId: widget.buildController.activeProjectId!,
                        artifactManager: widget.buildController.artifactManager,
                      );
                    },
                  ),
                IconButton(
                  key: const Key('close_diagnostics_button'),
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const Divider(height: 24),
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_identitySettings != null) ...[
                        AppIdentitySection(
                        initialSettings: _identitySettings!,
                        settingsRepository: _settingsRepository,
                        onChanged: (updated) => _identitySettings = updated,
                      ),
                      const SizedBox(height: NomadBrand.space12),
                    ],
                    BuildEnvironmentSelector(
                      repository: _settingsRepository,
                      probe: (type) async {
                        try {
                          final orchestrator = widget.buildController.provider;
                          if (orchestrator is BuildOrchestrator) {
                            for (final p in orchestrator.providers) {
                              final caps = await p.getCapabilities();
                              if (caps.providerType == type) return caps;
                            }
                          }
                          final current = await widget.buildController.provider.getCapabilities();
                          if (current.providerType == type) return current;
                        } catch (e) {
                          return BuildCapabilities(
                            providerType: type,
                            providerName: BuildEnvironmentSelector.labelFor(type),
                            isAvailable: false,
                            unavailableReason: e.toString(),
                          );
                        }
                        return BuildCapabilities(
                          providerType: type,
                          providerName: BuildEnvironmentSelector.labelFor(type),
                          isAvailable: type == BuildProviderType.remoteRunner || type == BuildProviderType.hostLocal,
                          unavailableReason: type == BuildProviderType.onDeviceCompanion ? 'Companion agent offline' : null,
                        );
                      },
                    ),
                    const SizedBox(height: NomadBrand.space12),
                      _buildCloudEndpointSection(theme),
                    const SizedBox(height: NomadBrand.space12),
                    if (!isSuccess && classified != null && classified.kind != BuildErrorKind.unknown) ...[
                      Container(
                        padding: const EdgeInsets.all(NomadBrand.space12),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.errorContainer.withAlpha(80),
                          borderRadius: BorderRadius.circular(NomadBrand.radiusMedium),
                          border: Border.all(color: theme.colorScheme.error.withAlpha(120)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(Icons.lightbulb_outline, size: 18, color: theme.colorScheme.error),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    classified.title,
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      fontWeight: FontWeight.bold,
                                      color: theme.colorScheme.error,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              classified.userMessage,
                              style: theme.textTheme.bodySmall,
                            ),
                            if (classified.suggestion != null) ...[
                              const SizedBox(height: 4),
                              Text(
                                classified.suggestion!,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: NomadBrand.space12),
                    ],
                    if (isSuccess && (artifact != null || result?.apkPath != null)) ...[
                      Container(
                        padding: const EdgeInsets.all(NomadBrand.space12),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.primaryContainer.withAlpha(50),
                          borderRadius: BorderRadius.circular(NomadBrand.radiusMedium),
                          border: Border.all(color: theme.colorScheme.primary.withAlpha(80)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Artifact: ${artifact?.fileName ?? "app-debug.apk"}',
                              style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Location: ${artifact?.filePath ?? result!.apkPath}',
                              style: theme.textTheme.labelSmall?.copyWith(
                                fontFamily: 'monospace',
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Text(
                                  'ADB Devices:',
                                  style: theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
                                ),
                                const Spacer(),
                                if (_isLoadingDevices)
                                  const SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(strokeWidth: 2),
                                  )
                                else
                                  IconButton(
                                    icon: const Icon(Icons.refresh, size: 16),
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints(),
                                    tooltip: 'Refresh devices',
                                    onPressed: _loadDevices,
                                  ),
                              ],
                            ),
                            if (_devices.isEmpty && !_isLoadingDevices)
                              Padding(
                                padding: const EdgeInsets.symmetric(vertical: 4),
                                child: Text(
                                  'No connected Android devices found via ADB.',
                                  style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.outline),
                                ),
                              )
                            else
                              ..._devices.map(
                                (dev) => Padding(
                                  padding: const EdgeInsets.only(top: 4.0),
                                  child: Row(
                                    children: [
                                      Icon(
                                        dev.isAuthorized ? Icons.phone_android : Icons.phonelink_erase,
                                        size: 16,
                                        color: dev.isAuthorized ? Colors.green : Colors.red,
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          dev.displayName,
                                          style: theme.textTheme.bodySmall,
                                        ),
                                      ),
                                      if (dev.isAuthorized)
                                        FilledButton.tonal(
                                          key: Key('install_btn_${dev.serial}'),
                                          style: FilledButton.styleFrom(
                                            visualDensity: VisualDensity.compact,
                                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 0),
                                          ),
                                          onPressed: _isInstalling ? null : () => _installToDevice(dev),
                                          child: const Text('Install', style: TextStyle(fontSize: 12)),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            if (_installStatusMessage != null) ...[
                              const SizedBox(height: 6),
                              Text(
                                _installStatusMessage!,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: _installStatusMessage!.contains('failed')
                                      ? Colors.red
                                      : Colors.green,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: NomadBrand.space12),
                    ],
                    Text(
                      'Build Output & Diagnostics:',
                      style: theme.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      height: 180,
                      padding: const EdgeInsets.all(NomadBrand.space8),
                      decoration: BoxDecoration(
                        color: NomadBrand.surfaceDark,
                        borderRadius: BorderRadius.circular(NomadBrand.radiusMedium),
                      ),
                      child: SingleChildScrollView(
                        key: const Key('build_log_scroll_view'),
                        child: Text(
                          result?.log.isNotEmpty == true ? result!.log : '(No build output recorded)',
                          key: const Key('build_log_text'),
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 11,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCloudEndpointSection(ThemeData theme) {
    return Container(
      padding: const EdgeInsets.all(NomadBrand.space12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(NomadBrand.radiusMedium),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.cloud_sync_outlined, size: 16, color: theme.colorScheme.primary),
              const SizedBox(width: 6),
              Text(
                'Cloud Build API Server (AL-11 Remote)',
                style: theme.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _endpointController,
            decoration: const InputDecoration(
              isDense: true,
              contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              border: OutlineInputBorder(),
              labelText: 'Endpoint URL (HTTPS)',
              hintText: 'https://<your-server-id>.app.github.dev',
            ),
            style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _tokenController,
                  obscureText: true,
                  decoration: const InputDecoration(
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    border: OutlineInputBorder(),
                    labelText: 'NOMAD_AUTH_TOKEN',
                    hintText: 'Enter secret auth token',
                  ),
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.tonal(
                onPressed: _applyAndTestEndpoint,
                child: const Text('Connect'),
              ),
            ],
          ),
          if (_cloudHealthStatus != null) ...[
            const SizedBox(height: 6),
            Text(
              _cloudHealthStatus!,
              style: TextStyle(
                fontSize: 11,
                color: _cloudHealthStatus!.startsWith('Connected') ? Colors.green : Colors.orange,
              ),
            ),
          ],
        ],
      ),
    );
  }
}



