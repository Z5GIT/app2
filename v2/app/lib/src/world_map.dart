part of '../main.dart';

/// Parsed `assets/world/world.json`: a coarse land mask plus the coastline of
/// every country. It is loaded once and shared by every map in the app.
class WorldMapData {
  WorldMapData._(this.cols, this.rows, this._mask, this.countries) {
    final builder = Path();
    for (final shape in countries.values) {
      for (final ring in shape.rings) {
        if (ring.length < 6) continue;
        builder.moveTo(_nx(ring[0]), _ny(ring[1]));
        for (var i = 2; i < ring.length - 1; i += 2) {
          builder.lineTo(_nx(ring[i]), _ny(ring[i + 1]));
        }
        builder.close();
      }
    }
    landPath = builder;
  }

  static const int _scale = 10;

  final int cols;
  final int rows;
  final Uint8List _mask;
  final Map<String, CountryShape> countries;
  late final Path landPath;

  static WorldMapData? _cached;
  static Future<WorldMapData>? _loading;

  static WorldMapData? get instance => _cached;

  static Future<WorldMapData> load() {
    final cached = _cached;
    if (cached != null) return Future<WorldMapData>.value(cached);
    return _loading ??= _read().then((data) {
      _cached = data;
      return data;
    });
  }

  static Future<WorldMapData> _read() async {
    final raw = await rootBundle.loadString('assets/world/world.json');
    return parse(raw);
  }

  static WorldMapData parse(String raw) {
    final json = jsonDecode(raw) as Map<String, dynamic>;
    final grid = (json['grid'] as List<dynamic>)
        .map((item) => (item as num).toInt())
        .toList();
    final mask = base64Decode('${json['mask']}');
    final shapes = <String, CountryShape>{};
    final rawCountries = json['countries'] as Map<String, dynamic>;
    for (final entry in rawCountries.entries) {
      final value = entry.value as Map<String, dynamic>;
      final rings = (value['r'] as List<dynamic>)
          .map((ring) => (ring as List<dynamic>)
              .map((item) => (item as num).toInt())
              .toList())
          .toList();
      final centre = (value['c'] as List<dynamic>)
          .map((item) => (item as num).toInt())
          .toList();
      final bounds = (value['b'] as List<dynamic>)
          .map((item) => (item as num).toInt())
          .toList();
      shapes[entry.key] =
          CountryShape(rings: rings, centre: centre, bounds: bounds);
    }
    return WorldMapData._(grid[0], grid[1], mask, shapes);
  }

  static double _nx(int value) => (value / _scale + 180) / 360;

  static double _ny(int value) => (90 - value / _scale) / 180;

  /// Normalised (0..1) longitude of a country centre, for framing the map.
  double? centreLon(String? code) {
    final shape = code == null ? null : countries[code.toUpperCase()];
    if (shape == null) return null;
    return (shape.centre[0] / _scale + 180) / 360;
  }

  double? centreLat(String? code) {
    final shape = code == null ? null : countries[code.toUpperCase()];
    if (shape == null) return null;
    return (90 - shape.centre[1] / _scale) / 180;
  }

  bool _maskBit(int col, int row) {
    final stride = (cols + 7) >> 3;
    final index = row * stride + (col >> 3);
    if (index < 0 || index >= _mask.length) return false;
    return (_mask[index] >> (col & 7)) & 1 == 1;
  }

  bool landAt(int col, int row) => _maskBit(col, row);

  Path? countryPath(String? code) {
    final shape = code == null ? null : countries[code.toUpperCase()];
    if (shape == null) return null;
    final path = Path();
    for (final ring in shape.rings) {
      if (ring.length < 6) continue;
      path.moveTo(_nx(ring[0]), _ny(ring[1]));
      for (var i = 2; i < ring.length - 1; i += 2) {
        path.lineTo(_nx(ring[i]), _ny(ring[i + 1]));
      }
      path.close();
    }
    return path;
  }

  /// Point (normalised 0..1) for a coordinate pair.
  static Offset project(double lat, double lon) =>
      Offset((lon + 180) / 360, (90 - lat) / 180);
}

class CountryShape {
  const CountryShape(
      {required this.rings, required this.centre, required this.bounds});

  final List<List<int>> rings;

  /// Country centre in 0.1 degree units.
  final List<int> centre;

  /// mins/maxs in 0.1 degree units: lonMin, latMin, lonMax, latMax.
  final List<int> bounds;
}

/// Paints the dotted world map, the highlighted country and the route between
/// the IP of the phone and the IP of the tunnel.
class WorldMapPainter extends CustomPainter {
  WorldMapPainter({
    required this.data,
    required this.phase,
    required this.origin,
    required this.exit,
    required this.accent,
    required this.originCode,
    required this.exitCode,
    this.dim = 1,
  });

  final WorldMapData data;
  final double phase;
  final Offset? origin;
  final Offset? exit;
  final Color accent;
  final String? originCode;
  final String? exitCode;
  final double dim;

  static Object? _cacheKey;
  static ui.Picture? _cachePicture;

  /// The dotted land is expensive, so it is recorded once per layout, focus
  /// and highlight and then blitted every frame.
  ui.Picture _landPicture(Size size) {
    final key = Object.hash(size.width.round(), size.height.round(), originCode,
        exitCode, accent.toARGB32(), dim);
    final cached = _cachePicture;
    if (cached != null && _cacheKey == key) return cached;

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    _paintLand(canvas, size);
    final picture = recorder.endRecording();
    _cacheKey = key;
    _cachePicture = picture;
    return picture;
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.drawPicture(_landPicture(size));

    final highlight = exitCode ?? originCode;
    if (highlight != null) _paintCountry(canvas, size, highlight);

    final from = origin;
    final to = exit;
    if (from != null && to != null) _paintRoute(canvas, size, from, to);
    if (from != null)
      _paintMarker(canvas, size, from, const Color(0xFF6FA8FF), false);
    if (to != null) _paintMarker(canvas, size, to, accent, true);
    canvas.restore();
  }

