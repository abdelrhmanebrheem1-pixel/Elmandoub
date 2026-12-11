# المندوب – Marketplace

منصة متاجر وطلبات تعمل على Cloudflare Workers وCloudflare D1، بواجهة عربية.

## المتطلبات
- Node.js 22.13 أو أحدث.
- Cloudflare account مع صلاحيات Workers وD1.
- قاعدة D1 مربوطة بالـ Worker تحت binding باسم `DB`.
- الأصول الثابتة من مجلد `public` مربوطة تحت binding باسم `ASSETS`.

## الاختبارات
```bash
npm install
npm test
```

تشغّل الاختبارات الموجودة للتطبيق والترحيل.

## إعداد أسرار تسجيل دخول الإدارة
يحتاج Worker إلى السرّين التاليين، ويجب ضبطهما في إعدادات Worker نفسه على Cloudflare:
- `ADMIN_USERNAME`
- `ADMIN_PASSWORD`

لا تضع قيم الأسرار في GitHub أو في هذا الملف. لا تستخدم `.dev.vars` في الإنتاج.

## إعدادات الإنتاج
ملف `wrangler.toml` يحدد Worker الإنتاج `almandoub` وقاعدة D1 الإنتاجية. لا تغيّر اسم Worker أو database_id عند النشر.

قبل أول ترحيل لقاعدة موجودة:
1. أنشئ نسخة D1 احتياطية قابلة للاسترجاع.
2. اختبر ملف `migrations/0002_marketplace.sql` على قاعدة منفصلة.
3. تحقق من سلامة البيانات والإعدادات القديمة.
4. نفّذ الترحيل مرة واحدة فقط على قاعدة الإنتاج الصحيحة.
5. انشر Worker بعد التحقق من إعدادات الأسرار وD1 وASSETS.

## المعاينة
- الموقع: https://almandoub-preview.mafiareal6.workers.dev
- لوحة الإدارة: https://almandoub-preview.mafiareal6.workers.dev/admin
- لوحة المحلات: https://almandoub-preview.mafiareal6.workers.dev/merchant

ملف إعداد المعاينة هو `wrangler.preview.toml`، ويربط Worker `almandoub-preview` بقاعدة D1 مستقلة. لا تستخدم قاعدة المعاينة في الإنتاج.

## الصور والملفات
تُخزّن الصور في قاعدة D1 باستخدام جدول `images`. لا يتطلب المشروع R2.
