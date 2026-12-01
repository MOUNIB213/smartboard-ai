import 'package:flutter/material.dart';

class AppLocalizations {
  final Locale locale;

  AppLocalizations(this.locale);

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations) ??
        AppLocalizations(const Locale('ar'));
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  static const List<Locale> supportedLocales = [
    Locale('ar'),
    Locale('en'),
    Locale('fr'),
  ];

  bool get isRtl => locale.languageCode == 'ar';

  static final Map<String, Map<String, String>> _strings = {
    'ar': {
      'app_title': 'SmartBoard AI',
      'projects': 'السبورات والمشاريع',
      'new_board': 'سبورة جديدة',
      'templates': 'القوالب الجاهزة',
      'folders': 'المجلدات',
      'search_boards': 'ابحث في السبورات...',
      'settings': 'الإعدادات',
      'ai_assistant': 'المساعد الذكي AI',
      'presentation_mode': 'وضع العرض التقديمي',
      'export': 'تصدير',
      'import': 'استيراد ملفات',
      'share': 'مشاركة وتعاون',
      'undo': 'تراجع',
      'redo': 'إعادة',
      'select': 'تحديد',
      'pen': 'قلم',
      'eraser': 'ممحاة',
      'shapes': 'أشكال هندسية',
      'text': 'نص ومعادلات',
      'tools': 'أدوات تعليمية',
      'record': 'تسجيل',
      'pages': 'الصفحات',
      'add_page': 'إضافة صفحة',
      'backgrounds': 'الخلفيات',
      'history': 'السجل الزمني',
      'palm_rejection': 'منع راحة اليد',
      'dark_mode': 'الوضع الداكن',
      'language': 'اللغة',
      'api_settings': 'إعدادات الذكاء الاصطناعي API',
      'save': 'حفظ',
      'cancel': 'إلغاء',
      'delete': 'حذف',
      'lock': 'قفل',
      'unlock': 'إلغاء القفل',
      'group': 'تجميع',
      'ungroup': 'فك التجميع',
      'copy': 'نسخ',
      'paste': 'لصق',
      'bring_front': 'إحضار للأمام',
      'send_back': 'إرسال للخلف',
      'ruler': 'مسطرة',
      'protractor': 'منقلة',
      'compass': 'فرجار',
      'laser': 'مؤشر ليزر',
      'spotlight': 'تسليط الضوء',
      'curtain': 'ستارة رقمية',
      'timer': 'مؤقت',
      'function_plot': 'رسم دالة',
      'random_wheel': 'عجلة الاختيار',
      'mind_map': 'خريطة ذهنية',
      'flashcards': 'بطاقات تعليمية',
      'ocr': 'استخراج النص OCR',
    },
    'en': {
      'app_title': 'SmartBoard AI',
      'projects': 'Boards & Projects',
      'new_board': 'New Board',
      'templates': 'Templates',
      'folders': 'Folders',
      'search_boards': 'Search boards...',
      'settings': 'Settings',
      'ai_assistant': 'AI Assistant',
      'presentation_mode': 'Presentation Mode',
      'export': 'Export',
      'import': 'Import Files',
      'share': 'Share & Collaborate',
      'undo': 'Undo',
      'redo': 'Redo',
      'select': 'Select',
      'pen': 'Pen',
      'eraser': 'Eraser',
      'shapes': 'Geometry',
      'text': 'Text & Math',
      'tools': 'Edu Tools',
      'record': 'Record',
      'pages': 'Pages',
      'add_page': 'Add Page',
      'backgrounds': 'Backgrounds',
      'history': 'Version History',
      'palm_rejection': 'Palm Rejection',
      'dark_mode': 'Dark Mode',
      'language': 'Language',
      'api_settings': 'AI API Settings',
      'save': 'Save',
      'cancel': 'Cancel',
      'delete': 'Delete',
      'lock': 'Lock',
      'unlock': 'Unlock',
      'group': 'Group',
      'ungroup': 'Ungroup',
      'copy': 'Copy',
      'paste': 'Paste',
      'bring_front': 'Bring to Front',
      'send_back': 'Send to Back',
      'ruler': 'Ruler',
      'protractor': 'Protractor',
      'compass': 'Compass',
      'laser': 'Laser Pointer',
      'spotlight': 'Spotlight',
      'curtain': 'Digital Curtain',
      'timer': 'Timer',
      'function_plot': 'Function Plotter',
      'random_wheel': 'Random Wheel',
      'mind_map': 'Mind Map',
      'flashcards': 'Flashcards',
      'ocr': 'Extract Text (OCR)',
    },
    'fr': {
      'app_title': 'SmartBoard AI',
      'projects': 'Tableaux et Projets',
      'new_board': 'Nouveau Tableau',
      'templates': 'Modèles',
      'folders': 'Dossiers',
      'search_boards': 'Rechercher des tableaux...',
      'settings': 'Paramètres',
      'ai_assistant': 'Assistant IA',
      'presentation_mode': 'Mode Présentation',
      'export': 'Exporter',
      'import': 'Importer',
      'share': 'Partager',
      'undo': 'Annuler',
      'redo': 'Rétablir',
      'select': 'Sélectionner',
      'pen': 'Stylo',
      'eraser': 'Gomme',
      'shapes': 'Géométrie',
      'text': 'Texte & Maths',
      'tools': 'Outils Éducatifs',
      'record': 'Enregistrer',
      'pages': 'Pages',
      'add_page': 'Ajouter Page',
      'backgrounds': 'Arrière-plans',
      'history': 'Historique',
      'palm_rejection': 'Rejet de paume',
      'dark_mode': 'Mode Sombre',
      'language': 'Langue',
      'api_settings': 'Paramètres API IA',
      'save': 'Enregistrer',
      'cancel': 'Annuler',
      'delete': 'Supprimer',
      'lock': 'Verrouiller',
      'unlock': 'Déverrouiller',
      'group': 'Grouper',
      'ungroup': 'Dégrouper',
      'copy': 'Copier',
      'paste': 'Coller',
      'bring_front': 'Mettre au premier plan',
      'send_back': 'Mettre en arrière-plan',
      'ruler': 'Règle',
      'protractor': 'Rapporteur',
      'compass': 'Compas',
      'laser': 'Pointeur Laser',
      'spotlight': 'Projecteur',
      'curtain': 'Rideau Numérique',
      'timer': 'Minuteur',
      'function_plot': 'Grapheur',
      'random_wheel': 'Roue Aléatoire',
      'mind_map': 'Carte Mentale',
      'flashcards': 'Fiches Mémo',
      'ocr': 'Extraire Texte (OCR)',
    },
  };

  String t(String key) {
    return _strings[locale.languageCode]?[key] ??
        _strings['en']?[key] ??
        key;
  }
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) =>
      ['ar', 'en', 'fr'].contains(locale.languageCode);

  @override
  Future<AppLocalizations> load(Locale locale) async =>
      AppLocalizations(locale);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}
