#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <random>
#define VERIFY_CLEAN
#include <gmpxx.h>
using Big = mpz_class;
#include "words.hpp"
int main() {
  std::mt19937 rng(1);
  for (int i = 0; i < 100000; i++) {
    uint32_t x = rng(), y = i % 3 == 0 ? x : rng();
    if (gates::add(x, y) != x + y || gates::sub(x, y) != x - y ||
        gates::eq(x, y) != (x == y) ||
        gates::lt(x, y) != (int32_t(x) < int32_t(y)) ||
        gates::band(x, y) != (x & y) || gates::bor(x, y) != (x | y) ||
        gates::bxor(x, y) != (x ^ y) || gates::bnot(x) != ~x)
      return 1;
  }
  puts("PASS 100000 word pairs, 8 circuits, inputs and scratch checked");

  gmp_randclass gen(gmp_randinit_default);
  gen.seed(777);
  for (int i = 0; i < 1000; ++i) {
    Big a = gen.get_z_bits(1 + rng() % 300),
        b = gen.get_z_bits(1 + rng() % 300);
    if (qeq(a, b) != (a == b) || qlt(a, b) != (a < b) || qadd(a, b) != a + b ||
        qmul(a, b) != a * b || qand(a, b) != (a & b) || qor(a, b) != (a | b) ||
        qxor(a, b) != (a ^ b))
      return 1;
    if (a < b)
      std::swap(a, b);
    if (qsub(a, b) != a - b)
      return 1;
    if (b > 0 && (qdiv(a, b) != a / b || qmod(a, b) != a % b))
      return 1;
  }
  if (PowerQ(Big(123), 5) != Big("28153056843"))
    return 1;
  puts("PASS 1000 arbitrary precision pairs and exponentiation");
}
