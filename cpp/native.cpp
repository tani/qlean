// Storage and scheduling backend for QLean. All judgement rules live in src/.
#include <algorithm>
#include <atomic>
#include <chrono>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <fstream>
#include <gmpxx.h>
#include <omp.h>
#include <unordered_map>
#include <vector>
using Big = mpz_class;
using DB = std::vector<const int *>;
static_assert(sizeof(int) == 4);
struct Cell {
  int tag, a, b, l, r, d;
  int next;
  int memo[5];
};
static unsigned hashOf(int t, int a, int b, int x, int y, int z) {
  unsigned h = (unsigned(t) * 1000003u + a) * 65599u + b;
  h = (h * 65599u + x) * 1000003u + y;
  h = (h * 65599u + z) * 2654435769u;
  return h ^ (h >> 16);
}
struct Arena {
  std::vector<Cell> nodes;
  std::vector<int> buckets;
  std::unordered_map<uint64_t, int> tables[3];
  int steps;
  void reset() {
    steps = 0;
    if (nodes.capacity() > 200000) {
      std::vector<Cell>().swap(nodes);
      std::vector<int>().swap(buckets);
    }
    nodes.resize(1);
    buckets.assign(1024, 0);
    for (auto &m : tables) {
      m.clear();
      if (m.bucket_count() > 10000)
        m.rehash(128);
    }
  }
  void grow() {
    buckets.assign(buckets.size() * 2, 0);
    for (int i = 1; i < int(nodes.size()); ++i) {
      auto &c = nodes[i];
      auto &head = buckets[hashOf(c.tag, c.a, c.b, c.l, c.r, c.d) &
                           (buckets.size() - 1)];
      c.next = head;
      head = i;
    }
  }
  int intern(int t, int a, int b, int l, int r, int d) {
    // Large mutual proofs in Std.BVDecide need over 11 million interned cells.
    if (++steps > 100000000 || nodes.size() > 16000000)
      throw "tree budget";
    if (nodes.size() > buckets.size())
      grow();
    auto &head = buckets[hashOf(t, a, b, l, r, d) & (buckets.size() - 1)];
    for (int i = head; i; i = nodes[i].next) {
      const auto &c = nodes[i];
      if (c.tag == t && c.a == a && c.b == b && c.l == l && c.r == r &&
          c.d == d)
        return i;
    }
    nodes.push_back({t, a, b, l, r, d, head, {-1, -1, -1, -1, -1}});
    return head = int(nodes.size() - 1);
  }
};
thread_local Arena arena;
int Nil() { return 0; }
int Node(int t, int a, int b, int x, int y, int z) {
  return arena.intern(t, a, b, x, y, z);
}
int Tag(int x) { return arena.nodes[x].tag; }
const Cell &cell(int x) {
  if (!x)
    throw "empty tree";
  return arena.nodes[x];
}
int A(int x) { return cell(x).a; }
int B(int x) { return cell(x).b; }
int L(int x) { return cell(x).l; }
int R(int x) { return cell(x).r; }
int D(int x) { return cell(x).d; }
#ifdef QLEAN_WORDS
#include "scope.hpp"
#include "words.hpp"
bool Same(int x, int y) { return qeq(x, y); }
#else
bool Same(int x, int y) { return x == y; }
#endif
Big Wide(int x) { return Big(x); }
int Narrow(const Big &x) {
  if (!x.fits_sint_p())
    throw "integer range";
  return x.get_si();
}
Big Pow(const Big &x, int y) {
  if (y < 0 || mpz_sizeinbase(x.get_mpz_t(), 2) * size_t(y) > 8000000)
    throw "power budget";
#ifdef QLEAN_WORDS
  return PowerQ(x, y);
#else
  Big r;
  mpz_pow_ui(r.get_mpz_t(), x.get_mpz_t(), y);
  return r;
#endif
}
#ifdef QLEAN_QUANTUM
#include "bridge.hpp"
#endif
#include "kernel.inc"

