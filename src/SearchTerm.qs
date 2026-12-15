namespace QLean {
    // Superpose all de Bruijn leaf indices simultaneously (two bits each).
    // Output bits: validation followed by the candidate word, little endian.
    operation Synthesize(env : Int[], declared : Int[], actual : Int[],
                         root : Int, tree : Int[], w : Int, width : Int,
                         leaves : Int, rounds : Int) : Result[] {
        use indices = Qubit[2*leaves];
        use good = Qubit();
        for q in indices { H(q); }
        X(good);
        H(good);
        for i in 1..rounds {
            CheckTerm(env,declared,actual,root,tree,w,width,2,indices,good);
            Mix(indices);
        }
        H(good);
        X(good);
        CheckTerm(env,declared,actual,root,tree,w,width,2,indices,good);
        mutable bits = [M(good)];
        Reset(good);
        for q in indices {
            set bits += [M(q)];
            Reset(q);
        }
        return bits;
    }
}
