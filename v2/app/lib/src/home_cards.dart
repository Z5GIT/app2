part of '../main.dart';

class _TrafficCard extends StatelessWidget {
  const _TrafficCard({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
      decoration: BoxDecoration(
        color: _surface.fade(.9),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _lineSoft),
      ),
      child: Row(
        children: [
          Expanded(
            child: _StatTile(
              icon: AppIcons.download,
              color: _cyan,
              label: 'دریافت',
              value: formatBytes(state.downBytes),
            ),
          ),
          _VerticalDivider(),
          Expanded(
            child: _StatTile(
              icon: AppIcons.upload,
              color: _violet,
              label: 'ارسال',
              value: formatBytes(state.upBytes),
            ),
          ),
          _VerticalDivider(),
          Expanded(
            child: _StatTile(
              icon: AppIcons.clock,
              color: _amber,
              label: 'مدت',
              value: _durationText(state.sessionDuration),
              ltr: true,
            ),
          ),
        ],
      ),
    );
  }
}

class _VerticalDivider extends StatelessWidget {
  @override
  Widget build(BuildContext context) =>
      Container(width: 1, height: 30, color: _lineSoft);
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
    this.ltr = false,
  });

  final String icon;
  final Color color;
  final String label;
  final String value;
  final bool ltr;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AppIcon(icon, size: 12, color: color),
            const SizedBox(width: 4),
            Text(label,
                style: const TextStyle(
                    fontSize: 9.5, color: _muted, fontWeight: FontWeight.w700)),
          ],
        ),
        const SizedBox(height: 5),
        Text(
          value,
          textDirection: ltr ? TextDirection.ltr : null,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w900),
        ),
      ],
    );
  }
}

String _durationText(Duration duration) {
  final hours = duration.inHours;
  final minutes = duration.inMinutes.remainder(60);
  final seconds = duration.inSeconds.remainder(60);
  return faNum(
      '${hours.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}');
}

class _UsageCard extends StatelessWidget {
  const _UsageCard({required this.subscription, required this.onTap});

  final ProxySubscription? subscription;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final sub = subscription;
    final total = sub?.totalBytes ?? 0;
    final used = sub?.usedBytes ?? 0;
    final progress = total > 0 ? (used / total).clamp(0.0, 1.0) : 0.0;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 13, 14, 14),
        decoration: BoxDecoration(
          color: _surface.fade(.9),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: _lineSoft),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const AppIcon(AppIcons.layers, size: 14, color: _violet),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    sub?.name ?? 'اشتراکی انتخاب نشده',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 12.5, fontWeight: FontWeight.w900),
                  ),
                ),
                Text(
                  total > 0
                      ? '${faNum((progress * 100).round())}٪'
                      : (sub?.quota ?? ''),
                  style: const TextStyle(
                      fontSize: 10, color: _muted, fontWeight: FontWeight.w800),
                ),
                const SizedBox(width: 4),
                const AppIcon(AppIcons.chevronLeft, size: 13, color: _dim),
              ],
            ),
            const SizedBox(height: 11),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: TweenAnimationBuilder<double>(
                duration: const Duration(milliseconds: 700),
                curve: Curves.easeOutCubic,
                tween: Tween<double>(begin: 0, end: progress),
                builder: (context, value, _) => LinearProgressIndicator(
                  value: value,
                  minHeight: 6,
                  backgroundColor: _lineSoft,
                  valueColor:
                      AlwaysStoppedAnimation<Color>(value > .9 ? _red : _blue),
                ),
              ),
            ),
            const SizedBox(height: 9),
            Row(
              children: [
                Text(
                  total > 0
                      ? '${formatBytes(used)} از ${formatBytes(total)}'
                      : (used > 0
                          ? '${formatBytes(used)} مصرف‌شده'
                          : 'مصرف نامحدود'),
                  style: const TextStyle(fontSize: 9.5, color: _muted),
                ),
                const Spacer(),
                Text(
                  sub?.expiry ?? 'بدون تاریخ انقضا',
                  style: const TextStyle(fontSize: 9.5, color: _dim),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickActions extends StatelessWidget {
  const _QuickActions({
    required this.state,
    required this.onOpenServers,
    required this.onOpenSubscriptions,
    required this.onToast,
  });

  final AppState state;
  final VoidCallback onOpenServers;
  final VoidCallback onOpenSubscriptions;
  final void Function(String message) onToast;

  @override
  Widget build(BuildContext context) {
    final actions = <_QuickAction>[
      _QuickAction(
        icon: AppIcons.gauge,
        color: _green,
        label: 'تست پینگ',
        onTap: () async {
          await state.testAllLatency();
          onToast('تأخیر همهٔ سرورها اندازه‌گیری شد.');
        },
      ),
      _QuickAction(
        icon: AppIcons.radar,
        color: _cyan,
        label: state.settings.autoSwitch ? 'توقف خودکار' : 'حالت خودکار',
        onTap: () {
          state.setSettings((draft) => draft.autoSwitch = !draft.autoSwitch);
          onToast(state.settings.autoSwitch
              ? 'تست خودکار هر ۱۰ ثانیه فعال شد.'
              : 'تست خودکار خاموش شد.');
        },
      ),
      _QuickAction(
        icon: AppIcons.refresh,
        color: _blue,
        label: 'به‌روزرسانی',
        onTap: () async {
          await state.refreshIps();
          onToast('IP و موقعیت مکانی دوباره خوانده شد.');
        },
      ),
      _QuickAction(
        icon: AppIcons.layers,
        color: _violet,
        label: 'اشتراک‌ها',
        onTap: onOpenSubscriptions,
      ),
    ];

    return Row(
      children: [
        for (var i = 0; i < actions.length; i++) ...<Widget>[
          if (i > 0) const SizedBox(width: 9),
          Expanded(child: _QuickActionTile(action: actions[i])),
        ],
      ],
    );
  }
}

class _QuickAction {
  const _QuickAction(
      {required this.icon,
      required this.color,
      required this.label,
      required this.onTap});

  final String icon;
  final Color color;
  final String label;
  final VoidCallback onTap;
}

class _QuickActionTile extends StatelessWidget {
  const _QuickActionTile({required this.action});

  final _QuickAction action;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: action.onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 13),
        decoration: BoxDecoration(
          color: _surface.fade(.86),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: _lineSoft),
        ),
        child: Column(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                  color: action.color.fade(.13),
                  borderRadius: BorderRadius.circular(12)),
              child: Center(
                  child: AppIcon(action.icon, size: 16, color: action.color)),
            ),
            const SizedBox(height: 7),
            Text(
              action.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style:
                  const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800),
            ),
          ],
        ),
      ),
    );
  }
}

