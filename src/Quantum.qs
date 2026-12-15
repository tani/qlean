namespace QLean {
    // A program is a topologically ordered sequence of (kind, a, b).
    // Its output wires start after constant zero, constant one and mask.
    // kind 0 = copy, 1 = conjunction, 2 = disjunction. Each target is fresh.
    operation Evaluate(program : Int[], n : Int, wire : Qubit[]) : Unit is Adj {
        X(wire[1]);
        for i in 0..Length(program)/3-1 {
            let op = program[3*i];
            let a = wire[program[3*i+1]];
            let b = wire[program[3*i+2]];
            let z = wire[n+2+i];
            if op == 0 {
                CNOT(a,z);
            } else {
                if op == 2 {
                    CNOT(a,z);
                    CNOT(b,z);
                }
                CCNOT(a,b,z);
            }
        }
    }

    // Clean XOR oracle. The n region bits start at wire[2]. The hot
    // parameter is fixed when the threshold circuit is synthesized.
    operation Disagree(program : Int[], n : Int, lhs : Int[], rhs : Int[],
                       wire : Qubit[], target : Qubit) : Unit is Adj {
        use matchBits = Qubit[Length(lhs)];
        within {
            Evaluate(program,n,wire);
            for j in 0..Length(lhs)-1 {
                X(matchBits[j]);
                CNOT(wire[lhs[j]],matchBits[j]);
                CNOT(wire[rhs[j]],matchBits[j]);
            }
        } apply {
            X(target);
            Controlled X(matchBits,target);
        }
    }

    operation Mix(mask : Qubit[]) : Unit is Adj {
        let k = Length(mask)-1;
        within {
            for q in mask { H(q); X(q); }
        } apply {
            if k == 0 { Z(mask[0]); }
            else { Controlled Z(mask[0..k-1],mask[k]); }
        }
    }

    // Grover finds a candidate counterexample. Only a measured witness
    // permits early termination. A miss cannot establish equality.
    operation SearchRaw(program : Int[], n : Int, lhs : Int[], rhs : Int[],
                         rounds : Int) : Result[] {
        use wire = Qubit[n+2+Length(program)/3];
        use flag = Qubit();
        let mask = wire[2..n+1];
        for q in mask { H(q); }
        X(flag);
        H(flag);
        for i in 1..rounds {
            Disagree(program,n,lhs,rhs,wire,flag);
            Mix(mask);
        }
        H(flag);
        X(flag);
        Disagree(program,n,lhs,rhs,wire,flag);
        mutable bits = [M(flag)];
        Reset(flag);
        for j in 0..n-1 {
            set bits += [M(mask[j])];
            Reset(mask[j]);
        }
        return bits;
    }

    operation SearchMask(program : Int[], n : Int, lhs : Int[], rhs : Int[],
                         rounds : Int) : Int {
        let bits = SearchRaw(program,n,lhs,rhs,rounds);
        mutable index = 0;
        for j in 0..n-1 {
            if bits[1+j] == One { set index += 1 <<< j; }
        }
        if bits[0] == One { return index; }
        return -1;
    }

    // Parallel Deutsch tests. A selector in |+> receives phase (-1)^L
    // on its zero branch and (-1)^R on its one branch. The final Hadamard
    // returns L xor R exactly on an ideal machine. No amplitude inspection.
    operation Decode(program : Int[], n : Int, lhs : Int[], rhs : Int[],
                     wire : Qubit[], selectors : Qubit[]) : Unit is Adj {
        within {
            Evaluate(program,n,wire);
        } apply {
            for j in 0..Length(lhs)-1 {
                H(selectors[j]);
                X(selectors[j]);
                CZ(selectors[j],wire[lhs[j]]);
                X(selectors[j]);
                CZ(selectors[j],wire[rhs[j]]);
                H(selectors[j]);
            }
        }
    }

    // Return the first counterexample, or -1 after exact coverage.
    // For a hot probe, masks with that parameter zero duplicate baseline.
    operation Exhaust(program : Int[], n : Int, lhs : Int[], rhs : Int[],
                      hot : Int) : Int {
        use wire = Qubit[n+2+Length(program)/3];
        use selectors = Qubit[Length(lhs)];
        for m in 0..(1 <<< n)-1 {
            if hot < 0 or ((m >>> hot) &&& 1) == 1 {
                within {
                    for j in 0..n-1 {
                        if ((m >>> j) &&& 1) == 1 { X(wire[2+j]); }
                    }
                } apply {
                    Decode(program,n,lhs,rhs,wire,selectors);
                }
                mutable differs = false;
                for bit in selectors {
                    if M(bit) == One { set differs = true; }
                    Reset(bit);
                }
                if differs { return m; }
            }
        }
        return -1;
    }
}

namespace QLean {
    operation LoadNumber(value : Int, reg : Qubit[]) : Unit is Adj {
        for j in 0..Length(reg)-1 {
            if ((value >>> j) &&& 1) == 1 { X(reg[j]); }
        }
    }

    // Normalize the two semantic representations of a Pi. Keep the
    // discriminator so this many-to-one map is reversible.
    operation NormalizePi(tag : Qubit[], inferred : Qubit) : Unit is Adj {
        within {
            X(tag[1]);
            X(tag[3]);
        } apply {
            Controlled X(tag,inferred);
        }
        // 21 xor 6 = 19
        CNOT(inferred,tag[0]);
        CNOT(inferred,tag[1]);
        CNOT(inferred,tag[4]);
    }

    // Clean phase oracle on two quantum descriptors. Registers may be
    // entangled with a reference. Low 5 bits are the semantic tag.
    operation RigidPhase(a : Qubit[], b : Qubit[], probe : Qubit) : Unit is Adj {
        use markers = Qubit[2];
        within {
            NormalizePi(a[0..4],markers[0]);
            NormalizePi(b[0..4],markers[1]);
            for j in 0..Length(a)-1 {
                CNOT(a[j],b[j]);
                X(b[j]);
            }
        } apply {
            Controlled Z(b,probe);
        }
    }

    operation CompareHeads(x : Int[], y : Int[], idBits : Int, arityBits : Int) : Bool {
        let w = 5+idBits+arityBits;
        use a = Qubit[w];
        use b = Qubit[w];
        use probe = Qubit();
        H(probe);
        within {
            LoadNumber(x[0],a[0..4]);
            LoadNumber(y[0],b[0..4]);
            LoadNumber(x[1],a[5..4+idBits]);
            LoadNumber(y[1],b[5..4+idBits]);
            LoadNumber(x[2],a[5+idBits...]);
            LoadNumber(y[2],b[5+idBits...]);
        } apply {
            RigidPhase(a,b,probe);
        }
        H(probe);
        let equal = M(probe) == One;
        Reset(probe);
        return equal;
    }
}
