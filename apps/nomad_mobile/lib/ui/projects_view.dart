import 'package:flutter/material.dart';
import 'package:nomad_core/nomad_core.dart';
import 'package:uuid/uuid.dart';
import '../branding/nomad_brand.dart';
import '../data/templates/web_template.dart';
import '../data/templates/android_starter_template.dart';
import '../data/templates/android_template_generator.dart';
import '../portability/project_archive_service.dart';
import 'portability/import_preview_dialog.dart';

/// Displays the list of user projects and the "Create Project" dialog.
class ProjectsView extends StatefulWidget {
  final ProjectRepository repository;
  final WorkspaceRepository? workspaceRepository;
  final FileContentRepository? contentRepository;
  final ProjectArchiveService? archiveService;
  final void Function(Project)? onProjectSelected;

  const ProjectsView({
    super.key,
    required this.repository,
    this.workspaceRepository,
    this.contentRepository,
    this.archiveService,
    this.onProjectSelected,
  });

  @override
  State<ProjectsView> createState() => _ProjectsViewState();
}

class _ProjectsViewState extends State<ProjectsView> {
  List<Project> _projects = [];
  bool _isLoading = true;
  bool _isImporting = false;
  late final ProjectArchiveService _archiveService;

  @override
  void initState() {
    super.initState();
    _archiveService = widget.archiveService ??
        ProjectArchiveService(
          projectRepository: widget.repository,
          workspaceRepository: widget.workspaceRepository ??
              _ThrowingWorkspaceRepository(),
          fileContentRepository: widget.contentRepository ??
              _ThrowingFileContentRepository(),
        );
    _loadProjects();
  }

  Future<void> _loadProjects() async {
    setState(() => _isLoading = true);
    final projects = await widget.repository.getAllProjects();
    if (mounted) {
      setState(() {
        _projects = projects;
        _isLoading = false;
      });
    }
  }

  Future<void> _importArchive() async {
    if (_isImporting) return;
    if (widget.workspaceRepository == null || widget.contentRepository == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Workspace storage not initialized for import')),
      );
      return;
    }

    setState(() => _isImporting = true);
    try {
      final staged = await _archiveService.pickAndInspectArchive();
      if (staged == null || !mounted) return;

      final confirmation = await ImportPreviewDialog.show(
        context,
        inspection: staged.inspection,
      );

      if (confirmation == null) {
        _archiveService.discardStagedArchive(staged);
        return;
      }

      final imported = await _archiveService.executeImport(
        staged: staged,
        projectType: confirmation.projectType,
        projectName: confirmation.projectName,
      );

      await _loadProjects();

      if (!mounted) return;

      // C5 Explicit Open Project Dialog
      final shouldOpen = await showDialog<bool>(
        context: context,
        barrierDismissible: true,
        builder: (dialogCtx) => AlertDialog(
          key: const Key('import_success_dialog'),
          title: const Row(
            children: [
              Icon(Icons.check_circle_outline, color: Colors.green),
              SizedBox(width: 8),
              Text('Project Imported'),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Imported "${imported.name}" successfully.',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Text(
                'Type: ${imported.type == ProjectType.android ? "Android" : "Web"}',
                style: Theme.of(dialogCtx).textTheme.bodyMedium,
              ),
              const SizedBox(height: 12),
              const Text('Would you like to open this project now?'),
            ],
          ),
          actions: [
            TextButton(
              key: const Key('import_success_stay_button'),
              onPressed: () => Navigator.of(dialogCtx).pop(false),
              child: const Text('Stay on Projects'),
            ),
            FilledButton(
              key: const Key('import_success_open_project_button'),
              onPressed: () => Navigator.of(dialogCtx).pop(true),
              child: const Text('Open Project'),
            ),
          ],
        ),
      );

