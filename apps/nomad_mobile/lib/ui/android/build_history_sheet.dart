import 'dart:io';
import 'package:flutter/material.dart';
import 'package:nomad_core/nomad_core.dart';
import '../../android_build/artifact_delivery_service.dart';
import '../../android_build/artifact_manager.dart';
import '../../branding/nomad_brand.dart';

/// Modal bottom sheet providing a complete user-facing artifact lifecycle:
/// view history, install, export, share, and delete APK builds.
class BuildHistorySheet extends StatefulWidget {
  final EntityId projectId;
  final String projectName;
  final ArtifactManager artifactManager;
  final ArtifactDeliveryService deliveryService;

  const BuildHistorySheet({
    super.key,
    required this.projectId,
    this.projectName = 'Project',
    required this.artifactManager,
    required this.deliveryService,
  });

  static Future<void> show(
    BuildContext context, {
    required EntityId projectId,
    String projectName = 'Project',
    ArtifactManager? artifactManager,
    ArtifactDeliveryService? deliveryService,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(NomadBrand.radiusLarge)),
      ),
      builder: (ctx) => FractionallySizedBox(
        heightFactor: 0.80,
        child: BuildHistorySheet(
          projectId: projectId,
          projectName: projectName,
          artifactManager: artifactManager ?? ArtifactManager(),
          deliveryService: deliveryService ?? AndroidArtifactDeliveryService(),
        ),
      ),
    );
  }

  @override
  State<BuildHistorySheet> createState() => _BuildHistorySheetState();
}

class _BuildHistorySheetState extends State<BuildHistorySheet> {
  List<ApkArtifact> _artifacts = [];
  bool _isLoading = true;
  String? _busyAction; // e.g. 'Exporting...', 'Installing...'

  @override
  void initState() {
    super.initState();
    _loadArtifacts();
  }

