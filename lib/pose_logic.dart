// Şınav formu analizi ve tekrar sayımı.
// Flutter'a bağlı değildir; yalnızca nokta koordinatlarıyla çalışır.
// Koordinatlar: x sağa, y aşağıya doğru büyür (yer = görüntünün altı).

import 'dart:math';

class Pt {
  final double x, y, v; // v = görünürlük olasılığı (0..1)
  const Pt(this.x, this.y, [this.v = 1]);
}

/// Bir yandan (sol ya da sağ) vücut noktaları.
class Side {
  final Pt shoulder, elbow, wrist, hip, ankle;
  const Side(this.shoulder, this.elbow, this.wrist, this.hip, this.ankle);

  double get visibility =>
      [shoulder, elbow, wrist, hip, ankle].map((p) => p.v).reduce(min);
}

/// b noktasındaki açı (derece), a-b-c.
double angleAt(Pt a, Pt b, Pt c) {
  final abx = a.x - b.x, aby = a.y - b.y, cbx = c.x - b.x, cby = c.y - b.y;
  final m = sqrt(abx * abx + aby * aby) * sqrt(cbx * cbx + cby * cby);
  if (m == 0) return 180;
  final cosv = ((abx * cbx + aby * cby) / m).clamp(-1.0, 1.0);
  return acos(cosv) * 180 / pi;
}

/// Kalçanın omuz–ayak bileği çizgisinden dikey sapması, vücut boyuna oranla.
/// Pozitif: kalça çizginin altında (bel çöküyor).
/// Negatif: kalça çizginin üstünde (kalça havada).
/// Ayna görüntüsünden etkilenmez.
double hipDeviation(Pt sh, Pt hip, Pt ank) {
  final dx = ank.x - sh.x, dy = ank.y - sh.y;
  final len = sqrt(dx * dx + dy * dy);
  if (dx.abs() < 1e-6 || len == 0) return 0;
  final t = (hip.x - sh.x) / dx;
  final lineY = sh.y + t * dy;
  return (hip.y - lineY) / len;
}

enum Fault { none, shallow, sag, pike }

String faultText(Fault f) {
  switch (f) {
    case Fault.shallow:
      return 'Daha aşağı in';
    case Fault.sag:
      return 'Belin çöktü, karnını sık';
    case Fault.pike:
      return 'Kalçan çok yukarıda';
    case Fault.none:
      return 'Doğru';
  }
}

class RepEvent {
  final bool good;
  final Fault fault;
  final int goodCount, badCount;
  const RepEvent(this.good, this.fault, this.goodCount, this.badCount);
}

class RepCounter {
  // Eşikler (derece / oran). Gerekirse buradan ayarla.
  static const double upAngle = 150; // kollar düz sayılır
  static const double startDip = 135; // iniş başladı
  static const double downAngle = 95; // yeterince derin
  static const double minAttempt = 125; // bundan az bükülme tekrar sayılmaz
  static const double sagLimit = 0.10;
  static const double pikeLimit = 0.12;
  static const double minVisibility = 0.4;

  int good = 0, bad = 0;
  bool started = false;
  bool _inRep = false;
  double _minElbow = 180, _worstSag = 0, _worstPike = 0;
  final List<double> _hist = [];

  double elbow = 180; // yumuşatılmış dirsek açısı
  double deviation = 0;
  String message = 'Telefonu yana koy, tüm vücudun görünsün';
  bool warning = false;

  void reset() {
    good = bad = 0;
    started = _inRep = false;
    _hist.clear();
    message = 'Plank pozisyonuna geç';
    warning = false;
  }

  /// İki yandan görünürlüğü daha iyi olanı seçer.
  static Side? pickSide(Side? left, Side? right) {
    final cands = [left, right].whereType<Side>().toList()
      ..sort((a, b) => b.visibility.compareTo(a.visibility));
    if (cands.isEmpty || cands.first.visibility < minVisibility) return null;
    return cands.first;
  }

  RepEvent? update(Side? s) {
    if (s == null) {
      message = 'Tüm vücudun kadrajda olsun';
      warning = true;
      return null;
    }

    final raw = angleAt(s.shoulder, s.elbow, s.wrist);
    _hist.add(raw);
    if (_hist.length > 3) _hist.removeAt(0);
    elbow = _hist.reduce((a, b) => a + b) / _hist.length;
    deviation = hipDeviation(s.shoulder, s.hip, s.ankle);

    final horizontal =
        (s.ankle.x - s.shoulder.x).abs() > (s.ankle.y - s.shoulder.y).abs();
    if (!horizontal) {
      message = 'Yere, yatay pozisyona geç';
      warning = true;
      _inRep = false;
      return null;
    }

    if (!started) {
      if (elbow > upAngle && deviation.abs() < sagLimit) {
        started = true;
        message = 'Hazır! Başla';
        warning = false;
      } else {
        message = 'Kollar düz, vücut dümdüz plank pozisyonu al';
        warning = true;
      }
      return null;
    }

    if (!_inRep && elbow < startDip) {
      _inRep = true;
      _minElbow = elbow;
      _worstSag = 0;
      _worstPike = 0;
    }

    if (_inRep) {
      _minElbow = min(_minElbow, elbow);
      _worstSag = max(_worstSag, deviation);
      _worstPike = max(_worstPike, -deviation);

      if (deviation > sagLimit) {
        message = 'Kalçanı kaldır, karnını sık';
        warning = true;
      } else if (-deviation > pikeLimit) {
        message = 'Kalçanı indir, düz çizgi';
        warning = true;
      } else if (elbow <= downAngle) {
        message = 'Güzel, şimdi it';
        warning = false;
      } else {
        message = 'İn...';
        warning = false;
      }

      if (elbow > upAngle) {
        _inRep = false;
        if (_minElbow > minAttempt) return null; // küçük kıpırdama
        Fault f = Fault.none;
        if (_minElbow > downAngle) {
          f = Fault.shallow;
        } else if (_worstSag > sagLimit) {
          f = Fault.sag;
        } else if (_worstPike > pikeLimit) {
          f = Fault.pike;
        }
        if (f == Fault.none) {
          good++;
        } else {
          bad++;
        }
        message = f == Fault.none ? 'Doğru! $good' : faultText(f);
        warning = f != Fault.none;
        return RepEvent(f == Fault.none, f, good, bad);
      }
    } else {
      if (deviation > sagLimit) {
        message = 'Kalçanı kaldır, karnını sık';
        warning = true;
      } else if (-deviation > pikeLimit) {
        message = 'Kalçanı indir, düz çizgi';
        warning = true;
      } else if (warning) {
        message = 'Hazır';
        warning = false;
      }
    }
    return null;
  }
}
