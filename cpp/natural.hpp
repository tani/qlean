// GMP only stores the limbs and performs exact wire routing (power-of-two
// shifts, fixed-position reads, and serialization). Arithmetic uses the
// measured output words of gates.inc. Inputs and results are nonnegative.
namespace bigq {
constexpr unsigned width = 30;
constexpr unsigned radix = 1u << width;
inline thread_local uint64_t calls[8] = {};
inline bool zero(const Big &v) { return mpz_sgn(v.get_mpz_t()) == 0; }
inline size_t bits(const Big &v) {
  return zero(v) ? 0 : mpz_sizeinbase(v.get_mpz_t(), 2);
}
inline size_t length(const Big &v) { return (bits(v) + width - 1) / width; }
inline std::vector<unsigned> unpack(const Big &a, size_t n) {
  std::vector<unsigned> v(n);
  if (!zero(a))
    mpz_export(v.data(), nullptr, -1, 4, 0, 2, a.get_mpz_t());
  return v;
}
inline Big pack(const std::vector<unsigned> &v) {
  Big r;
  if (!v.empty())
    mpz_import(r.get_mpz_t(), v.size(), -1, 4, 0, 2, v.data());
  return r;
}
inline bool compare(const Big &a, const Big &b, bool less) {
  ++calls[0];
  size_t n = std::max(length(a), length(b));
  auto x = unpack(a, n), y = unpack(b, n);
  for (size_t j = n; j--;) {
    if (!qeq(x[j], y[j]))
      return less && qlt(x[j], y[j]);
  }
  return !less;
}
inline Big binary(const Big &a, const Big &b, unsigned op) {
  ++calls[op];
  size_t n = std::max(length(a), length(b));
  auto x = unpack(a, n), y = unpack(b, n);
  int carry = 0;
  for (size_t j = 0; j < n; ++j) {
    int u = x[j], v = y[j];
    if (op == 1) {
      int s = qadd(qadd(u, v), carry);
      x[j] = qand(s, radix - 1);
      carry = (unsigned)s >> width;
    } else if (op == 2) {
      int s = qsub(qsub(u, v), carry);
      x[j] = qand(s, radix - 1);
      carry = qlt(s, 0);
    } else if (op == 3)
      x[j] = qand(u, v);
    else if (op == 4)
      x[j] = qor(u, v);
    else
      x[j] = qxor(u, v);
  }
  if (carry) {
    if (op == 2)
      throw "negative natural";
    x.push_back(carry);
  }
  return pack(x);
}
} // namespace bigq
inline bool qeq(const Big &a, const Big &b) {
  return bigq::compare(a, b, false);
}
inline bool qlt(const Big &a, const Big &b) {
  return bigq::compare(a, b, true);
}
inline Big qadd(const Big &a, const Big &b) { return bigq::binary(a, b, 1); }
inline Big qsub(const Big &a, const Big &b) { return bigq::binary(a, b, 2); }
inline Big qand(const Big &a, const Big &b) { return bigq::binary(a, b, 3); }
inline Big qor(const Big &a, const Big &b) { return bigq::binary(a, b, 4); }
inline Big qxor(const Big &a, const Big &b) { return bigq::binary(a, b, 5); }
inline Big qshl(const Big &a, int b) { return a << b; }
inline Big qshr(const Big &a, int b) { return a >> b; }
inline Big qmul(const Big &a, const Big &b) {
  ++bigq::calls[6];
  Big prod = 0;
  for (size_t j = 0; j < bigq::bits(b); ++j)
    if (mpz_tstbit(b.get_mpz_t(), j))
      prod = qadd(prod, qshl(a, j));
  return prod;
}
inline Big quotient(const Big &a, const Big &b, bool mod) {
  ++bigq::calls[7];
  if (bigq::zero(b))
    throw "zero divisor";
  Big rem = a, out = 0;
  auto n = bigq::bits(a), m = bigq::bits(b);
  if (n >= m) {
    for (size_t i = n - m + 1; i--;) {
      Big shift = qshl(b, i);
      if (!qlt(rem, shift)) {
        rem = qsub(rem, shift);
        mpz_setbit(out.get_mpz_t(), i);
      }
    }
  }
  return mod ? rem : out;
}
inline Big qdiv(const Big &a, const Big &b) { return quotient(a, b, false); }
inline Big qmod(const Big &a, const Big &b) { return quotient(a, b, true); }
inline Big PowerQ(Big base, int exp) {
  Big out = 1;
  while (exp) {
    if (qand(exp, 1))
      out = qmul(out, base);
    exp >>= 1;
    if (exp)
      base = qmul(base, base);
  }
  return out;
}
