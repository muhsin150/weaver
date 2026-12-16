// ============================================================================
// SİNİR HARİTASI (MindMapView — Obsidian esintili, sarmal galaksi yolculuğu)
// ----------------------------------------------------------------------------
// Plan, soldan sağa hafif kıvrılan bir yolculuk ve her günün etrafında
// sarmal galaksi kolları gibi kıvrılan görev kümeleri olarak çizilir:
//   - Günler soldan sağa hafif bir zikzakla ilerler (ana yolculuk omurgası).
//   - Her günün görevleri düz çubuklar yerine, merkezin etrafında açısı
//     dönerek içe doğru eğilim gösteren sarmal (spiral) kollar oluşturur.
//   - Tüm bağlantılar kavis olmadan dümdüz çizilir.
//   - Ağ kendi kendine hareket etmez. Bir düğüm çekildiğinde parmağı canlı
//     biçimde takip eder, bırakılınca Obsidian'daki gibi dinamik ve hızlı
//     bir yaylanmayla yerine oturur ve durur.
//   - Uzaklaştırma sınırı tüm haritayı soldan sağa gösterecek ve üzerine
//     biraz daha uzaklaştırılabilecek şekilde dinamik hesaplanır.
//   - Bekleyen görevler turuncu, tamamlananlar soluk mavi-gri olur.
// ============================================================================

import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:intl/intl.dart' hide TextDirection;

import '../animations/drawn_mark.dart';
import '../models/plan.dart';
import '../models/task.dart';
import '../theme/app_theme.dart';

// --- Harita renkleri (temanın pastel tonlarıyla uyumlu) ---
const _pendingColor = Color(0xFFE08A5C); // bekleyen görev: sıcak turuncu
const _doneColor = Color(0xFF8DA4B8); // tamamlanan görev: soluk mavi-gri
const _doneLineColor = Color(0xFFC9D5DF); // tamamlanan dala giden çizgi
const _missedColor = Color(0xFFD09086); // yapılamayan görev: soluk gül
const _spineColor = Color(0xFFDCD3C7); // günleri bağlayan ana omurga
const _branchColor = Color(0xFFE9E2D8); // görev dalları
const _dayFill = Color(0xFFFBF8F3);
const _dayRing = Color(0xFFCDBFAE);

const _maxScale = 2.8;

enum _NodeType { day, task }

/// Yazının düğüme göre nerede duracağı.
enum _LabelSide { left, right, above, below }

class _GraphNode {
  _GraphNode({
    required this.id,
    required this.title,
    required this.type,
    required this.anchor,
    required this.labelSide,
    this.dayDate,
    this.task,
    this.isToday = false,
    this.revealStart = 0.0,
    this.revealEnd = 0.1,
  })  : x = anchor.dx,
        y = anchor.dy;

  final String id;
  final String title;
  final _NodeType type;
  final DateTime? dayDate;
  final bool isToday;
  final _LabelSide labelSide;
  Task? task;

  // Açılış örülme animasyonunda bu düğümün görünme penceresi (0.0..1.0)
  double revealStart;
  double revealEnd;

  /// Tasarlanan yerleşimdeki "evi". Bırakılan düğüm dinamikçe buraya döner.
  final Offset anchor;

  double x;
  double y;
  double vx = 0; // piksel / saniye
  double vy = 0;

  double get radius => type == _NodeType.day ? 7.5 : 5.0;
  double get maxStretch => type == _NodeType.day ? 115.0 : 95.0;
}

enum _LinkType { spine, branch }

class _GraphLink {
  _GraphLink(
    this.source,
    this.target,
    this.type, {
    this.revealStart = 0.0,
    this.revealEnd = 0.1,
  }) : rest = (target.anchor - source.anchor).distance;

  final _GraphNode source;
  final _GraphNode target;
  final _LinkType type;

  // Açılış örülme animasyonunda bu çizginin uzama penceresi (0.0..1.0)
  double revealStart;
  double revealEnd;

  /// Yayın dinlenme uzunluğu = tasarlanan mesafe.
  final double rest;
}

class MindMapView extends StatefulWidget {
  const MindMapView({
    super.key,
    required this.plan,
    required this.onToggleTask,
    required this.onSelectDay,
    this.bottomInset = 0,
  });

  final Plan plan;
  final void Function(String taskId, TaskStatus status) onToggleTask;
  final ValueChanged<DateTime> onSelectDay;
  final double bottomInset;

  @override
  State<MindMapView> createState() => _MindMapViewState();
}

