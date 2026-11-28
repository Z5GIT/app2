part of '../main.dart';

class _Card extends StatelessWidget {
  const _Card({required this.child, this.padding = const EdgeInsets.all(14)});

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: _surface.fade(.92),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _lineSoft),
      ),
      child: child,
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text, {this.trailing});

  final String text;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 9),
      child: Row(
        children: [
          Container(
              width: 3,
              height: 12,
              decoration: BoxDecoration(
                  color: _blue.fade(.8),
                  borderRadius: BorderRadius.circular(3))),
          const SizedBox(width: 7),
          Text(text,
              style: const TextStyle(
                  fontSize: 12, fontWeight: FontWeight.w900, color: _text)),
          const Spacer(),
          if (trailing != null)
            Text(trailing!, style: const TextStyle(fontSize: 10, color: _dim)),
        ],
      ),
    );
  }
}

class _IconBadge extends StatelessWidget {
  const _IconBadge(this.icon, this.color, {this.size = 38});

  final String icon;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color.fade(.13),
        borderRadius: BorderRadius.circular(size * .32),
        border: Border.all(color: color.fade(.22)),
      ),
      child: Center(child: AppIcon(icon, size: size * .46, color: color)),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.icon,
    required this.color,
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
  });

  final String icon;
  final Color color;
  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
      child: Row(
        children: [
          _IconBadge(icon, color),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: const TextStyle(
                        fontSize: 12.5, fontWeight: FontWeight.w800)),
                if (subtitle != null) ...<Widget>[
                  const SizedBox(height: 3),
                  Text(subtitle!,
                      style: const TextStyle(
                          fontSize: 9.5, color: _muted, height: 1.5)),
                ],
              ],
            ),
          ),
          Transform.scale(
            scale: .82,
            child: Switch.adaptive(
              value: value,
              onChanged: onChanged,
              activeTrackColor: _green.fade(.5),
              activeThumbColor: _green,
              inactiveTrackColor: _line,
            ),
          ),
        ],
      ),
    );
  }
}

class _ValueRow extends StatelessWidget {
  const _ValueRow({
    required this.icon,
    required this.color,
    required this.title,
    required this.onTap,
    this.value,
    this.subtitle,
  });

  final String icon;
  final Color color;
  final String title;
  final String? value;
  final String? subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
        child: Row(
          children: [
            _IconBadge(icon, color),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: const TextStyle(
                          fontSize: 12.5, fontWeight: FontWeight.w800)),
                  if (subtitle != null) ...<Widget>[
                    const SizedBox(height: 3),
                    Text(subtitle!,
                        style: const TextStyle(
                            fontSize: 9.5, color: _muted, height: 1.5)),
                  ],
                ],
              ),
            ),
            if (value != null)
              Text(value!,
                  style: const TextStyle(
                      fontSize: 11,
                      color: _muted,
                      fontWeight: FontWeight.w700)),
            const SizedBox(width: 6),
            const AppIcon(AppIcons.chevronLeft, size: 13, color: _dim),
          ],
        ),
      ),
    );
  }
}

class _GhostButton extends StatelessWidget {
  const _GhostButton(
      {required this.label,
      required this.icon,
      required this.onTap,
      this.danger = false});

  final String label;
  final String icon;
  final VoidCallback onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final color = danger ? _red : _text;
    return SizedBox(
      width: double.infinity,
      height: 46,
      child: OutlinedButton.icon(
        onPressed: onTap,
        icon: AppIcon(icon, size: 16, color: color),
        label: Text(label,
            style: TextStyle(
                fontSize: 11.5, fontWeight: FontWeight.w800, color: color)),
        style: OutlinedButton.styleFrom(
          side: BorderSide(color: danger ? _red.fade(.35) : _line),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          backgroundColor: _surface2.fade(.5),
        ),
      ),
    );
  }
}

class _SmallButton extends StatelessWidget {
  const _SmallButton(
      {required this.label, required this.icon, required this.onTap});

  final String label;
  final String icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: onTap,
      icon: AppIcon(icon, size: 13, color: _muted),
      label: Text(label,
          style: const TextStyle(
              fontSize: 10, fontWeight: FontWeight.w800, color: _muted)),
      style: OutlinedButton.styleFrom(
        side: const BorderSide(color: _line),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
      ),
    );
  }
}

class _PingBadge extends StatelessWidget {
  const _PingBadge({required this.ping, this.compact = false});

  final int ping;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    if (ping <= 0) {
      return Container(
        padding: EdgeInsets.symmetric(horizontal: compact ? 7 : 9, vertical: 4),
        decoration: BoxDecoration(
            color: _lineSoft, borderRadius: BorderRadius.circular(30)),
        child: Text('—',
            style: TextStyle(
                color: _dim,
                fontSize: compact ? 9 : 10,
                fontWeight: FontWeight.w800)),
      );
    }
    final color = _pingColor(ping);
    return Container(
      padding: EdgeInsets.symmetric(horizontal: compact ? 7 : 9, vertical: 4),
      decoration: BoxDecoration(
          color: color.fade(.12), borderRadius: BorderRadius.circular(30)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _SignalBars(ping: ping, color: color),
          const SizedBox(width: 4),
          Text(
            faNum(ping),
            textDirection: TextDirection.ltr,
            style: TextStyle(
                color: color,
                fontSize: compact ? 9 : 10,
                fontWeight: FontWeight.w900),
          ),
        ],
      ),
    );
  }
}

