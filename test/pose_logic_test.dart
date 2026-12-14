import 'package:flutter_test/flutter_test.dart';
import 'package:sinav_kocu/pose_logic.dart';

// Yandan görünüm: baş solda, ayaklar sağda, yer aşağıda (y büyük).
Side pose({required double elbowDrop, double hipOffset = 0}) {
  // Kollar düzken omuz y=100; iniş sırasında omuz aşağı iner.
  final shY = 100 + elbowDrop;
  final sh = Pt(100, shY);
  final wr = const Pt(100, 200);
  // Dirsek: omuz ile bilek arasında, inişte geriye (sağa) çıkar.
  final midY = (shY + 200) / 2;
  final el = Pt(100 + elbowDrop * 0.9, midY);
  const ank = Pt(400, 190);
  final hipY = shY + (190 - shY) * (250 - 100) / 300 + hipOffset;
  return Side(sh, el, wr, Pt(250, hipY), ank);
}

void main() {
  test('düz kol açısı ~180', () {
    expect(angleAt(const Pt(0, 0), const Pt(0, 1), const Pt(0, 2)), closeTo(180, 1));
  });

  test('kalça sapma işareti', () {
    expect(hipDeviation(const Pt(0, 0), const Pt(50, 20), const Pt(100, 0)) > 0, true);
    expect(hipDeviation(const Pt(0, 0), const Pt(50, -20), const Pt(100, 0)) < 0, true);
  });

  RepCounter run(List<Side> frames) {
    final c = RepCounter();
    for (final f in frames) {
      c.update(f);
    }
    return c;
  }

  List<Side> rep({double hip = 0, double depth = 80}) => [
        for (var i = 0; i < 4; i++) pose(elbowDrop: 0),
        for (var d = 10.0; d <= depth; d += 10) pose(elbowDrop: d, hipOffset: hip),
        for (var d = depth; d >= 0; d -= 10) pose(elbowDrop: d, hipOffset: hip),
        for (var i = 0; i < 4; i++) pose(elbowDrop: 0),
      ];

  test('doğru tekrar sayılır', () {
    final c = run(rep());
    expect(c.good, 1);
    expect(c.bad, 0);
  });

  test('bel çökmesi hatalı sayılır', () {
    final c = run([...rep(), ...rep(hip: 60)]);
    expect(c.good, 1);
    expect(c.bad, 1);
  });

  test('yarım tekrar hatalı sayılır', () {
    final c = run([...rep(), ...rep(depth: 30)]);
    expect(c.good, 1);
    expect(c.bad, 1);
  });
}
