part of '../main.dart';

class _HomeView extends StatelessWidget {
  const _HomeView({
    super.key,
    required this.state,
    required this.mapPhase,
    required this.breathe,
    required this.spin,
    required this.entrance,
    required this.onToggle,
    required this.onOpenServers,
    required this.onOpenSubscriptions,
    required this.onToast,
  });

  final AppState state;
  final Animation<double> mapPhase;
  final Animation<double> breathe;
  final Animation<double> spin;
  final Animation<double> entrance;
  final Future<void> Function() onToggle;
  final VoidCallback onOpenServers;
  final VoidCallback onOpenSubscriptions;
  final void Function(String message) onToast;

  @override
  Widget build(BuildContext context) {
    final accent = state.status == VpnStatus.error
        ? _red
        : state.isConnected
            ? _green
            : _blue;
    final node = state.connectedNode ?? state.selectedNode;

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 2, 14, 18),
      physics:
          const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
      children: [
        _FadeUp(
          animation: entrance,
          delay: 0,
          child: SizedBox(
            height: 452,
            child: Stack(
              children: [
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  height: 306,
                  child: _MapCard(
                    state: state,
                    phase: mapPhase,
                    accent: accent,
                    onOpenServers: onOpenServers,
                    showMap: state.settings.showMap,
                  ),
                ),
                Positioned(
                  top: 28,
                  left: 16,
                  right: 16,
                  child: Row(
                    children: [
                      _StatusPill(status: state.status, accent: accent),
                      const Spacer(),
                      if (state.autoProbeEnabled)
                        _MiniPill(
                          icon: AppIcons.radar,
                          label:
                              'خودکار · ${faNum(state.probeCountdown)} ثانیه',
                          color: _cyan,
                        ),
                    ],
                  ),
                ),
                Positioned(
                  top: 168,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: _PowerOrb(
                      active: state.isConnected,
                      busy: state.isBusy,
                      accent: accent,
                      breathe: breathe,
                      spin: spin,
                      onTap: state.isBusy ? () {} : onToggle,
                    ),
                  ),
                ),
                Positioned(
                  top: 352,
                  left: 12,
                  right: 12,
                  child: Column(
                    children: [
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 320),
                        child: Text(
                          state.statusLabel,
                          key: ValueKey<VpnStatus>(state.status),
                          style: TextStyle(
                              fontSize: 25,
                              fontWeight: FontWeight.w900,
                              color: accent,
                              height: 1.1),
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        state.statusHint,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: _muted, fontSize: 11.5, height: 1.55),
                      ),
                      if (node != null) ...<Widget>[
                        const SizedBox(height: 10),
                        _ServerChip(
                            node: node,
                            onTap: onOpenServers,
                            automatic: state.automatic),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        if (state.settings.showIp) ...<Widget>[
          _FadeUp(
            animation: entrance,
            delay: 90,
            child: _IpPair(state: state, onToast: onToast),
          ),
          const SizedBox(height: 12),
        ],
        _FadeUp(
          animation: entrance,
          delay: 150,
          child: _TrafficCard(state: state),
        ),
        const SizedBox(height: 12),
        _FadeUp(
          animation: entrance,
          delay: 210,
          child: _UsageCard(
              subscription: state.activeSubscription,
              onTap: onOpenSubscriptions),
        ),
        const SizedBox(height: 12),
        _FadeUp(
          animation: entrance,
          delay: 260,
          child: _QuickActions(
            state: state,
            onOpenServers: onOpenServers,
            onOpenSubscriptions: onOpenSubscriptions,
            onToast: onToast,
          ),
        ),
        const SizedBox(height: 14),
        Center(
          child: Text(
            state.engineSummary,
            textDirection: TextDirection.ltr,
            style:
                const TextStyle(color: _dim, fontSize: 10, letterSpacing: .2),
          ),
        ),
      ],
    );
  }
}

class _MapCard extends StatelessWidget {
  const _MapCard({
    required this.state,
    required this.phase,
    required this.accent,
    required this.onOpenServers,
    required this.showMap,
  });

  final AppState state;
  final Animation<double> phase;
  final Color accent;
  final VoidCallback onOpenServers;
  final bool showMap;

  @override
  Widget build(BuildContext context) {
    final origin = state.originIp;
    final exit = state.exitIp;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: _lineSoft),
        boxShadow: <BoxShadow>[
          BoxShadow(
              color: accent.fade(.10),
              blurRadius: 34,
              offset: const Offset(0, 14)),
          const BoxShadow(
              color: Color(0x66000000), blurRadius: 24, offset: Offset(0, 10)),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(29),
        child: Stack(
          fit: StackFit.expand,
          children: [
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: <Color>[Color(0xFF0B1220), Color(0xFF080C14)],
                ),
              ),
            ),
            if (showMap)
              AnimatedBuilder(
                animation: phase,
                builder: (context, _) => WorldMapView(
                  phase: phase.value,
                  origin: origin,
                  exit: exit,
                  accent: accent,
                  dim: state.isConnected ? 1 : .82,
                ),
              )
            else
              Center(
                child: AppIcon(
                  state.isConnected ? AppIcons.shieldCheck : AppIcons.globe,
                  size: 64,
                  color: accent.fade(.35),
                ),
              ),
            // Fade the map into the page so the orb sits on top of it cleanly.
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: <double>[.45, .78, 1],
                  colors: <Color>[Color(0x0005070C), Color(0xB305070C), _bg],
                ),
              ),
            ),
            if (state.settings.showIp)
              Positioned(
                left: 16,
                right: 16,
                bottom: 62,
                child: Row(
                  children: [
                    _MapLabel(
                      icon: AppIcons.pin,
                      color: const Color(0xFF6FA8FF),
                      text: origin == null
                          ? 'IP فعلی: نامشخص'
                          : '${origin.flag} ${origin.place}',
                    ),
                    const Spacer(),
                    if (exit != null && exit.hasLocation)
                      _MapLabel(
                        icon: AppIcons.route,
                        color: accent,
                        text: '${exit.flag} ${exit.place}',
                      )
                    else if (state.isConnected)
                      _MapLabel(
                          icon: AppIcons.timer,
                          color: _amber,
                          text: 'در حال خواندن IP تونل…')
                    else
                      _MapLabel(
                          icon: AppIcons.lock, color: _dim, text: 'تونل خاموش'),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _MapLabel extends StatelessWidget {
  const _MapLabel(
      {required this.icon, required this.color, required this.text});

  final String icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: _bg.fade(.72),
        borderRadius: BorderRadius.circular(40),
        border: Border.all(color: _line.fade(.8)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppIcon(icon, size: 12, color: color),
          const SizedBox(width: 5),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 132),
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  color: _text, fontSize: 9.5, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.status, required this.accent});

  final VpnStatus status;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final label = switch (status) {
      VpnStatus.connected => 'متصل',
      VpnStatus.connecting => 'در حال اتصال',
      VpnStatus.disconnecting => 'در حال قطع',
      VpnStatus.error => 'خطا',
      VpnStatus.disconnected => 'غیرفعال',
    };
    return AnimatedContainer(
      duration: const Duration(milliseconds: 320),
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      decoration: BoxDecoration(
        color: _bg.fade(.66),
        borderRadius: BorderRadius.circular(40),
        border: Border.all(color: accent.fade(.42)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _PulseDot(color: accent, active: status == VpnStatus.connected),
          const SizedBox(width: 6),
          Text(label,
              style: TextStyle(
                  color: accent, fontSize: 10, fontWeight: FontWeight.w800)),
        ],
      ),
    );
  }
}

