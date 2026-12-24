import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import '../models/models.dart';
import '../palette.dart';
import '../utils/currencies.dart';
import 'avatar.dart';

/// The hero: you at the bottom, friends on an arc, strand thickness = share of the largest balance.
/// Owed strands flow toward you; a rose strand points away when you owe (TVC-207 spec).
class SettleCircle extends StatefulWidget {
  final List<FriendBalance> friends; // top few, already sorted by |balance|
  final String currency;
  final String myInitials;
  const SettleCircle({super.key, required this.friends, required this.currency, required this.myInitials});

  @override
  State<SettleCircle> createState() => _SettleCircleState();
}

class _SettleCircleState extends State<SettleCircle> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400));

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    if (still) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
    final fr = widget.friends.take(5).toList();
    final scale = MediaQuery.textScalerOf(context).scale(1);
    final labels = scale < 1.6;
    final owedColor = context.suOwed == const Color(0xFF17663F) ? const Color(0xFF9FF0C3) : context.suOwed;
    final oweColor = context.suOwe == const Color(0xFFA12F4B) ? const Color(0xFFFFB3C4) : context.suOwe;
    final desc = fr.isEmpty
        ? 'Just you so far'
        : fr
            .map((f) => '${f.user.name.split(' ').first} ${f.balance > 0 ? 'owes you' : 'you owe'} ${formatAmount(f.balance.abs(), widget.currency)}')
            .join(', ');
    return Semantics(
      label: desc,
      excludeSemantics: true,
      child: AspectRatio(
        aspectRatio: 350 / 246,
        child: LayoutBuilder(builder: (context, box) {
          final k = box.maxWidth / 350;
          final me = Offset(175 * k, 200 * k);
          final n = fr.length;
          final maxAbs = fr.fold<double>(0.01, (m, f) => math.max(m, f.balance.abs()));
          final pts = <Offset>[];
          for (var i = 0; i < n; i++) {
            final t = n == 1 ? .5 : i / (n - 1);
            final ang = math.pi * (1.1 - 1.2 * t); // fan over the top
            pts.add(Offset(175 * k + math.cos(ang) * 125 * k * (n == 1 ? 0 : 1), (175 - math.sin(ang) * 113) * k));
          }
          if (n == 1) pts[0] = Offset(175 * k, 62 * k);
          return Stack(children: [
            Positioned.fill(
              child: AnimatedBuilder(
                animation: _c,
                builder: (_, __) => CustomPaint(
                  painter: _CirclePainter(
                    me: me,
                    pts: pts,
                    widths: [for (final f in fr) (2.5 + 3 * f.balance.abs() / maxAbs) * k],
                    owed: [for (final f in fr) f.balance > 0],
                    owedColor: owedColor,
                    oweColor: oweColor,
                    phase: still ? 0 : _c.value,
                  ),
                ),
              ),
            ),
            for (var i = 0; i < n; i++) ...[
              Positioned(
                left: pts[i].dx - 24 * k,
                top: pts[i].dy - 24 * k,
                child: _Coin(text: fr[i].user.initials, size: 48 * k, color: coinColor(fr[i].user.initials)),
              ),
              if (labels)
                Positioned(
                  left: pts[i].dx - 60,
                  width: 120,
                  top: pts[i].dy - 24 * k - 26,
                  child: Text(
                    '${fr[i].user.name.split(' ').first} ${formatAmount(fr[i].balance.abs(), widget.currency).replaceAll(RegExp(r'\.00$'), '')}',
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Color(0xFFDDE5FF), fontSize: 14, fontWeight: FontWeight.w500),
                  ),
                ),
            ],
            Positioned(
              left: me.dx - 28 * k,
              top: me.dy - 28 * k,
              child: _Coin(text: widget.myInitials, size: 56 * k, color: Colors.white, textColor: const Color(0xFF13256B), border: false),
            ),
          ]);
        }),
      ),
    );
  }
}

class _Coin extends StatelessWidget {
  final String text;
  final double size;
  final Color color;
  final Color textColor;
  final bool border;
  const _Coin({required this.text, required this.size, required this.color, this.textColor = Colors.white, this.border = true});

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: color,
          border: border ? Border.all(color: const Color(0xE6FFFFFF), width: 2.5) : null,
        ),
        child: Text(text, style: TextStyle(color: textColor, fontSize: size * .36, fontWeight: FontWeight.w700)),
      );
}

class _CirclePainter extends CustomPainter {
  final Offset me;
  final List<Offset> pts;
  final List<double> widths;
  final List<bool> owed;
  final Color owedColor, oweColor;
  final double phase;
  _CirclePainter({required this.me, required this.pts, required this.widths, required this.owed, required this.owedColor, required this.oweColor, required this.phase});

  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < pts.length; i++) {
      final p = pts[i];
      final dir = (me - p);
      final start = p + dir / dir.distance * 26;
      final end = me - dir / dir.distance * 30;
      final mid = (start + end) / 2;
      final bend = Offset(-dir.dy, dir.dx) / dir.distance * 18 * (p.dx < me.dx ? 1 : -1);
      final path = Path()
        ..moveTo(start.dx, start.dy)
        ..quadraticBezierTo(mid.dx + bend.dx, mid.dy + bend.dy, end.dx, end.dy);
      final col = owed[i] ? owedColor : oweColor;
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = widths[i]
        ..color = col.withValues(alpha: .9);
      canvas.drawPath(path, paint..color = col.withValues(alpha: .35));
      // flowing dashes: toward me when owed, away when you owe
      for (final m in path.computeMetrics()) {
        const dash = 10.0, gap = 14.0;
        final off = phase * (dash + gap) * (owed[i] ? -1 : 1);
        for (var d = -(dash + gap) + (off % (dash + gap)); d < m.length; d += dash + gap) {
          final a = math.max(0.0, d), b = math.min(m.length, d + dash);
          if (b > a) canvas.drawPath(m.extractPath(owed[i] ? m.length - b : a, owed[i] ? m.length - a : b), paint..color = col);
        }
      }
    }
  }

  @override
  bool shouldRepaint(_CirclePainter o) => o.phase != phase || o.pts != pts || o.widths != widths;
}
