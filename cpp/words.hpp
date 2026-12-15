#pragma once
// Readout and fixed bit routing in a basis simulator of the QIR modules.
#include "gates.inc"
inline bool qnot(bool x) { return gates::bnot(x) & 1; }
inline bool qeq(int x, int y) { return gates::eq(x, y); }
inline bool qlt(int x, int y) { return gates::lt(x, y); }
inline int qadd(int x, int y) { return int32_t(gates::add(x, y)); }
inline int qsub(int x, int y) { return int32_t(gates::sub(x, y)); }
inline int qand(int x, int y) { return int32_t(gates::band(x, y)); }
inline int qor(int x, int y) { return int32_t(gates::bor(x, y)); }
inline int qxor(int x, int y) { return int32_t(gates::bxor(x, y)); }
inline int qshr(int x, int y) { return x >> y; }
inline int qshl(int x, int y) { return int32_t(uint32_t(x) << y); }
inline int qmul(int x, int y) {
  // Constant strides are fixed wire permutations and additions.
  switch (x) {
  case 3:
    return qadd(qshl(y, 1), y);
  case 5:
    return qadd(qshl(y, 2), y);
  case 16:
    return qshl(y, 4);
  default:
    throw "unexpected column stride";
  }
}
#include "natural.hpp"
