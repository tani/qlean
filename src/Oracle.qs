namespace QLean {
    // Bit i is addressed by 2*i. Its complement is addressed by 2*i+1.
    // Row (op,a,b) writes a fresh AND (0) or XOR (1) target. The compiler
    // guarantees distinct control wires and a topological order.
    operation ReadLiteral(code : Int, reg : Qubit[], dest : Qubit) : Unit is Adj {
        if code % 2 == 1 { X(dest); }
        if code >= 2 { CNOT(reg[code/2],dest); }
    }

    operation ComputeNbE(ops : Int[], n : Int, reg : Qubit[]) : Unit is Adj {
        for j in 0..Length(ops)/3-1 {
            let a = ops[3*j+1];
            let b = ops[3*j+2];
            let dst = reg[n+1+j];
            if ops[3*j] == 1 {
                ReadLiteral(a,reg,dst);
                ReadLiteral(b,reg,dst);
            } else {
                let x = reg[a/2];
                let y = reg[b/2];
                within {
                    if a%2 == 1 { X(x); }
                    if b%2 == 1 { X(y); }
                } apply {
                    CCNOT(x,y,dst);
                }
            }
        }
    }

    // |x,a,t,0> -> |x,a XOR accepted(x),t XOR exhausted(x),0>.
    operation Judgement(ops : Int[], ok : Int, limit : Int,
                        x : Qubit[], a : Qubit, t : Qubit) : Unit is Adj {
        use tmp = Qubit[Length(ops)/3];
        use zero = Qubit();
        let reg = [zero]+x+tmp;
        within {
            ComputeNbE(ops,Length(x),reg);
        } apply {
            ReadLiteral(ok,reg,a);
            ReadLiteral(limit,reg,t);
        }
    }

    // No flag measurement, including for branches that exhaust fuel.
    operation PhaseNbE(ops : Int[], ok : Int, x : Qubit[]) : Unit is Adj {
        use tmp = Qubit[Length(ops)/3];
        use zero = Qubit();
        let reg = [zero]+x+tmp;
        within {
            ComputeNbE(ops,Length(x),reg);
            if ok%2 == 1 { X(reg[ok/2]); }
        } apply {
            Z(reg[ok/2]);
        }
    }

    operation SearchNbE(n : Int, ops : Int[], ok : Int, limit : Int, rounds : Int) : Result[] {
        use x = Qubit[n];
        use good = Qubit();
        use exhausted = Qubit();
        for q in x { H(q); }
        for r in 1..rounds {
            PhaseNbE(ops,ok,x);
            Mix(x);
        }
        Judgement(ops,ok,limit,x,good,exhausted);
        mutable output = [M(good),M(exhausted)];
        Reset(good);
        Reset(exhausted);
        for q in x {
            set output += [M(q)];
            Reset(q);
        }
        return output;
    }

    // Independent opaque proofs can be amplified separately. No readout
    // until the complete conjunction is evaluated on the joint register.
    operation ProductSearch(n : Int, ops : Int[], ok : Int, limit : Int,
                            widths : Int[], blocks : Int[][], marks : Int[],
                            rounds : Int[]) : Result[] {
        use x = Qubit[n];
        use good = Qubit();
        use exhausted = Qubit();
        mutable offset = 0;
        for k in 0..Length(widths)-1 {
            let sub = x[offset..offset+widths[k]-1];
            for q in sub { H(q); }
            for r in 1..rounds[k] {
                PhaseNbE(blocks[k],marks[k],sub);
                Mix(sub);
            }
            set offset += widths[k];
        }
        Judgement(ops,ok,limit,x,good,exhausted);
        mutable output = [M(good),M(exhausted)];
        Reset(good);
        Reset(exhausted);
        for q in x {
            set output += [M(q)];
            Reset(q);
        }
        return output;
    }

    operation TrialNbE(n : Int, ops : Int[], ok : Int, limit : Int, addr : Int) : Int {
        use x = Qubit[n];
        use a = Qubit();
        use t = Qubit();
        within { LoadNumber(addr,x); }
        apply { Judgement(ops,ok,limit,x,a,t); }
        let res = (M(a) == One ? 1 | 0) + (M(t) == One ? 2 | 0);
        Reset(a);
        Reset(t);
        return res;
    }

    // Hadamard interference of adjacent vertices of the input hypercube.
    // The bit must be 1 iff the two verdicts have unequal accept bits.
    operation RelativePhase(n : Int, ops : Int[], ok : Int, addr : Int, j : Int) : Bool {
        use x = Qubit[n];
        LoadNumber(addr,x);
        H(x[j]);
        PhaseNbE(ops,ok,x);
        H(x[j]);
        Adjoint LoadNumber(addr,x);
        let answer = M(x[j]) == One;
        Reset(x[j]);
        return answer;
    }
}
