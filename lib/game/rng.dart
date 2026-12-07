/// Small seeded RNG (mulberry32) whose whole state is one int, so it can be
/// saved and restored exactly. Pure Dart, deterministic on every platform.
class Rng {
  int _state;

  Rng(int seed) : _state = seed & 0xFFFFFFFF;

  int get state => _state;

  int _next32() {
    _state = (_state + 0x6D2B79F5) & 0xFFFFFFFF;
    var t = _state;
    t = _imul(t ^ (t >> 15), t | 1);
    t ^= (t + _imul(t ^ (t >> 7), t | 61)) & 0xFFFFFFFF;
    return (t ^ (t >> 14)) & 0xFFFFFFFF;
  }

  static int _imul(int a, int b) {
    final aHi = (a >> 16) & 0xFFFF, aLo = a & 0xFFFF;
    final bHi = (b >> 16) & 0xFFFF, bLo = b & 0xFFFF;
    return ((aLo * bLo) + (((aHi * bLo + aLo * bHi) << 16) & 0xFFFFFFFF)) & 0xFFFFFFFF;
  }

  /// Uniform double in [0, 1).
  double next() => _next32() / 4294967296.0;

  /// Uniform int in [min, max] inclusive.
  int range(int min, int max) => min + (next() * (max - min + 1)).floor();

  bool chance(double p) => next() < p;

  T pick<T>(List<T> items) => items[(next() * items.length).floor()];
}
