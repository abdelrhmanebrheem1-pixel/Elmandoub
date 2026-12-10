# المندوب: خدمات التوصيل بين يديك
Cloudflare Workers + D1 فقط. الصور محفوظة في D1 كـ BLOB (حد 1.5MB). يتطلب Node 22.13 أو أحدث.

## التشغيل المحلي
    npm install
    echo "SETUP_KEY=ضع-مفتاحاً-طويلاً-عشوائياً" > .dev.vars
    npx wrangler d1 execute almandoub --local --file=schema.sql
    npm run dev
افتح http://localhost:8787/#setup لإنشاء المدير الأول. الاختبارات: `npm test`

## الربط بـ Cloudflare
    npx wrangler login
    npx wrangler d1 create almandoub     # انسخ database_id إلى wrangler.toml
    npx wrangler d1 execute almandoub --remote --file=schema.sql
    npx wrangler secret put SETUP_KEY
    npm run deploy
بعدها افتح `/#setup` على رابط المشروع فوراً. لترقية قاعدة من نسخة سابقة أعد تنفيذ `schema.sql`.

لا ترفع `.dev.vars` إلى GitHub. أيقونات `public/icon-*.png` مؤقتة حتى رفع اللوجو من لوحة المدير.
