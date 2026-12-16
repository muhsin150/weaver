// ============================================================================
// NEURAL WEAVE — Sinir ağı gibi dallanan çizgi animasyonu
// ----------------------------------------------------------------------------
// Uygulamanın imza animasyonu. Ortadaki bir düğümden çizgiler nöron gibi
// dallanarak uzar, uçlarında yeni düğümler belirir ve bir ağ oluşur.
//
// İki kullanım şekli var:
//   NeuralWeave(loop: true)  -> Gemini düşünürken sürekli döner, her turda
//                               yeni bir şekil çizer (yükleniyor animasyonu).
//   NeuralWeave(loop: false) -> Bir kez çizilir ve öyle kalır (logo / süs).
//
// Nasıl çalışıyor?
//   1. Kutunun içine rastgele ama birbirine çok yakın olmayan noktalar koyuyoruz.
//   2. Bu noktaları "en kısa bağlantı ağacı" (Prim algoritması) ile bağlıyoruz.
//      Böylece merkezden dışa doğru doğal dallanan bir yapı oluşuyor.
//   3. Her çizgi, merkeze olan "derinliğine" göre sırayla uzuyor.
//   4. Birkaç ekstra çizgi ekleyip ağı örüyoruz (uygulamanın adı da buradan).
// ============================================================================

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class NeuralWeave extends StatefulWidget {
  const NeuralWeave({
    super.key,
    this.size = 180,
    this.loop = true,
    this.nodeCount = 14,
    this.duration = const Duration(milliseconds: 3200),
    this.seed = 7,
    this.color = AppColors.clay,
    this.secondaryColor = AppColors.butter,
    this.strokeWidth = 1.6,
  });

  final double size;
  final bool loop;
  final int nodeCount;
  final Duration duration;
  final int seed;
  final Color color;
  final Color secondaryColor;
  final double strokeWidth;

  @override
  State<NeuralWeave> createState() => _NeuralWeaveState();
}

class _NeuralWeaveState extends State<NeuralWeave>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late _Graph _graph;
  late int _seed;

  @override
  void initState() {
    super.initState();
    _seed = widget.seed;
    _graph = _Graph.generate(widget.nodeCount, _seed);

    _controller = AnimationController(vsync: this, duration: widget.duration)
      ..addStatusListener(_onStatus)
      ..forward();
  }

  /// Döngü modunda her tur bitince yeni bir şekil üretip baştan başlıyoruz.
  void _onStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed && widget.loop && mounted) {
      setState(() {
        _seed++;
        _graph = _Graph.generate(widget.nodeCount, _seed);
      });
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: widget.size,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) => CustomPaint(
          painter: _WeavePainter(
            graph: _graph,
            t: _controller.value,
            loop: widget.loop,
            color: widget.color,
            secondaryColor: widget.secondaryColor,
            strokeWidth: widget.strokeWidth,
          ),
        ),
      ),
    );
  }
}

// ----------------------------------------------------------------------------
// Ağın verisi: noktalar ve bağlantılar (0-1 arası normalize koordinatlar)
// ----------------------------------------------------------------------------
class _Edge {
  final int from, to;
  final int depth; // merkeze kaç adım uzakta başlıyor
  final bool extra; // ağacın parçası mı yoksa sonradan örülen ek çizgi mi
  _Edge(this.from, this.to, this.depth, {this.extra = false});
}

class _Graph {
  final List<Offset> nodes;
  final List<int> nodeDepth;
  final List<_Edge> edges;
  final int maxDepth;
  _Graph(this.nodes, this.nodeDepth, this.edges, this.maxDepth);

  factory _Graph.generate(int count, int seed) {
    final rnd = math.Random(seed);
    final nodes = <Offset>[];

    // 1) Noktaları yerleştir. İlk nokta tam merkezde olsun.
    nodes.add(const Offset(0.5, 0.5));
    var attempts = 0;
    while (nodes.length < count && attempts < 2000) {
      attempts++;
      // Noktaları bir dairenin içine koyuyoruz ki şekil yuvarlak dursun.
      final angle = rnd.nextDouble() * math.pi * 2;
      final radius = 0.12 + math.sqrt(rnd.nextDouble()) * 0.36;
      final p = Offset(
        0.5 + math.cos(angle) * radius,
        0.5 + math.sin(angle) * radius,
      );
      // Birbirine çok yakın noktaları istemiyoruz.
      if (nodes.every((n) => (n - p).distance > 0.13)) nodes.add(p);
    }

    // 2) Prim algoritması: merkezden başlayıp her adımda ağaca en yakın
    //    noktayı ekle. Sonuç doğal, dallanan bir yapı.
    final inTree = List<bool>.filled(nodes.length, false);
    final depth = List<int>.filled(nodes.length, 0);
    final edges = <_Edge>[];
    inTree[0] = true;

    for (var step = 1; step < nodes.length; step++) {
      var best = double.infinity;
      int bu = -1, bv = -1;
      for (var u = 0; u < nodes.length; u++) {
        if (!inTree[u]) continue;
        for (var v = 0; v < nodes.length; v++) {
          if (inTree[v]) continue;
          final d = (nodes[u] - nodes[v]).distance;
          if (d < best) {
            best = d;
            bu = u;
            bv = v;
          }
        }
      }
      inTree[bv] = true;
      depth[bv] = depth[bu] + 1;
      edges.add(_Edge(bu, bv, depth[bu]));
    }

    final maxDepth = depth.reduce(math.max);

    // 3) Ağı "örmek" için birkaç ek çizgi: her noktayı, ağaçta zaten bağlı
    //    olmadığı en yakın komşusuna bağla (kısa olanları seç).
    final extraCount = (nodes.length / 3).round();
    final candidates = <(double, int, int)>[];
    for (var u = 0; u < nodes.length; u++) {
      for (var v = u + 1; v < nodes.length; v++) {
        final connected = edges.any((e) =>
            (e.from == u && e.to == v) || (e.from == v && e.to == u));
        if (!connected) {
          candidates.add(((nodes[u] - nodes[v]).distance, u, v));
        }
      }
    }
    candidates.sort((a, b) => a.$1.compareTo(b.$1));
    for (final c in candidates.take(extraCount)) {
      edges.add(_Edge(c.$2, c.$3, maxDepth, extra: true));
    }

    return _Graph(nodes, depth, edges, maxDepth);
  }
}

