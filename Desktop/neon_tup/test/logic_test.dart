import 'package:flutter_test/flutter_test.dart';
import 'package:neon_tup/logic/level_gen.dart';
import 'package:neon_tup/logic/puzzle.dart';
import 'package:neon_tup/logic/solver.dart';

void main() {
  group('Puzzle kuralları', () {
    test('aynı renk ya da boş tüpe dökülebilir', () {
      final tubes = <List<int>>[
        [0 | kReveal, 1 | kReveal],
        [1 | kReveal],
        <int>[],
        [0 | kReveal],
      ];
      // Listenin son elemanı tüpün en üstüdür.
      expect(Puzzle.canPour(tubes, 0, 1, 4), isTrue);
      expect(Puzzle.canPour(tubes, 0, 2, 4), isTrue);
      expect(Puzzle.canPour(tubes, 1, 0, 4), isTrue); // iki üst de 1
      expect(Puzzle.canPour(tubes, 3, 0, 4), isFalse); // 0, üstü 1 olan tüpe dökülemez
      expect(Puzzle.canPour(tubes, 2, 0, 4), isFalse); // boş tüpten dökülemez
      expect(Puzzle.canPour(tubes, 0, 0, 4), isFalse);
    });

    test('kapasite aşılmaz ve ardışık aynı renkler birlikte akar', () {
      final tubes = <List<int>>[
        [2, 1 | kReveal, 0 | kReveal, 0 | kReveal],
        [0 | kReveal, 0 | kReveal],
      ];
      final n = Puzzle.pour(tubes, 0, 1, 4);
      expect(n, 2);
      expect(tubes[1].length, 4);
      expect(tubes[0].length, 2);
    });

    test('çözülmüş durum tespiti', () {
      final solved = <List<int>>[
        [0, 0, 0, 0],
        [1, 1, 1, 1],
        <int>[],
      ];
      expect(Puzzle.isSolved(solved, 4), isTrue);
      final notSolved = <List<int>>[
        [0, 0, 0, 1],
        [1, 1, 1, 0],
        <int>[],
      ];
      expect(Puzzle.isSolved(notSolved, 4), isFalse);
    });
  });

  group('Seviye üretimi', () {
    test('ilk 60 seviye çözülebilir ve renk sayıları doğru', () {
      for (int n = 1; n <= 60; n++) {
        final lv = generateLevel(n);
        final counts = <int, int>{};
        for (final t in lv.tubes) {
          expect(t.length <= lv.capacity, isTrue, reason: 'seviye $n tüp taşıyor');
          for (final s in t) {
            counts[segColor(s)] = (counts[segColor(s)] ?? 0) + 1;
          }
        }
        expect(counts.length, lv.spec.colors, reason: 'seviye $n renk sayısı');
        for (final c in counts.values) {
          expect(c, lv.capacity, reason: 'seviye $n her renkten kapasite kadar olmalı');
        }
        final sol = Solver.solve(lv.tubes, lv.capacity, nodeLimit: 8000);
        expect(sol, isNotNull, reason: 'seviye $n çözülebilir olmalı');
        expect(lv.par, greaterThan(0));
      }
    });

    test('aynı seviye her seferinde aynı üretilir (deterministik)', () {
      final a = generateLevel(37);
      final b = generateLevel(37);
      expect(a.tubes.toString(), b.tubes.toString());
    });

    test('çözüm hamleleri uygulanınca bulmaca biter', () {
      final lv = generateLevel(25);
      final tubes = Puzzle.copy(lv.tubes);
      final sol = Solver.solve(tubes, lv.capacity)!;
      for (final m in sol) {
        expect(Puzzle.canPour(tubes, m.from, m.to, lv.capacity), isTrue);
        Puzzle.pour(tubes, m.from, m.to, lv.capacity);
      }
      expect(Puzzle.isSolved(tubes, lv.capacity), isTrue);
    });

    test('günlük meydan okuma üretilir', () {
      final lv = generateDaily(DateTime(2026, 12, 3));
      expect(lv.tubes.isNotEmpty, isTrue);
      expect(Solver.solve(lv.tubes, lv.capacity), isNotNull);
    });
  });
}
