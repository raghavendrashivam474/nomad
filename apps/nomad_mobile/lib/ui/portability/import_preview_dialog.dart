import 'package:flutter/material.dart';
import 'package:nomad_core/nomad_core.dart';
import '../../branding/nomad_brand.dart';
import '../../portability/archive_inspection_result.dart';

/// Result from the import preview dialog upon confirmation.
class ImportConfirmation {
  final String projectName;
  final ProjectType projectType;

  const ImportConfirmation({
    required this.projectName,
    required this.projectType,
  });
}

/// Dialog displaying pre-extraction archive inspection details, security
/// warnings, file counts, and allows project type / name customization.
class ImportPreviewDialog extends StatefulWidget {
  final ArchiveInspectionResult inspection;

  const ImportPreviewDialog({
    super.key,
    required this.inspection,
  });

  /// Displays the modal inspection dialog and returns the confirmed import options,
  /// or null if cancelled.
  static Future<ImportConfirmation?> show(
    BuildContext context, {
    required ArchiveInspectionResult inspection,
  }) {
    return showDialog<ImportConfirmation>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => ImportPreviewDialog(inspection: inspection),
    );
  }

  @override
  State<ImportPreviewDialog> createState() => _ImportPreviewDialogState();
}

class _ImportPreviewDialogState extends State<ImportPreviewDialog> {
  late final TextEditingController _nameController;
  late ProjectType _selectedType;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(
      text: widget.inspection.suggestedName,
    );
    _selectedType = widget.inspection.detectedType ?? ProjectType.web;
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final inspection = widget.inspection;
    final hasSecurityError = inspection.securityError != null;
    final isNomadTypeA = inspection.isNomadArchive;

