# ZoomX ۳.۰ — کلاینت VPN با هستهٔ واقعی

این پوشه نسخهٔ واقعی برنامه است (جایگزین نمونهٔ UI که در `v2/zoomx_ui_demo.zip` بود).
رابط کاربری همان طرح قبلی است، اما همهٔ بخش‌ها به موتور واقعی وصل شده‌اند.

## چه چیزی واقعی است؟

| بخش | پیاده‌سازی |
| --- | --- |
| تونل VPN | `VpnService` واقعی (`ZoomXVpnService.kt`)، رابط TUN، نوتیفیکیشن پایدار، قطع با `onRevoke` |
| موتورها | باینری رسمی **sing-box 1.14.6** و **Xray-core 26.11.9** داخل `jniLibs` (بدون روت) |
| مسیر داده | `VpnService` fd → پل **tun2socks 2.7.0** → SOCKS5 محلی هسته → اوت‌باند کاربر |
| اشتراک | دریافت واقعی با HTTP از لینک، پشتیبانی از متن base64 و هدر `subscription-userinfo` (حجم/انقضا) |
| لینک کانفیگ | پارس `vless`, `vmess`, `trojan`, `ss`, `hysteria2`, `tuic` و تولید مجدد لینک برای کپی |
| انتخاب سرور | «خودکار» بر اساس **پینگ واقعی TCP**؛ تست تک‌تک یا همهٔ سرورها |
| ترافیک | آمار زنده از `clash_api` (sing-box) و `StatsService` (Xray) |
| تنظیمات | «ایران مستقیم» و «مسدودسازی تبلیغات» به قانون‌های `rule_set` واقعی تبدیل می‌شوند |
| ذخیره‌سازی | اشتراک‌ها، سرورها و تنظیمات روی دستگاه (`shared_preferences`) |

## معماری

```
برنامه‌های دستگاه
      │  (مسیر پیش‌فرض سیستم)
      ▼
 VpnService  ──(fd خام)──►  tun2socks  ──SOCKS5──►  sing-box / Xray  ──►  سرور شما
   (Kotlin)                 (Go static)              (باینری bundled)
```

خودِ ZoomX از تونل خارج می‌شود (`addDisallowedApplication`) تا حلقهٔ ترافیک ایجاد نشود.

## ساخت

```bash
cd v2/app
./scripts/bootstrap_android.sh   # پوشهٔ android را از اسکلت Flutter می‌سازد
./scripts/fetch_cores.sh         # sing-box + Xray + tun2socks را برای هر ABI می‌آورد/می‌سازد
flutter pub get
dart run flutter_launcher_icons
flutter build apk --release --split-per-abi
```

`fetch_cores.sh` به `curl`، `go` و `git` نیاز دارد؛ روی CI همین کار انجام می‌شود
(`.github/workflows/android.yml`) و خروجی در Release تگ `v3.0.0` منتشر می‌شود.

## محدودیت‌های شناخته‌شده

- **Xray روی armeabi-v7a نیست**: پروژهٔ Xray-core دیگر باینری `android-arm` منتشر نمی‌کند؛
  روی گوشی‌های ۳۲ بیتی به‌طور خودکار sing-box استفاده می‌شود.
- «سایت‌های ایرانی مستقیم» با `rule_set` از نوع remote پیاده شده و فایل‌های `.srs` در اولین
  اتصال از طریق خود پروکسی دانلود می‌شوند (نیاز به اینترنت در شروع).
- قانون geoip ایران فقط برای sing-box تولید می‌شود؛ Xray برای این کار به `geoip.dat` جدا نیاز دارد.
- تونل‌سازی جداگانه برای هر برنامه (per-app) در این نسخه پیاده نشده و همهٔ برنامه‌ها از تونل عبور می‌کنند.
- امضای Release با کلید debug است (برای نصب مستقیم کافی است، ولی مناسب انتشار در فروشگاه نیست).
- آمار Xray از `xray api statsquery` خوانده می‌شود؛ اگر این دستور در نسخهٔ هسته تغییر کند،
  شمارنده صفر می‌ماند و تونل دست‌نخورده کار می‌کند.
