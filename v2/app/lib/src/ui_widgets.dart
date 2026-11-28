part of '../main.dart';

class _SubscriptionCard extends StatelessWidget {
  const _SubscriptionCard({
    required this.subscription,
    required this.active,
    required this.expanded,
    required this.onToggleExpanded,
    required this.onSelect,
    required this.onRename,
    required this.onDelete,
    required this.onAddNode,
    required this.onNodeTap,
    required this.onRefresh,
  });

  final ProxySubscription subscription;
  final bool active;
  final bool expanded;
  final VoidCallback onToggleExpanded;
  final VoidCallback onSelect;
  final VoidCallback onRename;
  final VoidCallback onDelete;
  final VoidCallback onAddNode;
  final ValueChanged<ProxyNode> onNodeTap;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: active ? _blue.withOpacity(.65) : _line),
        boxShadow: active ? [BoxShadow(color: _blue.withOpacity(.08), blurRadius: 25, spreadRadius: 1)] : [],
      ),
      child: Column(
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(22),
            onTap: onToggleExpanded,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 15, 14),
              child: Row(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(color: _blue.withOpacity(.15), borderRadius: BorderRadius.circular(15)),
                    child: const Icon(Icons.layers_rounded, color: _blue, size: 23),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(subscription.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14)),
                            ),
                            if (_isBuiltInSubscription(subscription)) const _BuiltInPill(),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text('${subscription.kind} · ${faNum(subscription.nodes.length)} سرور',
                            style: const TextStyle(color: _muted, fontSize: 11)),
                        const SizedBox(height: 4),
                        Text(subscription.quota, style: const TextStyle(color: _muted, fontSize: 10)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  if (active) const _ActivePill() else _TinyAction(icon: Icons.check_rounded, label: 'فعال', onTap: onSelect),
                  const SizedBox(width: 4),
                  Icon(expanded ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded, color: _muted),
                ],
              ),
            ),
          ),
          if (expanded) ...[
            const Divider(height: 1, color: _line),
            Padding(
              padding: const EdgeInsets.fromLTRB(13, 10, 13, 8),
              child: Row(
                children: [
                  const Text('سرورهای این اشتراک', style: TextStyle(color: _muted, fontSize: 11, fontWeight: FontWeight.w700)),
                  const Spacer(),
                  _MiniIconButton(icon: Icons.sync_rounded, onTap: onRefresh),
                  _MiniIconButton(icon: Icons.edit_rounded, onTap: onRename),
                  _MiniIconButton(icon: Icons.delete_outline_rounded, danger: true, onTap: onDelete),
                ],
              ),
            ),
            ...subscription.nodes.map((node) => InkWell(
                  onTap: () => onNodeTap(node),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 8, 14, 9),
                    child: Row(
                      children: [
                        _FlagBubble(flag: node.flag, size: 34),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(node.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
                              Text('${node.protocol} · ${node.country}', style: const TextStyle(color: _muted, fontSize: 10)),
                            ],
                          ),
                        ),
                        _PingBadge(ping: node.ping),
                        const SizedBox(width: 4),
                        const Icon(Icons.chevron_left_rounded, color: _muted, size: 19),
                      ],
                    ),
                  ),
                )),
            Padding(
              padding: const EdgeInsets.fromLTRB(13, 8, 13, 13),
              child: Row(
                children: [
                  Expanded(child: _SmallOutlineButton(label: 'افزودن کانفیگ تکی', icon: Icons.add_rounded, onTap: onAddNode)),
                  const SizedBox(width: 8),
                  Expanded(child: _SmallOutlineButton(label: active ? 'اشتراک فعال' : 'انتخاب اشتراک', icon: Icons.swap_horiz_rounded, onTap: onSelect)),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _WorldMapPainter extends CustomPainter {
  _WorldMapPainter(this.phase);
  final double phase;

  static const _continents = <List<Offset>>[
    [Offset(.04, .22), Offset(.09, .14), Offset(.19, .11), Offset(.27, .16), Offset(.34, .24), Offset(.29, .33), Offset(.24, .37), Offset(.21, .47), Offset(.15, .42), Offset(.13, .34), Offset(.08, .32)],
    [Offset(.24, .47), Offset(.30, .50), Offset(.33, .57), Offset(.31, .67), Offset(.28, .79), Offset(.25, .91), Offset(.22, .79), Offset(.20, .66), Offset(.18, .55)],
    [Offset(.43, .27), Offset(.47, .20), Offset(.54, .19), Offset(.58, .23), Offset(.62, .20), Offset(.69, .23), Offset(.76, .18), Offset(.84, .23), Offset(.93, .29), Offset(.90, .40), Offset(.83, .40), Offset(.79, .47), Offset(.73, .43), Offset(.68, .39), Offset(.64, .48), Offset(.57, .41), Offset(.51, .40), Offset(.48, .34)],
    [Offset(.48, .43), Offset(.55, .45), Offset(.60, .52), Offset(.58, .64), Offset(.54, .76), Offset(.50, .68), Offset(.47, .56)],
    [Offset(.77, .50), Offset(.83, .53), Offset(.87, .60), Offset(.86, .69), Offset(.82, .73), Offset(.78, .65), Offset(.75, .57)],
    [Offset(.92, .77), Offset(.97, .78), Offset(.98, .84), Offset(.94, .88), Offset(.91, .83)],
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final dotPaint = Paint()..style = PaintingStyle.fill;
    final double stepX = math.max(5.8, size.width / 72).toDouble();
    final double stepY = stepX * .92;
    final polygons = _continents.map((points) => points.map((p) => Offset(p.dx * size.width, p.dy * size.height)).toList()).toList();

    for (double y = 0; y <= size.height; y += stepY) {
      for (double x = 0; x <= size.width; x += stepX) {
        final point = Offset(x, y);
        if (_insideAny(point, polygons)) {
          final fade = (1 - ((y / size.height) - .48).abs() * .55).clamp(.24, .72).toDouble();
          dotPaint.color = const Color(0xFF566174).withOpacity(fade * .45);
          canvas.drawCircle(point, 1.05, dotPaint);
        }
      }
    }

    final points = [
      Offset(size.width * .17, size.height * .30),
      Offset(size.width * .51, size.height * .30),
      Offset(size.width * .64, size.height * .37),
      Offset(size.width * .82, size.height * .52),
    ];
    final routePaint = Paint()
      ..color = const Color(0xFF6B91C8).withOpacity(.25)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1;
    for (var i = 0; i < points.length - 1; i++) {
      final start = points[i];
      final end = points[i + 1];
      final control = Offset((start.dx + end.dx) / 2, math.min(start.dy, end.dy) - 20);
      final path = Path()..moveTo(start.dx, start.dy)..quadraticBezierTo(control.dx, control.dy, end.dx, end.dy);
      canvas.drawPath(path, routePaint);
    }

    final glow = (math.sin(phase * math.pi * 2) + 1) / 2;
    final hubs = [points[0], points[1], points[2], points[3]];
    for (var i = 0; i < hubs.length; i++) {
      final p = hubs[i];
      final isMain = i == 2;
      final radius = isMain ? 3.4 + glow * 2 : 2.4 + glow * 1.1;
      final halo = Paint()..color = (isMain ? _blue : Colors.white).withOpacity(.08 + glow * .09);
      canvas.drawCircle(p, radius * 3.2, halo);
      final core = Paint()..color = isMain ? const Color(0xFFE8F1FF) : const Color(0xFFC4D2E6);
      canvas.drawCircle(p, radius, core);
    }
  }

  bool _insideAny(Offset point, List<List<Offset>> polygons) {
    for (final polygon in polygons) {
      if (_insidePolygon(point, polygon)) return true;
    }
    return false;
  }

  bool _insidePolygon(Offset point, List<Offset> polygon) {
    var inside = false;
    var j = polygon.length - 1;
    for (var i = 0; i < polygon.length; i++) {
      final a = polygon[i];
      final b = polygon[j];
      final crosses = ((a.dy > point.dy) != (b.dy > point.dy)) &&
          (point.dx < (b.dx - a.dx) * (point.dy - a.dy) / ((b.dy - a.dy) == 0 ? .0001 : (b.dy - a.dy)) + a.dx);
      if (crosses) inside = !inside;
      j = i;
    }
    return inside;
  }

  @override
  bool shouldRepaint(covariant _WorldMapPainter oldDelegate) => oldDelegate.phase != phase;
}

class _HomeInfoPanel extends StatelessWidget {
  const _HomeInfoPanel({
    required this.subscription,
    required this.serverTitle,
    required this.serverSubtitle,
    required this.busy,
    required this.onServerTap,
    required this.onAccountTap,
    required this.onRefresh,
  });

  final ProxySubscription? subscription;
  final String serverTitle;
  final String serverSubtitle;
  final bool busy;
  final VoidCallback onServerTap;
  final VoidCallback onAccountTap;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    final sub = subscription;
    final total = sub?.totalBytes ?? 0;
    final hasQuota = total > 0;
    final progress = hasQuota ? (sub!.usedBytes / total).clamp(0.0, 1.0).toDouble() : 0.0;
    final empty = sub == null || sub.nodes.isEmpty;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12),
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
      decoration: BoxDecoration(
        color: _surface.withOpacity(.97),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26), bottom: Radius.circular(22)),
        border: Border.all(color: _line.withOpacity(.85)),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(.28), blurRadius: 30, offset: const Offset(0, -6))],
      ),
      child: Column(
        children: [
          InkWell(
            onTap: onServerTap,
            borderRadius: BorderRadius.circular(18),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(11, 10, 10, 11),
              child: Row(
                children: [
                  Container(
                    width: 43,
                    height: 43,
                    decoration: BoxDecoration(color: _blue.withOpacity(.16), shape: BoxShape.circle),
                    child: const Icon(Icons.public_rounded, color: _blue, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(serverTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14)),
                        const SizedBox(height: 3),
                        Text(serverSubtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: _muted, fontSize: 10.5)),
                      ],
                    ),
                  ),
                  if (empty)
                    _TinyAction(icon: Icons.add_rounded, label: 'افزودن', onTap: onAccountTap)
                  else
                    const Icon(Icons.chevron_left_rounded, color: _muted),
                ],
              ),
            ),
          ),
          const Divider(height: 1, color: _line),
          InkWell(
            onTap: onAccountTap,
            borderRadius: BorderRadius.circular(16),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(13, 12, 10, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(sub?.name ?? 'اشتراکی انتخاب نشده',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5)),
                      ),
                      if (sub != null && _isBuiltInSubscription(sub)) const _BuiltInPill(),
                      const Icon(Icons.chevron_left_rounded, color: _muted),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    sub == null
                        ? 'یک لینک اشتراک اضافه کن'
                        : hasQuota
                            ? '${formatBytes(sub.remainingBytes)} باقی‌مانده از ${formatBytes(total)}'
                            : sub.quota,
                    style: const TextStyle(color: _muted, fontSize: 10.5),
                  ),
                  if (hasQuota) ...[
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(3),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 4,
                        backgroundColor: _line,
                        color: progress > .9 ? _red : _blue,
                      ),
                    ),
                  ],
                  const SizedBox(height: 4),
                  Text(
                    sub?.expiry ?? 'برای دیدن جزئیات، اشتراک‌ها را باز کن',
                    style: const TextStyle(color: Color(0xFF7F8999), fontSize: 10),
                  ),
                ],
              ),
            ),
          ),
          if (empty)
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 4),
              child: _SmallOutlineButton(
                label: busy ? 'در حال به‌روزرسانی…' : 'دریافت سرورها',
                icon: Icons.sync_rounded,
                onTap: busy ? () {} : () => onRefresh(),
              ),
            ),
        ],
      ),
    );
  }
}