  Future<void> _loadArtifacts() async {
    setState(() => _isLoading = true);
    try {
      final list = await widget.artifactManager.listArtifacts(widget.projectId);
      if (mounted) {
        setState(() {
          _artifacts = list;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  String _formatTimestamp(DateTime dt) {
    final now = DateTime.now();
    final diff = now.difference(dt);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    return '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')} '
        '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  }

  Future<void> _handleExport(ApkArtifact artifact) async {
    if (!File(artifact.filePath).existsSync()) {
      _showMessage('Artifact file not found on disk.', isError: true);
      _loadArtifacts();
      return;
    }

    setState(() => _busyAction = 'Exporting APK...');
    try {
      final suggestedName = '${widget.projectName.toLowerCase().replaceAll(RegExp(r'\s+'), '-')}-${artifact.fileName}';
      final result = await widget.deliveryService.exportArtifact(
        artifact.filePath,
        suggestedName: suggestedName,
      );
      if (mounted) {
        setState(() => _busyAction = null);
        if (result.success) {
          _showMessage('Exported successfully.');
        } else if (!result.cancelled) {
          _showMessage('Export failed: ${result.message}', isError: true);
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _busyAction = null);
        _showMessage('Export error: $e', isError: true);
      }
    }
  }

  Future<void> _handleInstall(ApkArtifact artifact) async {
    if (!File(artifact.filePath).existsSync()) {
      _showMessage('Artifact file not found on disk.', isError: true);
      _loadArtifacts();
      return;
    }

    setState(() => _busyAction = 'Launching installer...');
    try {
      final canInstall = await widget.deliveryService.canRequestPackageInstalls();
      if (!canInstall) {
        if (mounted) {
          setState(() => _busyAction = null);
          _showPermissionDialog();
        }
        return;
      }

      final result = await widget.deliveryService.installPackage(artifact.filePath);
      if (mounted) {
        setState(() => _busyAction = null);
        if (result.requiresPermission) {
          _showPermissionDialog();
        } else if (result.cancelled) {
          _showMessage('Installation cancelled. The artifact remains available.');
        } else {
          _showMessage(result.message);
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _busyAction = null);
        _showMessage('Install error: $e', isError: true);
      }
    }
  }

  Future<void> _handleShare(ApkArtifact artifact) async {
    if (!File(artifact.filePath).existsSync()) {
      _showMessage('Artifact file not found on disk.', isError: true);
      _loadArtifacts();
      return;
    }

    setState(() => _busyAction = 'Opening share sheet...');
    try {
      final result = await widget.deliveryService.shareArtifact(
        artifact.filePath,
        title: 'Share ${artifact.fileName}',
      );
      if (mounted) {
        setState(() => _busyAction = null);
        if (!result.launched) {
          _showMessage(result.message, isError: true);
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _busyAction = null);
        _showMessage('Share error: $e', isError: true);
      }
    }
  }

  Future<void> _handleDelete(ApkArtifact artifact) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Build Artifact?'),
        content: Text('Delete "${artifact.fileName}" (${artifact.formattedSize})? This cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const Key('confirm_delete_button'),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        final deleted = await widget.artifactManager.deleteArtifact(
          projectId: widget.projectId,
          filePath: artifact.filePath,
        );
        if (deleted) {
          _showMessage('Artifact deleted.');
          await _loadArtifacts();
        } else {
          _showMessage('Artifact was already removed.', isError: true);
          await _loadArtifacts();
        }
      } catch (e) {
        _showMessage('Failed to delete: $e', isError: true);
      }
    }
  }

  void _showPermissionDialog() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Permission Required'),
        content: const Text(
          'Nomad requires permission to install APKs directly.\n\n'
          'Would you like to open Settings and allow "Install unknown apps"?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              widget.deliveryService.openInstallPermissionSettings();
            },
            child: const Text('Open Settings'),
          ),
        ],
      ),
    );
  }

  void _showMessage(String text, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(text),
        backgroundColor: isError ? Theme.of(context).colorScheme.error : null,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: NomadBrand.space16,
          vertical: NomadBrand.space12,
        ),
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
                Icon(Icons.history_rounded, color: theme.colorScheme.primary, size: 24),
                const SizedBox(width: NomadBrand.space8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Build History & Artifacts',
                        style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      Text(
                        'Retains up to 3 latest builds • ${widget.projectName}',
                        style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.outline),
                      ),
                    ],
                  ),
                ),
                if (_busyAction != null)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Row(
                      children: [
                        const SizedBox(width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 2)),
                        const SizedBox(width: 6),
                        Text(_busyAction!, style: theme.textTheme.labelSmall),
                      ],
                    ),
                  ),
                IconButton(
                  key: const Key('refresh_history_button'),
                  icon: const Icon(Icons.refresh, size: 20),
                  tooltip: 'Refresh',
                  onPressed: _busyAction != null ? null : _loadArtifacts,
                ),
                IconButton(
                  key: const Key('close_history_button'),
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const Divider(height: 20),
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : _artifacts.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.inventory_2_outlined, size: 48, color: theme.colorScheme.outline),
                              const SizedBox(height: NomadBrand.space12),
                              Text(
                                'No build artifacts yet',
                                style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Trigger a build to generate and manage APKs here.',
                                style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.outline),
                              ),
                            ],
                          ),
                        )
                      : ListView.separated(
                          itemCount: _artifacts.length,
                          separatorBuilder: (_, __) => const SizedBox(height: NomadBrand.space8),
                          itemBuilder: (ctx, index) {
                            final art = _artifacts[index];
                            final exists = File(art.filePath).existsSync();
                            final isNewest = index == 0;

                            return Card(
                              elevation: 0,
                              color: isNewest
                                  ? theme.colorScheme.primaryContainer.withAlpha(40)
                                  : theme.colorScheme.surfaceContainerHighest.withAlpha(50),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(NomadBrand.radiusMedium),
                                side: BorderSide(
                                  color: isNewest
                                      ? theme.colorScheme.primary.withAlpha(80)
                                      : theme.colorScheme.outlineVariant,
                                ),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(NomadBrand.space12),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Icon(
                                          Icons.android_rounded,
                                          size: 20,
                                          color: isNewest ? theme.colorScheme.primary : theme.colorScheme.outline,
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            art.fileName,
                                            style: theme.textTheme.bodyMedium?.copyWith(
                                              fontWeight: FontWeight.bold,
                                              fontFamily: 'monospace',
                                            ),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        if (isNewest)
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: theme.colorScheme.primary,
                                              borderRadius: BorderRadius.circular(4),
                                            ),
                                            child: Text(
                                              'LATEST',
                                              style: TextStyle(
                                                fontSize: 10,
                                                fontWeight: FontWeight.bold,
                                                color: theme.colorScheme.onPrimary,
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    Row(
                                      children: [
                                        Text(
                                          'Size: ${art.formattedSize}',
                                          style: theme.textTheme.bodySmall,
                                        ),
                                        const SizedBox(width: 12),
                                        Text(
                                          'Built: ${_formatTimestamp(art.modifiedAt)}',
                                          style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.outline),
                                        ),
                                        const Spacer(),
                                        if (!exists)
                                          Text(
                                            'File missing',
                                            style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.error),
                                          ),
                                      ],
                                    ),
                                    const SizedBox(height: 10),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 4,
                                      children: [
                                        FilledButton.tonalIcon(
                                          key: Key('install_btn_${art.fileName}'),
                                          icon: const Icon(Icons.install_mobile_rounded, size: 16),
                                          label: const Text('Install', style: TextStyle(fontSize: 12)),
                                          style: FilledButton.styleFrom(
                                            visualDensity: VisualDensity.compact,
                                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 0),
                                          ),
                                          onPressed: _busyAction != null ? null : () => _handleInstall(art),
                                        ),
                                        FilledButton.tonalIcon(
                                          key: Key('export_btn_${art.fileName}'),
                                          icon: const Icon(Icons.file_download_outlined, size: 16),
                                          label: const Text('Export', style: TextStyle(fontSize: 12)),
                                          style: FilledButton.styleFrom(
                                            visualDensity: VisualDensity.compact,
                                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 0),
                                          ),
                                          onPressed: _busyAction != null ? null : () => _handleExport(art),
                                        ),
                                        FilledButton.tonalIcon(
                                          key: Key('share_btn_${art.fileName}'),
                                          icon: const Icon(Icons.share_outlined, size: 16),
                                          label: const Text('Share', style: TextStyle(fontSize: 12)),
                                          style: FilledButton.styleFrom(
                                            visualDensity: VisualDensity.compact,
                                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 0),
                                          ),
                                          onPressed: _busyAction != null ? null : () => _handleShare(art),
                                        ),
                                        IconButton(
                                          key: Key('delete_btn_${art.fileName}'),
                                          icon: Icon(Icons.delete_outline, size: 18, color: theme.colorScheme.error),
                                          tooltip: 'Delete artifact',
                                          visualDensity: VisualDensity.compact,
                                          padding: EdgeInsets.zero,
                                          constraints: const BoxConstraints(),
                                          onPressed: _busyAction != null ? null : () => _handleDelete(art),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }
}