// ----------------------------------------------------------------------------
// Çizim
// ----------------------------------------------------------------------------
class _WeavePainter extends CustomPainter {
  _WeavePainter({
    required this.graph,
    required this.t,
    required this.loop,
    required this.color,
    required this.secondaryColor,
    required this.strokeWidth,
  });

  final _Graph graph;
  final double t; // 0.0 - 1.0 animasyon ilerlemesi
  final bool loop;
  final Color color;
  final Color secondaryColor;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    // Zaman çizelgesi (döngü modunda):
    //   0.00 - 0.70  çizgiler uzar
    //   0.70 - 0.88  ağ tamam, üzerinde ışık darbeleri gezer
    //   0.88 - 1.00  yavaşça kaybolur
    final drawEnd = loop ? 0.70 : 1.0;
    final draw = (t / drawEnd).clamp(0.0, 1.0);
    final fade = loop && t > 0.88 ? 1 - (t - 0.88) / 0.12 : 1.0;

    Offset pos(int i) =>
        Offset(graph.nodes[i].dx * size.width, graph.nodes[i].dy * size.height);

    // Her derinlik seviyesi zaman çizelgesinde bir "dilim" alıyor.
    final levels = graph.maxDepth + 2; // +1 ek çizgiler için
    final slot = 1 / levels;

    final nodeVisible = List<double>.filled(graph.nodes.length, 0);
    nodeVisible[0] = Curves.easeOutBack.transform((draw / slot).clamp(0.0, 1.0));

    for (final e in graph.edges) {
      // Bu çizginin ne zaman başlayıp ne zaman biteceği
      final start = (e.extra ? graph.maxDepth + 1 : e.depth + 0.6) * slot;
      final local = ((draw - start) / (slot * 1.3)).clamp(0.0, 1.0);
      if (local <= 0) continue;
      final eased = Curves.easeInOutCubic.transform(local);

      final a = pos(e.from);
      final b = pos(e.to);
      final tip = Offset.lerp(a, b, eased)!;

      // Derinleştikçe renk turuncudan sarıya kayıyor.
      final mix = graph.maxDepth == 0 ? 0.0 : e.depth / graph.maxDepth;
      final lineColor = Color.lerp(color, secondaryColor, mix * 0.8)!;

      final paint = Paint()
        ..color = lineColor.withValues(alpha: (e.extra ? 0.35 : 0.85) * fade)
        ..strokeWidth = e.extra ? strokeWidth * 0.7 : strokeWidth
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;
      canvas.drawLine(a, tip, paint);

      // Çizgi uzarken ucunda parlayan küçük "kalem ucu"
      if (local < 1) {
        canvas.drawCircle(
          tip,
          strokeWidth * 2.2,
          Paint()
            ..color = secondaryColor.withValues(alpha: 0.5 * fade)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
        );
      }

      // Çizgi hedefe ulaştığında hedef düğüm "pıt" diye belirir.
      if (!e.extra && local >= 1) {
        final since = ((draw - start - slot * 1.3) / (slot * 0.8)).clamp(0.0, 1.0);
        nodeVisible[e.to] = Curves.easeOutBack.transform(since);
      }
    }

    // Işık darbeleri: ağ tamamlanınca merkezden dışa doğru gezen noktalar
    if (loop && t > 0.70 && t < 0.92) {
      final p = (t - 0.70) / 0.22 * (graph.maxDepth + 1);
      for (final e in graph.edges.where((e) => !e.extra)) {
        final f = p - e.depth;
        if (f <= 0 || f >= 1) continue;
        final dot = Offset.lerp(pos(e.from), pos(e.to), f)!;
        canvas.drawCircle(
          dot,
          strokeWidth * 1.6,
          Paint()..color = Colors.white.withValues(alpha: 0.9 * fade),
        );
        canvas.drawCircle(
          dot,
          strokeWidth * 3,
          Paint()
            ..color = color.withValues(alpha: 0.35 * fade)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
        );
      }
    }

    // Düğümler (çizgilerin üstünde dursunlar diye en son çiziyoruz)
    for (var i = 0; i < graph.nodes.length; i++) {
      final v = nodeVisible[i];
      if (v <= 0) continue;
      final isRoot = i == 0;
      final r = (isRoot ? strokeWidth * 3.4 : strokeWidth * 2.1) * v;
      final c = Color.lerp(
        color,
        secondaryColor,
        graph.maxDepth == 0 ? 0 : graph.nodeDepth[i] / graph.maxDepth * 0.8,
      )!;

      if (isRoot) {
        // Merkez düğümün etrafında yumuşak bir hale
        canvas.drawCircle(
          pos(i),
          r * 2.6,
          Paint()..color = color.withValues(alpha: 0.12 * fade),
        );
      }
      canvas.drawCircle(pos(i), r, Paint()..color = c.withValues(alpha: fade));
      canvas.drawCircle(
        pos(i),
        r * 0.45,
        Paint()..color = Colors.white.withValues(alpha: 0.7 * fade),
      );
    }
  }

  @override
  bool shouldRepaint(_WeavePainter old) =>
      old.t != t || old.graph != graph;
}