bool _isBuiltInSubscription(ProxySubscription subscription) =>
    subscription.id == 'sub-official' || subscription.url == AppState.officialSubscriptionUrl;

class _BuiltInPill extends StatelessWidget {
  const _BuiltInPill();
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(left: 6),
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
        decoration: BoxDecoration(color: _blue.withOpacity(.12), borderRadius: BorderRadius.circular(20)),
        child: const Text('پیش‌فرض', style: TextStyle(color: _blue, fontSize: 9, fontWeight: FontWeight.w800)),
      );
}

class _PowerPreviewButton extends StatelessWidget {
  const _PowerPreviewButton({required this.active, required this.onTap});
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accent = active ? _green : _blue;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 450),
        curve: Curves.easeOutCubic,
        width: 188,
        height: 94,
        padding: const EdgeInsets.all(7),
        decoration: BoxDecoration(
          color: active ? const Color(0xFF102B1D) : _surface,
          borderRadius: BorderRadius.circular(70),
          border: Border.all(color: active ? _green.withOpacity(.85) : _line, width: 2),
          boxShadow: [
            BoxShadow(color: accent.withOpacity(active ? .24 : .12), blurRadius: active ? 40 : 28, spreadRadius: 3),
            const BoxShadow(color: Colors.black54, blurRadius: 18, offset: Offset(0, 8)),
          ],
        ),
        child: AnimatedAlign(
          duration: const Duration(milliseconds: 500),
          curve: Curves.easeOutBack,
          alignment: active ? Alignment.centerLeft : Alignment.centerRight,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 350),
            width: 76,
            height: 76,
            decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle, boxShadow: [BoxShadow(color: accent.withOpacity(.18), blurRadius: 22)]),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              child: Icon(active ? Icons.check_rounded : Icons.power_settings_new_rounded, key: ValueKey(active), size: 34, color: accent),
            ),
          ),
        ),
      ),
    );
  }
}