/// A staggered entrance used by the home sections.
class _FadeUp extends StatelessWidget {
  const _FadeUp(
      {required this.animation, required this.delay, required this.child});

  final Animation<double> animation;
  final double delay;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      builder: (context, widget) {
        final start = (delay / 1000).clamp(0.0, .85);
        final t = ((animation.value - start) / (1 - start)).clamp(0.0, 1.0);
        final curved = Curves.easeOutCubic.transform(t);
        return Opacity(
          opacity: curved,
          child: Transform.translate(
              offset: Offset(0, 18 * (1 - curved)), child: widget),
        );
      },
      child: child,
    );
  }
}

class _GlassIconButton extends StatelessWidget {
  const _GlassIconButton({
    required this.icon,
    required this.onTap,
    required this.tooltip,
  });

  final String icon;
  final VoidCallback onTap;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: _surface.fade(.9),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: const BorderSide(color: _line)),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: SizedBox(
            width: 40,
            height: 40,
            child: Center(child: AppIcon(icon, size: 18, color: _text)),
          ),
        ),
      ),
    );
  }
}

class _BottomNav extends StatelessWidget {
  const _BottomNav({required this.index, required this.onChanged});

  final int index;
  final ValueChanged<int> onChanged;

  static const List<(String, String)> _items = <(String, String)>[
    (AppIcons.house, 'خانه'),
    (AppIcons.server, 'سرورها'),
    (AppIcons.layers, 'اشتراک'),
    (AppIcons.settings, 'تنظیمات'),
  ];

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
      child: Container(
        padding: const EdgeInsets.all(5),
        decoration: BoxDecoration(
          color: _surface.fade(.96),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: _line),
          boxShadow: const <BoxShadow>[
            BoxShadow(
                color: Color(0x88000000), blurRadius: 26, offset: Offset(0, 10))
          ],
        ),
        child: Row(
          children: [
            for (var i = 0; i < _items.length; i++)
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onChanged(i),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 280),
                    curve: Curves.easeOutCubic,
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    decoration: BoxDecoration(
                      color: i == index ? _blue.fade(.15) : Colors.transparent,
                      borderRadius: BorderRadius.circular(19),
                      border: Border.all(
                          color: i == index
                              ? _blue.fade(.34)
                              : Colors.transparent),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AppIcon(
                          _items[i].$1,
                          size: 19,
                          color: i == index ? _blue : _dim,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _items[i].$2,
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight:
                                i == index ? FontWeight.w900 : FontWeight.w600,
                            color: i == index ? _blue : _dim,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