int main(int argc, char **argv) {
  if (argc != 2)
    return 2;
  std::ifstream f(argv[1], std::ios::binary);
  std::vector<std::vector<int>> cols(6);
  for (auto &col : cols) {
    uint32_t n = 0;
    if (!f.read((char *)&n, 4) || n > 500000000)
      return 2;
    col.resize(n);
    if (!f.read((char *)col.data(), n * 4ull))
      return 2;
  }
  const auto &jobs = cols[5];
  int count = int(jobs.size() / 5);
  if (jobs.size() % 5 || count == 0)
    return 2;
#ifdef QLEAN_WORDS
  try {
    scope::run(cols[0], cols[1], jobs);
  } catch (const char *reason) {
    fprintf(stderr, "REJECT task=scope %s\n", reason);
    return 1;
  }
#endif
  std::atomic<int> bad{-1};
  long long judgements = 0;
  uint64_t ops[8] = {}, bigs[8] = {}, totals[6] = {};
  int checked = 0, rules = 0;
#pragma omp parallel reduction(+ : checked, rules, judgements)
  {
    int context[2];
    DB db{cols[0].data(), cols[1].data(), cols[2].data(),
          cols[3].data(), cols[4].data(), context};
#pragma omp for schedule(dynamic, 4)
    for (int i = 0; i < count; i++) {
      if (bad.load() >= 0)
        continue;
      int n = jobs[i * 5 + 2], c = jobs[i * 5 + 3], rhs = jobs[i * 5 + 4];
      context[0] = jobs[i * 5 + 1];
      context[1] = db[3][db[1][16 * n + 4]];
      arena.reset();
      try {
        if (!Check(db, n, c, rhs))
          throw "false";
        if (c >= 0)
          ++rules;
        else
          ++checked;
        judgements += arena.tables[0].size();
        if (getenv("PROGRESS") && (i % 2500 == 0 || arena.steps > 1000000))
          fprintf(stderr, "task=%d nodes=%zu steps=%d\n", i, arena.nodes.size(),
                  arena.steps);
      } catch (const char *reason) {
        if (bad.exchange(i) < 0)
          fprintf(stderr, "REJECT task=%d line=%d nameId=%d nodes=%zu %s\n", i,
                  jobs[5 * i], n, arena.nodes.size(), reason);
      }
    }
#ifdef QLEAN_WORDS
#pragma omp critical
    {
      for (int i = 0; i < 6; i++)
        totals[i] += pages[i];
      for (int i = 0; i < 8; i++) {
        ops[i] += gates::count[i];
        bigs[i] += bigq::calls[i];
      }
    }
#endif
  }
#ifdef QLEAN_WORDS
  fprintf(stderr, "BIG");
  for (int i = 0; i < 8; i++)
    fprintf(stderr, " %llu", (unsigned long long)bigs[i]);
  fprintf(stderr, "\n");
  uint64_t total = 0;
  fprintf(stderr, "QIR");
  for (int i = 0; i < 8; i++) {
    total += ops[i] * gates::costs[i];
    fprintf(stderr, " %llu", (unsigned long long)ops[i]);
  }
  fprintf(stderr, " gates=%llu\n", (unsigned long long)total);
#endif
#ifdef QLEAN_QUANTUM
  fprintf(stderr, "RULES");
  for (int i = 0; i < 6; i++)
    fprintf(stderr, " %llu", (unsigned long long)totals[i]);
  fprintf(stderr, "\n");
  printf("ORACLE requests=%lld heads=%lld pairs=%zu rules=%d\n", requests,
         headRequests, results.size(), rulePairs);
#endif
  if (bad >= 0 || checked + rules != count)
    return 1;
  printf("ACCEPT checked=%d rules=%d infer_cache_misses=%lld\n", checked, rules,
         judgements);
}
