import 'dart:math';

import 'puzzle.dart';
import 'solver.dart';

class LevelSpec {
  final int colors;
  final int empties;
  final int capacity;
  final bool mystery; // altta kalan segmentler "?" olur
  final bool spread; // tüpler farklı yükseklikte dolu başlar
  final bool hard; // tek boş tüp
  final bool boss; // her 10. seviye
  final int seed;

  const LevelSpec({
    required this.colors,
    required this.empties,
    this.capacity = 4,
    this.mystery = false,
    this.spread = false,
    this.hard = false,
    this.boss = false,
    required this.seed,
  });
}

class Level {
  final int number; // 0 = günlük meydan okuma
  final LevelSpec spec;
  final List<List<int>> tubes;
  final int par; // çözücünün bulduğu hamle sayısı (yıldız hesabı için)

  const Level(this.number, this.spec, this.tubes, this.par);

  int get capacity => spec.capacity;
}

/// Seviye numarasına göre zorluk eğrisi. Sonsuz seviye üretir.
LevelSpec specForLevel(int n) {
  int colors;
  if (n <= 2) {
    colors = 3;
  } else if (n <= 4) {
    colors = 4;
  } else if (n <= 7) {
    colors = 5;
  } else if (n <= 11) {
    colors = 6;
  } else if (n <= 16) {
    colors = 7;
  } else if (n <= 22) {
    colors = 8;
  } else if (n <= 30) {
    colors = 9;
  } else if (n <= 40) {
    colors = 10;
  } else if (n <= 52) {
    colors = 11;
  } else {
    colors = 12;
  }

  final boss = n % 10 == 0;
  final hard = n >= 8 && n % 5 == 0 && colors <= 8;
  final spread = n >= 10 && !hard && n % 3 == 1;
  bool mystery = false;
  if (!hard) {
    if (n >= 60) {
      mystery = n % 4 == 3;
    } else if (n >= 15) {
      mystery = n % 7 == 3;
    }
    if (boss && colors > 8 && n >= 30) mystery = true;
  }

  return LevelSpec(
    colors: colors,
    empties: hard ? 1 : 2,
    mystery: mystery,
    spread: spread,
    hard: hard,
    boss: boss,
    seed: n * 7919 + 17,
  );
}

/// Günlük meydan okuma: aynı gün herkes için aynı bulmaca.
LevelSpec dailySpec(DateTime d) {
  final seed = d.year * 10000 + d.month * 100 + d.day;
  final wd = d.weekday; // 1..7
  final colors = 6 + (wd % 4); // 6..9
  final hard = colors <= 8 && wd % 2 == 0;
  return LevelSpec(
    colors: colors,
    empties: hard ? 1 : 2,
    mystery: wd >= 6 && !hard,
    spread: false,
    hard: hard,
    boss: false,
    seed: seed * 31 + 7,
  );
}

Level generateLevel(int number) => buildLevel(specForLevel(number), number: number);

Level generateDaily(DateTime d) => buildLevel(dailySpec(d), number: 0);

/// Çözülebilirliği çözücü ile doğrulanmış bir seviye üretir (deterministik).
Level buildLevel(LevelSpec spec, {int number = 0}) {
  final rnd = Random(spec.seed);
  final cap = spec.capacity;
  final sw = Stopwatch()..start();
  int empties = spec.empties;
  List<List<int>>? last;

  for (int attempt = 0; attempt < 120; attempt++) {
    // Zaman bütçesi dolarsa ya da çok denemeden sonra rahatlat: ikinci boş tüp.
    if ((sw.elapsedMilliseconds > 1800 || attempt > 70) && empties < 2) {
      empties = 2;
    }
    final tubes = spec.spread
        ? _spreadLayout(rnd, spec.colors, empties, cap)
        : _classicLayout(rnd, spec.colors, empties, cap);
    last = tubes;

    if (!spec.spread && spec.colors > 3) {
      bool trivial = false;
      for (final t in tubes) {
        if (t.length == cap && t.every((s) => s == t.first)) {
          trivial = true;
          break;
        }
      }
      if (trivial) continue;
    }

    final sol = Solver.solve(tubes, cap, nodeLimit: 5000);
    if (sol != null) {
      return Level(number, spec, _applyReveal(tubes, spec.mystery), sol.length);
    }
  }
  // Çok olası değil; yine de oyun asla takılmasın.
  final fallback = last ?? _classicLayout(rnd, spec.colors, 2, cap);
  return Level(number, spec, _applyReveal(fallback, spec.mystery), spec.colors * 3);
}

List<List<int>> _classicLayout(Random r, int colors, int empties, int cap) {
  final segs = <int>[
    for (int c = 0; c < colors; c++)
      for (int i = 0; i < cap; i++) c
  ];
  segs.shuffle(r);
  final tubes = <List<int>>[];
  for (int i = 0; i < colors; i++) {
    tubes.add(segs.sublist(i * cap, (i + 1) * cap));
  }
  for (int i = 0; i < empties; i++) {
    tubes.add(<int>[]);
  }
  return tubes;
}

List<List<int>> _spreadLayout(Random r, int colors, int empties, int cap) {
  final total = colors + empties;
  final counts = List<int>.filled(total, 0);
  for (int i = 0; i < colors; i++) {
    counts[i] = cap;
  }
  for (int k = 0; k < cap * colors; k++) {
    final a = r.nextInt(total);
    final b = r.nextInt(total);
    if (a != b && counts[a] > 0 && counts[b] < cap) {
      counts[a]--;
      counts[b]++;
    }
  }
  counts.shuffle(r);
  final segs = <int>[
    for (int c = 0; c < colors; c++)
      for (int i = 0; i < cap; i++) c
  ];
  segs.shuffle(r);
  final tubes = <List<int>>[];
  int k = 0;
  for (final c in counts) {
    tubes.add(segs.sublist(k, k + c));
    k += c;
  }
  return tubes;
}

List<List<int>> _applyReveal(List<List<int>> tubes, bool mystery) {
  final res = <List<int>>[];
  for (final t in tubes) {
    final n = <int>[];
    for (int i = 0; i < t.length; i++) {
      final isTop = i == t.length - 1;
      n.add(mystery && !isTop ? t[i] : (t[i] | kReveal));
    }
    res.add(n);
  }
  return res;
}