class _AutoServerTile extends StatelessWidget {
  const _AutoServerTile({required this.selected, required this.bestNode, required this.onTap});
  final bool selected;
  final ProxyNode? bestNode;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      decoration: BoxDecoration(
        color: selected ? _blue.withOpacity(.13) : _surface2,
        border: Border.all(color: selected ? _blue.withOpacity(.7) : _line),
        borderRadius: BorderRadius.circular(18),
      ),
      child: ListTile(
        onTap: onTap,
        leading: Container(width: 42, height: 42, decoration: const BoxDecoration(color: _blue, shape: BoxShape.circle), child: const Icon(Icons.bolt_rounded, color: Colors.white)),
        title: const Text('انتخاب خودکار', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14)),
        subtitle: Text(bestNode == null ? 'سروری برای انتخاب نیست' : 'سریع‌ترین سرور: ${bestNode!.name}', style: const TextStyle(color: _muted, fontSize: 10)),
        trailing: selected ? const Icon(Icons.check_circle_rounded, color: _blue) : const Icon(Icons.radio_button_unchecked_rounded, color: _muted),
      ),
    );
  }
}

class _PingBadge extends StatelessWidget {
  const _PingBadge({required this.ping});
  final int ping;

  @override
  Widget build(BuildContext context) {
    if (ping <= 0) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(color: _muted.withOpacity(.10), borderRadius: BorderRadius.circular(30)),
        child: const Text('تست نشده', style: TextStyle(color: _muted, fontWeight: FontWeight.w700, fontSize: 10)),
      );
    }
    final color = ping < 80 ? _green : ping < 180 ? const Color(0xFFF2B84B) : _red;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(color: color.withOpacity(.11), borderRadius: BorderRadius.circular(30)),
      child: Text('${faNum(ping)} ms', style: TextStyle(color: color, fontWeight: FontWeight.w900, fontSize: 10)),
    );
  }
}

