part of '../main.dart';

// ---------------------------------------------------------------- servers

class _ServersView extends StatefulWidget {
  const _ServersView({super.key, required this.state, required this.onToast});

  final AppState state;
  final void Function(String message) onToast;

  @override
  State<_ServersView> createState() => _ServersViewState();
}

class _ServersViewState extends State<_ServersView> {
  String _query = '';
  int _sort = 0;

  AppState get state => widget.state;

  List<ProxyNode> get _nodes {
    var nodes = <ProxyNode>[...state.activeNodes];
    final query = _query.trim().toLowerCase();
    if (query.isNotEmpty) {
      nodes = nodes
          .where((node) =>
              node.name.toLowerCase().contains(query) ||
              node.country.contains(query) ||
              node.host.toLowerCase().contains(query))
          .toList();
    }
    int rank(ProxyNode node) => node.ping <= 0 ? 1 << 30 : node.ping;
    if (_sort == 1) {
      nodes.sort((a, b) => a.name.compareTo(b.name));
    } else if (_sort == 2) {
      nodes.sort((a, b) => a.country.compareTo(b.country));
    } else {
      nodes.sort((a, b) => rank(a).compareTo(rank(b)));
    }
    return nodes;
  }

  Future<void> _pick(ProxyNode node) async {
    await state.selectNode(node);
    if (state.isConnected) await state.connect();
  }

  @override
  Widget build(BuildContext context) {
    final nodes = _nodes;
    final selected = state.selectedNode;
    final measured = state.activeNodes.where((node) => node.ping > 0).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 4, 18, 8),
          child: Row(
            children: [
              const Text('سرورها',
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900)),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                    color: _surface2, borderRadius: BorderRadius.circular(20)),
                child: Text(
                  '${faNum(state.activeNodes.length)} سرور',
                  style: const TextStyle(
                      fontSize: 9, color: _muted, fontWeight: FontWeight.w800),
                ),
              ),
              const Spacer(),
              _SmallButton(
                label: state.busy ? 'در حال تست…' : 'تست پینگ',
                icon: AppIcons.gauge,
                onTap: () async {
                  await state.testAllLatency();
                  widget.onToast(
                      'پینگ ${faNum(state.activeNodes.length)} سرور اندازه‌گیری شد.');
                },
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: TextField(
            onChanged: (value) => setState(() => _query = value),
            textDirection: TextDirection.rtl,
            style: const TextStyle(fontSize: 12),
            decoration: InputDecoration(
              hintText: 'جست‌وجوی نام، کشور یا آدرس…',
              prefixIcon: const Padding(
                padding: EdgeInsets.only(right: 14, left: 8),
                child: AppIcon(AppIcons.search, size: 16, color: _dim),
              ),
              prefixIconConstraints: const BoxConstraints(minWidth: 40),
              isDense: true,
            ),
          ),
        ),
        const SizedBox(height: 10),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: _AutoServerCard(state: state),
        ),
        const SizedBox(height: 10),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              _SortChip(
                  label: 'سریع‌ترین',
                  selected: _sort == 0,
                  onTap: () => setState(() => _sort = 0)),
              const SizedBox(width: 7),
              _SortChip(
                  label: 'نام',
                  selected: _sort == 1,
                  onTap: () => setState(() => _sort = 1)),
              const SizedBox(width: 7),
              _SortChip(
                  label: 'کشور',
                  selected: _sort == 2,
                  onTap: () => setState(() => _sort = 2)),
              const Spacer(),
              Text(
                '${faNum(measured)} اندازه‌گیری‌شده',
                style: const TextStyle(fontSize: 9, color: _dim),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: nodes.isEmpty
              ? ListView(
                  padding: const EdgeInsets.all(14),
                  children: const <Widget>[
                    _EmptyState(
                      icon: AppIcons.server,
                      title: 'سروری در این اشتراک نیست',
                      subtitle:
                          'از تب «اشتراک» یک لینک یا کانفیگ اضافه کنید تا سرورها اینجا ظاهر شوند.',
                    ),
                  ],
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(14, 2, 14, 20),
                  physics: const BouncingScrollPhysics(),
                  itemCount: nodes.length,
                  separatorBuilder: (context, index) =>
                      const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final node = nodes[index];
                    return _NodeCard(
                      node: node,
                      selected: selected?.id == node.id,
                      running: state.isConnected &&
                          state.connectedNode?.id == node.id,
                      onTap: () => _pick(node),
                      onLongPress: () => _showNodeSheet(context, node),
                    );
                  },
                ),
        ),
      ],
    );
  }

  void _showNodeSheet(BuildContext context, ProxyNode node) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) =>
          _NodeSheet(state: state, node: node, onToast: widget.onToast),
    );
  }
}

