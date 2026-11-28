part of '../main.dart';

// ------------------------------------------------------------ subscription

class _SubscriptionsView extends StatefulWidget {
  const _SubscriptionsView(
      {super.key, required this.state, required this.onToast});

  final AppState state;
  final void Function(String message) onToast;

  @override
  State<_SubscriptionsView> createState() => _SubscriptionsViewState();
}

class _SubscriptionsViewState extends State<_SubscriptionsView> {
  String? _expanded;

  AppState get state => widget.state;

  Future<void> _refreshAll() async {
    final message = await state.refreshAll();
    widget.onToast(message);
    if (mounted) setState(() {});
  }

  Future<void> _addLink() async {
    final controller = TextEditingController();
    final url = await showDialog<String>(
      context: context,
      builder: (dialogContext) => _DarkDialog(
        title: 'افزودن اشتراک',
        primaryLabel: 'دانلود',
        description:
            'لینک اشتراک یا یک کانفیگ (vless، vmess، trojan، ss، hysteria2…) را وارد کنید.',
        onPrimary: () => Navigator.pop(dialogContext, controller.text),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLines: 3,
          minLines: 1,
          textDirection: TextDirection.ltr,
          style: const TextStyle(fontSize: 11),
          decoration:
              const InputDecoration(hintText: 'https://example.com/sub'),
        ),
      ),
    );
    if (url == null || url.trim().isEmpty) return;
    final message = await state.importContent(url);
    widget.onToast(message);
    if (mounted) setState(() {});
  }

  Future<void> _pasteConfig(ProxySubscription? target) async {
    final controller = TextEditingController();
    final text = await showDialog<String>(
      context: context,
      builder: (dialogContext) => _DarkDialog(
        title: target == null ? 'چسباندن کانفیگ' : 'افزودن به «${target.name}»',
        primaryLabel: 'ذخیره',
        description:
            'هر تعداد کانفیگ را می‌توانید در یک خط یا چند خط بچسبانید.',
        onPrimary: () => Navigator.pop(dialogContext, controller.text),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLines: 4,
          minLines: 2,
          textDirection: TextDirection.ltr,
          style: const TextStyle(fontSize: 10.5),
          decoration: const InputDecoration(hintText: 'vless://…'),
        ),
      ),
    );
    if (text == null || text.trim().isEmpty) return;
    final message = target == null
        ? await state.importContent(text)
        : await state.importContentTo(target, text);
    widget.onToast(message);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final subscriptions = state.subscriptions;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 4, 18, 10),
          child: Row(
            children: [
              const Text('اشتراک‌ها',
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900)),
              const Spacer(),
              _SmallButton(
                label: state.busy ? 'صبر…' : 'به‌روزرسانی',
                icon: AppIcons.refresh,
                onTap: state.busy ? () {} : _refreshAll,
              ),
              const SizedBox(width: 7),
              GestureDetector(
                onTap: _addLink,
                child: Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: _blue.fade(.16),
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(color: _blue.fade(.4)),
                  ),
                  child: const Center(
                      child: AppIcon(AppIcons.plus, size: 15, color: _blue)),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 20),
            physics: const BouncingScrollPhysics(),
            children: [
              if (subscriptions.isEmpty)
                const _EmptyState(
                  icon: AppIcons.layers,
                  title: 'هنوز اشتراکی ندارید',
                  subtitle:
                      'یک لینک اشتراک اضافه کنید یا کانفیگ‌ها را مستقیم بچسبانید.',
                ),
              for (final item in subscriptions) ...<Widget>[
                _SubscriptionCard(
                  subscription: item,
                  state: state,
                  expanded: _expanded == item.id,
                  onToggleExpand: () => setState(
                      () => _expanded = _expanded == item.id ? null : item.id),
                  onToast: widget.onToast,
                  onAddConfig: () => _pasteConfig(item),
                ),
                const SizedBox(height: 10),
              ],
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: _GhostButton(
                        label: 'لینک اشتراک',
                        icon: AppIcons.globe,
                        onTap: _addLink),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: _GhostButton(
                        label: 'چسباندن کانفیگ',
                        icon: AppIcons.copy,
                        onTap: () => _pasteConfig(null)),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const _Note(
                'اشتراک‌ها پس از هر به‌روزرسانی دوباره تست می‌شوند؛ در حالت خودکار سرور سریع‌تر به‌صورت خودکار انتخاب می‌شود.',
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SubscriptionCard extends StatelessWidget {
  const _SubscriptionCard({
    required this.subscription,
    required this.state,
    required this.expanded,
    required this.onToggleExpand,
    required this.onToast,
    required this.onAddConfig,
  });

  final ProxySubscription subscription;
  final AppState state;
  final bool expanded;
  final VoidCallback onToggleExpand;
  final void Function(String message) onToast;
  final VoidCallback onAddConfig;

  bool get _active => state.activeSubscription?.id == subscription.id;

  @override
  Widget build(BuildContext context) {
    final total = subscription.totalBytes;
    final used = subscription.usedBytes;
    final progress = total > 0 ? (used / total).clamp(0.0, 1.0) : 0.0;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 260),
      padding: const EdgeInsets.fromLTRB(13, 12, 13, 12),
      decoration: BoxDecoration(
        color: _surface.fade(.92),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _active ? _blue.fade(.42) : _lineSoft),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _IconBadge(_active ? AppIcons.shieldCheck : AppIcons.layers,
                  _active ? _green : _violet),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            subscription.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 12.5, fontWeight: FontWeight.w900),
                          ),
                        ),
                        if (_active) ...<Widget>[
                          const SizedBox(width: 5),
                          const AppIcon(AppIcons.check,
                              size: 12, color: _green),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${subscription.kind} · ${faNum(subscription.nodes.length)} سرور',
                      style: const TextStyle(fontSize: 9.5, color: _muted),
                    ),
                  ],
                ),
              ),
              GestureDetector(
                onTap: onToggleExpand,
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: AnimatedRotation(
                    turns: expanded ? .5 : 0,
                    duration: const Duration(milliseconds: 240),
                    child: const AppIcon(AppIcons.chevronDown,
                        size: 16, color: _muted),
                  ),
                ),
              ),
            ],
          ),
          if (total > 0) ...<Widget>[
            const SizedBox(height: 11),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: progress.toDouble(),
                minHeight: 5,
                backgroundColor: _lineSoft,
                valueColor: AlwaysStoppedAnimation<Color>(
                    progress > .9 ? _red : _violet),
              ),
            ),
            const SizedBox(height: 7),
            Row(
              children: [
                Text(
                  '${formatBytes(used)} از ${formatBytes(total)}',
                  style: const TextStyle(fontSize: 9, color: _muted),
                ),
                const Spacer(),
                Text(
                  subscription.expiry,
                  style: const TextStyle(fontSize: 9, color: _dim),
                ),
              ],
            ),
          ],
          if (expanded) ...<Widget>[
            const SizedBox(height: 11),
            Container(height: 1, color: _lineSoft),
            const SizedBox(height: 6),
            if (subscription.nodes.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 10),
                child: Text('سروری ندارد.',
                    style: TextStyle(fontSize: 10, color: _dim)),
              )
            else
              ...subscription.nodes.take(40).map(
                    (node) => InkWell(
                      onTap: () async {
                        await state.setActiveSubscription(subscription.id);
                        await state.selectNode(node);
                        onToast('«${node.name}» انتخاب شد.');
                      },
                      borderRadius: BorderRadius.circular(10),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            vertical: 7, horizontal: 2),
                        child: Row(
                          children: [
                            Text(node.flag,
                                style: const TextStyle(fontSize: 12)),
                            const SizedBox(width: 7),
                            Expanded(
                              child: Text(
                                node.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700),
                              ),
                            ),
                            _PingBadge(ping: node.ping, compact: true),
                          ],
                        ),
                      ),
                    ),
                  ),
            if (subscription.nodes.length > 40)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  'و ${faNum(subscription.nodes.length - 40)} سرور دیگر…',
                  style: const TextStyle(fontSize: 9, color: _dim),
                ),
              ),
            const SizedBox(height: 8),
            Row(
              children: <Widget>[
                Expanded(
                  child: _GhostButton(
                    label: _active ? 'اشتراک فعال' : 'فعال‌سازی',
                    icon: AppIcons.check,
                    onTap: () async {
                      await state.setActiveSubscription(subscription.id);
                      onToast('«${subscription.name}» فعال شد.');
                    },
                  ),
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: _GhostButton(
                    label: 'افزودن کانفیگ',
                    icon: AppIcons.plus,
                    onTap: onAddConfig,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 7),
            Row(
              children: <Widget>[
                if (subscription.url != null)
                  Expanded(
                    child: _GhostButton(
                      label: 'به‌روزرسانی',
                      icon: AppIcons.refresh,
                      onTap: () async {
                        final message =
                            await state.refreshSubscription(subscription);
                        onToast(message);
                      },
                    ),
                  ),
                if (subscription.url != null) const SizedBox(width: 7),
                Expanded(
                  child: _GhostButton(
                    label: 'حذف',
                    icon: AppIcons.trash,
                    danger: true,
                    onTap: () async {
                      await state.deleteSubscription(subscription);
                      onToast('اشتراک حذف شد.');
                    },
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