class _PageHeader extends StatelessWidget {
  const _PageHeader({required this.title, required this.onBack});
  final String title;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(17, 12, 17, 8),
      child: Row(
        children: [
          _RoundIconButton(icon: Icons.arrow_forward_rounded, onTap: onBack, tooltip: 'بازگشت'),
          const Spacer(),
          Text(title, style: const TextStyle(fontSize: 25, fontWeight: FontWeight.w900)),
          const Spacer(),
          const SizedBox(width: 44),
        ],
      ),
    );
  }
}

class _ProfileCard extends StatelessWidget {
  const _ProfileCard({required this.title, required this.subtitle});
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: _surface, borderRadius: BorderRadius.circular(22), border: Border.all(color: _line)),
      child: Row(
        children: [
          Container(width: 54, height: 54, decoration: BoxDecoration(color: _blue.withOpacity(.14), shape: BoxShape.circle), child: const Icon(Icons.person_outline_rounded, color: _blue, size: 29)),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900)),
                const SizedBox(height: 4),
                Text(subtitle, style: const TextStyle(color: _muted, fontSize: 11), maxLines: 2),
              ],
            ),
          ),
          const Icon(Icons.verified_user_outlined, color: _blue),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title);
  final String title;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3),
        child: Text(title, style: const TextStyle(color: _muted, fontSize: 13, fontWeight: FontWeight.w800)),
      );
}

