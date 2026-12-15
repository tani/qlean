export QDK_PYTHON_TELEMETRY = none
export QSHARP_PYTHON_TELEMETRY = none

CXXFLAGS ?= -O3 -std=c++17 -fopenmp
native: native.cpp kernel.inc
	$(CXX) $(CXXFLAGS) -o $@ native.cpp -lgmpxx -lgmp
kernel.inc: src/*.qs lower.py word_lower.py
	python3 lower.py > $@.tmp && mv $@.tmp $@
clean:
	rm -f native hybrid kernel.inc gate_test gates.inc
.PHONY: clean

test: native hybrid gate_test
	./gate_test
	python3 test.py
	python3 test_quantum.py
	python3 synthesis.py

init: hybrid
	python3 check.py init.ndjson

.PHONY: test init


hybrid: native.cpp bridge.hpp scope.hpp kernel.inc words.hpp natural.hpp gates.inc
	$(CXX) $(CXXFLAGS) -DQLEAN_QUANTUM -DQLEAN_WORDS -o $@ native.cpp -lgmpxx -lgmp

gates.inc: src/ALU.qs circuits.py
	python3 circuits.py
gate_test: gates.inc words.hpp natural.hpp gate_test.cpp
	$(CXX) $(CXXFLAGS) gate_test.cpp -lgmpxx -lgmp -o gate_test

NINE = Eq.symm Eq.trans Eq.subst congrArg And.left And.comm Nat.zero_add Nat.add_zero Nat.add_succ
.PHONY: nine init9 oracle-test proof repair-full exact

nine:
	python3 oracle.py --product $(NINE)

init9: hybrid
	python3 oracle.py --init --product $(NINE)

oracle-test: native
	python3 test_oracle.py
	python3 test_numeric.py
	python3 machine.py
	python3 test_repair.py

proof:
	lean proof/Oracle.lean
	lean proof/Independent.lean

repair-full: native
	python3 test_repair.py --full

exact:
	python3 test_qir.py

.PHONY: std test-std
std: hybrid
	python3 check.py --std

test-std: native hybrid
	python3 test_std.py

.PHONY: inputs
inputs: init.ndjson Std.ndjson
	sha256sum -c inputs.sha256

init.ndjson Std.ndjson:
	@set -eu; tmp=$$(mktemp "$@.tmp.XXXXXX"); trap 'rm -f "$$tmp"' EXIT; \
	leanexport $(if $(filter init.ndjson,$@),Init,Std) > "$$tmp"; \
	hash=$$(awk -v target="$@" '$$2 == target { print $$1 }' inputs.sha256); \
	printf '%s  %s\n' "$$hash" "$$tmp" | sha256sum -c -; \
	mv "$$tmp" "$@"
