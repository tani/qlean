namespace QLean {
    // Direct, bounded quantum Krivine machine for Bool observations.
    // pc, env, stack are registers. Program and input syntax are read-only.
    operation MatchWord(addr : Qubit[], k : Int, target : Qubit) : Unit is Adj {
        within { LoadNumber((1 <<< Length(addr))-1-k,addr); }
        apply { Controlled X(addr,target); }
    }

    operation ReadCode(table : Int[], addr : Qubit[], dst : Qubit[]) : Unit is Adj {
        use select = Qubit();
        for i in 0..Length(table)-1 {
            if table[i] != 0 {
                within { MatchWord(addr,i,select); }
                apply {
                    for j in 0..Length(dst)-1 {
                        if ((table[i] >>> j) &&& 1) == 1 { CNOT(select,dst[j]); }
                    }
                }
            }
        }
    }

    operation Bus(enable : Qubit, src : Qubit[], dst : Qubit[]) : Unit is Adj {
        for j in 0..Length(src)-1 { CCNOT(enable,src[j],dst[j]); }
    }
    operation Imm(enable : Qubit, number : Int, dst : Qubit[]) : Unit is Adj {
        for j in 0..Length(dst)-1 {
            if ((number >>> j) &&& 1) == 1 { CNOT(enable,dst[j]); }
        }
    }
    operation ReadFrame(past : Qubit[], ptr : Qubit[], out : Qubit[]) : Unit is Adj {
        let size = Length(out);
        use found = Qubit();
        for i in 0..Length(past)/size-1 {
            within { MatchWord(ptr,i+1,found); }
            apply { Bus(found,past[i*size..(i+1)*size-1],out); }
        }
    }

    // Frames carry (closure or false arm, true arm, saved env, link, isCase).
    // Each step targets a fresh history row. Popping changes a pointer.
    operation StepK(code : Int[], w : Int, idx : Int, choice : Qubit[],
                    s : Qubit[], old : Qubit[], next : Qubit[], row : Qubit[]) : Unit is Adj {
        let ip = s[0..w-1];
        let ep = s[w..2*w-1];
        let sp = s[2*w...];
        let pc = next[0..w-1];
        let env = next[w..2*w-1];
        let stack = next[2*w...];
        let arg = row[0..w-1];
        let alt = row[w..2*w-1];
        let saved = row[2*w..3*w-1];
        let link = row[3*w..4*w-1];
        use ins = Qubit[4+3*w];
        use top = Qubit[4*w+1];
        use slot = Qubit[4*w+1];
        use op = Qubit[12];
        use cond = Qubit[9];
        let empty = cond[0];
        let beta = cond[1];
        let iFalse = cond[2];
        let iTrue = cond[3];
        let doneF = cond[4];
        let doneT = cond[5];
        let hasEnv = cond[6];
        let lookup = cond[7];
        let skip = cond[8];
        within {
            ReadCode(code,ip,ins);
            ReadFrame(old,sp,top);
            ReadFrame(old,ep,slot);
            for j in 1..11 { MatchWord(ins[0..3],j,op[j]); }
            MatchWord(sp,0,empty);
            MatchWord(ep,0,hasEnv);
            X(hasEnv);
            CCNOT(hasEnv,op[1],lookup);
            CCNOT(hasEnv,op[2],skip);
            within { X(empty); X(top[4*w]); }
            apply { Controlled X([op[4],empty,top[4*w]],beta); }
            CCNOT(op[8],top[4*w],iFalse);
            CCNOT(op[9],top[4*w],iTrue);
            CCNOT(op[8],empty,doneF);
            CCNOT(op[9],empty,doneT);
        } apply {
            let a = ins[4..3+w];
            let b = ins[4+w..3+2*w];
            let c = ins[4+2*w...];
            let pop = top[3*w..4*w-1];
            let caller = top[2*w..3*w-1];
            // de Bruijn 0 forces the selected closure. Successor walks parent.
            Bus(lookup,slot[0..w-1],pc);
            Bus(lookup,slot[2*w..3*w-1],env);
            Bus(skip,a,pc);
            Bus(skip,slot[3*w..4*w-1],env);
            // Application and case analysis push a frame.
            for k in [3,7] {
                Bus(op[k],a,pc);
                Bus(op[k],ep,env);
                Imm(op[k],idx,stack);
                Bus(op[k],b,arg);
                Bus(op[k],ep,saved);
                Bus(op[k],sp,link);
            }
            Bus(op[7],c,alt);
            CNOT(op[7],row[4*w]);
            // Beta: the argument retains the caller's environment.
            Bus(beta,a,pc);
            Imm(beta,idx,env);
            Bus(beta,pop,stack);
            Bus(beta,top[0..w-1],arg);
            Bus(beta,caller,saved);
            Bus(beta,ep,link);
            // Zeta: delayed let binding.
            Bus(op[5],b,pc);
            Imm(op[5],idx,env);
            Bus(op[5],a,arg);
            Bus(op[5],ep,saved);
            Bus(op[5],ep,link);
            // Delta: enter a closed definition with an empty environment.
            Bus(op[6],a,pc);
            // Iota for Bool.rec.
            Bus(iFalse,top[0..w-1],pc);
            Bus(iTrue,top[w..2*w-1],pc);
            for bit in [iFalse,iTrue] {
                Bus(bit,caller,env);
                Bus(bit,pop,stack);
            }
            Imm(doneT,1,pc);
            Imm(doneF,2,pc);
            // Input hole and terminal stuttering. Address zero traps.
            Bus(op[10],choice,pc);
            Bus(op[10],ep,env);
            for k in [1,2,5,6,10] {
                if k == 1 { Bus(lookup,sp,stack); }
                elif k == 2 { Bus(skip,sp,stack); }
                else { Bus(op[k],sp,stack); }
            }
            Bus(op[11],ip,pc);
        }
    }

    operation RunK(code : Int[], choices : Int[], start : Int, w : Int,
                   fuel : Int, x : Qubit[], out : Qubit[]) : Unit is Adj {
        let size = 4*w+1;
        use rows = Qubit[size*fuel];
        use states = Qubit[3*w*(fuel+1)];
        use chosen = Qubit[w];
        within {
            LoadNumber(start,states[0..w-1]);
            ReadCode(choices,x,chosen);
            for i in 0..fuel-1 {
                let k = 3*w*i;
                StepK(code,w,i+1,chosen,states[k..k+3*w-1],rows[0..size*i-1],
                      states[k+3*w..k+6*w-1],rows[size*i..size*(i+1)-1]);
            }
        } apply {
            let final = states[3*w*fuel..3*w*fuel+w-1];
            // One-hot true, false, trap. All zero means fuel exhausted.
            MatchWord(final,1,out[0]);
            MatchWord(final,2,out[1]);
            MatchWord(final,0,out[2]);
        }
    }

    operation TrialK(code : Int[], choices : Int[], start : Int, w : Int,
                     fuel : Int, n : Int, addr : Int) : Int {
        use x = Qubit[n];
        use out = Qubit[3];
        within { LoadNumber(addr,x); }
        apply { RunK(code,choices,start,w,fuel,x,out); }
        mutable result = 0;
        for j in 0..2 {
            if M(out[j]) == One { set result += 1 <<< j; }
            Reset(out[j]);
        }
        return result;
    }

    // Direct reduction on all candidates, plus an independent type check
    // of the same candidate register, before the first readout.
    operation SearchK(code : Int[], choices : Int[], start : Int, w : Int,
                      fuel : Int, n : Int, ops : Int[], ok : Int, limit : Int) : Result[] {
        use x = Qubit[n];
        use out = Qubit[3];
        use passed = Qubit();
        use timed = Qubit();
        for q in x { H(q); }
        within {
            RunK(code,choices,start,w,fuel,x,out);
            Judgement(ops,ok,limit,x,passed,timed);
        } apply {
            CZ(out[0],passed);
        }
        Mix(x);
        Judgement(ops,ok,limit,x,passed,timed);
        RunK(code,choices,start,w,fuel,x,out);
        mutable bits = [M(passed),M(timed),M(out[0]),M(out[1]),M(out[2])];
        Reset(passed);
        Reset(timed);
        for q in out { Reset(q); }
        for q in x { set bits += [M(q)]; Reset(q); }
        return bits;
    }
}