class _SettingsCard extends StatelessWidget {
  const _SettingsCard({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(color: _surface, borderRadius: BorderRadius.circular(22), border: Border.all(color: _line)),
        child: Column(children: children),
      );
}

class _SettingSwitchRow extends StatelessWidget {
  const _SettingSwitchRow({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
        child: Row(
          children: [
            _IconTile(icon: icon, color: iconColor),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                  if (subtitle != null) ...[
                    const SizedBox(height: 4),
                    Text(subtitle!, style: const TextStyle(color: _muted, fontSize: 10, height: 1.45)),
                  ],
                ],
              ),
            ),
            Switch.adaptive(value: value, onChanged: onChanged, activeColor: _green),
          ],
        ),
      );
}

class _SettingValueRow extends StatelessWidget {
  const _SettingValueRow({required this.icon, required this.iconColor, required this.title, required this.onTap, this.value, this.subtitle});
  final IconData icon;
  final Color iconColor;
  final String title;
  final String? value;
  final String? subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
          child: Row(
            children: [
              _IconTile(icon: icon, color: iconColor),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                  if (subtitle != null) Text(subtitle!, style: const TextStyle(color: _muted, fontSize: 10)),
                ]),
              ),
              if (value != null) Text(value!, style: const TextStyle(color: _muted, fontSize: 12)),
              const SizedBox(width: 8),
              const Icon(Icons.chevron_left_rounded, color: _muted, size: 20),
            ],
          ),
        ),
      );
}

class _StaticSettingRow extends StatelessWidget {
  const _StaticSettingRow({required this.icon, required this.iconColor, required this.title, required this.value});
  final IconData icon;
  final Color iconColor;
  final String title;
  final String value;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 13),
        child: Row(children: [
          _IconTile(icon: icon, color: iconColor),
          const SizedBox(width: 12),
          Expanded(child: Text(title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800))),
          Text(value, style: const TextStyle(color: _muted, fontSize: 11)),
        ]),
      );
}

class _IconTile extends StatelessWidget {
  const _IconTile({required this.icon, required this.color});
  final IconData icon;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
        width: 41,
        height: 41,
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(12), boxShadow: [BoxShadow(color: color.withOpacity(.22), blurRadius: 13, offset: const Offset(0, 4))]),
        child: Icon(icon, color: Colors.white, size: 21),
      );
}

class _FlagBubble extends StatelessWidget {
  const _FlagBubble({required this.flag, this.size = 40});
  final String flag;
  final double size;
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: _surface2, shape: BoxShape.circle, border: Border.all(color: _line)),
        child: Text(flag, style: TextStyle(fontSize: size * .48)),
      );
}

class _RoundIconButton extends StatelessWidget {
  const _RoundIconButton({required this.icon, required this.onTap, required this.tooltip});
  final IconData icon;
  final VoidCallback onTap;
  final String tooltip;
  @override
  Widget build(BuildContext context) => Tooltip(
        message: tooltip,
        child: Material(
          color: _surface,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(width: 43, height: 43, child: Icon(icon, color: const Color(0xFFC5CCD8), size: 21)),
          ),
        ),
      );
}

class _TinyAction extends StatelessWidget {
  const _TinyAction({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(40),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
          child: Row(children: [Icon(icon, size: 16, color: _blue), const SizedBox(width: 5), Text(label, style: const TextStyle(color: _blue, fontSize: 11, fontWeight: FontWeight.w800))]),
        ),
      );
}

class _MiniIconButton extends StatelessWidget {
  const _MiniIconButton({required this.icon, required this.onTap, this.danger = false});
  final IconData icon;
  final VoidCallback onTap;
  final bool danger;
  @override
  Widget build(BuildContext context) => IconButton(
        onPressed: onTap,
        visualDensity: VisualDensity.compact,
        icon: Icon(icon, size: 19, color: danger ? _red : _muted),
      );
}

class _ActivePill extends StatelessWidget {
  const _ActivePill();
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(color: _green.withOpacity(.12), borderRadius: BorderRadius.circular(30)),
        child: const Text('فعال', style: TextStyle(color: _green, fontSize: 10, fontWeight: FontWeight.w900)),
      );
}

