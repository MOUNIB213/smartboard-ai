import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/models/board_models.dart';
import '../../core/storage/database_service.dart';
import '../settings/settings_screen.dart';
import '../whiteboard/widgets/whiteboard_screen.dart';

class ProjectsScreen extends StatefulWidget {
  const ProjectsScreen({super.key});

  @override
  State<ProjectsScreen> createState() => _ProjectsScreenState();
}

class _ProjectsScreenState extends State<ProjectsScreen> {
  final _uuid = const Uuid();
  final _searchCtrl = TextEditingController();
  List<BoardProject> _projects = [];
  List<BoardFolder> _folders = [];
  String? _selectedFolderId;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final folders = await DatabaseService.instance.getFolders();
    final projects = await DatabaseService.instance.getProjects(
      query: _searchCtrl.text,
      folderId: _selectedFolderId,
    );
    if (mounted) {
      setState(() {
        _folders = folders;
        _projects = projects;
        _loading = false;
      });
    }
  }

  Future<void> _createNewBoard({
    required String title,
    BackgroundType bg = BackgroundType.grid,
    List<BoardElement> initialElements = const [],
  }) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final project = BoardProject(
      id: _uuid.v4(),
      title: title,
      folderId: _selectedFolderId,
      pages: [
        BoardPage(
          id: _uuid.v4(),
          title: 'صفحة 1',
          backgroundType: bg,
          elements: initialElements,
        ),
      ],
      createdAtMs: now,
      updatedAtMs: now,
    );
    await DatabaseService.instance.saveProject(project);
    await _loadData();
    if (mounted) {
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => WhiteboardScreen(project: project)),
      );
      _loadData();
    }
  }

  void _showTemplatesDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('اختر قالباً جاهزاً'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.crop_square),
              title: const Text('سبورة بيضاء فارغة'),
              onTap: () {
                Navigator.pop(ctx);
                _createNewBoard(title: 'سبورة جديدة', bg: BackgroundType.white);
              },
            ),
            ListTile(
              leading: const Icon(Icons.grid_4x4),
              title: const Text('سبورة رياضيات ورسوم بيانية'),
              onTap: () {
                Navigator.pop(ctx);
                _createNewBoard(
                  title: 'درس رياضيات',
                  bg: BackgroundType.engineering,
                  initialElements: [
                    ShapeElement(
                      id: _uuid.v4(),
                      shapeType: ShapeType.coordinateAxes,
                      start: const Offset(150, 120),
                      end: const Offset(550, 480),
                      strokeColorValue: 0xFF0F172A,
                    ),
                  ],
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.account_tree),
              title: const Text('خريطة ذهنية جاهزة'),
              onTap: () {
                Navigator.pop(ctx);
                final rootId = _uuid.v4();
                _createNewBoard(
                  title: 'خريطة ذهنية',
                  bg: BackgroundType.dotted,
                  initialElements: [
                    MindMapNodeElement(
                      id: rootId,
                      text: 'الموضوع الرئيسي',
                      position: const Offset(300, 220),
                    ),
                    MindMapNodeElement(
                      id: _uuid.v4(),
                      text: 'المحور الأول',
                      position: const Offset(100, 140),
                      colorValue: 0xFF16A34A,
                      parentId: rootId,
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.t('app_title')),
        actions: [
          IconButton(
            icon: const Icon(Icons.restore),
            tooltip: 'استعادة نسخة احتياطية .sbai',
            onPressed: () async {
              final res = await FilePicker.platform.pickFiles(type: FileType.any);
              if (res != null && res.files.single.path != null) {
                await DatabaseService.instance
                    .importProjectBackup(File(res.files.single.path!));
                _loadData();
              }
            },
          ),
          IconButton(
            icon: const Icon(Icons.settings),
            tooltip: l10n.t('settings'),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const SettingsScreen()),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchCtrl,
                    decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.search),
                      hintText: l10n.t('search_boards'),
                    ),
                    onChanged: (_) => _loadData(),
                  ),
                ),
                const SizedBox(width: 10),
                OutlinedButton.icon(
                  onPressed: _showTemplatesDialog,
                  icon: const Icon(Icons.dashboard_customize),
                  label: Text(l10n.t('templates')),
                ),
              ],
            ),
          ),
          if (_folders.isNotEmpty)
            SizedBox(
              height: 44,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  FilterChip(
                    label: const Text('الكل'),
                    selected: _selectedFolderId == null,
                    onSelected: (_) {
                      setState(() => _selectedFolderId = null);
                      _loadData();
                    },
                  ),
                  const SizedBox(width: 8),
                  ..._folders.map((f) => Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: FilterChip(
                          label: Text(f.name),
                          selected: _selectedFolderId == f.id,
                          onSelected: (_) {
                            setState(() => _selectedFolderId = f.id);
                            _loadData();
                          },
                        ),
                      )),
                ],
              ),
            ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _projects.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.draw_outlined, size: 72, color: Colors.grey),
                            const SizedBox(height: 12),
                            const Text('لا توجد سبورات بعد. أنشئ أول سبورة ذكية!'),
                            const SizedBox(height: 16),
                            FilledButton.icon(
                              onPressed: () => _createNewBoard(title: 'سبورتي الأولى'),
                              icon: const Icon(Icons.add),
                              label: Text(l10n.t('new_board')),
                            ),
                          ],
                        ),
                      )
                    : GridView.builder(
                        padding: const EdgeInsets.all(16),
                        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: 280,
                          childAspectRatio: 1.25,
                          crossAxisSpacing: 14,
                          mainAxisSpacing: 14,
                        ),
                        itemCount: _projects.length,
                        itemBuilder: (ctx, idx) {
                          final proj = _projects[idx];
                          return Card(
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              onTap: () async {
                                await Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                      builder: (_) => WhiteboardScreen(project: proj)),
                                );
                                _loadData();
                              },
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        const Icon(Icons.space_dashboard, color: Color(0xFF2563EB)),
                                        const Spacer(),
                                        IconButton(
                                          icon: const Icon(Icons.delete_outline, size: 20),
                                          onPressed: () async {
                                            await DatabaseService.instance.deleteProject(proj.id);
                                            _loadData();
                                          },
                                        ),
                                      ],
                                    ),
                                    const Spacer(),
                                    Text(
                                      proj.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                          fontSize: 16, fontWeight: FontWeight.bold),
                                    ),
                                    const SizedBox(height: 4),
                                    Text('${proj.pages.length} صفحات',
                                        style: Theme.of(context).textTheme.bodySmall),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _createNewBoard(title: 'سبورة ${_projects.length + 1}'),
        icon: const Icon(Icons.add),
        label: Text(l10n.t('new_board')),
      ),
    );
  }
}
