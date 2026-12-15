// Hand off the *operands* of equality to the Q# process. The only
// answers in this process are replies already measured in this invocation.
#include <mutex>
#include <string>

static std::string term(int i) {
  auto v = cell(i);
  switch (v.tag) {
  case 14:
    return "0";
  case 15:
    return "u" + std::to_string(v.a);
  case 16:
    return "S" + term(v.l);
  case 17:
    return "M" + term(v.l) + "," + term(v.r);
  case 18:
    return "I" + term(v.l) + "," + term(v.r);
  default:
    throw "invalid level tag";
  }
}

static std::mutex channel;
static std::unordered_map<std::string, bool> results;
static long long requests = 0, headRequests = 0;
static bool query(const std::string &key, bool head) {
  std::lock_guard<std::mutex> lock(channel);
  if (head)
    ++headRequests;
  else
    ++requests;
  const auto old = results.find(key);
  if (old != results.end())
    return old->second;
  printf("%s\n", key.c_str());
  fflush(stdout);
  char reply[4];
  if (!fgets(reply, sizeof(reply), stdin) ||
      (strcmp(reply, "0\n") != 0 && strcmp(reply, "1\n") != 0))
    throw "quantum oracle disconnected";
  bool equal = reply[0] == '1';
  results.emplace(key, equal);
  return equal;
}

static bool QuantumEqual(int x, int y) {
  auto left = term(x), right = term(y);
  if (right < left)
    std::swap(left, right);
  return query("LEVEL " + left + " " + right, false);
}

static bool QuantumHeads(int t, int a, int n, int u, int b, int m) {
  char buf[100];
  snprintf(buf, sizeof(buf), "HEAD %d %d %d %d %d %d", t, a, n, u, b, m);
  return query(buf, true);
}
// Finite instruction cache. Only responses obtained on this run can hit.
static int ruleCache[6][32][32];
static thread_local int localRules[6][32][32];
static thread_local uint64_t pages[6];
static int rulePairs;
static int QuantumRule(int page, int a, int b) {
  if (unsigned(page) >= 6 || unsigned(a) >= 32 || unsigned(b) >= 32)
    throw "rule input";
  ++pages[page];
  int &local = localRules[page][a][b];
  if (!local) {
    std::lock_guard<std::mutex> lock(channel);
    int &global = ruleCache[page][a][b];
    if (!global) {
      printf("RULE %d %d %d\n", page, a, b);
      fflush(stdout);
      char reply[16];
      if (!fgets(reply, sizeof(reply), stdin))
        throw "rule decoder disconnected";
      char *end = nullptr;
      long n = strtol(reply, &end, 10);
      if (end == reply || strcmp(end, "\n") || n < 0 || n >= 16)
        throw "bad decoder response";
      global = 1 + int(n);
      ++rulePairs;
    }
    local = global;
  }
  return local - 1;
}