class _PrimaryButton extends StatelessWidget {
  const _PrimaryButton({required this.label, required this.icon, required this.onTap});
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          onPressed: onTap,
          icon: Icon(icon, size: 19),
          label: Text(label, style: const TextStyle(fontWeight: FontWeight.w900)),
          style: FilledButton.styleFrom(
            backgroundColor: _blue,
            foregroundColor: Colors.white,
            minimumSize: const Size.fromHeight(52),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          ),
        ),
      );
}

class _SecondaryButton extends StatelessWidget {
  const _SecondaryButton({required this.label, required this.icon, required this.onTap, this.danger = false});
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool danger;
  @override
  Widget build(BuildContext context) => SizedBox(
        width: double.infinity,
        child: OutlinedButton.icon(
          onPressed: onTap,
          icon: Icon(icon, size: 18),
          label: Text(label, style: const TextStyle(fontWeight: FontWeight.w800)),
          style: OutlinedButton.styleFrom(
            foregroundColor: danger ? _red : const Color(0xFFD5DBE6),
            side: BorderSide(color: danger ? _red.withOpacity(.35) : _line),
            minimumSize: const Size.fromHeight(48),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
          ),
        ),
      );
}

class _SmallOutlineButton extends StatelessWidget {
  const _SmallOutlineButton({required this.label, required this.icon, required this.onTap});
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
        onPressed: onTap,
        icon: Icon(icon, size: 15),
        label: Text(label, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800)),
        style: OutlinedButton.styleFrom(
          foregroundColor: const Color(0xFFC7CFDC),
          side: const BorderSide(color: _line),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
}

class _SmallNote extends StatelessWidget {
  const _SmallNote({required this.text});
  final String text;
  @override
  Widget build(BuildContext context) => Text(
        text,
        textAlign: TextAlign.center,
        style: const TextStyle(color: Color(0xFF7F8999), fontSize: 10, height: 1.5),
      );
}

class _EmptyCard extends StatelessWidget {
  const _EmptyCard({required this.icon, required this.title, required this.subtitle});
  final IconData icon;
  final String title;
  final String subtitle;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(color: _surface, borderRadius: BorderRadius.circular(20), border: Border.all(color: _line)),
        child: Column(children: [
          Icon(icon, color: _muted, size: 30),
          const SizedBox(height: 10),
          Text(title, style: const TextStyle(fontWeight: FontWeight.w900)),
          const SizedBox(height: 5),
          Text(subtitle, textAlign: TextAlign.center, style: const TextStyle(color: _muted, fontSize: 11)),
        ]),
      );
}

class _SheetShell extends StatelessWidget {
  const _SheetShell({required this.child, this.height});
  final Widget child;
  final double? height;
  @override
  Widget build(BuildContext context) => Container(
        height: height,
        decoration: const BoxDecoration(
          color: _surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          border: Border(top: BorderSide(color: _line)),
        ),
        child: SafeArea(top: false, child: child),
      );
}

class _SheetHandle extends StatelessWidget {
  const _SheetHandle();
  @override
  Widget build(BuildContext context) => Center(
        child: Container(width: 42, height: 4, decoration: BoxDecoration(color: const Color(0xFF525B6B), borderRadius: BorderRadius.circular(10))),
      );
}

class _DarkDialog extends StatelessWidget {
  const _DarkDialog({
    required this.title,
    required this.primaryLabel,
    required this.onPrimary,
    this.description,
    this.content,
    this.danger = false,
  });
  final String title;
  final String primaryLabel;
  final VoidCallback onPrimary;
  final String? description;
  final Widget? content;
  final bool danger;
  @override
  Widget build(BuildContext context) => AlertDialog(
        backgroundColor: _surface2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(23), side: const BorderSide(color: _line)),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
        content: description == null && content == null
            ? null
            : Column(mainAxisSize: MainAxisSize.min, children: [
                if (description != null) Text(description!, style: const TextStyle(color: _muted, fontSize: 12, height: 1.5)),
                if (description != null && content != null) const SizedBox(height: 15),
                if (content != null) content!,
              ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('انصراف')),
          FilledButton(
            onPressed: onPrimary,
            style: FilledButton.styleFrom(backgroundColor: danger ? _red : _blue, foregroundColor: Colors.white),
            child: Text(primaryLabel),
          ),
        ],
      );
}