class _SignalBars extends StatelessWidget {
  const _SignalBars({required this.ping, required this.color});

  final int ping;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final level = ping < 90 ? 3 : (ping < 200 ? 2 : 1);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < 3; i++) ...<Widget>[
          if (i > 0) const SizedBox(width: 1.5),
          Container(
            width: 2,
            height: 3.0 + i * 2,
            decoration: BoxDecoration(
              color: i < level ? color : color.fade(.25),
              borderRadius: BorderRadius.circular(1),
            ),
          ),
        ],
      ],
    );
  }
}

class _FlagBubble extends StatelessWidget {
  const _FlagBubble({required this.flag, this.size = 38, this.active = false});

  final String flag;
  final double size;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 260),
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: active ? _blue.fade(.14) : _surface2,
        shape: BoxShape.circle,
        border: Border.all(color: active ? _blue.fade(.5) : _line),
      ),
      child: Text(flag, style: TextStyle(fontSize: size * .44)),
    );
  }
}

class _SheetShell extends StatelessWidget {
  const _SheetShell({required this.child, this.height});

  final Widget child;
  final double? height;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border.all(color: _line.fade(.9)),
      ),
      child: SafeArea(top: false, child: child),
    );
  }
}

class _SheetHandle extends StatelessWidget {
  const _SheetHandle();

  @override
  Widget build(BuildContext context) => Center(
        child: Container(
          width: 40,
          height: 4,
          margin: const EdgeInsets.only(top: 2),
          decoration: BoxDecoration(
              color: _line, borderRadius: BorderRadius.circular(10)),
        ),
      );
}

class _DarkDialog extends StatelessWidget {
  const _DarkDialog({
    required this.title,
    required this.primaryLabel,
    required this.onPrimary,
    this.description,
    this.content,
  });

  final String title;
  final String primaryLabel;
  final VoidCallback onPrimary;
  final String? description;
  final Widget? content;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: _surface2,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: const BorderSide(color: _line)),
      title: Text(title,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
      content: description == null && content == null
          ? null
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (description != null)
                  Text(description!,
                      style: const TextStyle(
                          fontSize: 11.5, color: _muted, height: 1.6)),
                if (description != null && content != null)
                  const SizedBox(height: 14),
                if (content != null) content!,
              ],
            ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('انصراف',
              style: TextStyle(color: _muted, fontSize: 12)),
        ),
        FilledButton(
          onPressed: onPrimary,
          style: FilledButton.styleFrom(
            backgroundColor: _blue,
            foregroundColor: Colors.white,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          child: Text(primaryLabel,
              style:
                  const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
        ),
      ],
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState(
      {required this.icon, required this.title, required this.subtitle});

  final String icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return _Card(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 26),
      child: Column(
        children: [
          _IconBadge(icon, _muted, size: 44),
          const SizedBox(height: 12),
          Text(title,
              style:
                  const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w900)),
          const SizedBox(height: 6),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 10.5, color: _muted, height: 1.6),
          ),
        ],
      ),
    );
  }
}

class _Note extends StatelessWidget {
  const _Note(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
        text,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 9.5, color: _dim, height: 1.6),
      );
}

void showLogsSheet(BuildContext context, AppState state) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) => AnimatedBuilder(
      animation: state,
      builder: (context, _) => _SheetShell(
        height: MediaQuery.of(context).size.height * .82,
        child: Column(
          children: [
            const _SheetHandle(),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 10),
              child: Row(
                children: [
                  const Expanded(
                    child: Text('گزارش اتصال',
                        style: TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w900)),
                  ),
                  _MiniAction(
                    icon: AppIcons.copy,
                    label: 'کپی',
                    onTap: () => Clipboard.setData(
                        ClipboardData(text: state.logs.join('\n'))),
                  ),
                  const SizedBox(width: 6),
                  _MiniAction(
                      icon: AppIcons.trash,
                      label: 'پاک‌سازی',
                      onTap: state.clearLogs),
                ],
              ),
            ),
            Expanded(
              child: state.logs.isEmpty
                  ? const Center(
                      child: Text('هنوز چیزی ثبت نشده است.',
                          style: TextStyle(color: _dim, fontSize: 11)))
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(14, 0, 14, 20),
                      itemCount: state.logs.length,
                      itemBuilder: (context, index) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Text(
                          state.logs[index],
                          textDirection: TextDirection.ltr,
                          style: const TextStyle(
                              fontSize: 10, color: _muted, height: 1.5),
                        ),
                      ),
                    ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _MiniAction extends StatelessWidget {
  const _MiniAction(
      {required this.icon, required this.label, required this.onTap});

  final String icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(30),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Row(
          children: [
            AppIcon(icon, size: 13, color: _blue),
            const SizedBox(width: 4),
            Text(label,
                style: const TextStyle(
                    fontSize: 10, color: _blue, fontWeight: FontWeight.w800)),
          ],
        ),
      ),
    );
  }
}