class _PulseDot extends StatefulWidget {
  const _PulseDot({required this.color, required this.active});

  final Color color;
  final bool active;

  @override
  State<_PulseDot> createState() => _PulseDotState();
}

class _PulseDotState extends State<_PulseDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  @override
  void initState() {
    super.initState();
    if (widget.active) _controller.repeat();
  }

  @override
  void didUpdateWidget(covariant _PulseDot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!widget.active && _controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 10,
      height: 10,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final t = _controller.value;
          return Stack(
            alignment: Alignment.center,
            children: [
              if (widget.active)
                Container(
                  width: 4 + t * 9,
                  height: 4 + t * 9,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: widget.color.fade((1 - t) * .45),
                  ),
                ),
              Container(
                width: 5,
                height: 5,
                decoration:
                    BoxDecoration(shape: BoxShape.circle, color: widget.color),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _MiniPill extends StatelessWidget {
  const _MiniPill(
      {required this.icon, required this.label, required this.color});

  final String icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: color.fade(.12),
        borderRadius: BorderRadius.circular(40),
        border: Border.all(color: color.fade(.32)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppIcon(icon, size: 12, color: color),
          const SizedBox(width: 5),
          Text(label,
              style: TextStyle(
                  color: color, fontSize: 9.5, fontWeight: FontWeight.w800)),
        ],
      ),
    );
  }
}

