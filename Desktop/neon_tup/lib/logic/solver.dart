import 'puzzle.dart';

class _Node {
  final List<List<int>> tubes;
  final int g;
  final double f;
  final _Node? parent;
  final Move? move;
  _Node(this.tubes, this.g, this.f, this.parent, this.move);
}

/// Basit ikili yığın (öncelik kuyruğu). Eşit f değerlerinde sıra deterministiktir.
class _Heap {
  final List<_Node> _a = [];

  bool get isNotEmpty => _a.isNotEmpty;

  void add(_Node n) {
    _a.add(n);
    int i = _a.length - 1;
    while (i > 0) {
      final p = (i - 1) >> 1;
      if (_a[p].f <= _a[i].f) break;
      final t = _a[p];
      _a[p] = _a[i];
      _a[i] = t;
      i = p;
    }
  }

  _Node removeFirst() {
    final top = _a.first;
    final last = _a.removeLast();
    if (_a.isNotEmpty) {
      _a[0] = last;
      int i = 0;
      final n = _a.length;
      while (true) {
        final l = 2 * i + 1;
        final r = l + 1;
        int m = i;
        if (l < n && _a[l].f < _a[m].f) m = l;
        if (r < n && _a[r].f < _a[m].f) m = r;
        if (m == i) break;
        final t = _a[m];
        _a[m] = _a[i];
        _a[i] = t;
        i = m;
      }
    }
    return top;
  }
}

/// Ağırlıklı A* çözücü. Hem seviye üretiminde (çözülebilirlik + "par" hamle sayısı)
/// hem de ipucu sisteminde kullanılır.
class Solver {
  Solver._();

  /// Çözüm hamle listesini döndürür; bulunamazsa null.
  static List<Move>? solve(
    List<List<int>> input,
    int cap, {
    int nodeLimit = 6000,
    double weight = 1.6,
  }) {
    final start = [
      for (final t in input) [for (final s in t) segColor(s)]
    ];
    if (Puzzle.isSolved(start, cap)) return <Move>[];

    final seen = <String>{_key(start)};
    final heap = _Heap();
    heap.add(_Node(start, 0, weight * _h(start), null, null));
    int nodes = 0;

    while (heap.isNotEmpty && nodes < nodeLimit) {
      final cur = heap.removeFirst();
      nodes++;
      final t = cur.tubes;
      if (Puzzle.isSolved(t, cap)) return _path(cur);

      for (int a = 0; a < t.length; a++) {
        final ta = t[a];
        if (ta.isEmpty) continue;
        final top = ta.last;
        final uniformA = _uniform(ta);
        for (int b = 0; b < t.length; b++) {
          if (a == b) continue;
          final tb = t[b];
          if (tb.length >= cap) continue;
          if (tb.isEmpty) {
            if (uniformA) continue; // anlamsız hamle
          } else if (tb.last != top) {
            continue;
          }
          final next = _apply(t, a, b, cap);
          final k = _key(next);
          if (!seen.add(k)) continue;
          final g = cur.g + 1;
          heap.add(_Node(next, g, g + weight * _h(next), cur, Move(a, b)));
        }
      }
    }
    return null;
  }

  /// Mevcut durumdan tek bir ipucu hamlesi üretir. Çözücü bulamazsa basit bir
  /// sezgisel hamle döner. Hiç hamle yoksa null.
  static Move? hint(List<List<int>> tubes, int cap) {
    final sol = solve(tubes, cap, nodeLimit: 4000);
    if (sol != null && sol.isNotEmpty) return sol.first;
    Move? best;
    int bestScore = -1;
    for (int a = 0; a < tubes.length; a++) {
      for (int b = 0; b < tubes.length; b++) {
        if (!Puzzle.canPour(tubes, a, b, cap)) continue;
        if (tubes[b].isEmpty && _uniform(tubes[a])) continue;
        final score = (tubes[b].isEmpty ? 0 : 10) + Puzzle.pourCount(tubes, a, b, cap);
        if (score > bestScore) {
          bestScore = score;
          best = Move(a, b);
        }
      }
    }
    return best;
  }

  // ---- yardımcılar ----

  static bool _uniform(List<int> t) {
    final c = t.first;
    for (final s in t) {
      if (s != c) return false;
    }
    return true;
  }

  static List<List<int>> _apply(List<List<int>> t, int a, int b, int cap) {
    final n = [for (final x in t) List<int>.of(x)];
    final ta = n[a];
    final tb = n[b];
    final top = ta.last;
    while (ta.isNotEmpty && ta.last == top && tb.length < cap) {
      tb.add(ta.removeLast());
    }
    return n;
  }

  /// Tüplerin sırası önemsiz -> sıralı anahtar (simetrik durumları birleştirir).
  static String _key(List<List<int>> tubes) {
    final parts = <String>[for (final t in tubes) String.fromCharCodes(t)];
    parts.sort();
    return parts.join('|');
  }

  static double _h(List<List<int>> tubes) {
    int bad = 0;
    final base = <int, int>{};
    for (final t in tubes) {
      if (t.isEmpty) continue;
      int run = 1;
      while (run < t.length && t[run] == t[0]) {
        run++;
      }
      bad += t.length - run;
      base[t[0]] = (base[t[0]] ?? 0) + 1;
    }
    int frag = 0;
    for (final v in base.values) {
      frag += v - 1;
    }
    return (bad * 2 + frag).toDouble();
  }

  static List<Move> _path(_Node n) {
    final res = <Move>[];
    _Node? c = n;
    while (c != null && c.move != null) {
      res.add(c.move!);
      c = c.parent;
    }
    return res.reversed.toList();
  }
}
