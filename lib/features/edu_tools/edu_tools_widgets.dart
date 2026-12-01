import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';

class RandomWheelDialog extends StatefulWidget {
  const RandomWheelDialog({super.key});

  @override
  State<RandomWheelDialog> createState() => _RandomWheelDialogState();
}

class _RandomWheelDialogState extends State<RandomWheelDialog>
    with SingleTickerProviderStateMixin {
  final _controller = TextEditingController(text: 'أحمد\nسارة\nخالد\nمريم\nيوسف\nليلى');
  late AnimationController _anim;
  double _currentAngle = 0;
  double _targetAngle = 0;
  String? _winner;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    )..addListener(() {
        setState(() {});
      });
  }

  List<String> get _items => _controller.text
      .split('\n')
      .map((e) => e.trim())
      .where((e) => e.isNotEmpty)
      .toList();

  void _spin() {
    final items = _items;
    if (items.isEmpty) return;
    final rng = math.Random();
    _currentAngle = _targetAngle % (2 * math.pi);
    final extra = 4 * 2 * math.pi + rng.nextDouble() * 2 * math.pi;
    _targetAngle = _currentAngle + extra;
    _anim.reset();
    _anim.forward().then((_) {
      final slice = 2 * math.pi / items.length;
      final norm = (2 * math.pi - (_targetAngle % (2 * math.pi))) % (2 * math.pi);
      final idx = (norm / slice).floor() % items.length;
      setState(() => _winner = items[idx]);
    });
  }

  @override
  void dispose() {
    _anim.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    final t = Curves.easeOutCubic.transform(_anim.value);
    final angle = _currentAngle + (_targetAngle - _currentAngle) * t;

    return AlertDialog(
      title: const Text('عجلة الاختيار العشوائي'),
      content: SizedBox(
        width: 360,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 220,
                height: 220,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Transform.rotate(
                      angle: angle,
                      child: CustomPaint(
                        size: const Size(210, 210),
                        painter: _WheelPainter(items),
                      ),
                    ),
                    const Positioned(
                      top: 0,
                      child: Icon(Icons.arrow_drop_down, size: 36, color: Colors.red),
                    ),
                  ],
                ),
              ),
              if (_winner != null) ...[
                const SizedBox(height: 8),
                Chip(
                  label: Text('الفائز: $_winner',
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                  backgroundColor: Colors.amber.shade100,
                ),
              ],
              const SizedBox(height: 12),
              TextField(
                controller: _controller,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'الأسماء أو الخيارات (سطر لكل خيار)',
                ),
                onChanged: (_) => setState(() {}),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('إغلاق')),
        FilledButton.icon(
          onPressed: _spin,
          icon: const Icon(Icons.casino),
          label: const Text('تدوير العجلة'),
        ),
      ],
    );
  }
}

class _WheelPainter extends CustomPainter {
  final List<String> items;
  _WheelPainter(this.items);

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;
    if (items.isEmpty) return;

    const palette = [
      Color(0xFF2563EB),
      Color(0xFF16A34A),
      Color(0xFFD97706),
      Color(0xFF9333EA),
      Color(0xFFDC2626),
      Color(0xFF0EA5E9),
    ];

    final slice = 2 * math.pi / items.length;
    for (int i = 0; i < items.length; i++) {
      final start = i * slice - math.pi / 2;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        start,
        slice,
        true,
        Paint()..color = palette[i % palette.length],
      );
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(start + slice / 2);
      final tp = TextPainter(
        text: TextSpan(
          text: items[i],
          style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
        ),
        textDirection: TextDirection.rtl,
      )..layout(maxWidth: radius * 0.65);
      tp.paint(canvas, Offset(radius * 0.28, -tp.height / 2));
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _WheelPainter oldDelegate) => true;
}

class FloatingTimerWidget extends StatefulWidget {
  final VoidCallback onClose;
  const FloatingTimerWidget({super.key, required this.onClose});

  @override
  State<FloatingTimerWidget> createState() => _FloatingTimerWidgetState();
}

class _FloatingTimerWidgetState extends State<FloatingTimerWidget> {
  int _seconds = 300;
  int _counter = 0;
  bool _running = false;
  Timer? _timer;

  void _toggle() {
    if (_running) {
      _timer?.cancel();
      setState(() => _running = false);
    } else {
      setState(() => _running = true);
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (_seconds > 0) {
          setState(() => _seconds--);
        } else {
          _timer?.cancel();
          setState(() => _running = false);
        }
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mins = (_seconds ~/ 60).toString().padLeft(2, '0');
    final secs = (_seconds % 60).toString().padLeft(2, '0');
    final now = TimeOfDay.now();

    return Material(
      elevation: 6,
      borderRadius: BorderRadius.circular(16),
      color: Theme.of(context).colorScheme.surface,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('$mins:$secs',
                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                Text('الساعة: ${now.format(context)} | العداد: $_counter',
                    style: const TextStyle(fontSize: 11)),
              ],
            ),
            const SizedBox(width: 10),
            IconButton(
              icon: Icon(_running ? Icons.pause : Icons.play_arrow),
              onPressed: _toggle,
              tooltip: 'تشغيل / إيقاف المؤقت',
            ),
            IconButton(
              icon: const Icon(Icons.add_circle_outline),
              onPressed: () => setState(() => _counter++),
              tooltip: 'زيادة العداد',
            ),
            IconButton(
              icon: const Icon(Icons.refresh),
              onPressed: () => setState(() {
                _seconds = 300;
                _counter = 0;
              }),
            ),
            IconButton(
              icon: const Icon(Icons.close, size: 18),
              onPressed: widget.onClose,
            ),
          ],
        ),
      ),
    );
  }
}
