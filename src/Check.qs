namespace QLean {
    // Open the two telescopes with the same fresh variables.
    // Return (left result, right result, arguments in order).
    function Paired(db : Int[][], n : Int, a : Int[], b : Int[], used : Int[]) : Int[] {
        mutable x = a;
        mutable y = b;
        mutable xs = Nil();
        mutable i = 0;
        while (i < n) {
            let p = ExpectPi(db,x);
            let q = ExpectPi(db,y);
            if (not ConvertType(db,L(p),L(q))) { fail "rule binder mismatch"; }
            let z = Fresh(L(p),Pair(13,x,y),Pair(13,used,xs));
            set x = OpenBody(db,p,z);
            set y = OpenBody(db,q,z);
            set xs = Cons(z,xs);
            set i += 1;
        }
        return Node(22,0,0,x,y,Reverse(xs));
    }
    function CheckRule(db : Int[][], n : Int, g : Int[], c : Int, rhs : Int) : Bool {
        let prefix = db[1][16*n+12];
        let ni = db[1][16*n+7];
        let np = db[1][16*c+6];
        let nf = db[1][16*c+8];
        let family = db[1][16*c+9];
        let pair = Paired(db,prefix,ConstType(db,n,L(g)),Infer(db,g,rhs),Nil());
        mutable t = L(pair);
        mutable i = 0;
        mutable used = D(pair);
        while (i < ni) {
            let p = ExpectPi(db,t);
            let z = Fresh(L(p),p,used);
            set used = Cons(z,used);
            set t = OpenBody(db,p,z);
            set i += 1;
        }
        let major = Whnf(db,L(ExpectPi(db,t)));
        let h = Head(major);
        if (Tag(h) != 3 or A(h) != family or Size(Args(major)) != np+ni) {
            fail "wrong major premise family";
        }
        let us = L(h);
        let params = Take(Args(major),np);
        let base = InstMany(db,ConstType(db,c,us),params);
        let fields = Paired(db,nf,base,R(pair),used);
        let resultTy = Whnf(db,L(fields));
        let k = Head(resultTy);
        let args = Args(resultTy);
        if (Tag(k) != 3 or A(k) != family or not ListUEq(db,L(k),us)
            or Size(args) != np+ni or not Congruent(db,params,Take(args,np))) {
            fail "wrong rule family or parameters";
        }
        let ctor = Apps(Apps(Global(db,c,us),params),D(fields));
        let p = ExpectPi(db,InstMany(db,L(pair),Drop(args,np)));
        if (not ConvertType(db,L(p),resultTy) or not ConvertType(db,R(fields),OpenBody(db,p,ctor))) {
            fail "computation rule type mismatch";
        }
        return true;
    }
    function Check(db : Int[][], n : Int, c : Int, rhs : Int) : Bool {
        let d = 16*n;
        let p = db[1][d+4];
        mutable j = db[3][p];
        if (db[5][1] != j) { fail "universe context"; }
        mutable us = Nil();
        while (j > 0) {
            set j -= 1;
            set us = Cons(Leaf(15,j),us);
        }
        let g = Node(11,p,0,us,Nil(),Nil());
        mutable computation = 0;
        if (c >= 0) { set computation = 1; }
        let obligations = Rule(4,db[1][d+1],computation);
        if (obligations == 4) { return CheckRule(db,n,g,c,rhs); }
        let ty = db[1][d+2];
        let sort = ExpectSort(db,Infer(db,g,ty));
        if ((obligations &&& 2) != 0 and not UEq(db,sort,ZeroU())) { fail "theorem outside Prop"; }
        let bodyId = db[1][d+3];
        if (((obligations &&& 1) != 0) != (bodyId >= 0)) { fail "inconsistent body flag"; }
        if ((obligations &&& 1) != 0 and not ConvertType(db,Infer(db,g,bodyId),Delay(db,g,ty))) {
            fail "declaration type mismatch";
        }
        return true;
    }
}
