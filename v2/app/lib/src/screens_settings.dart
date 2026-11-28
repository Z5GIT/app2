part of '../main.dart';

// ---------------------------------------------------------------- settings

class _SettingsView extends StatelessWidget {
  const _SettingsView({super.key, required this.state, required this.onToast});

  final AppState state;
  final void Function(String message) onToast;

  @override
  Widget build(BuildContext context) {
    final settings = state.settings;
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 4, 14, 24),
      physics: const BouncingScrollPhysics(),
      children: <Widget>[
        const Padding(
          padding: EdgeInsets.only(right: 4, bottom: 10),
          child: Text('تنظیمات',
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900)),
        ),
        _SectionLabel('هستهٔ اتصال', trailing: 'انتخاب خودکار بر اساس کانفیگ'),
        _Card(
          padding: const EdgeInsets.fromLTRB(13, 12, 13, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  for (final kind in CoreKind.values) ...<Widget>[
                    Expanded(
                      child: GestureDetector(
                        onTap: () =>
                            state.setSettings((draft) => draft.core = kind),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          decoration: BoxDecoration(
                            color: settings.core == kind
                                ? _blue.fade(.16)
                                : _surface2,
                            borderRadius: BorderRadius.circular(13),
                            border: Border.all(
                                color: settings.core == kind
                                    ? _blue.fade(.45)
                                    : _line),
                          ),
                          child: Column(
                            children: <Widget>[
                              AppIcon(
                                kind == CoreKind.auto
                                    ? AppIcons.sparkles
                                    : kind == CoreKind.xray
                                        ? AppIcons.zap
                                        : AppIcons.shield,
                                size: 16,
                                color: settings.core == kind ? _blue : _dim,
                              ),
                              const SizedBox(height: 5),
                              Text(
                                kind.label,
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  color: settings.core == kind ? _blue : _muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    if (kind != CoreKind.values.last) const SizedBox(width: 7),
                  ],
                ],
              ),
              const SizedBox(height: 11),
              Row(
                children: <Widget>[
                  const AppIcon(AppIcons.cpu, size: 13, color: _muted),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      settings.core == CoreKind.auto
                          ? 'برای کانفیگ فعلی «${state.resolvedCore.label}» انتخاب می‌شود.'
                          : 'همیشه با ${settings.core.label} اجرا می‌شود.',
                      style: const TextStyle(
                          fontSize: 10, color: _muted, height: 1.5),
                    ),
                  ),
                ],
              ),
              if (settings.core == CoreKind.auto)
                const Padding(
                  padding: EdgeInsets.only(top: 6),
                  child: _Note(
                    'Hysteria2/TUIC، مسیر مستقیم ایران و حذف تبلیغات با sing-box اجرا می‌شوند؛ بقیهٔ کانفیگ‌ها با Xray.',
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _SectionLabel('حالت خودکار'),
        _Card(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: <Widget>[
              _SwitchRow(
                icon: AppIcons.radar,
                color: _cyan,
                title: 'تست هر ۱۰ ثانیه و اتصال به بهترین سرور',
                subtitle:
                    'سرورها پشت سر هم سنجیده می‌شوند و اگر سرور سریع‌تری پیدا شود، تونل بدون قطعی جابه‌جا می‌شود.',
                value: settings.autoSwitch,
                onChanged: (value) =>
                    state.setSettings((draft) => draft.autoSwitch = value),
              ),
              Container(
                  height: 1,
                  color: _lineSoft,
                  margin: const EdgeInsets.symmetric(horizontal: 13)),
              _SwitchRow(
                icon: AppIcons.zap,
                color: _amber,
                title: 'انتخاب سرور بر اساس سرعت',
                subtitle:
                    'در حالت خودکار، سرورِ اندازه‌گیری‌شده با کمترین تأخیر انتخاب می‌شود.',
                value: state.automatic,
                onChanged: (value) async {
                  if (value) {
                    await state.setAutomatic();
                  } else {
                    await state.selectNode(state.selectedNode);
                  }
                },
              ),
              Container(
                  height: 1,
                  color: _lineSoft,
                  margin: const EdgeInsets.symmetric(horizontal: 13)),
              _SwitchRow(
                icon: AppIcons.power,
                color: _green,
                title: 'اتصال خودکار در باز شدن برنامه',
                value: settings.autoConnect,
                onChanged: (value) =>
                    state.setSettings((draft) => draft.autoConnect = value),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _SectionLabel('مسیر و نمایش'),
        _Card(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: <Widget>[
              _SwitchRow(
                icon: AppIcons.route,
                color: _green,
                title: 'عبور مستقیم سایت‌های ایرانی',
                subtitle:
                    'ترافیک داخلی از تونل خارج نمی‌شود (نیازمند sing-box).',
                value: settings.directIran,
                onChanged: (value) =>
                    state.setSettings((draft) => draft.directIran = value),
              ),
              Container(
                  height: 1,
                  color: _lineSoft,
                  margin: const EdgeInsets.symmetric(horizontal: 13)),
              _SwitchRow(
                icon: AppIcons.shield,
                color: _violet,
                title: 'حذف تبلیغات و ردگیرها',
                subtitle:
                    'فهرست‌های محلی تبلیغات مسدود می‌شوند (نیازمند sing-box).',
                value: settings.adBlock,
                onChanged: (value) =>
                    state.setSettings((draft) => draft.adBlock = value),
              ),
              Container(
                  height: 1,
                  color: _lineSoft,
                  margin: const EdgeInsets.symmetric(horizontal: 13)),
              _SwitchRow(
                icon: AppIcons.pin,
                color: _blue,
                title: 'نمایش IP قبل و بعد از اتصال',
                value: settings.showIp,
                onChanged: (value) =>
                    state.setSettings((draft) => draft.showIp = value),
              ),
              Container(
                  height: 1,
                  color: _lineSoft,
                  margin: const EdgeInsets.symmetric(horizontal: 13)),
              _SwitchRow(
                icon: AppIcons.map,
                color: _cyan,
                title: 'نقشهٔ پس‌زمینه بر اساس IP',
                subtitle:
                    'نقشه با موقعیت IP فعلی و مقصد تونل هم‌زمان حرکت می‌کند.',
                value: settings.showMap,
                onChanged: (value) =>
                    state.setSettings((draft) => draft.showMap = value),
              ),
              Container(
                  height: 1,
                  color: _lineSoft,
                  margin: const EdgeInsets.symmetric(horizontal: 13)),
              _SwitchRow(
                icon: AppIcons.sparkles,
                color: _amber,
                title: 'انیمیشن‌های رابط کاربری',
                subtitle: 'با خاموش‌کردن، مصرف باتری کمتر می‌شود.',
                value: settings.animations,
                onChanged: (value) =>
                    state.setSettings((draft) => draft.animations = value),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _SectionLabel('شبکه'),
        _Card(
          padding: const EdgeInsets.fromLTRB(13, 12, 13, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  const AppIcon(AppIcons.memory, size: 14, color: _muted),
                  const SizedBox(width: 7),
                  const Text('MTU',
                      style: TextStyle(
                          fontSize: 11.5, fontWeight: FontWeight.w800)),
                  const Spacer(),
                  Text(
                    faNum(settings.mtu),
                    textDirection: TextDirection.ltr,
                    style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w900,
                        color: _blue),
                  ),
                ],
              ),
              Slider(
                value: settings.mtu.toDouble(),
                min: 1280,
                max: 1500,
                divisions: 22,
                activeColor: _blue,
                inactiveColor: _line,
                onChanged: (value) =>
                    state.setSettings((draft) => draft.mtu = value.round()),
              ),
              const _Note(
                  'مقدار پیشنهادی ۱۴۰۰ است؛ در شبکه‌های ضعیف ۱۳۸۰ پایدارتر است.'),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _SectionLabel('عیب‌یابی'),
        _Card(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: <Widget>[
              _ValueRow(
                icon: AppIcons.wifi,
                color: _blue,
                title: 'IP فعلی',
                subtitle: state.directIp == null
                    ? 'در حال خواندن…'
                    : state.directIp!.place,
                value: state.directIp?.ip,
                onTap: () async {
                  await state.refreshDirectIp();
                  onToast('IP دوباره خوانده شد.');
                },
              ),
              Container(
                  height: 1,
                  color: _lineSoft,
                  margin: const EdgeInsets.symmetric(horizontal: 13)),
              _ValueRow(
                icon: AppIcons.clock,
                color: _amber,
                title: 'آخرین تست خودکار',
                subtitle: state.lastProbeAt == null
                    ? 'هنوز انجام نشده'
                    : '${faNum(state.lastProbeCount)} سرور سنجیده شد',
                value: state.lastProbeAt == null
                    ? null
                    : _clockTime(state.lastProbeAt!),
                onTap: () async {
                  await state.testAllLatency();
                  onToast('همهٔ سرورها تست شدند.');
                },
              ),
              Container(
                  height: 1,
                  color: _lineSoft,
                  margin: const EdgeInsets.symmetric(horizontal: 13)),
              _ValueRow(
                icon: AppIcons.scroll,
                color: _violet,
                title: 'گزارش اتصال',
                subtitle: '${faNum(state.logs.length)} خط ثبت شده',
                onTap: () => showLogsSheet(context, state),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _SectionLabel('درباره'),
        _Card(
          padding: const EdgeInsets.fromLTRB(14, 13, 14, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  const AppIcon(AppIcons.info, size: 14, color: _muted),
                  const SizedBox(width: 7),
                  const Text('ZoomX',
                      style: TextStyle(
                          fontSize: 12.5, fontWeight: FontWeight.w900)),
                  const Spacer(),
                  Text(
                    'نسخهٔ ${faNum('3.2.0')} (${faNum('6')})',
                    style: const TextStyle(fontSize: 10, color: _muted),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                state.engineSummary,
                textDirection: TextDirection.ltr,
                style: const TextStyle(fontSize: 9.5, color: _dim),
              ),
              const SizedBox(height: 8),
              const _Note(
                'هسته‌ها، فهرست قواعد و آیکون‌ها همراه برنامه عرضه می‌شوند تا رفتار در همهٔ نسخه‌ها یکسان بماند.',
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Center(
          child: TextButton(
            onPressed: () => state.setSettings((draft) => draft.mtu = 1400),
            child: const Text('بازگرداندن MTU به پیش‌فرض',
                style: TextStyle(fontSize: 10.5, color: _muted)),
          ),
        ),
      ],
    );
  }

  static String _clockTime(DateTime at) => faNum(
      '${at.hour.toString().padLeft(2, '0')}:${at.minute.toString().padLeft(2, '0')}');
}
