import 'package:flutter/material.dart';
import 'package:nomad_core/nomad_core.dart';
import '../android_build/adb_service.dart';
import '../android_build/android_build_controller.dart';
import '../android_build/providers/build_environment_state.dart';
import '../android_build/providers/build_provider.dart';
import 'android/build_diagnostics_sheet.dart';
import 'android/build_history_sheet.dart';

/// Bottom workspace status bar for tablet and wide layouts.
///
/// Consolidates build environment selection, APK build trigger,
/// in-flight progress, build history, and build diagnostics into a single
/// stable workspace footer region without crowding the explorer header.
class WorkspaceStatusBar extends StatelessWidget {
  final Project project;
  final AndroidBuildController? buildController;
  final BuildEnvironmentState? environmentState;
  final AdbService? adbService;
  final VoidCallback? onTriggerBuild;
  final VoidCallback? onOpenDiagnostics;

  const WorkspaceStatusBar({
    super.key,
    required this.project,
    this.buildController,
    this.environmentState,
    this.adbService,
    this.onTriggerBuild,
    this.onOpenDiagnostics,
  });

  void _openEnvironmentSwitcher(BuildContext context) {
    if (environmentState == null) return;
    showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (sheetCtx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16.0, horizontal: 8.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
                  child: Text(
                    'Select Build Environment',
                    style: Theme.of(sheetCtx).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.cloud_outlined, color: Colors.purple),
                  title: const Text('Cloud (Codespaces)'),
                  subtitle: const Text('Remote build via GitHub Codespaces pipeline'),
                  trailing: environmentState!.activeProvider == BuildProviderType.remoteRunner
                      ? const Icon(Icons.check, color: Colors.purple)
                      : null,
                  onTap: () {
                    environmentState!.setActiveProvider(BuildProviderType.remoteRunner);
                    Navigator.of(sheetCtx).pop();
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.computer, color: Colors.blue),
                  title: const Text('Local Windows Build Server'),
                  subtitle: const Text('Fast local companion daemon over LAN/USB'),
                  trailing: environmentState!.activeProvider == BuildProviderType.localServer
                      ? const Icon(Icons.check, color: Colors.blue)
                      : null,
                  onTap: () {
                    environmentState!.setActiveProvider(BuildProviderType.localServer);
                    Navigator.of(sheetCtx).pop();
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _openBuildHistory(BuildContext context) {
    if (buildController == null) return;
    BuildHistorySheet.show(
      context,
      projectId: project.id,
      projectName: project.name,
      artifactManager: buildController!.artifactManager,
    );
  }

  void _openDiagnosticsSheet(BuildContext context) {
    if (onOpenDiagnostics != null) {
      onOpenDiagnostics!();
      return;
    }
    if (buildController == null) return;
    BuildDiagnosticsSheet.show(
      context,
      buildController: buildController!,
      adbService: adbService,
      projectId: project.id,
      projectName: project.name,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isAndroidProject = project.type == ProjectType.android;
    if (!isAndroidProject) {
      return const SizedBox.shrink();
    }

    final listenables = <Listenable>[];
    if (buildController != null) {
      listenables.add(buildController!);
    }
    if (environmentState != null) {
      listenables.add(environmentState!);
    }

    return ListenableBuilder(
      listenable: Listenable.merge(listenables),
      builder: (context, _) {
        final isBusy = buildController?.isBusy ?? false;
        final envState = environmentState;
        final isLocal = envState?.activeProvider == BuildProviderType.localServer;

        return Container(
          height: 38,
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerHighest.withAlpha(120),
            border: Border(
              top: BorderSide(
                color: Theme.of(context).dividerColor.withAlpha(60),
                width: 1.0,
              ),
            ),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 12.0),
          child: Row(
            children: [
              if (envState != null) ...[
                ActionChip(
                  key: const Key('environment_quick_switch_chip'),
                  visualDensity: VisualDensity.compact,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  padding: const EdgeInsets.symmetric(horizontal: 6.0),
                  avatar: Icon(
                    isLocal ? Icons.computer : Icons.cloud_outlined,
                    size: 14,
                    color: isBusy
                        ? Theme.of(context).disabledColor
                        : (isLocal ? Colors.blue : Colors.purple),
                  ),
                  label: Text(
                    isLocal ? 'Local Windows' : 'Cloud',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: isBusy ? Theme.of(context).disabledColor : null,
                    ),
                  ),
                  tooltip: isBusy
                      ? 'Build in progress (environment locked)'
                      : 'Switch Build Environment',
                  onPressed: isBusy ? null : () => _openEnvironmentSwitcher(context),
                ),
                const SizedBox(width: 8),
              ],
              if (isBusy) ...[
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2.0),
                ),
                const SizedBox(width: 8),
                Text(
                  'Building APK…',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: Theme.of(context).colorScheme.primary,
                        fontWeight: FontWeight.w500,
                      ),
                ),
              ] else if (onTriggerBuild != null) ...[
                TextButton.icon(
                  key: const Key('build_apk_button'),
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
                  ),
                  icon: const Icon(Icons.build_circle_outlined, size: 16),
                  label: const Text('Build APK', style: TextStyle(fontSize: 11)),
                  onPressed: onTriggerBuild,
                ),
              ],
              const Spacer(),
              if (buildController != null) ...[
                IconButton(
                  key: const Key('build_history_button'),
                  tooltip: 'Build History & Artifacts',
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.all(2.0),
                  constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                  icon: const Icon(Icons.history, size: 18),
                  onPressed: () => _openBuildHistory(context),
                ),
                if (buildController!.lastResult != null) ...[
                  const SizedBox(width: 4),
                  IconButton(
                    key: const Key('build_diagnostics_button'),
                    tooltip: 'Build Diagnostics',
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.all(2.0),
                    constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                    icon: Icon(
                      buildController!.lastResult!.isSuccess
                          ? Icons.assignment_turned_in_outlined
                          : Icons.assignment_late_outlined,
                      size: 18,
                      color: buildController!.lastResult!.isSuccess ? Colors.green : Colors.red,
                    ),
                    onPressed: () => _openDiagnosticsSheet(context),
                  ),
                ],
              ],
            ],
          ),
        );
      },
    );
  }
}
