export QDK_PYTHON_TELEMETRY = none
export QSHARP_PYTHON_TELEMETRY = none

CXXFLAGS ?= -O3 -std=c++17 -fopenmp
CPPFLAGS += -Ibuild
LDLIBS += -lgmpxx -lgmp
NINE = Eq.symm Eq.trans Eq.subst congrArg And.left And.comm Nat.zero_add Nat.add_zero Nat.add_succ
.DELETE_ON_ERROR:

.PHONY: native hybrid gate_test clean
native: build/native
hybrid: build/hybrid
gate_test: build/gate_test

build:
	mkdir -p $@

build/kernel.inc: src/*.qs qlean/lower.py qlean/word_lower.py | build
	python3 -m qlean.lower > $@.tmp && mv $@.tmp $@

build/gates.inc: src/ALU.qs qlean/circuits.py qlean/qdk_local.py | build
	python3 -m qlean.circuits

build/native: cpp/native.cpp build/kernel.inc
	$(CXX) $(CPPFLAGS) $(CXXFLAGS) $< -o $@ $(LDLIBS)

build/hybrid: cpp/native.cpp cpp/*.hpp build/kernel.inc build/gates.inc
	$(CXX) $(CPPFLAGS) $(CXXFLAGS) -DQLEAN_QUANTUM -DQLEAN_WORDS $< -o $@ $(LDLIBS)

build/gate_test: cpp/gate_test.cpp cpp/words.hpp cpp/natural.hpp build/gates.inc
	$(CXX) $(CPPFLAGS) $(CXXFLAGS) $< -o $@ $(LDLIBS)

clean:
	rm -rf build

.PHONY: init std nine init9 repair-full
init: init.ndjson hybrid
	python3 check.py

std: Std.ndjson hybrid
	python3 check.py --std

nine: init.ndjson
	python3 oracle.py --product $(NINE)

init9: init.ndjson hybrid
	python3 oracle.py --init --product $(NINE)

repair-full: init.ndjson native
	python3 -m tests.test_repair --full

.PHONY: test test-std oracle-test proof exact tapes
test: init.ndjson native hybrid gate_test
	./build/gate_test
	python3 -m tests.test_kernel
	python3 -m tests.test_quantum
	python3 -m qlean.synthesis

test-std: native hybrid
	python3 -m tests.test_std

tapes: init.ndjson native
	python3 -m tests.test_oracle

oracle-test: tapes
	python3 -m tests.test_numeric
	python3 -m qlean.machine
	python3 -m tests.test_repair

proof: tapes
	lean proof/Oracle.lean
	lean proof/Independent.lean

# Compile from current sources, never validate a stale IR snapshot.
exact: init.ndjson | build
	rm -rf build/ir
	mkdir build/ir
	python3 oracle.py Eq.trans --emit build/ir/Eq.trans.ll
	python3 oracle.py --input examples/Power.ndjson --spec examples/power.json --emit build/ir/Power.ll
	python3 oracle.py --product $(NINE) --emit build/ir/Proofs.ll
	python3 -m qlean.machine --emit build/ir/Machine.ll
	python3 -m tests.test_qir

.PHONY: inputs
inputs: init.ndjson Std.ndjson
	sha256sum -c inputs.sha256

init.ndjson Std.ndjson:
	@set -eu; tmp=$$(mktemp "$@.tmp.XXXXXX"); trap 'rm -f "$$tmp"' EXIT; \
	leanexport $(if $(filter init.ndjson,$@),Init,Std) > "$$tmp"; \
	hash=$$(awk -v target="$@" '$$2 == target { print $$1 }' inputs.sha256); \
	printf '%s  %s\n' "$$hash" "$$tmp" | sha256sum -c -; \
	mv "$$tmp" "$@"