class _SortChip extends StatelessWidget {
  const _SortChip(
      {required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? _blue.fade(.14) : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: selected ? _blue.fade(.4) : _line),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 9.5,
            fontWeight: FontWeight.w800,
            color: selected ? _blue : _dim,
          ),
        ),
      ),
    );
  }
}

class _AutoServerCard extends StatelessWidget {
  const _AutoServerCard({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final enabled = state.settings.autoSwitch;
    final progress = state.probeSeconds == 0
        ? 0.0
        : 1 - (state.probeCountdown / state.probeSeconds).clamp(0.0, 1.0);
    return Container(
      padding: const EdgeInsets.fromLTRB(13, 11, 13, 13),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: <Color>[_cyan.fade(enabled ? .10 : .04), _surface.fade(.92)],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: enabled ? _cyan.fade(.32) : _lineSoft),
      ),
      child: Column(
        children: [
          Row(
            children: [
              _IconBadge(AppIcons.radar, _cyan),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Text('حالت خودکار',
                            style: TextStyle(
                                fontSize: 12.5, fontWeight: FontWeight.w900)),
                        const SizedBox(width: 6),
                        if (state.automatic)
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                                color: _green.fade(.14),
                                borderRadius: BorderRadius.circular(20)),
                            child: const Text('فعال',
                                style: TextStyle(
                                    fontSize: 8.5,
                                    color: _green,
                                    fontWeight: FontWeight.w900)),
                          ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      enabled
                          ? 'هر ${faNum(state.probeSeconds)} ثانیه همهٔ سرورها تست و تونل روی سریع‌ترین تنظیم می‌شود.'
                          : 'با روشن‌کردن این گزینه، سرورها هر ${faNum(state.probeSeconds)} ثانیه سنجیده می‌شوند.',
                      style: const TextStyle(
                          fontSize: 9.5, color: _muted, height: 1.55),
                    ),
                  ],
                ),
              ),
              Transform.scale(
                scale: .8,
                child: Switch.adaptive(
                  value: enabled,
                  activeTrackColor: _cyan.fade(.5),
                  activeThumbColor: _cyan,
                  inactiveTrackColor: _line,
                  onChanged: (value) =>
                      state.setSettings((draft) => draft.autoSwitch = value),
                ),
              ),
            ],
          ),
          if (enabled) ...<Widget>[
            const SizedBox(height: 10),
            Row(
              children: [
                Text(
                  'تست بعدی در ${faNum(state.probeCountdown)} ثانیه',
                  style: const TextStyle(fontSize: 9, color: _muted),
                ),
                const Spacer(),
                if (state.bestPing != null)
                  Text(
                    'بهترین: ${faNum(state.bestPing!)}ms',
                    style: const TextStyle(
                        fontSize: 9,
                        color: _green,
                        fontWeight: FontWeight.w800),
                  ),
                if (state.autoSwitches > 0) ...<Widget>[
                  const SizedBox(width: 8),
                  Text(
                    'جابه‌جایی: ${faNum(state.autoSwitches)}',
                    style: const TextStyle(fontSize: 9, color: _dim),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: progress.toDouble(),
                minHeight: 4,
                backgroundColor: _lineSoft,
                valueColor: const AlwaysStoppedAnimation<Color>(_cyan),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _NodeCard extends StatelessWidget {
  const _NodeCard({
    required this.node,
    required this.selected,
    required this.running,
    required this.onTap,
    required this.onLongPress,
  });

  final ProxyNode node;
  final bool selected;
  final bool running;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 240),
        padding: const EdgeInsets.fromLTRB(11, 10, 11, 10),
        decoration: BoxDecoration(
          color: selected ? _blue.fade(.09) : _surface.fade(.9),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: selected ? _blue.fade(.42) : _lineSoft),
        ),
        child: Row(
          children: [
            _FlagBubble(flag: node.flag, active: selected),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          node.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 12, fontWeight: FontWeight.w800),
                        ),
                      ),
                      if (running) ...<Widget>[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 5, vertical: 2),
                          decoration: BoxDecoration(
                              color: _green.fade(.16),
                              borderRadius: BorderRadius.circular(20)),
                          child: const Text('وصل',
                              style: TextStyle(
                                  fontSize: 7.5,
                                  color: _green,
                                  fontWeight: FontWeight.w900)),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${node.country} · ${node.protocol}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 9, color: _muted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                _PingBadge(ping: node.ping),
                const SizedBox(height: 5),
                Text(
                  node.endpoint,
                  textDirection: TextDirection.ltr,
                  style: const TextStyle(fontSize: 7.5, color: _dim),
                ),
              ],
            ),
            const SizedBox(width: 8),
            AnimatedContainer(
              duration: const Duration(milliseconds: 240),
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: selected ? _blue : Colors.transparent,
                border: Border.all(color: selected ? _blue : _line),
              ),
              child: selected
                  ? const Center(
                      child: AppIcon(AppIcons.check,
                          size: 11, color: Colors.white))
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}

