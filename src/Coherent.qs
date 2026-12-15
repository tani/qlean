namespace QLean {
    // Specialization for closed polymorphic lambda telescopes. Variable
    // indices, including all candidate substitutions, remain quantum data.
    operation ReadContext(env : Int[], addr : Qubit[], dst : Qubit[]) : Unit is Adj {
        for slot in 0..Length(env)-1 {
            if slot < (1 <<< Length(addr)) {
                within {
                    LoadNumber(((1 <<< Length(addr))-1) - slot,addr);
                } apply {
                    for j in 0..Length(dst)-1 {
                        if ((env[slot] >>> j) &&& 1) != 0 {
                            Controlled X(addr,dst[j]);
                        }
                    }
                }
            }
        }
    }

    operation IsZero(reg : Qubit[], bit : Qubit) : Unit is Adj {
        within { for q in reg { X(q); } }
        apply { Controlled X(reg,bit); }
    }

    // Low w bits of a type are its next argument (or final result).
    // Higher bits encode its remaining domains followed by its result.
    // Every subterm must have a nonzero type, so overapplication fails.
    operation CheckTerm(env : Int[], declared : Int[], actual : Int[],
                        root : Int, tree : Int[], w : Int, width : Int,
                        addressBits : Int, addresses : Qubit[], flag : Qubit) : Unit is Adj {
        let count = Length(tree)/2;
        use types = Qubit[width*count];
        use annotations = Qubit[width*Length(declared)];
        use ready = Qubit[2*count+2];
        within {
            for i in 0..Length(declared)-1 {
                let row = annotations[i*width..(i+1)*width-1];
                LoadNumber(declared[i],row);
                LoadNumber(actual[i],row);
            }
            IsZero(annotations,ready[2*count]);
            for i in 0..count-1 {
                let dst = types[i*width..(i+1)*width-1];
                let fn = tree[2*i];
                let arg = tree[2*i+1];
                if fn < 0 {
                    ReadContext(env,addresses[arg*addressBits..(arg+1)*addressBits-1],dst);
                    X(ready[2*i]);
                } else {
                    // Domain equality is checked on the quantum register.
                    // An argument which is itself an arrow must fail here.
                    let given = types[arg*width..(arg+1)*width-1];
                    within {
                        for j in 0..w-1 { CNOT(types[fn*width+j],given[j]); }
                    } apply {
                        IsZero(given,ready[2*i]);
                    }
                    for j in w..width-1 { CNOT(types[fn*width+j],dst[j-w]); }
                }
                X(ready[2*i+1]);
                IsZero(dst,ready[2*i+1]);
            }
            let resultType = types[(count-1)*width...];
            within { LoadNumber(root,resultType); }
            apply { IsZero(resultType,ready[2*count+1]); }
        } apply {
            Controlled X(ready,flag);
        }
    }

    // Query an actual body, or superpose the two low bits of one leaf
    // and amplify its unique well-typed replacement (when unique).
    operation TermTrial(env : Int[], declared : Int[], actual : Int[],
                        root : Int, tree : Int[], w : Int, width : Int,
                        addressBits : Int, leaves : Int[], pick : Int,
                        rounds : Int) : Int {
        use addresses = Qubit[addressBits*Length(leaves)];
        use flag = Qubit();
        for i in 0..Length(leaves)-1 {
            if i != pick {
                LoadNumber(leaves[i],addresses[i*addressBits..(i+1)*addressBits-1]);
            }
        }
        if pick >= 0 {
            let search = addresses[pick*addressBits..pick*addressBits+1];
            for q in search { H(q); }
            X(flag);
            H(flag);
            for step in 1..rounds {
                CheckTerm(env,declared,actual,root,tree,w,width,addressBits,addresses,flag);
                Mix(search);
            }
            H(flag);
            X(flag);
        }
        CheckTerm(env,declared,actual,root,tree,w,width,addressBits,addresses,flag);
        let accepted = M(flag) == One;
        Reset(flag);
        mutable index = 0;
        if pick >= 0 {
            for j in 0..1 {
                if M(addresses[pick*addressBits+j]) == One { set index += 1 <<< j; }
            }
        }
        for q in addresses { Reset(q); }
        if accepted { return index; }
        return -1;
    }
}
