# گذرایکس (GozarX)

کلاینت اندرویدی VPN با رابط فارسی و هسته sing-box. این پروژه برای ساخت APK از طریق GitHub Actions آماده شده است.

## قابلیت‌های فعلی

- وارد کردن لینک اشتراک HTTPS
- دریافت متن اشتراک و استخراج پروفایل‌ها با parser وابستگی sing-box
- پشتیبانی هسته از VLESS، VMess، Trojan، Shadowsocks، Hysteria/Hysteria2، TUIC، WireGuard، AnyTLS، SOCKS و HTTP مطابق فهرست پشتیبانی همان نسخه
- ذخیره امن لینک اشتراک با Android Keystore از طریق flutter_secure_storage
- انتخاب سرور و اتصال/قطع VPN از طریق Android VpnService
- نمایش وضعیت اتصال، سرعت لحظه‌ای و آمار ترافیک نشست جاری
- بررسی اتصال سرورها: قبل از روشن‌شدن VPN تست TCP به مقصد هر سرور؛ پس از اتصال تست URL/HTTP از مسیر پروکسی با مقصد Google `gstatic` انجام می‌شود
- خواندن متادیتای حجم از هدر `subscription-userinfo` در صورت ارائه توسط سرویس‌دهنده

## نکات مهم و محدودیت‌ها

1. **این ZIP سورس برنامه است، نه APK آماده.** محیط فعلی Flutter/Android SDK ندارد؛ بنابراین کامپایل APK در این محیط انجام و تأیید نشده است. GitHub Actions ساخت را انجام می‌دهد.
2. هسته native `libbox` به‌صورت فایل باینری بزرگ در ZIP قرار نگرفته است. وابستگی `sing_box` در زمان `flutter pub get` و build کتابخانه native را از release خودش دریافت و SHA-256 آن را بررسی می‌کند.
3. وابستگی Flutter با نام `sing_box` یک پروژه جامعه‌محور و غیررسمی است و ناشر آن در pub.dev تأییدشده نیست. این برنامه آن را به‌عنوان وابستگی خارجی مشخص کرده است؛ پیش از انتشار عمومی یا واردکردن اشتراک حساس، کد و زنجیره انتشار وابستگی را مستقل ممیزی کن.
4. طبق اعلام بسته، `sing_box` و هسته sing-box تحت GPL-3.0-or-later هستند؛ توزیع نسخه تغییریافته باید الزامات مجوز و notices را رعایت کند.
5. اگر هدر `subscription-userinfo` دارای `total=0` باشد، برنامه «نامحدود» نشان می‌دهد. اگر هدر یا مقدار total موجود نباشد، برنامه به‌جای حدس‌زدن «اطلاعات حجم اعلام نشده» نمایش می‌دهد.
6. نام کشور و پرچم از نام پروفایل حدس زده می‌شود؛ این تشخیص قطعی موقعیت جغرافیایی IP نیست.
7. تست TCP قبل از اتصال، ping واقعی Google نیست. تست HTTP به Google/Gstatic فقط از مسیر پروکسی و بعد از برقراری VPN معنا دارد. برای بعضی پروتکل‌های UDP، تست TCP قبل از اتصال قابل استفاده نیست.
8. لینک اشتراک حاوی اطلاعات دسترسی است. آن را در مخزن عمومی GitHub، Issue، اسکرین‌شات یا گزارش خطا قرار نده.

## ساخت APK با GitHub Actions

1. فایل ZIP را استخراج کن.
2. در GitHub یک repository خالی بساز.
3. فایل‌های داخل پوشه پروژه را در ریشه repository آپلود و commit کن.
4. وارد تب **Actions** شو و workflow با نام **Build GozarX APK** را اجرا کن (یا به شاخه main پوش کن).
5. پس از اتمام موفق، از بخش Artifacts فایل `gozarx-android-apks` را دانلود کن.
6. برای گوشی‌های معمولی 64-bit، فایل `app-arm64-v8a-release.apk` را انتخاب کن.

برای ساخت محلی، نصب Flutter 3.44+ و Android SDK لازم است:

```bash
./scripts/bootstrap_android.sh
flutter pub get
flutter build apk --release --split-per-abi
```

## هسته و وابستگی‌ها

- sing-box / libbox: هسته شبکه
- `sing_box` Flutter plugin: لایه اتصال Flutter به libbox و Android VpnService
- `http`: دریافت متن سابسکریپشن HTTPS
- `flutter_secure_storage`: نگهداری آدرس اشتراک در فضای امن اندروید

## مجوز

کد این پروژه تحت GPL-3.0-or-later ارائه می‌شود. فایل `LICENSE` و notices وابستگی‌ها را نگه دار.

### ساخت هسته از سورس

در GitHub Actions هنگام اجرای دستی workflow می‌توان گزینه `Build libbox from sing-box source` را فعال کرد. این حالت Go 1.25+ را نصب می‌کند و اسکریپت build همراه بسته `sing_box` را برای ساخت `libbox.aar` از سورس اجرا می‌کند. این کار زمان و منابع بیشتری از دریافت AAR آماده مصرف می‌کند.
