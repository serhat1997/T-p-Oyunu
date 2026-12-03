/// Segment: alt 8 bit = renk indeksi, 0x100 biti = "görünür" (gizemli seviyelerde
/// altta kalan segmentler üstü açılana kadar "?" olarak gösterilir).
const int kReveal = 0x100;

int segColor(int s) => s & 0xFF;
bool segRevealed(int s) => (s & kReveal) != 0;

class Move {
  final int from;
  final int to;
  const Move(this.from, this.to);

  @override
  String toString() => '$from->$to';
}

/// Saf (UI'dan bağımsız) bulmaca kuralları.
class Puzzle {
  Puzzle._();

  static bool canPour(List<List<int>> tubes, int a, int b, int cap) {
    if (a == b) return false;
    final ta = tubes[a];
    final tb = tubes[b];
    if (ta.isEmpty || tb.length >= cap) return false;
    if (tb.isEmpty) return true;
    return segColor(tb.last) == segColor(ta.last);
  }

  /// a tüpünden b tüpüne kaç segment akacağını döndürür (kural uygunsa).
  static int pourCount(List<List<int>> tubes, int a, int b, int cap) {
    if (!canPour(tubes, a, b, cap)) return 0;
    final ta = tubes[a];
    final tb = tubes[b];
    final col = segColor(ta.last);
    int run = 0;
    for (int i = ta.length - 1; i >= 0 && segColor(ta[i]) == col; i--) {
      run++;
    }
    final space = cap - tb.length;
    return run < space ? run : space;
  }

  /// Aktarımı uygular. Aktarılan segment sayısını döner.
  static int pour(List<List<int>> tubes, int a, int b, int cap) {
    final n = pourCount(tubes, a, b, cap);
    final ta = tubes[a];
    final tb = tubes[b];
    for (int i = 0; i < n; i++) {
      tb.add(ta.removeLast() | kReveal);
    }
    if (ta.isNotEmpty) {
      ta[ta.length - 1] = ta.last | kReveal;
    }
    return n;
  }

  static bool tubeComplete(List<int> t, int cap) {
    if (t.length != cap) return false;
    final c = segColor(t.first);
    for (final s in t) {
      if (segColor(s) != c) return false;
    }
    return true;
  }

  static bool isSolved(List<List<int>> tubes, int cap) {
    for (final t in tubes) {
      if (t.isEmpty) continue;
      if (!tubeComplete(t, cap)) return false;
    }
    return true;
  }

  static bool hasMoves(List<List<int>> tubes, int cap) {
    for (int a = 0; a < tubes.length; a++) {
      for (int b = 0; b < tubes.length; b++) {
        if (canPour(tubes, a, b, cap)) {
          // Tam dolu tek renkli tüpü boş tüpe boşaltmak anlamsız hamledir.
          if (tubes[b].isEmpty && tubeComplete(tubes[a], cap)) continue;
          if (tubes[b].isEmpty && _uniform(tubes[a])) continue;
          return true;
        }
      }
    }
    return false;
  }

  static bool _uniform(List<int> t) {
    final c = segColor(t.first);
    for (final s in t) {
      if (segColor(s) != c) return false;
    }
    return true;
  }

  static List<List<int>> copy(List<List<int>> tubes) =>
      [for (final t in tubes) List<int>.of(t)];
}
