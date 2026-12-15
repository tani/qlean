#include "words.hpp"
// QIR word simulator for src/Scope.qs. The expression graph, binder
// positions and packing into 32-bit lanes are fixed circuit wiring.
// Each lane is XORed into a fresh target. A second pass in reverse order
// clears all node and prefix registers. Copy out the Trim masks separately.
namespace scope {
using Word = uint32_t;
inline Word join(Word x, Word y) { return gates::bor(x, y); }
inline void run(std::vector<int> &expr, const std::vector<int> &decl,
                const std::vector<int> &jobs) {
  const size_t n = expr.size() / 5;
  unsigned high = 0;
  for (size_t i = 0; i < n; ++i)
    if (expr[5 * i] == 1)
      high = std::max(high, unsigned(expr[5 * i + 1]));
  const size_t lanes = 1 + high / 32;
  if (lanes > 128 || n * lanes > 150000000)
    throw "scope register budget";
  std::vector<Word> wires(n * lanes);
  auto step = [&](size_t i) {
    const int *e = expr.data() + 5 * i;
    const unsigned x = e[1], y = e[2], z = e[3];
    auto at = [&](size_t a, size_t j) { return wires[a * lanes + j]; };
    auto bind = [&](size_t a, size_t j) {
      Word next = j + 1 < lanes ? at(a, j + 1) : Word(0);
      return (at(a, j) >> 1) | (next << 31);
    };
    for (size_t j = 0; j < lanes; ++j) {
      Word v = 0;
      switch (e[0]) {
      case 1:
        if (j == x / 32)
          v = Word(1) << (x % 32);
        break;
      case 4:
        v = join(at(x, j), at(y, j));
        break;
      case 5:
      case 6:
        v = join(at(x, j), bind(y, j));
        break;
      case 7:
        v = join(join(at(x, j), at(y, j)), bind(z, j));
        break;
      case 8:
        v = at(z, j);
        break;
      }
      Word &out = wires[i * lanes + j];
      out = gates::bxor(out, v);
    }
  };
  for (size_t i = 0; i < n; ++i)
    step(i);
  std::vector<int> roots;
  for (size_t k = 0; k < jobs.size(); k += 5) {
    if (jobs[k + 3] >= 0)
      roots.push_back(jobs[k + 4]);
    else {
      auto d = &decl[16 * jobs[k + 2]];
      roots.push_back(d[2]);
      if (d[3] >= 0)
        roots.push_back(d[3]);
    }
  }
  std::vector<Word> prefix(1 + roots.size() * lanes);
  auto fold = [&](size_t k) {
    Word next =
        join(prefix[k], wires[size_t(roots[k / lanes]) * lanes + k % lanes]);
    prefix[k + 1] = gates::bxor(prefix[k + 1], next);
  };
  for (size_t k = 0; k + 1 < prefix.size(); ++k)
    fold(k);
  Word closed = gates::eq(prefix.back(), 0);
  for (size_t k = prefix.size() - 1; k--;)
    fold(k);
  // The original NbE uses 30 live slots and -1 for a larger context.
  // Output this separate classical metadata only after scope computation.
  for (size_t i = n; i--;) {
    Word lo = wires[i * lanes], rest = lo >> 30;
    for (size_t j = 1; j < lanes; ++j)
      rest = join(rest, wires[i * lanes + j]);
    expr[5 * i + 4] = gates::eq(0, rest) ? int(lo) : -1;
    step(i);
  }
  if (std::any_of(wires.begin(), wires.end(), [](Word w) { return w != 0; }) ||
      std::any_of(prefix.begin(), prefix.end(), [](Word w) { return w != 0; }))
    throw "unclean scope register";
  fprintf(stderr,
          "SCOPE expressions=%zu roots=%zu width=%zu clean=1 closed=%u\n", n,
          roots.size(), lanes * 32, closed);
  if (!closed)
    throw "unbound variable in type, body or rule";
}
} // namespace scope
