# Rostam — سرور بازی

این مخزن شامل پروژه‌ی Godot 4.8 «رستم» و سرور اختصاصی بازی است.

## ساختار
- `rostam/` — پروژه‌ی Godot (بازی اندروید و سرور)
- `rostam/game_server.tscn` — سرور بازی (دو بازیکن، اجرای headless)
- `rostam/game_link.gd` — اتصال WebSocket بین سرور و بازیکن‌ها
- `Dockerfile` — ساخت سرور لینوکس از سورس در Render
- `render.yaml` — تعریف سرویس برای Render

## استقرار روی Render
1. این مخزن را در GitHub قرار دهید (فقط سورس؛ فایل‌های `.apk`، `.pck` و `.x86_64` در `.gitignore` هستند).
2. در Render گزینه‌ی **New → Blueprint** را بزنید و مخزن را انتخاب کنید (یا **New → Web Service** با Runtime = Docker).
3. Render از `Dockerfile` استفاده می‌کند: Godot 4.8 را دانلود، سرور را export و اجرا می‌کند.
4. اولین ساخت حدود ۱۰ تا ۲۰ دقیقه طول می‌کشد (دانلود قالب‌های export حدود ۱.۳ گیگابایت است). ساخت‌های بعدی سریع‌تر هستند.
5. بعد از اتمام، آدرس سرویس را کپی کنید؛ مثلاً `https://rostam-game-server.onrender.com`.
6. در بازی آدرس را به صورت `wss://...` در `rostam/select.gd` در ثابت `GAME_URL` قرار دهید.

## اجرای محلی سرور
با Godot 4.8 در پوشه‌ی `rostam/`:

    godot --headless --path rostam -- --server

یا خروجی گرفتن از سرور:

    godot --headless --path rostam --export-release "Linux Server" build/rostam_server.x86_64
    PORT=9100 ./build/rostam_server.x86_64 --headless -- --server

## نکات
- سرویس رایگان Render بعد از مدتی بی‌فعالی می‌خوابد؛ اولین اتصال ممکن است چند ثانیه طول بکشد.
- هر تغییری که در گیت push شود، استقرار جدید می‌سازد.