class _NodeSheet extends StatelessWidget {
  const _NodeSheet(
      {required this.state, required this.node, required this.onToast});

  final AppState state;
  final ProxyNode node;
  final void Function(String message) onToast;

  Future<void> _rename(BuildContext context) async {
    final controller = TextEditingController(text: node.name);
    final name = await showDialog<String>(
      context: context,
      builder: (dialogContext) => _DarkDialog(
        title: 'نام جدید سرور',
        primaryLabel: 'ذخیره',
        onPrimary: () => Navigator.pop(dialogContext, controller.text),
        content: TextField(
          controller: controller,
          autofocus: true,
          style: const TextStyle(fontSize: 12),
          decoration: const InputDecoration(hintText: 'نام سرور'),
        ),
      ),
    );
    if (name != null && name.trim().isNotEmpty) {
      await state.renameNode(node, name);
      onToast('نام سرور به‌روزرسانی شد.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return _SheetShell(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const _SheetHandle(),
            const SizedBox(height: 14),
            Row(
              children: [
                _FlagBubble(flag: node.flag, size: 44),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(node.name,
                          style: const TextStyle(
                              fontSize: 14, fontWeight: FontWeight.w900)),
                      const SizedBox(height: 3),
                      Text(
                        '${node.country} · ${node.protocol}',
                        style: const TextStyle(fontSize: 10, color: _muted),
                      ),
                    ],
                  ),
                ),
                _PingBadge(ping: node.ping),
              ],
            ),
            const SizedBox(height: 16),
            _DetailTile(
                label: 'آدرس',
                value: node.endpoint,
                ltr: true,
                icon: AppIcons.network),
            _DetailTile(
                label: 'شبکه',
                value: node.network,
                ltr: true,
                icon: AppIcons.route),
            _DetailTile(
                label: 'امنیت',
                value: node.security,
                ltr: true,
                icon: AppIcons.lock),
            if ((node.sni ?? '').isNotEmpty)
              _DetailTile(
                  label: 'SNI',
                  value: node.sni!,
                  ltr: true,
                  icon: AppIcons.shield),
            _DetailTile(
                label: 'هستهٔ پیشنهادی',
                value: state.resolvedCore.label,
                icon: AppIcons.cpu),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _GhostButton(
                    label: 'تست پینگ',
                    icon: AppIcons.gauge,
                    onTap: () async {
                      await state.testLatency(node);
                      onToast(
                          'پینگ: ${node.ping > 0 ? '${faNum(node.ping)} میلی‌ثانیه' : 'بدون پاسخ'}');
                    },
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: _GhostButton(
                    label: 'تغییر نام',
                    icon: AppIcons.pencil,
                    onTap: () => _rename(context),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 9),
            _GhostButton(
              label: 'حذف این سرور',
              icon: AppIcons.trash,
              danger: true,
              onTap: () async {
                Navigator.pop(context);
                await state.deleteNode(node);
                onToast('سرور حذف شد.');
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _DetailTile extends StatelessWidget {
  const _DetailTile(
      {required this.label,
      required this.value,
      required this.icon,
      this.ltr = false});

  final String label;
  final String value;
  final String icon;
  final bool ltr;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          AppIcon(icon, size: 13, color: _dim),
          const SizedBox(width: 8),
          Text(label, style: const TextStyle(fontSize: 10, color: _muted)),
          const Spacer(),
          Flexible(
            child: Text(
              value,
              textDirection: ltr ? TextDirection.ltr : null,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}
