namespace QLean {
    // 15 little-endian 32-qubit words: X, Y, output, six pairs of scratch
    // (propagate,generate). The circuit is clean even for entangled inputs.
    // Codes 0 eq, 1 signed lt, 2 add, 3 sub, 4 and, 5 or, 6 xor, 7 not.
    operation WordCircuit(op : Int, q : Qubit[]) : Unit is Adj {
        if op >= 4 {
            if op == 4 or op == 5 {
                for j in 0..31 { CCNOT(q[j],q[32+j],q[64+j]); }
            }
            if op >= 5 {
                for j in 0..31 { CNOT(q[j],q[64+j]); }
                if op == 7 {
                    for j in 0..31 { X(q[64+j]); }
                } else {
                    for j in 0..31 { CNOT(q[32+j],q[64+j]); }
                }
            }
        } else {
            within {
                // For a borrow, p = (x == y), g = !x && y.
                // For signed comparison reverse the order of the top bit.
                for j in 0..31 { CNOT(q[j],q[96+j]); }
                for j in 0..31 { CNOT(q[32+j],q[96+j]); }
                if op != 2 {
                    for j in 0..31 { X(q[96+j]); }
                }
                if op != 0 {
                    within {
                        if op == 1 {
                            for j in 0..30 { X(q[j]); }
                            X(q[63]);
                        } elif op == 3 {
                            for j in 0..31 { X(q[j]); }
                        }
                    } apply {
                        for j in 0..31 { CCNOT(q[j],q[32+j],q[128+j]); }
                    }
                }
                for stage in 0..4 {
                    let k = 1 <<< stage;
                    let p = 96+64*stage;
                    let g = p+32;
                    // P' = P_hi P_lo. G' = G_hi xor (P_hi G_lo).
                    for j in k..31 { CCNOT(q[p+j],q[p+j-k],q[p+64+j]); }
                    if op != 0 {
                        for j in 0..31 { CNOT(q[g+j],q[g+64+j]); }
                        for j in k..31 { CCNOT(q[p+j],q[g+j-k],q[g+64+j]); }
                    }
                }
            } apply {
                if op == 0 { CNOT(q[447],q[64]); }
                elif op == 1 { CNOT(q[479],q[64]); }
                else {
                    for j in 0..31 { CNOT(q[j],q[64+j]); }
                    for j in 0..31 { CNOT(q[32+j],q[64+j]); }
                    for j in 1..31 { CNOT(q[448+j-1],q[64+j]); }
                }
            }
        }
    }
    // Compilation entry. The basis simulator loads the first 64 wires.
    operation WordIR(op : Int) : Result[] {
        use q = Qubit[480];
        WordCircuit(op,q);
        mutable bits = [];
        for j in 0..31 { set bits += [M(q[64+j])]; }
        return bits;
    }
    operation TestWord(op : Int, a : Int, b : Int) : Int {
        use q = Qubit[480];
        within {
            for j in 0..31 {
                if ((a >>> j) &&& 1) == 1 { X(q[j]); }
                if ((b >>> j) &&& 1) == 1 { X(q[32+j]); }
            }
        } apply {
            WordCircuit(op,q);
        }
        mutable out = 0;
        for j in 0..31 {
            if M(q[64+j]) == One { set out += 1 <<< j; }
            Reset(q[64+j]);
        }
        return out;
    }
}
