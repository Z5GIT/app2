part of '../main.dart';

/// Icons used across the app. The SVGs come from the Lucide set (ISC licence)
/// and are bundled in `assets/icons`, so the look is identical on every device
/// and every release instead of varying with the system icon font.
abstract final class AppIcons {
  static const String power = 'power';
  static const String shield = 'shield';
  static const String shieldCheck = 'shield-check';
  static const String settings = 'settings';
  static const String user = 'user-round';
  static const String globe = 'globe';
  static const String zap = 'zap';
  static const String layers = 'layers';
  static const String gauge = 'gauge';
  static const String sliders = 'sliders-horizontal';
  static const String server = 'server';
  static const String memory = 'memory-stick';
  static const String house = 'house';
  static const String scroll = 'scroll-text';
  static const String info = 'info';
  static const String copy = 'copy';
  static const String trash = 'trash';
  static const String pencil = 'pencil';
  static const String save = 'save';
  static const String check = 'check';
  static const String refresh = 'refresh-cw';
  static const String plus = 'plus';
  static const String back = 'arrow-right';
  static const String chevronLeft = 'chevron-left';
  static const String chevronDown = 'chevron-down';
  static const String pin = 'map-pin';
  static const String clock = 'clock';
  static const String download = 'download';
  static const String upload = 'upload';
  static const String wifi = 'wifi';
  static const String radar = 'radar';
  static const String cpu = 'cpu';
  static const String map = 'map';
  static const String search = 'search';
  static const String timer = 'timer';
  static const String signal = 'signal';
  static const String lock = 'lock';
  static const String route = 'route';
  static const String network = 'network';
  static const String sparkles = 'sparkles';
  static const String activity = 'activity';
  static const String crosshair = 'crosshair';
  static const String close = 'x';
}

/// A monochrome Lucide icon, tinted at paint time.
class AppIcon extends StatelessWidget {
  const AppIcon(
    this.name, {
    super.key,
    this.size = 20,
    this.color = Colors.white,
    this.strokeWidth,
  });

  final String name;
  final double size;
  final Color color;
  final double? strokeWidth;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: SvgPicture.asset(
        'assets/icons/$name.svg',
        width: size,
        height: size,
        fit: BoxFit.contain,
        colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
      ),
    );
  }
}