class _ServerChip extends StatelessWidget {
  const _ServerChip(
      {required this.node, required this.onTap, required this.automatic});

  final ProxyNode node;
  final VoidCallback onTap;
  final bool automatic;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(9, 7, 11, 7),
        decoration: BoxDecoration(
          color: _surface2.fade(.86),
          borderRadius: BorderRadius.circular(40),
          border: Border.all(color: _line),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(node.flag, style: const TextStyle(fontSize: 13)),
            const SizedBox(width: 6),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 150),
              child: Text(
                node.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontSize: 10.5, fontWeight: FontWeight.w800),
              ),
            ),
            const SizedBox(width: 7),
            Container(width: 1, height: 12, color: _line),
            const SizedBox(width: 7),
            AppIcon(automatic ? AppIcons.zap : AppIcons.pin,
                size: 11, color: automatic ? _cyan : _muted),
            const SizedBox(width: 4),
            Text(
              node.ping > 0 ? '${faNum(node.ping)}ms' : '—',
              style: TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w800,
                  color: _pingColor(node.ping)),
            ),
            const SizedBox(width: 5),
            const AppIcon(AppIcons.chevronDown, size: 11, color: _dim),
          ],
        ),
      ),
    );
  }
}

Color _pingColor(int ping) {
  if (ping <= 0) return _dim;
  if (ping < 90) return _green;
  if (ping < 200) return _amber;
  return _red;
}

class _PowerOrb extends StatelessWidget {
  const _PowerOrb({
    required this.active,
    required this.busy,
    required this.accent,
    required this.breathe,
    required this.spin,
    required this.onTap,
  });

  final bool active;
  final bool busy;
  final Color accent;
  final Animation<double> breathe;
  final Animation<double> spin;
  final VoidCallback onTap;