class _MindMapViewState extends State<MindMapView>
    with TickerProviderStateMixin {
  late final Ticker _ticker;
  late final AnimationController _intro;

  final List<_GraphNode> _nodes = [];
  final List<_GraphLink> _links = [];

  /// Görevlerin kimlik listesi. Değişirse (yeni plan / yeniden örme) harita
  /// baştan kurulur; sadece tik/çarpı değiştiyse yalnızca renkler güncellenir.
  String _signature = '';

  // Zaman adımı takibi (kare hızından bağımsız dinamik fizik için)
  Duration _lastTick = Duration.zero;

  // Kamera
  Offset _pan = Offset.zero;
  double _scale = 1.0;
  double _minScale = 0.25;
  bool _needsFit = true;
  Size _lastSize = Size.zero;

  // Etkileşim
  _GraphNode? _dragged;
  Offset _dragStart = Offset.zero;
  Offset _dragTarget = Offset.zero;
  _GraphNode? _selected;
  Offset? _lastFocal;
  double _baseScale = 1.0;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick);
    _intro = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1450),
    )..addListener(() {
        if (mounted) setState(() {});
      });
    _rebuildGraph();
  }

  @override
  void didUpdateWidget(covariant MindMapView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_signatureOf(widget.plan) != _signature) {
      // Görevler değişti (ör. "Kalanları yeniden ör"): haritayı baştan kur.
      _selected = null;
      _dragged = null;
      _rebuildGraph();
    } else {
      // Sadece durumlar değişti: düğümlerdeki görev bilgisini tazele.
      final byId = {for (final t in widget.plan.tasks) t.id: t};
      for (final n in _nodes) {
        final t = n.task;
        if (t != null) n.task = byId[t.id] ?? t;
      }
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _intro.dispose();
    super.dispose();
  }

  static String _signatureOf(Plan p) =>
      '${p.startDate}|${p.endDate}|${p.tasks.map((t) => t.id).join(',')}';

  /// Testler için: haritadaki görev düğümlerinin kimlikleri.
  @visibleForTesting
  List<String> get debugTaskIds =>
      [for (final n in _nodes) if (n.task != null) n.task!.id];

  /// Testler için: harita şu an hareket ediyor mu?
  @visibleForTesting
  bool get debugIsAnimating => _ticker.isActive || _intro.isAnimating;

  /// Testler için: izin verilen en düşük uzaklaştırma ölçeği.
  @visibleForTesting
  double get debugMinScale => _minScale;

  /// Testler için: anlık kamera ölçeği.
  @visibleForTesting
  double get debugScale => _scale;

  /// Testler için: tüm haritanın yatay genişliği (dünya koordinatında).
  @visibleForTesting
  double get debugContentWidth {
    if (_nodes.isEmpty) return 0;
    var minX = double.infinity, maxX = -double.infinity;
    for (final n in _nodes) {
      minX = math.min(minX, n.anchor.dx);
      maxX = math.max(maxX, n.anchor.dx);
    }
    return maxX - minX;
  }

  /// Testler için: ilk düğümü belirli bir miktar çekip bırakmayı simüle eder.
  @visibleForTesting
  void debugPullAndRelease(Offset delta) {
    if (_nodes.isEmpty) return;
    final n = _nodes.first;
    n.x += delta.dx;
    n.y += delta.dy;
    n.vx = delta.dx * 3.0;
    n.vy = delta.dy * 3.0;
    _wake();
  }

  // --------------------------------------------------------------------------
  // YERLEŞİM: soldan sağa hafif kıvrımlı yolculuk + sarmal galaksi kolları
  // --------------------------------------------------------------------------
  void _rebuildGraph() {
    _signature = _signatureOf(widget.plan);
    _nodes.clear();
    _links.clear();

    final days = widget.plan.days;
    final dayCount = days.length;
    final today = dateOnly(DateTime.now());

    // Günler arası çizgiler kompakt ve kısa; görev kolları kendi ferahlığını korur.
    final dayGap = dayCount <= 3 ? 155.0 : (dayCount <= 7 ? 145.0 : 135.0);

    final dayNodes = <_GraphNode>[];
    final spineCount = math.max(1, dayCount - 1);
    for (var d = 0; d < dayCount; d++) {
      final date = days[d];
      final isToday = dateOnly(date) == today;
      final label = isToday
          ? 'Bugün'
          : DateFormat(dayCount <= 7 ? 'EEE d' : 'd MMM', 'tr_TR').format(date);

      // Soldan sağa hafif yılan gibi kıvrılan yolculuk hattı.
      final snakeY = dayCount == 1
          ? 0.0
          : (d == 0
              ? 0.0
              : (d.isOdd ? -1.0 : 1.0) * (34.0 + math.sin(d * 0.9) * 8.0));

      // Aşama 1 (0.00 - 0.24): Gün düğümleri soldan sağa belirir.
      final dayRevealStart = (d / math.max(1, dayCount)) * 0.14;
      final dayNode = _GraphNode(
        id: 'day-$d',
        title: label,
        type: _NodeType.day,
        dayDate: date,
        isToday: isToday,
        anchor: Offset(d * dayGap, snakeY),
        labelSide: snakeY < -10 ? _LabelSide.above : _LabelSide.below,
        revealStart: dayRevealStart,
        revealEnd: dayRevealStart + 0.10,
      );
      _nodes.add(dayNode);
      dayNodes.add(dayNode);
      if (d > 0) {
        // Aşama 2 (0.18 - 0.52): Günler arasındaki ana çizgiler sırayla uzar.
        final sStart = 0.18 + ((d - 1) / spineCount) * 0.20;
        _links.add(
          _GraphLink(
            dayNodes[d - 1],
            dayNode,
            _LinkType.spine,
            revealStart: sStart,
            revealEnd: sStart + 0.14,
          ),
        );
      }
    }

    // Ana omurga segmentlerini çıkar ki görev düğümleri ana çizgilere yaklaşmasın.
    final spineSegments = <(Offset, Offset)>[
      for (var d = 0; d < dayNodes.length - 1; d++)
        (dayNodes[d].anchor, dayNodes[d + 1].anchor),
    ];

    for (var d = 0; d < dayCount; d++) {
      final date = days[d];
      final tasks = widget.plan.tasksOn(date);
      _layoutSpiralCluster(
        dayNodes[d],
        tasks,
        date,
        dayIndex: d,
        dayCount: dayCount,
        spineSegments: spineSegments,
      );
    }

    // Aşama 3 zamanlarını 1.0 içine sığdır (çok görev olsa bile animasyon tam
    // 1.0'da bütün daireler tamamlanmış biçimde bitsin).
    var maxEnd = 1.0;
    for (final n in _nodes) {
      if (n.revealEnd > maxEnd) maxEnd = n.revealEnd;
    }
    for (final l in _links) {
      if (l.revealEnd > maxEnd) maxEnd = l.revealEnd;
    }
    if (maxEnd > 1.0) {
      const base = 0.44;
      final scaleT = (1.0 - base) / (maxEnd - base);
      for (final n in _nodes) {
        if (n.type == _NodeType.task) {
          n.revealStart = base + (n.revealStart - base) * scaleT;
          n.revealEnd = base + (n.revealEnd - base) * scaleT;
        }
      }
      for (final l in _links) {
        if (l.type == _LinkType.branch) {
          l.revealStart = base + (l.revealStart - base) * scaleT;
          l.revealEnd = base + (l.revealEnd - base) * scaleT;
        }
      }
    }

    // Fizik başlangıçta kapalı; açılış örülme animasyonu 1 kez oynar ve durur.
    if (_ticker.isActive) _ticker.stop();
    _lastTick = Duration.zero;
    _needsFit = true;
    _intro.forward(from: 0.0);
  }

  /// Bir gün düğümünün etrafında sarmal galaksi kolları (spiral arms) kurar.
  /// Görevler üst ve alt yarım kürede açısı dönerek kıvrılan organik sarmal
  /// kollar oluşturur ve günler arasındaki ana çizgilerden güvenle uzak kalır.
  void _layoutSpiralCluster(
    _GraphNode day,
    List<Task> tasks,
    DateTime date, {
    required int dayIndex,
    required int dayCount,
    required List<(Offset, Offset)> spineSegments,
  }) {
    if (tasks.isEmpty) return;

    final armCount = tasks.length >= 4 ? 2 : 1;
    final lastInArm = List<_GraphNode?>.filled(armCount, null);

    final baseUpper = -math.pi * 0.68 + (dayIndex.isOdd ? 0.14 : 0.0);
    final dayDelay = (dayIndex / math.max(1, dayCount)) * 0.14;

    for (var i = 0; i < tasks.length; i++) {
      final arm = i % armCount;
      final step = i ~/ armCount; // bu koldaki kaçıncı düğüm (0, 1, 2...)

      // Asimptotik açı artışı: ilk adımlarda belirgin kıvrılır, uçlarda ana
      // omurga çizgisine yaklaşmadan ~75° toplam kavis içinde kalır.
      final sweep = 1.32 * (1.0 - math.exp(-step * 0.52));
      final angle = baseUpper + arm * math.pi + sweep;
      final radius = 56.0 + step * 30.0;

      var pos =
          day.anchor + Offset(math.cos(angle) * radius, math.sin(angle) * radius);

      // Güvenlik: herhangi bir ana omurga çizgisine 58 birimden fazla yaklaştıysa
      // o çizgiden dik yönde dışarı it.
      pos = _keepAwayFromSpines(pos, day.anchor, spineSegments, minClearance: 58.0);

      final rel = pos - day.anchor;
      final side = rel.dx.abs() >= rel.dy.abs()
          ? (rel.dx >= 0 ? _LabelSide.right : _LabelSide.left)
          : (rel.dy >= 0 ? _LabelSide.below : _LabelSide.above);

      // Aşama 3 (0.46 - 1.00): Önce dal çizgisi uzar, uca varınca görev
      // dairesi teker teker doğar.
      final lineStart = 0.46 + dayDelay + step * 0.11 + arm * 0.035;
      final lineEnd = lineStart + 0.095;
      final nodeStart = lineEnd - 0.02;
      final nodeEnd = nodeStart + 0.075;

      final node = _GraphNode(
        id: tasks[i].id,
        title: tasks[i].title,
        type: _NodeType.task,
        dayDate: date,
        task: tasks[i],
        anchor: pos,
        labelSide: side,
        revealStart: nodeStart,
        revealEnd: nodeEnd,
      );
      _nodes.add(node);

      final parent = lastInArm[arm] ?? day;
      _links.add(
        _GraphLink(
          parent,
          node,
          _LinkType.branch,
          revealStart: lineStart,
          revealEnd: lineEnd,
        ),
      );
      lastInArm[arm] = node;
    }
  }

  /// Bir noktayı tüm günler-arası ana çizgilerden en az [minClearance] kadar
  /// uzakta tutar.
  Offset _keepAwayFromSpines(
    Offset pos,
    Offset dayCenter,
    List<(Offset, Offset)> segments, {
    required double minClearance,
  }) {
    var p = pos;
    for (final (a, b) in segments) {
      final ab = b - a;
      final lenSq = ab.dx * ab.dx + ab.dy * ab.dy;
      if (lenSq < 1.0) continue;
      final t = (((p.dx - a.dx) * ab.dx + (p.dy - a.dy) * ab.dy) / lenSq)
          .clamp(0.0, 1.0);
      final closest = Offset(a.dx + ab.dx * t, a.dy + ab.dy * t);
      final diff = p - closest;
      final dist = diff.distance;
      if (dist < minClearance) {
        // Çizginin dik yönünde (düğümün bulunduğu tarafa doğru) it.
        final pushDir = dist > 0.5
            ? diff / dist
            : Offset(0, p.dy <= dayCenter.dy ? -1.0 : 1.0);
        p = closest + pushDir * minClearance;
      }
    }
    return p;
  }

  // --------------------------------------------------------------------------
  // DİNAMİK OBSIDIAN FİZİĞİ (hızlı tepki, canlı geri dönüş, dt bağımsız)
  // --------------------------------------------------------------------------
  void _wake() {
    if (!_ticker.isActive) {
      _lastTick = Duration.zero;
      _ticker.start();
    }
  }

  void _onTick(Duration elapsed) {
    final dt = _lastTick == Duration.zero
        ? (1.0 / 60.0)
        : ((elapsed - _lastTick).inMicroseconds / 1e6).clamp(0.001, 0.05);
    _lastTick = elapsed;

    // Yüksek yay hızlarında tam kararlılık için 120Hz sabit alt adımlar.
    const maxStep = 1.0 / 120.0;
    var remaining = dt;
    while (remaining > 0) {
      final step = math.min(remaining, maxStep);
      _integrate(step);
      remaining -= step;
    }

    // Sürükleme yoksa ve düğümler yerine oturduysa tamamen dur (pil koruma).
    if (_dragged == null) {
      var maxDist = 0.0;
      var maxSpeed = 0.0;
      for (final n in _nodes) {
        final d = (Offset(n.x, n.y) - n.anchor).distance;
        final s = math.sqrt(n.vx * n.vx + n.vy * n.vy);
        if (d > maxDist) maxDist = d;
        if (s > maxSpeed) maxSpeed = s;
      }
      if (maxDist < 0.2 && maxSpeed < 1.2) {
        for (final n in _nodes) {
          n
            ..x = n.anchor.dx
            ..y = n.anchor.dy
            ..vx = 0
            ..vy = 0;
        }
        _ticker.stop();
        _lastTick = Duration.zero;
      }
    }

    if (mounted) setState(() {});
  }

  /// Dinamik ve diri yay fiziği:
  /// - Sürüklenen düğüm parmağı neredeyse anında takip eder.
  /// - Komşular güçlü bağlarla hemen peşinden çekilir.
  /// - Bırakıldığında düğümler ağır çekim değil, Obsidian gibi hızlı ve
  ///   dinamik bir yaylanmayla yerine geri fırlar.
  void _integrate(double dt) {
    final dragging = _dragged;

    // 1) Bağlantı yayları: komşular hızlıca tepki verip peşinden gelir.
    for (final l in _links) {
      final dx = l.target.x - l.source.x;
      final dy = l.target.y - l.source.y;
      final dist = math.max(0.5, math.sqrt(dx * dx + dy * dy));
      final stretch = dist - l.rest;
      final k = l.type == _LinkType.spine ? 105.0 : 135.0;
      final fx = (dx / dist) * stretch * k;
      final fy = (dy / dist) * stretch * k;

      l.source.vx += fx * dt;
      l.source.vy += fy * dt;
      l.target.vx -= fx * dt;
      l.target.vy -= fy * dt;
    }

    // 2) Çarpışma önleme: düğümler birbirinin üstüne binmez.
    for (var i = 0; i < _nodes.length; i++) {
      for (var j = i + 1; j < _nodes.length; j++) {
        final p = _nodes[i], q = _nodes[j];
        final dx = q.x - p.x, dy = q.y - p.y;
        final dist = math.max(0.5, math.sqrt(dx * dx + dy * dy));
        final minDist = p.radius + q.radius + 20.0;
        if (dist < minDist) {
          final push = (minDist - dist) / dist * 55.0;
          p.vx -= dx * push * dt;
          p.vy -= dy * push * dt;
          q.vx += dx * push * dt;
          q.vy += dy * push * dt;
        }
      }
    }

    // 3) Ev çapası + parmak takibi + sönümleme
    final anchorK = dragging != null ? 32.0 : 165.0;
    final damping = math.exp(-(dragging != null ? 10.5 : 9.2) * dt);
    final dragDamping = math.exp(-28.0 * dt);

    for (final n in _nodes) {
      if (identical(n, dragging)) {
        n.vx += (_dragTarget.dx - n.x) * 620.0 * dt;
        n.vy += (_dragTarget.dy - n.y) * 620.0 * dt;
        n.vx *= dragDamping;
        n.vy *= dragDamping;
      } else {
        n.vx += (n.anchor.dx - n.x) * anchorK * dt;
        n.vy += (n.anchor.dy - n.y) * anchorK * dt;
        n.vx *= damping;
        n.vy *= damping;
      }

      n.x += n.vx * dt;
      n.y += n.vy * dt;
    }
  }

  /// Lastik direnci: parmak uzaklaştıkça direnç yumuşakça artar.
  Offset _rubberBand(Offset rawDelta, double maxStretch) {
    final dist = rawDelta.distance;
    if (dist <= 0.001) return Offset.zero;
    final eased = maxStretch * (1.0 - math.exp(-dist / maxStretch));
    return rawDelta / dist * eased;
  }

  // --------------------------------------------------------------------------
  // KAMERA VE ZOOM
  // --------------------------------------------------------------------------
  ({double minX, double maxX, double minY, double maxY}) _bounds() {
    var minX = double.infinity, maxX = -double.infinity;
    var minY = double.infinity, maxY = -double.infinity;
    for (final n in _nodes) {
      minX = math.min(minX, n.anchor.dx);
      maxX = math.max(maxX, n.anchor.dx);
      minY = math.min(minY, n.anchor.dy);
      maxY = math.max(maxY, n.anchor.dy);
    }
    return (minX: minX, maxX: maxX, minY: minY, maxY: maxY);
  }

  /// Haritanın tamamını soldan sağa sığdıran ölçeği hesaplar ve uzaklaştırma
  /// alt sınırını (_minScale) bunun da biraz altına indirir.
  void _updateMinScale(Size size) {
    if (_nodes.isEmpty || size.isEmpty) return;
    final b = _bounds();
    final w = (b.maxX - b.minX) + 180.0;
    final h = (b.maxY - b.minY) + 140.0;
    final fitAll = math.min((size.width - 32) / w, (size.height - 100) / h);
    _minScale = math.min(0.4, fitAll * 0.65).clamp(0.06, 0.4);
  }

  /// Haritayı ekrana sığdırır.
  void _fitCamera(Size size) {
    if (_nodes.isEmpty || size.isEmpty) return;
    _updateMinScale(size);

    final b = _bounds();
    final w = (b.maxX - b.minX) + 180.0;
    final h = (b.maxY - b.minY) + 140.0;
    final fitAll = math.min((size.width - 32) / w, (size.height - 100) / h);

    _scale = fitAll.clamp(math.max(_minScale, 0.42), 1.0);

    final center = Offset(size.width / 2, size.height / 2);
    final contentW = w * _scale;
    final panX = contentW <= size.width - 24
        ? -((b.minX + b.maxX) / 2) * _scale
        : 44 - center.dx - b.minX * _scale;
    final panY = -((b.minY + b.maxY) / 2) * _scale + 8;
    _pan = Offset(panX, panY);
  }

  Offset _toWorld(Offset local, Size size) =>
      (local - Offset(size.width / 2, size.height / 2) - _pan) / _scale;

  _GraphNode? _hit(Offset local, Size size) {
    final w = _toWorld(local, size);
    _GraphNode? best;
    var bestDist = double.infinity;
    for (final n in _nodes) {
      final d = (Offset(n.x, n.y) - w).distance;
      final reach = n.radius + 16 / _scale;
      if (d <= reach && d < bestDist) {
        best = n;
        bestDist = d;
      }
    }
    return best;
  }

  void _zoomBy(double factor, Offset focal, Size size) {
    final old = _scale;
    final next = (old * factor).clamp(_minScale, _maxScale);
    if ((next - old).abs() < 0.0001) return;
    final c = focal - Offset(size.width / 2, size.height / 2);
    setState(() {
      _pan = c - (c - _pan) * (next / old);
      _scale = next;
    });
  }

  // --------------------------------------------------------------------------
  // ARAYÜZ
  // --------------------------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 4, 20, 12 + widget.bottomInset),
      child: Container(
        decoration: AppTheme.cardDecoration(radius: 24),
        clipBehavior: Clip.antiAlias,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final size = Size(constraints.maxWidth, constraints.maxHeight);
            if (_needsFit || size != _lastSize) {
              _fitCamera(size);
              _needsFit = false;
              _lastSize = size;
            }
            final cardOpen = _selected?.task != null;

            return Stack(
              children: [
                Listener(
                  onPointerSignal: (e) {
                    if (e is PointerScrollEvent) {
                      _zoomBy(e.scrollDelta.dy < 0 ? 1.12 : 0.89,
                          e.localPosition, size);
                    }
                  },
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapUp: (d) {
                      final hit = _hit(d.localPosition, size);
                      setState(() => _selected = hit);
                      final date = hit?.dayDate;
                      if (date != null) widget.onSelectDay(date);
                    },
                    onScaleStart: (d) {
                      _lastFocal = d.localFocalPoint;
                      _baseScale = _scale;
                      final hit = d.pointerCount == 1
                          ? _hit(d.localFocalPoint, size)
                          : null;
                      if (hit != null) {
                        _dragged = hit;
                        _dragStart = hit.anchor;
                        _dragTarget = Offset(hit.x, hit.y);
                        _wake();
                      }
                    },
                    onScaleUpdate: (d) {
                      final node = _dragged;
                      if (node != null && d.pointerCount == 1) {
                        final w = _toWorld(d.localFocalPoint, size);
                        final stretched =
                            _rubberBand(w - _dragStart, node.maxStretch);
                        _dragTarget = _dragStart + stretched;
                        _wake();
                        return;
                      }
                      setState(() {
                        if (d.pointerCount > 1) {
                          final old = _scale;
                          final next =
                              (_baseScale * d.scale).clamp(_minScale, _maxScale);
                          final c = d.localFocalPoint -
                              Offset(size.width / 2, size.height / 2);
                          _pan = c - (c - _pan) * (next / old);
                          _scale = next;
                        }
                        final last = _lastFocal;
                        if (last != null) _pan += d.localFocalPoint - last;
                        _lastFocal = d.localFocalPoint;
                      });
                    },
                    onScaleEnd: (_) {
                      if (_dragged != null) {
                        _dragged = null;
                        _wake();
                      }
                      _lastFocal = null;
                    },
                    child: CustomPaint(
                      size: size,
                      painter: _MindMapPainter(
                        nodes: _nodes,
                        links: _links,
                        pan: _pan,
                        scale: _scale,
                        selected: _selected,
                        dragged: _dragged,
                        introProgress: _intro.value,
                      ),
                    ),
                  ),
                ),

                // Üstte kısa ipucu
                Positioned(
                  top: 12,
                  left: 0,
                  right: 0,
                  child: IgnorePointer(
                    child: Center(
                      child: Text(
                        _scale < 0.72
                            ? 'Yazıları görmek için yakınlaştır'
                            : 'Kaydır, yakınlaştır, düğümlere dokun',
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.inkFaint,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                ),

                // Sağ altta yakınlaştırma düğmeleri
                Positioned(
                  right: 12,
                  bottom: cardOpen ? 132 : 12,
                  child: Column(
                    children: [
                      _MapButton(
                        icon: Icons.add_rounded,
                        tooltip: 'Yakınlaştır',
                        onTap: () => _zoomBy(1.25,
                            Offset(size.width / 2, size.height / 2), size),
                      ),
                      const SizedBox(height: 6),
                      _MapButton(
                        icon: Icons.remove_rounded,
                        tooltip: 'Uzaklaştır',
                        onTap: () => _zoomBy(0.8,
                            Offset(size.width / 2, size.height / 2), size),
                      ),
                      const SizedBox(height: 6),
                      _MapButton(
                        icon: Icons.center_focus_strong_rounded,
                        tooltip: 'Baştan göster',
                        onTap: () => setState(() => _needsFit = true),
                      ),
                    ],
                  ),
                ),

                // Sol altta renk açıklaması
                Positioned(
                  left: 14,
                  bottom: cardOpen ? 136 : 16,
                  child: const IgnorePointer(
                    child: Row(
                      children: [
                        _LegendDot(color: _pendingColor, label: 'Bekleyen'),
                        SizedBox(width: 12),
                        _LegendDot(color: _doneColor, label: 'Tamamlandı'),
                      ],
                    ),
                  ),
                ),

                // Seçili görev kartı
                if (cardOpen)
                  Positioned(
                    left: 12,
                    right: 12,
                    bottom: 10,
                    child: _SelectedTaskCard(
                      task: _selected!.task!,
                      onClose: () => setState(() => _selected = null),
                      onToggle: (s) =>
                          widget.onToggleTask(_selected!.task!.id, s),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

// ============================================================================
// ÇİZİM (Düz çizgiler, sade düğümler, yakınlaştıkça beliren yazılar)
// ============================================================================
class _MindMapPainter extends CustomPainter {
  _MindMapPainter({
    required this.nodes,
    required this.links,
    required this.pan,
    required this.scale,
    required this.selected,
    required this.dragged,
    required this.introProgress,
  });

  final List<_GraphNode> nodes;
  final List<_GraphLink> links;
  final Offset pan;
  final double scale;
  final _GraphNode? selected;
  final _GraphNode? dragged;
  final double introProgress;

  /// Bir elemanın [start..end] penceresindeki ilerleme oranını (0..1) döndürür.
  double _window(double start, double end) {
    if (introProgress >= 1.0) return 1.0;
    if (introProgress <= start) return 0.0;
    if (end <= start) return 1.0;
    return ((introProgress - start) / (end - start)).clamp(0.0, 1.0);
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.translate(size.width / 2 + pan.dx, size.height / 2 + pan.dy);
    canvas.scale(scale);

    // Seçili düğüm ve doğrudan komşuları vurgulanır, diğerleri hafifçe soluklaşır.
    final sel = selected;
    final focus = <_GraphNode>{};
    if (sel != null) {
      focus.add(sel);
      for (final l in links) {
        if (identical(l.source, sel)) focus.add(l.target);
        if (identical(l.target, sel)) focus.add(l.source);
      }
    }
    double dim(_GraphNode n) => sel == null || focus.contains(n) ? 1.0 : 0.35;

    final dayLabelAlpha = ((scale - 0.24) / 0.20).clamp(0.0, 1.0);
    final taskLabelAlpha = ((scale - 0.62) / 0.26).clamp(0.0, 1.0);

    // 1) Düz çizgiler (açılışta kaynaktan hedefe doğru uzayarak çizilir)
    for (final l in links) {
      final rawP = _window(l.revealStart, l.revealEnd);
      if (rawP <= 0.001) continue;
      final p = Curves.easeOutCubic.transform(rawP);

      final s = Offset(l.source.x, l.source.y);
      final targetPos = Offset(l.target.x, l.target.y);
      final t = p < 1.0 ? Offset.lerp(s, targetPos, p)! : targetPos;

      final highlighted = sel != null &&
          (identical(l.source, sel) || identical(l.target, sel));
      final done = l.target.task?.status == TaskStatus.done;

      Color color;
      if (highlighted) {
        color = done ? _doneColor : _pendingColor.withValues(alpha: 0.75);
      } else if (done) {
        color = _doneLineColor;
      } else {
        color = l.type == _LinkType.spine ? _spineColor : _branchColor;
      }
      final alpha = math.min(dim(l.source), dim(l.target));

      final baseW = l.type == _LinkType.spine ? 1.8 : 1.25;
      final minScreenW = (l.type == _LinkType.spine ? 1.1 : 0.8) / scale;
      final strokeW = math.max(baseW, minScreenW).clamp(baseW, 3.4) *
          (highlighted ? 1.4 : 1.0);

      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = strokeW
        ..color = color.withValues(alpha: color.a * alpha);

      canvas.drawLine(s, t, paint);

      // Çizgi henüz uzarken ucunda zarif küçük bir örülme noktası ilerler.
      if (p < 0.99) {
        final tipR = math.max(2.2, 1.8 / scale).clamp(2.2, 4.0);
        canvas.drawCircle(
          t,
          tipR,
          Paint()..color = _pendingColor.withValues(alpha: 0.85 * alpha),
        );
      }
    }

    // 2) Düğümler ve yazılar (açılışta çizgi uca varınca teker teker doğar)
    for (final n in nodes) {
      final rawP = _window(n.revealStart, n.revealEnd);
      if (rawP <= 0.001) continue;
      final pop = rawP < 1.0 ? Curves.easeOutBack.transform(rawP) : 1.0;
      final appearAlpha = rawP < 1.0 ? Curves.easeOut.transform(rawP) : 1.0;

      final pos = Offset(n.x, n.y);
      final a = dim(n) * appearAlpha;
      final isSel = identical(n, sel) || identical(n, dragged);
      final minR = (n.type == _NodeType.day ? 3.2 : 2.3) / scale;
      final r = math.max(n.radius, minR).clamp(n.radius, n.radius * 2.2) *
          (isSel ? 1.25 : 1.0) *
          pop;

      if (n.type == _NodeType.day) {
        final dayTasks =
            nodes.where((m) => m.task != null && m.dayDate == n.dayDate);
        final allDone = dayTasks.isNotEmpty &&
            dayTasks.every((m) => m.task!.status == TaskStatus.done);
        final ring = allDone
            ? _doneColor
            : (n.isToday || isSel ? _pendingColor : _dayRing);
        canvas.drawCircle(pos, r, Paint()..color = _dayFill.withValues(alpha: a));
        canvas.drawCircle(
          pos,
          r,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = math.max(1.6, 1.1 / scale).clamp(1.6, 3.0)
            ..color = ring.withValues(alpha: a),
        );
      } else {
        final status = n.task?.status ?? TaskStatus.pending;
        final fill = switch (status) {
          TaskStatus.done => _doneColor,
          TaskStatus.missed => _missedColor,
          TaskStatus.pending => _pendingColor,
        };
        if (isSel) {
          canvas.drawCircle(
              pos, r + 6, Paint()..color = fill.withValues(alpha: 0.16));
        }
        canvas.drawCircle(pos, r, Paint()..color = fill.withValues(alpha: a));
      }

      // Yazı
      final isTask = n.type == _NodeType.task;
      var textAlpha = isTask ? taskLabelAlpha : dayLabelAlpha;
      if (focus.contains(n)) textAlpha = 1.0;
      textAlpha *= a;
      if (textAlpha < 0.05) continue;

      final done = n.task?.status == TaskStatus.done;
      var text = n.title;
      if (isTask && text.length > 24 && !isSel && scale < 1.3) {
        text = '${text.substring(0, 23)}…';
      }
      final tp = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            fontSize: isTask ? 10.5 : 11,
            height: 1.2,
            fontWeight: isTask ? FontWeight.w400 : FontWeight.w600,
            color: (done
                    ? _doneColor
                    : (isTask ? AppColors.ink : AppColors.inkSoft))
                .withValues(alpha: textAlpha),
            decoration: done ? TextDecoration.lineThrough : null,
            decorationColor: _doneColor.withValues(alpha: textAlpha),
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();

      final offset = switch (n.labelSide) {
        _LabelSide.left =>
          Offset(pos.dx - r - 8 - tp.width, pos.dy - tp.height / 2),
        _LabelSide.right => Offset(pos.dx + r + 8, pos.dy - tp.height / 2),
        _LabelSide.above =>
          Offset(pos.dx - tp.width / 2, pos.dy - r - 8 - tp.height),
        _LabelSide.below => Offset(pos.dx - tp.width / 2, pos.dy + r + 8),
      };
      tp.paint(canvas, offset);
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _MindMapPainter oldDelegate) => true;
}

// ============================================================================
// KÜÇÜK YARDIMCI BİLEŞENLER
// ============================================================================
class _MapButton extends StatelessWidget {
  const _MapButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: AppColors.background,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(11),
          side: const BorderSide(color: AppColors.border),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(11),
          child: SizedBox(
            width: 32,
            height: 32,
            child: Icon(icon, size: 16, color: AppColors.inkSoft),
          ),
        ),
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: const TextStyle(fontSize: 10.5, color: AppColors.inkSoft),
        ),
      ],
    );
  }
}

/// Bir görev düğümüne dokununca altta açılan kart: tik veya çarpı atılabilir.
class _SelectedTaskCard extends StatelessWidget {
  const _SelectedTaskCard({
    required this.task,
    required this.onClose,
    required this.onToggle,
  });

  final Task task;
  final VoidCallback onClose;
  final ValueChanged<TaskStatus> onToggle;

  @override
  Widget build(BuildContext context) {
    final time = '${DateFormat('d MMM EEE', 'tr_TR').format(task.start)} · '
        '${DateFormat('HH:mm').format(task.start)} · ${task.durationMinutes} dk';

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: AppColors.ink.withValues(alpha: 0.06),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: CategoryColors.of(task.category),
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  task.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.ink,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${CategoryColors.labelOf(task.category)} · $time',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style:
                      const TextStyle(fontSize: 11.5, color: AppColors.inkSoft),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          DrawnMarkButton(
            type: MarkType.check,
            active: task.status == TaskStatus.done,
            onTap: () => onToggle(TaskStatus.done),
          ),
          const SizedBox(width: 6),
          DrawnMarkButton(
            type: MarkType.cross,
            active: task.status == TaskStatus.missed,
            onTap: () => onToggle(TaskStatus.missed),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            tooltip: 'Kapat',
            onPressed: onClose,
            icon: const Icon(Icons.close_rounded,
                size: 18, color: AppColors.inkSoft),
          ),
        ],
      ),
    );
  }
}