  void _paintLand(Canvas canvas, Size size) {
    final projection = _Projection(size);
    final land = Path();
    land.addPath(data.landPath, Offset.zero,
        matrix4: projection.matrix.storage);
    land.fillType = PathFillType.nonZero;

    final rect = Offset.zero & size;
    final fill = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[Color(0xFF1B2433), Color(0xFF101722)],
      ).createShader(rect);
    canvas.drawPath(land, fill);
    canvas.drawPath(
      land,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = .7
        ..color = const Color(0xFF3A4A63).fade(.55 * dim),
    );

    final step = size.width / 74;
    final dot = Paint()..style = PaintingStyle.fill;
    for (double y = 0; y <= size.height; y += step) {
      for (double x = 0; x <= size.width; x += step) {
        final col = (x / size.width * data.cols).floor();
        final row = (y / size.height * data.rows).floor();
        if (!data.landAt(col, row)) continue;
        final fade = (1 - ((y / size.height) - .46).abs() * .9)
            .clamp(.05, .62)
            .toDouble();
        dot.color = const Color(0xFF9CC0F0).fade(fade * .40 * dim);
        canvas.drawCircle(Offset(x, y), step * .30, dot);
      }
    }
  }

  void _paintCountry(Canvas canvas, Size size, String code) {
    final path = data.countryPath(code);
    if (path == null) return;
    final projection = _Projection(size);
    final scaled = Path();
    scaled.addPath(path, Offset.zero, matrix4: projection.matrix.storage);

    canvas.drawPath(
      scaled,
      Paint()
        ..color = accent.fade(.16)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 16),
    );
    canvas.drawPath(scaled, Paint()..color = accent.fade(.22));
    canvas.drawPath(
      scaled,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3
        ..color = accent.fade(.85),
    );
  }

  void _paintRoute(Canvas canvas, Size size, Offset from, Offset to) {
    final start = Offset(from.dx * size.width, from.dy * size.height);
    final end = Offset(to.dx * size.width, to.dy * size.height);
    if ((start - end).distance < 6) return;

    final mid = Offset((start.dx + end.dx) / 2,
        math.min(start.dy, end.dy) - (start - end).distance * .22);
    final path = Path()
      ..moveTo(start.dx, start.dy)
      ..quadraticBezierTo(mid.dx, mid.dy, end.dx, end.dy);

    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = accent.fade(.16)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = accent.fade(.42),
    );

    // A packet travelling along the arc, so the tunnel visibly moves traffic.
    final metric = path.computeMetrics().first;
    final travel = metric.length * ((phase * 1.6) % 1.0);
    final point = metric.getTangentForOffset(travel)?.position;
    if (point != null) {
      canvas.drawCircle(point, 5.5, Paint()..color = accent.fade(.22));
      canvas.drawCircle(point, 2.1, Paint()..color = Colors.white.fade(.95));
    }
  }

  void _paintMarker(
      Canvas canvas, Size size, Offset point, Color color, bool ring) {
    final centre = Offset(point.dx * size.width, point.dy * size.height);
    final pulse = (math.sin(phase * math.pi * 2 * 1.4) + 1) / 2;
    if (ring) {
      for (var i = 0; i < 2; i++) {
        final t = ((phase * 2 + i * .5) % 1.0);
        canvas.drawCircle(
          centre,
          5 + t * 20,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2
            ..color = color.fade((1 - t) * .45),
        );
      }
    }
    canvas.drawCircle(
        centre, 9, Paint()..color = color.fade(.18 + pulse * .08));
    canvas.drawCircle(centre, 3.6, Paint()..color = color);
    canvas.drawCircle(centre, 1.7, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant WorldMapPainter oldDelegate) =>
      oldDelegate.phase != phase ||
      oldDelegate.origin != origin ||
      oldDelegate.exit != exit ||
      oldDelegate.originCode != originCode ||
      oldDelegate.exitCode != exitCode ||
      oldDelegate.accent != accent;
}

/// Scales the normalised (0..1) world geometry of [WorldMapData] to the box.
class _Projection {
  _Projection(this.size);

  final Size size;

  Matrix4 get matrix => Matrix4.identity()..scale(size.width, size.height);
}

/// The map card: dotted world, IP markers, and a HUD showing where the traffic
/// enters and leaves the tunnel.
class WorldMapView extends StatelessWidget {
  const WorldMapView({
    super.key,
    required this.phase,
    required this.origin,
    required this.exit,
    required this.accent,
    required this.dim,
  });

  final double phase;
  final IpInfo? origin;
  final IpInfo? exit;
  final Color accent;
  final double dim;

  @override
  Widget build(BuildContext context) {
    final data = WorldMapData.instance;
    if (data == null) return const SizedBox.shrink();

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 650),
      child: CustomPaint(
        key: ValueKey<String>('${origin?.ip ?? '-'}|${exit?.ip ?? '-'}'),
        painter: WorldMapPainter(
          data: data,
          phase: phase,
          origin: origin?.hasLocation == true
              ? WorldMapData.project(origin!.latitude!, origin!.longitude!)
              : null,
          exit: exit?.hasLocation == true
              ? WorldMapData.project(exit!.latitude!, exit!.longitude!)
              : null,
          accent: accent,
          originCode: origin?.countryCode,
          exitCode: exit?.countryCode,
          dim: dim,
        ),
        child: const SizedBox.expand(),
      ),
    );
  }
}
