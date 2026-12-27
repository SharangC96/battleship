import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../models/ship.dart';
import '../theme.dart';

/// Detailed top-down naval warship widget used on the 10×10 ocean grid.
class ShipWidget extends StatelessWidget {
  const ShipWidget({
    super.key,
    required this.type,
    required this.orientation,
    this.isSunk = false,
    this.isHighlighted = false,
    this.showDetails = true,
  });

  final ShipType type;
  final ShipOrientation orientation;
  final bool isSunk;
  final bool isHighlighted;
  final bool showDetails;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: ShipPainter(
        type: type,
        orientation: orientation,
        isSunk: isSunk,
        isHighlighted: isHighlighted,
        showDetails: showDetails,
      ),
    );
  }
}

/// Compact horizontal ship silhouette icon for dock chips and fleet status strips.
class ShipIconWidget extends StatelessWidget {
  const ShipIconWidget({
    super.key,
    required this.type,
    required this.height,
    this.isSunk = false,
    this.isHighlighted = false,
  });

  final ShipType type;
  final double height;
  final bool isSunk;
  final bool isHighlighted;

  @override
  Widget build(BuildContext context) {
    // Aspect ratios tuned so icons read clearly at small sizes in chips & status strips.
    final aspect = switch (type) {
      ShipType.carrier => 3.3,
      ShipType.battleship => 3.1,
      ShipType.cruiser => 2.8,
      ShipType.submarine => 2.8,
      ShipType.destroyer => 2.5,
    };
    return SizedBox(
      width: height * aspect,
      height: height,
      child: ShipWidget(
        type: type,
        orientation: ShipOrientation.horizontal,
        isSunk: isSunk,
        isHighlighted: isHighlighted,
        showDetails: height >= 13,
      ),
    );
  }
}

class ShipPainter extends CustomPainter {
  const ShipPainter({
    required this.type,
    required this.orientation,
    this.isSunk = false,
    this.isHighlighted = false,
    this.showDetails = true,
  });

  final ShipType type;
  final ShipOrientation orientation;
  final bool isSunk;
  final bool isHighlighted;
  final bool showDetails;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();

    final double w;
    final double h;
    if (orientation == ShipOrientation.vertical) {
      canvas.translate(size.width, 0);
      canvas.rotate(math.pi / 2);
      w = size.height;
      h = size.width;
    } else {
      w = size.width;
      h = size.height;
    }

    final strokeColor = isHighlighted
        ? BattleshipTheme.brassLight
        : (isSunk
            ? BattleshipTheme.hitRed
            : const Color(0xFFCBD5E1).withValues(alpha: 0.72));

