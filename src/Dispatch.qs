namespace QLean {
    // Each pattern contributes an XOR to a coherent action register.
    // A negative pattern omits the corresponding field from the controls.
    operation Line(x : Qubit[], y : Qubit[], a : Int, b : Int,
                   code : Int, action : Qubit[]) : Unit is Adj {
        let regs = a < 0 ? y | (b < 0 ? x | x+y);
        within {
            if a >= 0 { LoadNumber(31-a,x); }
            if b >= 0 { LoadNumber(31-b,y); }
        } apply {
            for j in 0..Length(action)-1 {
                if ((code >>> j) &&& 1) == 1 { Controlled Z(regs,action[j]); }
            }
        }
    }

    // The page is static; tags and destinations can be superposed.
    operation SelectRule(page : Int, x : Qubit[], y : Qubit[], action : Qubit[]) : Unit is Adj {
        within {
            for q in action { H(q); }
        } apply {
            if page == 0 {
                // inference: bit 3 requests a domain-sort premise.
                for (a,c) in [(1,1),(2,2),(3,3),(4,4),(5,9),(6,10),(7,11),(8,5),(9,6),(10,7)] {
                    Line(x,y,a,-1,c,action);
                }
            } elif page == 1 {
                Line(x,y,19,-1,1,action);
                Line(x,y,4,-1,2,action);
                Line(x,y,4,5,1,action); // 2 xor 1: beta
            } elif page == 2 {
                Line(x,y,8,-1,1,action);
                for (b,c) in [(2,2),(7,3),(10,4),(11,5)] {
                    Line(x,y,3,b,c,action);
                }
            } elif page == 3 {
                for (a,c) in [(2,1),(9,2),(10,3),(5,4)] {
                    Line(x,y,a,a,c,action);
                }
                for a in [6,21] {
                    for b in [6,21] { Line(x,y,a,b,4,action); }
                }
            } elif page == 4 {
                // 1: check value, 2: require Prop, 4: computation rule.
                for a in [2,3,4] { Line(x,y,a,0,1,action); }
                Line(x,y,4,0,2,action);
                Line(x,y,7,1,4,action);
            } elif page == 5 {
                // Both binder representations synthesize a universe.
                for (a,c) in [(19,1),(20,2),(2,3),(3,4),(4,5),(5,6),(6,7),
                              (21,7),(8,8),(9,9),(10,10)] {
                    Line(x,y,a,-1,c,action);
                }
            }
        }
    }
    operation Decide(page : Int, a : Int, b : Int) : Int {
        use x = Qubit[5];
        use y = Qubit[5];
        use code = Qubit[4];
        within {
            LoadNumber(a,x);
            LoadNumber(b,y);
        } apply {
            SelectRule(page,x,y,code);
        }
        mutable answer = 0;
        for j in 0..3 {
            if M(code[j]) == One { set answer += 1 <<< j; }
            Reset(code[j]);
        }
        return answer;
    }
}
