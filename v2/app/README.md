# ZoomX 3.1

کلاینت VPN اندروید با هستهٔ sing-box و Xray. هسته‌ها داخل APK هستند و برنامه بدون
روت کار می‌کند.

## مسیر ترافیک

```
برنامه‌های گوشی
      │
      ▼
 VpnService ──(fd)──► tun2socks ──SOCKS5──► sing-box / Xray ──► سرور
```

خود ZoomX با `addDisallowedApplication` از تونل بیرون می‌ماند تا ترافیکش دور نزند.
پل tun2socks در یک فرآیند جدا اجرا می‌شود، پس برنامه قبل از اجرا کردنش
`FD_CLOEXEC` را از fd تونل برمی‌دارد؛ بدون این کار پل fd را نمی‌بیند.

## چه کارهایی می‌کند

- اتصال واقعی با `VpnService` و نوتیفیکیشن پایدار؛ قطع با `onRevoke`
- خواندن لینک اشتراک (متن ساده یا base64) و هدر `subscription-userinfo`
- پشتیبانی از `vless`, `vmess`, `trojan`, `ss`, `hysteria2`, `tuic`
- انتخاب خودکار سرور بر اساس پینگ TCP، و تست تک‌تک یا همهٔ سرورها
- نمایش مصرف و روزهای باقی‌ماندهٔ اشتراک
- قاعده‌های «ایران مستقیم» و «مسدودسازی تبلیغات» در کانفیگ هسته
- ذخیرهٔ محلی اشتراک‌ها و تنظیمات

## ساخت

```bash
cd v2/app
./scripts/bootstrap_android.sh   # پوشهٔ android و سورس Kotlin
./scripts/fetch_cores.sh         # sing-box + Xray + ساخت tun2socks
flutter pub get
dart run flutter_launcher_icons
flutter build apk --release --split-per-abi
```

`fetch_cores.sh` به `curl`، `go` و `git` نیاز دارد. بیلد خودکار در
`.github/workflows/android.yml` انجام می‌شود و خروجی در Release تگ `v3.1.0`
منتشر می‌شود.

## محدودیت‌ها

- Xray-core دیگر باینری `android-arm` منتشر نمی‌کند، پس روی `armeabi-v7a`
  فقط sing-box نصب می‌شود و برنامه خودکار همان را انتخاب می‌کند.
- قانون geoip ایران فقط برای sing-box تولید می‌شود؛ Xray برای این کار به
  `geoip.dat` جدا نیاز دارد.
- تونل‌سازی per-app پیاده نشده و همهٔ برنامه‌ها از تونل عبور می‌کنند.
- آمار Xray از `xray api statsquery` خوانده می‌شود. اگر این دستور در نسخهٔ
  بعدی هسته عوض شود، شمارنده صفر می‌ماند ولی اتصال قطع نمی‌شود.
- APKهای ریلیز با کلید debug امضا شده‌اند.
