namespace QLean {
    // Only expose one layer. Applications and projections keep their
    // arguments suspended until a reduction actually needs them.
    function Load(db : Int[][], g : Int[], i : Int) : Int[] {
        let t = db[0][5*i];
        let a = db[0][5*i+1];
        let b = db[0][5*i+2];
        let c = db[0][5*i+3];
        if (t == 1) { return R(Slot(g,a)); }
        if (t == 2) { return SortOf(Subst(db,g,a)); }
        if (t == 3) { return Global(db,a,Levels(db,g,b)); }
        if (t == 4) { return App(Delay(db,g,a),Delay(db,g,b)); }
        if (t == 5 or t == 6) { return Node(t,b,0,Delay(db,g,a),g,Nil()); }
        if (t == 7) { return Delay(db,Push(g,Delay(db,g,a),Delay(db,g,b)),c); }
        if (t == 8) { return Proj(a,b,Delay(db,g,c)); }
        if (t == 9) { return ReadNum(db,a); }
        if (t == 10) { return Leaf(10,a); }
        fail "unknown expression";
    }
    function OpenBody(db : Int[][], f : Int[], arg : Int[]) : Int[] {
        let v = Delay(db,Push(R(f),L(f),arg),A(f));
        if (Tag(f) == 21) { return TypeOf(db,v); }
        return v;
    }
    function Force(db : Int[][], x : Int[]) : Int[] {
        mutable f = Nil();
        if (Tag(x) == 4) { set f = Force(db,L(x)); }
        let act = Rule(1,Tag(x),Tag(f));
        if (act == 1) { return Force(db,Load(db,L(x),A(x))); }
        if (act == 3) { return Force(db,OpenBody(db,f,R(x))); }
        if (act == 2) { return App(f,R(x)); }
        return x;
    }
    function Head(x : Int[]) : Int[] {
        mutable h = x;
        while (Tag(h) == 4) { set h = L(h); }
        return h;
    }
    function Args(x : Int[]) : Int[] {
        mutable h = x;
        mutable s = Nil();
        while (Tag(h) == 4) {
            set s = Cons(R(h),s);
            set h = L(h);
        }
        return s;
    }
    function AsNat(db : Int[][], x : Int[]) : Int[] {
        let v = Whnf(db,x);
        if (Tag(v) == 9) { return v; }
        if (Tag(v) == 3 and A(v) == db[4][1]) { return Num(0L); }
        if (Tag(v) == 4 and Tag(L(v)) == 3 and A(L(v)) == db[4][2]) {
            let n = AsNat(db,R(v));
            if (Tag(n) == 9) { return Num(ValueOf(n)+1L); }
        }
        return Nil();
    }
    function ConstructorView(db : Int[][], x : Int[]) : Int[] {
        let v = Whnf(db,x);
        if (Tag(v) == 9 or Tag(v) == 10) { return Whnf(db,Unpack(db,v)); }
        return v;
    }
    function RecordCtor(db : Int[][], n : Int) : Int {
        if (db[1][16*n+1] == 5 and db[1][16*n+13] == 0) { return db[1][16*n+10]; }
        return 0;
    }
    function Iota(db : Int[][], h : Int[], xs : Int[]) : Int[] {
        let d = 16*A(h);
        let pos = db[1][d+11];
        if (Size(xs) <= pos) { return Nil(); }
        let m = Nth(xs,pos);
        let v = ConstructorView(db,m);
        let c = Head(v);
        let p = db[1][d+14];
        let len = db[3][p];
        mutable j = 1;
        mutable rhs = -1;
        mutable fields = Nil();
        while (j < len) {
            let n = db[3][p+j];
            if (Tag(c) == 3 and A(c) == n) {
                set fields = Drop(Args(v),db[1][16*n+6]);
                if (Size(fields) != db[1][16*n+8]) { fail "constructor arity"; }
                set rhs = db[3][p+j+1];
            }
            set j += 2;
        }
        // Singleton elimination (K) or eta expansion of a neutral record.
        if (rhs < 0 and len == 2) {
            let n = db[3][p+1];
            let t = db[1][16*n+9];
            let nf = db[1][16*n+8];
            let isK = db[1][d+13] == 1;
            if (not isK and RecordCtor(db,t) != n) { return Nil(); }
            let mt = TypeOf(db,m);
            let s = Whnf(db,mt);
            let a = Head(s);
            if (Tag(a) != 3 or A(a) != t) { return Nil(); }
            if (isK and nf == 0) {
                let params = Take(Args(s),db[1][16*n+6]);
                if (Equal(db,mt,InstMany(db,ConstType(db,n,L(a)),params))) {
                    set rhs = db[3][p+2];
                }
            } elif (RecordCtor(db,t) == n and not IsProp(db,mt)) {
                mutable k = nf;
                while (k > 0) {
                    set k -= 1;
                    set fields = Cons(Proj(t,k,m),fields);
                }
                set rhs = db[3][p+2];
            }
        }
        if (rhs < 0) { return Nil(); }
        let f = Delay(db,Scope(db,A(h),L(h)),rhs);
        return Apps(Apps(Apps(f,Take(xs,db[1][d+12])),fields),Drop(xs,pos+1));
    }
    function Reduce(db : Int[][], x : Int[]) : Int[] {
        let h = Head(x);
        mutable spec = 0;
        if (Tag(h) == 3) { set spec = db[1][16*A(h)+1]; }
        let act = Rule(2,Tag(h),spec);
        if (act == 1) {
            let v = ConstructorView(db,L(h));
            let c = Head(v);
            if (Tag(c) == 3) {
                let d = 16*A(c);
                if (db[1][d+1] == 6 and db[1][d+9] == A(h) and B(h) < db[1][d+8]) {
                    return Apps(Nth(Args(v),db[1][d+6]+B(h)),Args(x));
                }
            }
            return Nil();
        }
        if (act == 0) { return Nil(); }
        let d = 16*A(h);
        if (act == 2) {
            let op = db[1][d+15];
            let xs = Args(x);
            if (op > 0 and Size(xs) == 2) {
                let a = AsNat(db,L(xs));
                if (Tag(a) == 9) {
                    let b = AsNat(db,Nth(xs,1));
                    if (Tag(b) == 9) { return Calc(db,op,ValueOf(a),ValueOf(b)); }
                }
            }
            return Apps(Delay(db,Scope(db,A(h),L(h)),db[1][d+3]),xs);
        }
        if (act == 3) { return Iota(db,h,Args(x)); }
        if (act == 4 or act == 5) {
            let pos = 9-act;
            let xs = Args(x);
            if (Size(xs) > pos) {
                let v = Whnf(db,Nth(xs,pos));
                let c = Head(v);
                if (Tag(c) == 3 and A(c) == db[4][11] and Size(Args(v)) == 3) {
                    return Apps(App(Nth(xs,3),R(v)),Drop(xs,pos+1));
                }
            }
        }
        return Nil();
    }
    function Whnf(db : Int[][], x : Int[]) : Int[] {
        let v = Force(db,x);
        let r = Reduce(db,v);
        if (Tag(r) == 0) { return v; }
        return Whnf(db,r);
    }
}
