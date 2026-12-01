import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/native/android_native_bridge.dart';
import '../ai_assistant/ai_service.dart';

final appThemeModeProvider = StateProvider<ThemeMode>((ref) => ThemeMode.system);
final appLocaleProvider = StateProvider<Locale>((ref) => const Locale('ar'));

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final _apiKeyCtrl = TextEditingController();
  final _modelCtrl = TextEditingController();
  final _baseUrlCtrl = TextEditingController();
  AiProvider _provider = AiProvider.gemini;
  DeviceCapabilities _caps = const DeviceCapabilities();
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final cfg = await AiService.loadConfig();
    final caps = await AndroidNativeBridge.getDeviceCapabilities();
    if (!mounted) return;
    setState(() {
      _provider = cfg.provider;
      _apiKeyCtrl.text = cfg.apiKey;
      _modelCtrl.text = cfg.model;
      _baseUrlCtrl.text = cfg.customBaseUrl;
      _caps = caps;
      _loading = false;
    });
  }

  Future<void> _saveAi() async {
    await AiService.saveConfig(
      AiConfig(
        provider: _provider,
        model: _modelCtrl.text.trim(),
        apiKey: _apiKeyCtrl.text.trim(),
        customBaseUrl: _baseUrlCtrl.text.trim(),
      ),
    );
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم حفظ إعدادات الذكاء الاصطناعي بأمان')),
      );
    }
  }

  @override
  void dispose() {
    _apiKeyCtrl.dispose();
    _modelCtrl.dispose();
    _baseUrlCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final themeMode = ref.watch(appThemeModeProvider);
    final locale = ref.watch(appLocaleProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('الإعدادات')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('المظهر واللغة',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 12),
                        DropdownButtonFormField<ThemeMode>(
                          value: themeMode,
                          decoration: const InputDecoration(labelText: 'السمة (Theme)'),
                          items: const [
                            DropdownMenuItem(value: ThemeMode.system, child: Text('تلقائي (حسب النظام)')),
                            DropdownMenuItem(value: ThemeMode.light, child: Text('الوضع الفاتح')),
                            DropdownMenuItem(value: ThemeMode.dark, child: Text('الوضع الداكن')),
                          ],
                          onChanged: (v) {
                            if (v != null) ref.read(appThemeModeProvider.notifier).state = v;
                          },
                        ),
                        const SizedBox(height: 12),
                        DropdownButtonFormField<String>(
                          value: locale.languageCode,
                          decoration: const InputDecoration(labelText: 'اللغة (Language)'),
                          items: const [
                            DropdownMenuItem(value: 'ar', child: Text('العربية (RTL)')),
                            DropdownMenuItem(value: 'en', child: Text('English (LTR)')),
                            DropdownMenuItem(value: 'fr', child: Text('Français (LTR)')),
                          ],
                          onChanged: (v) {
                            if (v != null) ref.read(appLocaleProvider.notifier).state = Locale(v);
                          },
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('إعدادات الذكاء الاصطناعي API',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 12),
                        DropdownButtonFormField<AiProvider>(
                          value: _provider,
                          decoration: const InputDecoration(labelText: 'مزود الذكاء الاصطناعي'),
                          items: const [
                            DropdownMenuItem(value: AiProvider.gemini, child: Text('Google Gemini')),
                            DropdownMenuItem(value: AiProvider.openai, child: Text('OpenAI')),
                            DropdownMenuItem(value: AiProvider.anthropic, child: Text('Anthropic Claude')),
                            DropdownMenuItem(value: AiProvider.custom, child: Text('مزود متوافق مع OpenAI')),
                          ],
                          onChanged: (v) {
                            if (v != null) {
                              setState(() {
                                _provider = v;
                                if (v == AiProvider.gemini) _modelCtrl.text = 'gemini-2.5-flash';
                                if (v == AiProvider.openai) _modelCtrl.text = 'gpt-4o';
                                if (v == AiProvider.anthropic) _modelCtrl.text = 'claude-3-5-sonnet-latest';
                              });
                            }
                          },
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _modelCtrl,
                          decoration: const InputDecoration(labelText: 'اسم النموذج (Model)'),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _apiKeyCtrl,
                          obscureText: true,
                          decoration: const InputDecoration(labelText: 'مفتاح API (يُحفظ مشفراً)'),
                        ),
                        if (_provider == AiProvider.custom) ...[
                          const SizedBox(height: 12),
                          TextField(
                            controller: _baseUrlCtrl,
                            decoration: const InputDecoration(labelText: 'Base URL'),
                          ),
                        ],
                        const SizedBox(height: 14),
                        FilledButton.icon(
                          onPressed: _saveAi,
                          icon: const Icon(Icons.save),
                          label: const Text('حفظ إعدادات AI'),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.devices),
                    title: Text('${_caps.manufacturer} ${_caps.model} (Android SDK ${_caps.sdkInt})'),
                    subtitle: Text(
                      'القلم الذكي: ${_caps.supportsStylusHint ? "مدعوم" : "لمس قياسي"} | '
                      'تسجيل الشاشة: ${_caps.supportsMediaProjection ? "متاح" : "غير متاح"}',
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