    return AlertDialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(NomadBrand.radiusLarge),
      ),
      titlePadding: const EdgeInsets.fromLTRB(
        NomadBrand.space24,
        NomadBrand.space24,
        NomadBrand.space24,
        NomadBrand.space8,
      ),
      contentPadding: const EdgeInsets.symmetric(
        horizontal: NomadBrand.space24,
        vertical: NomadBrand.space8,
      ),
      actionsPadding: const EdgeInsets.fromLTRB(
        NomadBrand.space24,
        NomadBrand.space8,
        NomadBrand.space24,
        NomadBrand.space24,
      ),
      title: Row(
        children: [
          Icon(
            hasSecurityError
                ? Icons.gpp_bad_rounded
                : isNomadTypeA
                    ? Icons.folder_zip_rounded
                    : Icons.archive_outlined,
            color: hasSecurityError
                ? theme.colorScheme.error
                : theme.colorScheme.primary,
          ),
          const SizedBox(width: NomadBrand.space12),
          Expanded(
            child: Text(
              hasSecurityError ? 'Archive Security Error' : 'Import Project',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 380,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (hasSecurityError) ...[
                Container(
                  padding: const EdgeInsets.all(NomadBrand.space12),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.errorContainer,
                    borderRadius: BorderRadius.circular(NomadBrand.radiusMedium),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.error_outline_rounded,
                        color: theme.colorScheme.onErrorContainer,
                        size: 20,
                      ),
                      const SizedBox(width: NomadBrand.space8),
                      Expanded(
                        child: Text(
                          inspection.securityError!,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onErrorContainer,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: NomadBrand.space16),
                Text(
                  'This archive cannot be imported because it violates Nomad sandbox security policies.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ] else ...[
                // Project Name Input
                TextField(
                  key: const Key('import_project_name_input'),
                  controller: _nameController,
                  decoration: const InputDecoration(
                    labelText: 'Project Name',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.drive_file_rename_outline),
                  ),
                ),
                const SizedBox(height: NomadBrand.space16),

                // Project Type Selector (disabled if Type A with manifest)
                if (isNomadTypeA)
                  InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'Project Type',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.category_outlined),
                      helperText: 'Verified Nomad Project metadata descriptor',
                    ),
                    child: Text(
                      _selectedType == ProjectType.web
                          ? 'Web Application'
                          : 'Android Application',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  )
                else
                  DropdownButtonFormField<ProjectType>(
                    key: const Key('import_project_type_dropdown'),
                    // ignore: deprecated_member_use
                    value: _selectedType,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: 'Project Type',
                      border: const OutlineInputBorder(),
                      prefixIcon: const Icon(Icons.category_outlined),
                      helperText: inspection.isAmbiguous
                          ? 'Archive structure is ambiguous. Select target type.'
                          : 'Inferred from files in archive.',
                    ),
                    items: ProjectType.values.map((type) {
                      return DropdownMenuItem(
                        value: type,
                        child: Text(
                          type == ProjectType.web
                              ? 'Web Application'
                              : 'Android Application',
                        ),
                      );
                    }).toList(),
                    onChanged: (val) {
                      if (val != null) {
                        setState(() => _selectedType = val);
                      }
                    },
                  ),
                const SizedBox(height: NomadBrand.space16),

                // Inspection Summary Card
                Container(
                  padding: const EdgeInsets.all(NomadBrand.space12),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surfaceContainerHighest.withAlpha(120),
                    borderRadius: BorderRadius.circular(NomadBrand.radiusMedium),
                  ),
                  child: Column(
                    children: [
                      _buildSummaryRow(
                        context,
                        icon: Icons.description_outlined,
                        label: 'Total Files',
                        value: '${inspection.fileCount}',
                      ),
                      const Divider(height: NomadBrand.space12),
                      _buildSummaryRow(
                        context,
                        icon: Icons.data_usage_rounded,
                        label: 'Uncompressed Size',
                        value: inspection.formattedSize,
                      ),
                      const Divider(height: NomadBrand.space12),
                      _buildSummaryRow(
                        context,
                        icon: Icons.account_tree_outlined,
                        label: 'Archive Format',
                        value: isNomadTypeA
                            ? 'Nomad Format (Type A)'
                            : 'Generic ZIP (Type B)',
                      ),
                      if (inspection.rootPrefix.isNotEmpty) ...[
                        const Divider(height: NomadBrand.space12),
                        _buildSummaryRow(
                          context,
                          icon: Icons.folder_open_rounded,
                          label: 'Root Folder',
                          value: inspection.rootPrefix,
                        ),
                      ],
                    ],
                  ),
                ),

                // Sensitive File Warnings
                if (inspection.warnings.isNotEmpty) ...[
                  const SizedBox(height: NomadBrand.space16),
                  Container(
                    padding: const EdgeInsets.all(NomadBrand.space12),
                    decoration: BoxDecoration(
                      color: Colors.amber.withAlpha(30),
                      border: Border.all(color: Colors.amber.shade700.withAlpha(100)),
                      borderRadius: BorderRadius.circular(NomadBrand.radiusMedium),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.warning_amber_rounded,
                              color: Colors.amber.shade800,
                              size: 18,
                            ),
                            const SizedBox(width: NomadBrand.space8),
                            Expanded(
                              child: Text(
                                'Sensitive Files Detected',
                                style: theme.textTheme.labelLarge?.copyWith(
                                  color: Colors.amber.shade900,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: NomadBrand.space4),
                        ...inspection.warnings.map(
                          (warning) => Padding(
                            padding: const EdgeInsets.only(top: NomadBrand.space4),
                            child: Text(
                              '• $warning',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: Colors.amber.shade900,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          key: const Key('import_dialog_cancel_button'),
          onPressed: () => Navigator.of(context).pop(null),
          child: const Text('Cancel'),
        ),
        if (!hasSecurityError)
          FilledButton(
            key: const Key('import_dialog_confirm_button'),
            onPressed: () {
              final name = _nameController.text.trim();
              if (name.isEmpty) return;

              Navigator.of(context).pop(
                ImportConfirmation(
                  projectName: name,
                  projectType: _selectedType,
                ),
              );
            },
            child: const Text('Import Project'),
          ),
      ],
    );
  }

  Widget _buildSummaryRow(
    BuildContext context, {
    required IconData icon,
    required String label,
    required String value,
  }) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Icon(icon, size: 16, color: theme.colorScheme.onSurfaceVariant),
        const SizedBox(width: NomadBrand.space8),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        const SizedBox(width: NomadBrand.space8),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.end,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}