    final hullGradient = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: isSunk
          ? const [Color(0xFFA82020), Color(0xFF6B1212), Color(0xFF470B0B)]
          : const [Color(0xFF9EB3C8), Color(0xFF6B8098), Color(0xFF3E4E63)],
    ).createShader(Rect.fromLTWH(0, 0, w, h));

    final deckColor =
        isSunk ? const Color(0xFF5A1111) : const Color(0xFF4C5E73);
    final superColor =
        isSunk ? const Color(0xFF7F1D1D) : const Color(0xFFB8C7D6);
    final superDark =
        isSunk ? const Color(0xFF3B0909) : const Color(0xFF283545);
    final accent = isSunk
        ? BattleshipTheme.hitRed.withValues(alpha: 0.65)
        : (isHighlighted ? BattleshipTheme.brassLight : const Color(0xFFE2E8F0));

    final hullPath = _buildHullPath(w, h);

    // Soft ambient shadow underneath ship hull
    if (showDetails) {
      canvas.save();
      canvas.translate(0, h * 0.06);
      canvas.drawPath(
        hullPath,
        Paint()
          ..color = (isSunk ? BattleshipTheme.sunkCrimson : Colors.black)
              .withValues(alpha: isSunk ? 0.35 : 0.42)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5),
      );
      canvas.restore();
    }

    // Highlight halo during setup selection
    if (isHighlighted) {
      canvas.drawPath(
        hullPath,
        Paint()
          ..color = BattleshipTheme.brass.withValues(alpha: 0.45)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.2,
      );
    }

    // Hull fill + crisp outline
    canvas.drawPath(hullPath, Paint()..shader = hullGradient);
    canvas.drawPath(
      hullPath,
      Paint()
        ..color = strokeColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = isHighlighted ? 1.8 : 1.15
        ..strokeJoin = StrokeJoin.round,
    );

    if (showDetails) {
      switch (type) {
        case ShipType.carrier:
          _drawCarrierDetails(canvas, w, h, deckColor, superColor, superDark, accent);
        case ShipType.battleship:
          _drawBattleshipDetails(canvas, w, h, deckColor, superColor, superDark, accent);
        case ShipType.cruiser:
          _drawCruiserDetails(canvas, w, h, deckColor, superColor, superDark, accent);
        case ShipType.submarine:
          _drawSubmarineDetails(canvas, w, h, deckColor, superColor, superDark, accent);
        case ShipType.destroyer:
          _drawDestroyerDetails(canvas, w, h, deckColor, superColor, superDark, accent);
      }
    } else {
      // Simplified silhouette accent for ultra-small status strip icons
      if (type == ShipType.carrier) {
        canvas.drawLine(
          Offset(w * 0.14, h * 0.56),
          Offset(w * 0.88, h * 0.36),
          Paint()
            ..color = accent.withValues(alpha: 0.75)
            ..strokeWidth = 1.0,
        );
      } else {
        canvas.drawCircle(
          Offset(w * 0.46, h * 0.5),
          h * 0.16,
          Paint()..color = superColor.withValues(alpha: 0.9),
        );
      }
    }

    canvas.restore();
  }

  Path _buildHullPath(double w, double h) {
    final cy = h * 0.5;
    switch (type) {
      case ShipType.carrier:
        // Iconic wide flat-top with angled port flight deck overhang
        return Path()
          ..moveTo(w * 0.04, h * 0.24)
          ..lineTo(w * 0.24, h * 0.20)
          ..lineTo(w * 0.34, h * 0.08) // Angled deck sponsor edge
          ..lineTo(w * 0.68, h * 0.08)
          ..lineTo(w * 0.84, h * 0.20)
          ..lineTo(w * 0.96, h * 0.24)
          ..lineTo(w * 0.97, h * 0.72)
          ..lineTo(w * 0.80, h * 0.84)
          ..lineTo(w * 0.12, h * 0.84)
          ..lineTo(w * 0.03, h * 0.72)
          ..close();

      case ShipType.battleship:
        // Heavy armored hull, sharp flared bow, squared stern
        return Path()
          ..moveTo(w * 0.05, h * 0.26)
          ..lineTo(w * 0.20, h * 0.14)
          ..lineTo(w * 0.70, h * 0.12)
          ..quadraticBezierTo(w * 0.90, h * 0.18, w * 0.97, cy)
          ..quadraticBezierTo(w * 0.90, h * 0.82, w * 0.70, h * 0.88)
          ..lineTo(w * 0.20, h * 0.86)
          ..lineTo(w * 0.05, h * 0.74)
          ..quadraticBezierTo(w * 0.02, cy, w * 0.05, h * 0.26)
          ..close();

      case ShipType.cruiser:
        // Sleek elongated hull
        return Path()
          ..moveTo(w * 0.06, h * 0.32)
          ..lineTo(w * 0.22, h * 0.18)
          ..lineTo(w * 0.68, h * 0.18)
          ..quadraticBezierTo(w * 0.88, h * 0.24, w * 0.97, cy)
          ..quadraticBezierTo(w * 0.88, h * 0.76, w * 0.68, h * 0.82)
          ..lineTo(w * 0.22, h * 0.82)
          ..lineTo(w * 0.06, h * 0.68)
          ..quadraticBezierTo(w * 0.02, cy, w * 0.06, h * 0.32)
          ..close();

      case ShipType.submarine:
        // Smooth hydrodynamic teardrop hull + stern diving planes
        return Path()
          ..moveTo(w * 0.04, cy)
          ..lineTo(w * 0.09, h * 0.16) // Port stern fin
          ..lineTo(w * 0.14, h * 0.32)
          ..quadraticBezierTo(w * 0.45, h * 0.14, w * 0.80, h * 0.20)
          ..quadraticBezierTo(w * 0.97, h * 0.30, w * 0.97, cy)
          ..quadraticBezierTo(w * 0.97, h * 0.70, w * 0.80, h * 0.80)
          ..quadraticBezierTo(w * 0.45, h * 0.86, w * 0.14, h * 0.68)
          ..lineTo(w * 0.09, h * 0.84) // Starboard stern fin
          ..close();

      case ShipType.destroyer:
        // Compact agile hull with sharp nose
        return Path()
          ..moveTo(w * 0.06, h * 0.28)
          ..lineTo(w * 0.22, h * 0.20)
          ..lineTo(w * 0.62, h * 0.20)
          ..quadraticBezierTo(w * 0.85, h * 0.27, w * 0.96, cy)
          ..quadraticBezierTo(w * 0.85, h * 0.73, w * 0.62, h * 0.80)
          ..lineTo(w * 0.22, h * 0.80)
          ..lineTo(w * 0.06, h * 0.72)
          ..close();
    }
  }

  void _drawCarrierDetails(
    Canvas canvas,
    double w,
    double h,
    Color deckColor,
    Color superColor,
    Color superDark,
    Color accent,
  ) {
    // Dark asphalt-like flight deck inlay
    final deckRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.06, h * 0.18, w * 0.88, h * 0.59),
      Radius.circular(h * 0.08),
    );
    canvas.drawRRect(deckRect, Paint()..color = deckColor.withValues(alpha: 0.72));

    // Angled runway dashed centerline
    final dashPaint = Paint()
      ..color = (isSunk ? BattleshipTheme.hitRed : Colors.white)
          .withValues(alpha: 0.75)
      ..strokeWidth = math.max(1.0, h * 0.05)
      ..strokeCap = StrokeCap.round;
    const dashes = 6;
    for (var i = 0; i < dashes; i++) {
      final t1 = i / dashes;
      final t2 = (i + 0.52) / dashes;
      canvas.drawLine(
        Offset(w * (0.10 + 0.62 * t1), h * (0.56 - 0.30 * t1)),
        Offset(w * (0.10 + 0.62 * t2), h * (0.56 - 0.30 * t2)),
        dashPaint,
      );
    }

    // Forward catapult line
    canvas.drawLine(
      Offset(w * 0.52, h * 0.56),
      Offset(w * 0.90, h * 0.52),
      Paint()
        ..color = (isSunk ? BattleshipTheme.hitRed : BattleshipTheme.brassLight)
            .withValues(alpha: 0.65)
        ..strokeWidth = math.max(0.8, h * 0.035),
    );

    // Offset starboard island superstructure
    final island = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.42, h * 0.68, w * 0.22, h * 0.20),
      Radius.circular(h * 0.04),
    );
    canvas.drawRRect(island, Paint()..color = superColor);
    canvas.drawRRect(
      island,
      Paint()
        ..color = superDark
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9,
    );
    // Radar mast dot on island
    canvas.drawCircle(
      Offset(w * 0.51, h * 0.78),
      h * 0.045,
      Paint()..color = superDark,
    );

    // Tiny parked swept-wing jets on aft deck
    _drawMiniJet(canvas, w * 0.16, h * 0.67, h * 0.14, accent);
    _drawMiniJet(canvas, w * 0.27, h * 0.69, h * 0.14, accent);
  }

  void _drawMiniJet(Canvas canvas, double x, double y, double s, Color color) {
    final jet = Path()
      ..moveTo(x + s * 0.8, y)
      ..lineTo(x - s * 0.3, y - s * 0.55)
      ..lineTo(x - s * 0.1, y)
      ..lineTo(x - s * 0.3, y + s * 0.55)
      ..close();
    canvas.drawPath(jet, Paint()..color = color.withValues(alpha: 0.85));
  }

  void _drawBattleshipDetails(
    Canvas canvas,
    double w,
    double h,
    Color deckColor,
    Color superColor,
    Color superDark,
    Color accent,
  ) {
    // Inner teak/steel armored deck plate
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.14, h * 0.24, w * 0.68, h * 0.52),
        Radius.circular(h * 0.18),
      ),
      Paint()..color = deckColor.withValues(alpha: 0.6),
    );

    // Tiered central superstructure bridge + funnel
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.36, h * 0.29, w * 0.26, h * 0.42),
        Radius.circular(h * 0.08),
      ),
      Paint()..color = superColor,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.44, h * 0.35, w * 0.11, h * 0.30),
        Radius.circular(h * 0.05),
      ),
      Paint()..color = superDark,
    );

    // Smokestack oval
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.40, h * 0.5),
        width: w * 0.05,
        height: h * 0.18,
      ),
      Paint()..color = superDark,
    );

    // Forward superfiring turrets (B then A) pointing bow-ward
    _drawTurret(canvas, w * 0.67, h * 0.5, h * 0.16, w * 0.09, true, superColor, superDark);
    _drawTurret(canvas, w * 0.78, h * 0.5, h * 0.14, w * 0.09, true, superColor, superDark);

    // Aft main turret pointing stern-ward
    _drawTurret(canvas, w * 0.24, h * 0.5, h * 0.16, w * 0.09, false, superColor, superDark);
  }

  void _drawCruiserDetails(
    Canvas canvas,
    double w,
    double h,
    Color deckColor,
    Color superColor,
    Color superDark,
    Color accent,
  ) {
    // Deck stripe
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.16, h * 0.28, w * 0.64, h * 0.44),
        Radius.circular(h * 0.15),
      ),
      Paint()..color = deckColor.withValues(alpha: 0.55),
    );

    // Central bridge deckhouse
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.36, h * 0.31, w * 0.25, h * 0.38),
        Radius.circular(h * 0.08),
      ),
      Paint()..color = superColor,
    );
    canvas.drawRect(
      Rect.fromCenter(
        center: Offset(w * 0.47, h * 0.5),
        width: w * 0.07,
        height: h * 0.22,
      ),
      Paint()..color = superDark,
    );

    // Forward & aft twin turrets
    _drawTurret(canvas, w * 0.70, h * 0.5, h * 0.14, w * 0.10, true, superColor, superDark);
    _drawTurret(canvas, w * 0.25, h * 0.5, h * 0.13, w * 0.09, false, superColor, superDark);
  }

  void _drawSubmarineDetails(
    Canvas canvas,
    double w,
    double h,
    Color deckColor,
    Color superColor,
    Color superDark,
    Color accent,
  ) {
    // Subtle centerline spine seam
    canvas.drawLine(
      Offset(w * 0.18, h * 0.5),
      Offset(w * 0.88, h * 0.5),
      Paint()
        ..color = superDark.withValues(alpha: 0.55)
        ..strokeWidth = 1.0,
    );

    // Bow diving planes
    final planePaint = Paint()..color = superDark.withValues(alpha: 0.85);
    canvas.drawRect(
      Rect.fromCenter(
        center: Offset(w * 0.73, h * 0.22),
        width: w * 0.07,
        height: h * 0.10,
      ),
      planePaint,
    );
    canvas.drawRect(
      Rect.fromCenter(
        center: Offset(w * 0.73, h * 0.78),
        width: w * 0.07,
        height: h * 0.10,
      ),
      planePaint,
    );

    // Ovoid conning tower (sail)
    final sail = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(w * 0.56, h * 0.5),
        width: w * 0.24,
        height: h * 0.26,
      ),
      Radius.circular(h * 0.13),
    );
    canvas.drawRRect(sail, Paint()..color = superDark);
    canvas.drawRRect(
      sail,
      Paint()
        ..color = accent.withValues(alpha: 0.65)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9,
    );

    // Periscope/hatch highlights
    canvas.drawCircle(
      Offset(w * 0.60, h * 0.5),
      h * 0.045,
      Paint()..color = isSunk ? BattleshipTheme.hitRed : BattleshipTheme.sonarLight,
    );
    canvas.drawCircle(
      Offset(w * 0.50, h * 0.5),
      h * 0.035,
      Paint()..color = superColor.withValues(alpha: 0.75),
    );
  }

  void _drawDestroyerDetails(
    Canvas canvas,
    double w,
    double h,
    Color deckColor,
    Color superColor,
    Color superDark,
    Color accent,
  ) {
    // Aft helipad circle
    final padCenter = Offset(w * 0.21, h * 0.5);
    canvas.drawCircle(
      padCenter,
      h * 0.18,
      Paint()..color = deckColor.withValues(alpha: 0.85),
    );
    canvas.drawCircle(
      padCenter,
      h * 0.14,
      Paint()
        ..color = accent.withValues(alpha: 0.75)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9,
    );

    // Angular midship bridgehouse
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.36, h * 0.30, w * 0.26, h * 0.40),
        Radius.circular(h * 0.08),
      ),
      Paint()..color = superColor,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.46, h * 0.5),
        width: w * 0.09,
        height: h * 0.18,
      ),
      Paint()..color = superDark,
    );

    // Forward turret
    _drawTurret(canvas, w * 0.72, h * 0.5, h * 0.13, w * 0.12, true, superColor, superDark);
  }

  void _drawTurret(
    Canvas canvas,
    double cx,
    double cy,
    double radius,
    double barrelLen,
    bool pointRight,
    Color fill,
    Color outline,
  ) {
    final dir = pointRight ? 1.0 : -1.0;
    final barrelPaint = Paint()
      ..color = outline
      ..strokeWidth = math.max(1.1, radius * 0.32)
      ..strokeCap = StrokeCap.round;

    // Twin gun barrels
    canvas.drawLine(
      Offset(cx, cy - radius * 0.36),
      Offset(cx + dir * barrelLen, cy - radius * 0.36),
      barrelPaint,
    );
    canvas.drawLine(
      Offset(cx, cy + radius * 0.36),
      Offset(cx + dir * barrelLen, cy + radius * 0.36),
      barrelPaint,
    );

    // Turret housing
    canvas.drawCircle(Offset(cx, cy), radius, Paint()..color = fill);
    canvas.drawCircle(
      Offset(cx, cy),
      radius,
      Paint()
        ..color = outline
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.85,
    );
  }

  @override
  bool shouldRepaint(covariant ShipPainter oldDelegate) =>
      oldDelegate.type != type ||
      oldDelegate.orientation != orientation ||
      oldDelegate.isSunk != isSunk ||
      oldDelegate.isHighlighted != isHighlighted ||
      oldDelegate.showDetails != showDetails;
}