  static const double _size = 172;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: _size + 66,
        height: _size + 66,
        child: Stack(
          alignment: Alignment.center,
          children: [
            AnimatedBuilder(
              animation: breathe,
              builder: (context, _) {
                final t = active || busy
                    ? (math.sin(breathe.value * math.pi * 2) + 1) / 2
                    : .35;
                return Stack(
                  alignment: Alignment.center,
                  children: [
                    for (var i = 0; i < 3; i++)
                      Container(
                        width: _size * (.82 + .13 * i) + t * 8,
                        height: _size * (.82 + .13 * i) + t * 8,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color:
                                accent.fade((.16 - i * .045) * (.45 + t * .8)),
                            width: 1.1,
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
            AnimatedBuilder(
              animation: spin,
              builder: (context, _) {
                final turn = spin.value * math.pi * 2;
                return Transform.rotate(
                  angle: turn,
                  child: Container(
                    width: _size + 8,
                    height: _size + 8,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: SweepGradient(
                        colors: <Color>[
                          accent.fade(0),
                          accent.fade(active ? .85 : .55),
                          _cyan.fade(.35),
                          accent.fade(0),
                        ],
                        stops: const <double>[0, .30, .52, .72],
                        transform: GradientRotation(turn),
                      ),
                      boxShadow: <BoxShadow>[
                        BoxShadow(
                            color: accent.fade(active ? .34 : .18),
                            blurRadius: 30,
                            spreadRadius: 2),
                      ],
                    ),
                  ),
                );
              },
            ),
            AnimatedContainer(
              duration: const Duration(milliseconds: 420),
              width: _size,
              height: _size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  center: const Alignment(-.25, -.4),
                  radius: .95,
                  colors: <Color>[
                    (active ? _green : _blue).fade(.26),
                    _surface,
                    const Color(0xFF070B12),
                  ],
                  stops: const <double>[0, .62, 1],
                ),
                border: Border.all(color: accent.fade(.42), width: 1.4),
              ),
              child: Center(
                child: busy
                    ? SizedBox(
                        width: 44,
                        height: 44,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.4,
                          valueColor: AlwaysStoppedAnimation<Color>(accent),
                          backgroundColor: _line,
                        ),
                      )
                    : AppIcon(
                        active ? AppIcons.shieldCheck : AppIcons.power,
                        size: 52,
                        color: accent,
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _IpPair extends StatelessWidget {
  const _IpPair({required this.state, required this.onToast});

  final AppState state;
  final void Function(String message) onToast;

  @override
  Widget build(BuildContext context) {
    final origin = state.originIp;
    final exit = state.exitIp;
    return Row(
      children: [
        Expanded(
          child: _IpCard(
            label: 'قبل از اتصال',
            icon: AppIcons.wifi,
            color: _blue,
            info: origin,
            placeholder: state.ipBusy && origin == null
                ? 'در حال خواندن…'
                : 'در دسترس نیست',
            onCopy: origin == null
                ? null
                : () => _copy(origin.ip, 'IP فعلی کپی شد.', onToast),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Column(
            children: [
              AppIcon(AppIcons.chevronLeft, size: 14, color: _dim),
              const SizedBox(height: 2),
              Text('تونل', style: TextStyle(fontSize: 8, color: _dim.fade(.9))),
            ],
          ),
        ),
        Expanded(
          child: _IpCard(
            label: 'بعد از اتصال',
            icon: AppIcons.shieldCheck,
            color: state.ipChanged ? _green : _violet,
            info: exit,
            placeholder: state.isConnected
                ? (state.ipBusy ? 'در حال خواندن…' : 'خواندن IP تونل…')
                : 'تونل خاموش است',
            onCopy: exit == null
                ? null
                : () => _copy(exit.ip, 'IP تونل کپی شد.', onToast),
          ),
        ),
      ],
    );
  }
}

Future<void> _copy(
    String text, String message, void Function(String) onToast) async {
  await Clipboard.setData(ClipboardData(text: text));
  onToast(message);
}

class _IpCard extends StatelessWidget {
  const _IpCard({
    required this.label,
    required this.icon,
    required this.color,
    required this.info,
    required this.placeholder,
    required this.onCopy,
  });

  final String label;
  final String icon;
  final Color color;
  final IpInfo? info;
  final String placeholder;
  final VoidCallback? onCopy;

  @override
  Widget build(BuildContext context) {
    final value = info;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 11, 12, 12),
      decoration: BoxDecoration(
        color: _surface.fade(.92),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: value == null ? _lineSoft : color.fade(.35)),
        boxShadow: <BoxShadow>[
          BoxShadow(
              color: color.fade(value == null ? .03 : .10),
              blurRadius: 22,
              offset: const Offset(0, 8)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                    color: color.fade(.14),
                    borderRadius: BorderRadius.circular(8)),
                child: Center(child: AppIcon(icon, size: 13, color: color)),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(
                      fontSize: 10, color: _muted, fontWeight: FontWeight.w700),
                ),
              ),
              if (value != null)
                GestureDetector(
                  onTap: onCopy,
                  child: const Padding(
                    padding: EdgeInsets.all(2),
                    child: AppIcon(AppIcons.copy, size: 13, color: _dim),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 9),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 380),
            child: Text(
              value?.ip ?? placeholder,
              key: ValueKey<String>(value?.ip ?? placeholder),
              textDirection: TextDirection.ltr,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: value == null ? 11 : 15,
                fontWeight: FontWeight.w900,
                letterSpacing: value == null ? 0 : .4,
                color: value == null ? _dim : _text,
              ),
            ),
          ),
          const SizedBox(height: 5),
          Row(
            children: [
              if (value != null)
                Text(value.flag, style: const TextStyle(fontSize: 12)),
              if (value != null) const SizedBox(width: 4),
              Expanded(
                child: Text(
                  value == null ? '—' : value.place,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 9.5, color: _muted),
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            value == null ? ' ' : value.provider,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 9, color: _dim),
          ),
        ],
      ),
    );
  }
}
