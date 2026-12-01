import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../../../core/models/board_models.dart';
import '../../ai_assistant/ai_service.dart';

class AiAssistantSheet extends StatefulWidget {
  final String boardTextContext;
  final Future<Uint8List?> Function() captureSnapshot;
  final void Function(BoardElement element) onInsertToBoard;

  const AiAssistantSheet({
    super.key,
    required this.boardTextContext,
    required this.captureSnapshot,
    required this.onInsertToBoard,
  });

  @override
  State<AiAssistantSheet> createState() => _AiAssistantSheetState();
}

class _AiAssistantSheetState extends State<AiAssistantSheet> {
  final _promptController = TextEditingController();
  final _uuid = const Uuid();
  bool _loading = false;
  String _response = '';

  Future<void> _runAi(String prompt, {bool includeImage = true}) async {
    setState(() {
      _loading = true;
      _response = '';
    });
    final snap = includeImage ? await widget.captureSnapshot() : null;
    final answer = await AiService.askBoardAssistant(
      prompt: prompt,
      boardTextContext: widget.boardTextContext,
      boardSnapshotPng: snap,
    );
    if (mounted) {
      setState(() {
        _loading = false;
        _response = answer;
      });
    }
  }

  void _insertResponseAsText() {
    if (_response.trim().isEmpty) return;
    widget.onInsertToBoard(
      TextElement(
        id: _uuid.v4(),
        text: _response.trim(),
        position: const Offset(140, 140),
        size: const Size(420, 220),
        fontSize: 16,
        isRtl: true,
        createdAtMs: DateTime.now().millisecondsSinceEpoch,
      ),
    );
    Navigator.pop(context);
  }

  @override
  void dispose() {
    _promptController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final quickPrompts = [
      ('شرح المحتوى', 'اشرح محتوى هذه السبورة بأسلوب واضح ومبسط مع أمثلة.'),
      ('حل المسألة خطوة بخطوة', 'حل المسألة الرياضية الموجودة على السبورة خطوة بخطوة.'),
      ('تلخيص الملاحظات', 'لخص الملاحظات الموجودة على السبورة في نقاط مركزة.'),
      ('إنشاء اختبار قصير', 'أنشئ 5 أسئلة اختيار من متعدد مع الإجابات من محتوى السبورة.'),
      ('تصحيح لغوي', 'صحح الأخطاء الإملائية والنحوية في نصوص السبورة.'),
      ('خريطة ذهنية', 'حوّل أفكار السبورة إلى خريطة ذهنية منظمة بعناوين رئيسية وفرعية.'),
    ];

    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.auto_awesome, color: Color(0xFF2563EB)),
              const SizedBox(width: 8),
              const Text('المساعد الذكي AI للسبورة',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const Spacer(),
              IconButton(
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: quickPrompts
                .map((item) => ActionChip(
                      label: Text(item.$1),
                      onPressed: _loading ? null : () => _runAi(item.$2),
                    ))
                .toList(),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _promptController,
                  decoration: const InputDecoration(
                    hintText: 'اسأل المساعد الذكي عن السبورة أو اطلب رسماً/شرحاً...',
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: _loading
                    ? null
                    : () {
                        if (_promptController.text.trim().isNotEmpty) {
                          _runAi(_promptController.text.trim());
                        }
                      },
                child: const Icon(Icons.send),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_response.isNotEmpty) ...[
            Container(
              constraints: const BoxConstraints(maxHeight: 240),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHighest.withOpacity(0.5),
                borderRadius: BorderRadius.circular(12),
              ),
              child: SingleChildScrollView(child: SelectableText(_response)),
            ),
            const SizedBox(height: 10),
            FilledButton.icon(
              onPressed: _insertResponseAsText,
              icon: const Icon(Icons.add_box_outlined),
              label: const Text('إدراج النتيجة على السبورة'),
            ),
          ],
        ],
      ),
    );
  }
}
