namespace QLean {
    function ExpectPi(db : Int[][], x : Int[]) : Int[] {
        let p = Whnf(db,x);
        if (not PiLike(p)) { fail "expected dependent function"; }
        return p;
    }
    function InstMany(db : Int[][], ty : Int[], args : Int[]) : Int[] {
        mutable p = ty;
        mutable s = args;
        while (Tag(s) != 0) {
            set p = OpenBody(db,ExpectPi(db,p),L(s));
            set s = R(s);
        }
        return p;
    }
    function ExpectSort(db : Int[][], x : Int[]) : Int[] {
        let s = Whnf(db,x);
        if (Tag(s) != 2) { fail "expected a sort"; }
        return L(s);
    }
    function IsProp(db : Int[][], x : Int[]) : Bool {
        let v = Whnf(db,TypeOf(db,x));
        return Tag(v) == 2 and UEq(db,L(v),ZeroU());
    }
    function ProjectType(db : Int[][], n : Int, k : Int, ty : Int[], x : Int[]) : Int[] {
        let s = Whnf(db,ty);
        let h = Head(s);
        let c = db[1][16*n+10];
        if (Tag(h) != 3 or A(h) != n or c == 0 or k >= db[1][16*c+8]) {
            fail "invalid projection";
        }
        let params = Args(s);
        if (Size(params) != db[1][16*n+6]) { fail "projection parameters"; }
        mutable t = InstMany(db,ConstType(db,c,L(h)),params);
        mutable j = 0;
        while (j <= k) {
            let p = ExpectPi(db,t);
            if (IsProp(db,ty) and not IsProp(db,L(p))) { fail "projection out of Prop"; }
            if (j == k) { return L(p); }
            set t = OpenBody(db,p,Proj(n,j,x));
            set j += 1;
        }
        fail "projection index";
    }
    // Synthesize the type of an already checked semantic value.
    // This auxiliary operation must never replace Infer on untrusted syntax.
    function TypeOf(db : Int[][], x : Int[]) : Int[] {
        let t = Rule(5,Tag(x),0);
        if (t == 1) { return TypeOf(db,Load(db,L(x),A(x))); }
        if (t == 2) { return L(x); }
        if (t == 3) { return SortOf(SuccU(L(x))); }
        if (t == 4) { return ConstType(db,A(x),L(x)); }
        if (t == 5) { return OpenBody(db,ExpectPi(db,TypeOf(db,L(x))),R(x)); }
        if (t == 6) { return Node(21,A(x),0,L(x),R(x),Nil()); }
        if (t == 7) {
            let a = ExpectSort(db,TypeOf(db,L(x)));
            let b = OpenBody(db,x,Fresh(L(x),x,Nil()));
            return SortOf(Join(18,a,ExpectSort(db,TypeOf(db,b))));
        }
        if (t == 8) { return ProjectType(db,A(x),B(x),TypeOf(db,L(x)),L(x)); }
        if (t == 9) { return Builtin(db,0); }
        if (t == 10) { return Builtin(db,3); }
        fail "invalid semantic value";
    }
    function Infer(db : Int[][], g : Int[], i : Int) : Int[] {
        return InferLive(db,Trim(g,db[0][5*i+4]),i);
    }
    function InferLive(db : Int[][], g : Int[], i : Int) : Int[] {
        let t = Rule(0,db[0][5*i],0);
        let a = db[0][5*i+1];
        let b = db[0][5*i+2];
        let c = db[0][5*i+3];
        if (t == 1) { return L(Slot(g,a)); }
        if (t == 2) { return SortOf(SuccU(Subst(db,g,a))); }
        if (t == 3) { return ConstType(db,a,Levels(db,g,b)); }
        if (t == 4) {
            let p = ExpectPi(db,Infer(db,g,a));
            if (not ConvertType(db,Infer(db,g,b),L(p))) { fail "argument type mismatch"; }
            return OpenBody(db,p,Delay(db,g,b));
        }
        if ((t &&& 8) != 0) {
            let u = ExpectSort(db,Infer(db,g,a));
            let dom = Delay(db,g,a);
            if (t == 11) {
                if (not ConvertType(db,Infer(db,g,b),dom)) { fail "let type mismatch"; }
                return Infer(db,Push(g,dom,Delay(db,g,b)),c);
            }
            let cod = Infer(db,Push(g,dom,Fresh(dom,g,Nil())),b);
            if (t == 9) { return Node(21,b,0,dom,g,Nil()); }
            if (t == 10) { return SortOf(Join(18,u,ExpectSort(db,cod))); }
        }
        if (t == 5) { return ProjectType(db,a,b,Infer(db,g,c),Delay(db,g,c)); }
        if (t == 6) { return Builtin(db,0); }
        if (t == 7) { return Builtin(db,3); }
        fail "unknown syntax";
    }
}