      if (shouldOpen == true && mounted) {
        widget.onProjectSelected?.call(imported);
      }
    } catch (e) {
      if (mounted) {
        final errorMsg = e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Import failed: $errorMsg'),
            backgroundColor: Theme.of(context).colorScheme.error,
            duration: const Duration(seconds: 4),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isImporting = false);
      }
    }
  }

  Future<void> _exportProject(Project project) async {
    if (widget.workspaceRepository == null || widget.contentRepository == null) {
      return;
    }
    try {
      final result = await _archiveService.exportProject(project);
      if (mounted && !result.cancelled) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              result.success
                  ? 'Exported "${project.name}" archive'
                  : 'Export failed: ${result.message}',
            ),
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Export error: $e'),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      }
    }
  }

  Future<void> _shareProject(Project project) async {
    if (widget.workspaceRepository == null || widget.contentRepository == null) {
      return;
    }
    try {
      await _archiveService.shareProject(project);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Share error: $e'),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      }
    }
  }

  Future<void> _createProject(
    String name,
    ProjectType type, {
    AndroidStarterTemplate? androidTemplate,
  }) async {
    final now = DateTime.now();
    final projectId = EntityId(const Uuid().v4());
    final newProject = Project(
      id: projectId,
      name: name,
      type: type,
      createdAt: now,
      updatedAt: now,
    );

    try {
      await widget.repository.saveProject(newProject);
      final workspace = widget.workspaceRepository;
      final contents = widget.contentRepository;

      if (type == ProjectType.web && workspace != null && contents != null) {
        final starters = <String, String>{
          'index.html': WebTemplate.indexHtml,
          'style.css': WebTemplate.styleCss,
          'script.js': WebTemplate.scriptJs,
        };
        for (final entry in starters.entries) {
          final node = FileNode(
            id: EntityId(const Uuid().v4()),
            projectId: projectId,
            parentId: null,
            name: entry.key,
            type: FileNodeType.file,
            createdAt: now,
            updatedAt: now,
          );
          await workspace.createNode(node);
          await contents.writeFile(projectId, node.id, entry.value);
        }
      }

      if (type == ProjectType.android && workspace != null && contents != null) {
        await _createAndroidProjectFiles(
          projectId,
          name,
          workspace,
          contents,
          now,
          template: androidTemplate ?? AndroidStarterTemplate.counter,
        );
      }
    } catch (e) {
      try {
        await widget.repository.deleteProject(projectId);
        await widget.workspaceRepository?.deleteAllNodesForProject(projectId);
        await widget.contentRepository?.deleteAllContentForProject(projectId);
      } catch (_) {}

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to create project: $e'),
            backgroundColor: Theme.of(context).colorScheme.error,
            duration: const Duration(seconds: 4),
          ),
        );
      }
      return;
    }

    await _loadProjects();
  }

  Future<void> _createAndroidProjectFiles(
    EntityId projectId,
    String projectName,
    WorkspaceRepository workspace,
    FileContentRepository contents,
    DateTime now, {
    AndroidStarterTemplate template = AndroidStarterTemplate.counter,
  }) async {
    final files = AndroidTemplateGenerator.generate(
      template: template,
      projectName: projectName,
    );

    final dirPaths = <String>{};
    for (final filePath in files.keys) {
      final parts = filePath.split('/');
      for (var i = 1; i < parts.length; i++) {
        dirPaths.add(parts.sublist(0, i).join('/'));
      }
    }

    final sortedDirs = dirPaths.toList()
      ..sort((a, b) => a.split('/').length.compareTo(b.split('/').length));

    final dirNodeIds = <String, EntityId>{};
    for (final dirPath in sortedDirs) {
      final parts = dirPath.split('/');
      final dirName = parts.last;
      final parentPath =
          parts.length > 1 ? parts.sublist(0, parts.length - 1).join('/') : null;
      final parentId = parentPath != null ? dirNodeIds[parentPath] : null;
      final node = FileNode(
        id: EntityId(const Uuid().v4()),
        projectId: projectId,
        parentId: parentId,
        name: dirName,
        type: FileNodeType.folder,
        createdAt: now,
        updatedAt: now,
      );
      await workspace.createNode(node);
      dirNodeIds[dirPath] = node.id;
    }

    for (final entry in files.entries) {
      final parts = entry.key.split('/');
      final fileName = parts.last;
      final parentPath =
          parts.length > 1 ? parts.sublist(0, parts.length - 1).join('/') : null;
      final parentId = parentPath != null ? dirNodeIds[parentPath] : null;
      final node = FileNode(
        id: EntityId(const Uuid().v4()),
        projectId: projectId,
        parentId: parentId,
        name: fileName,
        type: FileNodeType.file,
        createdAt: now,
        updatedAt: now,
      );
      await workspace.createNode(node);
      await contents.writeFile(projectId, node.id, entry.value);
    }
  }

  Future<void> _createProjectDialog() async {
    final nameController = TextEditingController();
    var selectedType = ProjectType.web;
    var selectedTemplate = AndroidStarterTemplate.counter;
    var confirmed = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(NomadBrand.radiusLarge),
              ),
              title: const Text(
                'Create Project',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              content: SizedBox(
                width: 320,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextField(
                        key: const Key('project_name_input'),
                        controller: nameController,
                        autofocus: true,
                        decoration: const InputDecoration(
                          labelText: 'Project Name',
                          hintText: 'e.g. My Website',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: NomadBrand.space16),
                      DropdownButtonFormField<ProjectType>(
                        // ignore: deprecated_member_use
                        value: selectedType,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Project Type',
                          border: OutlineInputBorder(),
                        ),
                        items: ProjectType.values.map((type) {
                          return DropdownMenuItem(
                            value: type,
                            child: Text(type == ProjectType.web
                                ? 'Web Application'
                                : 'Android App'),
                          );
                        }).toList(),
                        onChanged: (val) {
                          if (val != null) {
                            setDialogState(() {
                              selectedType = val;
                              if (val == ProjectType.web) {
                                selectedTemplate = AndroidStarterTemplate.counter;
                              }
                            });
                          }
                        },
                      ),
                      if (selectedType == ProjectType.android) ...[
                        const SizedBox(height: NomadBrand.space16),
                        DropdownButtonFormField<AndroidStarterTemplate>(
                          key: const Key('android_template_selector'),
                          // ignore: deprecated_member_use
                          value: selectedTemplate,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Starting Template',
                            border: OutlineInputBorder(),
                          ),
                          items: AndroidStarterTemplate.values.map((t) {
                            return DropdownMenuItem(
                              value: t,
                              child: Text(t.displayName),
                            );
                          }).toList(),
                          onChanged: (val) {
                            if (val != null) {
                              setDialogState(() => selectedTemplate = val);
                            }
                          },
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  key: const Key('save_project_button'),
                  onPressed: () {
                    if (nameController.text.trim().isEmpty) return;
                    confirmed = true;
                    Navigator.of(ctx).pop();
                  },
                  child: const Text('Create'),
                ),
              ],
            );
          },
        );
      },
    );

    if (!confirmed) return;
    await _createProject(
      nameController.text.trim(),
      selectedType,
      androidTemplate: selectedType == ProjectType.android
          ? selectedTemplate
          : null,
    );
  }

  Future<void> _deleteProject(EntityId id) async {
    await widget.repository.deleteProject(id);
    await widget.workspaceRepository?.deleteAllNodesForProject(id);
    await widget.contentRepository?.deleteAllContentForProject(id);
    await _loadProjects();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Projects',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            key: const Key('import_project_button'),
            tooltip: 'Import ZIP Archive',
            icon: const Icon(Icons.file_download_outlined),
            onPressed: _importArchive,
          ),
          const SizedBox(width: NomadBrand.space8),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _projects.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(NomadBrand.space32),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.folder_open_outlined,
                          size: 64,
                          color: Theme.of(context).colorScheme.outline,
                        ),
                        const SizedBox(height: NomadBrand.space16),
                        Text(
                          'No projects yet',
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: NomadBrand.space8),
                        Text(
                          'Create your first project or import a ZIP archive.',
                          textAlign: TextAlign.center,
                          style:
                              Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurfaceVariant,
                                  ),
                        ),
                        const SizedBox(height: NomadBrand.space16),
                        OutlinedButton.icon(
                          key: const Key('import_empty_state_button'),
                          onPressed: _importArchive,
                          icon: const Icon(Icons.file_download_outlined),
                          label: const Text('Import Project ZIP'),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.symmetric(
                    horizontal: NomadBrand.space16,
                    vertical: NomadBrand.space12,
                  ),
                  itemCount: _projects.length,
                  separatorBuilder: (_, __) =>
                      const SizedBox(height: NomadBrand.space8),
                  itemBuilder: (context, index) {
                    final project = _projects[index];
                    final isWeb = project.type == ProjectType.web;
                    return Card(
                      child: ListTile(
                        key: Key('project_item_${project.name}'),
                        shape: RoundedRectangleBorder(
                          borderRadius:
                              BorderRadius.circular(NomadBrand.radiusMedium),
                        ),
                        leading: CircleAvatar(
                          backgroundColor:
                              Theme.of(context).colorScheme.primaryContainer,
                          foregroundColor:
                              Theme.of(context).colorScheme.onPrimaryContainer,
                          child: Icon(isWeb ? Icons.language : Icons.android),
                        ),
                        title: Text(
                          project.name,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(
                          isWeb ? 'Type: Web' : 'Type: Android',
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            PopupMenuButton<String>(
                              key: Key('project_menu_${project.name}'),
                              tooltip: 'Project Options',
                              icon: const Icon(Icons.more_vert),
                              onSelected: (val) {
                                if (val == 'export') {
                                  _exportProject(project);
                                } else if (val == 'share') {
                                  _shareProject(project);
                                }
                              },
                              itemBuilder: (ctx) => [
                                const PopupMenuItem(
                                  value: 'export',
                                  child: Row(
                                    children: [
                                      Icon(Icons.archive_outlined, size: 18),
                                      SizedBox(width: NomadBrand.space8),
                                      Text('Export as ZIP'),
                                    ],
                                  ),
                                ),
                                const PopupMenuItem(
                                  value: 'share',
                                  child: Row(
                                    children: [
                                      Icon(Icons.share_outlined, size: 18),
                                      SizedBox(width: NomadBrand.space8),
                                      Text('Share Archive'),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            IconButton(
                              key: Key('delete_project_${project.name}'),
                              icon: const Icon(Icons.delete_outline),
                              onPressed: () => _deleteProject(project.id),
                            ),
                          ],
                        ),
                        onTap: () => widget.onProjectSelected?.call(project),
                      ),
                    );
                  },
                ),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('add_project_fab'),
        onPressed: _createProjectDialog,
        icon: const Icon(Icons.add),
        label: const Text('New Project'),
      ),
    );
  }
}

class _ThrowingWorkspaceRepository implements WorkspaceRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _ThrowingFileContentRepository implements FileContentRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
