namespace QLean {
    // Tags 1..10 follow the syntax table. Additional semantic tags:
    // 11 root, 12 binder, 13 cons, 14..18 levels, 19 suspension,
    // 20 free variable, 21 dependent product with an inferred codomain.
    function MaxI(x : Int, y : Int) : Int {
        if (x > y) { return x; }
        return y;
    }
    function Leaf(t : Int, i : Int) : Int[] {
        return Node(t,i,0,Nil(),Nil(),Nil());
    }
    function Pair(t : Int, x : Int[], y : Int[]) : Int[] {
        return Node(t,0,0,x,y,Nil());
    }
    function Cons(x : Int[], xs : Int[]) : Int[] { return Pair(13,x,xs); }
    function Size(xs : Int[]) : Int {
        mutable s = xs;
        mutable n = 0;
        while (Tag(s) != 0) {
            set s = R(s);
            set n += 1;
        }
        return n;
    }
    function Drop(xs : Int[], n : Int) : Int[] {
        mutable s = xs;
        mutable i = 0;
        while (i < n) {
            if (Tag(s) == 0) { fail "short list"; }
            set s = R(s);
            set i += 1;
        }
        return s;
    }
    function Nth(xs : Int[], i : Int) : Int[] {
        let s = Drop(xs,i);
        if (Tag(s) == 0) { fail "missing argument"; }
        return L(s);
    }
    function Take(xs : Int[], n : Int) : Int[] {
        if (n == 0) { return Nil(); }
        if (Tag(xs) == 0) { fail "short prefix"; }
        return Cons(L(xs),Take(R(xs),n-1));
    }
    function Reverse(xs : Int[]) : Int[] {
        mutable s = xs;
        mutable out = Nil();
        while (Tag(s) != 0) {
            set out = Cons(L(s),out);
            set s = R(s);
        }
        return out;
    }
    function Visible(db : Int[][], n : Int) : Bool {
        return db[1][16*n] > 0 and db[1][16*n] <= db[5][0];
    }
    function Global(db : Int[][], n : Int, us : Int[]) : Int[] {
        if (not Visible(db,n)) { fail "unknown or forward constant"; }
        if (db[3][db[1][16*n+4]] != Size(us)) { fail "universe arity"; }
        return Node(3,n,0,us,Nil(),Nil());
    }
    function Builtin(db : Int[][], i : Int) : Int[] {
        return Global(db,db[4][i],Nil());
    }
    function RootOf(g : Int[]) : Int[] {
        mutable p = g;
        while (Tag(p) == 12) { set p = D(p); }
        return p;
    }
    function Slot(g : Int[], k : Int) : Int[] {
        mutable p = g;
        mutable i = k;
        while (i > 0 and Tag(p) == 12) {
            set i -= 1;
            set p = D(p);
        }
        if (Tag(p) != 12) { fail "unbound variable"; }
        return p;
    }
    function Push(g : Int[], ty : Int[], val : Int[]) : Int[] {
        return Node(12,0,0,ty,val,g);
    }
    // A fresh level exceeds every free local reachable from either operand.
    function Height(x : Int[]) : Int {
        if (Tag(x) == 0) { return 0; }
        if (Tag(x) == 20) { return A(x)+1; }
        return MaxI(Height(L(x)),MaxI(Height(R(x)),Height(D(x))));
    }
    function Fresh(ty : Int[], x : Int[], y : Int[]) : Int[] {
        let h = MaxI(Height(ty),MaxI(Height(x),Height(y)));
        return Node(20,h,0,ty,Nil(),Nil());
    }
    // Keep precisely the live slots. -1 means an unrepresentable mask.
    function Trim(g : Int[], mask : Int) : Int[] {
        if (mask < 0 or Tag(g) == 11) { return g; }
        if (mask == 0) { return RootOf(g); }
        let tail = Trim(D(g),mask >>> 1);
        if ((mask &&& 1) == 0) { return Push(tail,Nil(),Nil()); }
        if (Same(tail,D(g))) { return g; }
        return Push(tail,L(g),R(g));
    }
    function Delay(db : Int[][], g : Int[], i : Int) : Int[] {
        if (db[0][5*i] == 1) { return R(Slot(g,db[0][5*i+1])); }
        if (db[0][5*i+4] == 0) { return Node(19,i,0,RootOf(g),Nil(),Nil()); }
        return Node(19,i,0,Trim(g,db[0][5*i+4]),Nil(),Nil());
    }
    function PiLike(x : Int[]) : Bool { return Tag(x) == 6 or Tag(x) == 21; }
    function App(f : Int[], x : Int[]) : Int[] { return Pair(4,f,x); }
    function Apps(f : Int[], xs : Int[]) : Int[] {
        mutable h = f;
        mutable s = xs;
        while (Tag(s) != 0) {
            set h = App(h,L(s));
            set s = R(s);
        }
        return h;
    }
    function Proj(n : Int, k : Int, x : Int[]) : Int[] {
        return Node(8,n,k,x,Nil(),Nil());
    }
    function SortOf(u : Int[]) : Int[] { return Pair(2,u,Nil()); }
    function Scope(db : Int[][], n : Int, us : Int[]) : Int[] {
        let v = Global(db,n,us);
        return Node(11,db[1][16*A(v)+4],0,us,Nil(),Nil());
    }
    function ConstType(db : Int[][], n : Int, us : Int[]) : Int[] {
        return Delay(db,Scope(db,n,us),db[1][16*n+2]);
    }
}
