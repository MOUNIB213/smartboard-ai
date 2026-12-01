# SmartBoard AI – السبورة الرقمية الذكية الشاملة

تطبيق سبورة رقمية ذكية وتفاعلية متكامل مبني بـ **Flutter + Kotlin** لنظام Android (13 وما بعده) والأجهزة اللوحية والحواسيب، مع ملف **GitHub Actions** جاهز لبناء التطبيق وتحويله إلى ملف **APK** تلقائياً.

## كيفية بناء ملف APK عبر GitHub Actions

1. أنشئ مستودعاً جديداً على GitHub وارفع إليه محتويات مجلد `smartboard_ai`.
2. بمجرد الرفع (`git push`) إلى فرع `main` أو `master`، أو تشغيله يدوياً من تبويب **Actions -> Build SmartBoard AI APK -> Run workflow**:
   - سيتم تثبيت Java 17 وFlutter تلقائياً.
   - سيتم تشغيل `flutter analyze` و`flutter test`.
   - سيتم بناء ملفات `app-release.apk` (الشامل) وملفات `split-per-abi`.
3. حمّل ملف الـ APK مباشرة من قسم **Artifacts** في صفحة الـ Workflow على GitHub.
