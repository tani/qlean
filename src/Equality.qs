namespace QLean {
    function ProofEq(db : Int[][], x : Int[], y : Int[]) : Bool {
        if (Tag(x) == 2 or PiLike(x) or Tag(x) == 9 or Tag(x) == 10) { return false; }
        if (Tag(y) == 2 or PiLike(y) or Tag(y) == 9 or Tag(y) == 10) { return false; }
        let ty = TypeOf(db,x);
        return IsProp(db,ty) and Equal(db,ty,TypeOf(db,y));
    }
    function RecordEta(db : Int[][], x : Int[], y : Int[]) : Bool {
        let h = Head(x);
        if (Tag(h) != 3) { return false; }
        let d = 16*A(h);
        let n = db[1][d+9];
        if (db[1][d+1] != 6 or RecordCtor(db,n) != A(h)) { return false; }
        let np = db[1][d+6];
        let nf = db[1][d+8];
        let xs = Args(x);
        if (Size(xs) != np+nf or not Equal(db,TypeOf(db,x),TypeOf(db,y))) { return false; }
        mutable i = 0;
        while (i < nf) {
            if (not Equal(db,Nth(xs,np+i),Proj(n,i,y))) { return false; }
            set i += 1;
        }
        return true;
    }
    function Eta(db : Int[][], x : Int[], y : Int[]) : Bool {
        if (Tag(x) == 5) {
            let p = Whnf(db,TypeOf(db,y));
            if (not PiLike(p) or not Equal(db,L(x),L(p))) { return false; }
            let z = Fresh(L(x),x,y);
            return Equal(db,OpenBody(db,x,z),App(y,z));
        }
        if (Tag(y) == 5) { return Eta(db,y,x); }
        if (Tag(x) == 9 or Tag(x) == 10) { return Equal(db,Unpack(db,x),y); }
        if (Tag(y) == 9 or Tag(y) == 10) { return Equal(db,x,Unpack(db,y)); }
        if (RecordEta(db,x,y) or RecordEta(db,y,x)) { return true; }
        if (Tag(x) == 2 or Tag(y) == 2 or PiLike(x) or PiLike(y)) { return false; }
        let t = TypeOf(db,x);
        let h = Head(Whnf(db,t));
        if (Tag(h) != 3) { return false; }
        let c = RecordCtor(db,A(h));
        return c != 0 and db[1][16*c+8] == 0 and Equal(db,t,TypeOf(db,y));
    }
    function SameHead(db : Int[][], h : Int[], k : Int[]) : Bool {
        if (Same(h,k)) { return true; }
        if (Tag(h) != Tag(k) or A(h) != A(k)) { return false; }
        if (Tag(h) == 3) { return ListUEq(db,L(h),L(k)); }
        return Tag(h) == 8 and B(h) == B(k) and Equal(db,L(h),L(k));
    }
    function Congruent(db : Int[][], xs : Int[], ys : Int[]) : Bool {
        mutable a = xs;
        mutable b = ys;
        while (Tag(a) != 0 and Tag(b) != 0) {
            if (not Equal(db,L(a),L(b))) { return false; }
            set a = R(a);
            set b = R(b);
        }
        return Tag(a) == Tag(b);
    }
    function DeltaHeight(db : Int[][], h : Int[]) : Int {
        if (Tag(h) == 3) { return db[1][16*A(h)+5]; }
        return 0;
    }
    function ProofHead(db : Int[][], h : Int[]) : Bool {
        if (Tag(h) != 3) { return false; }
        let k = db[1][16*A(h)+1];
        return k == 1 or k == 4;
    }
    function ComputeEq(db : Int[][], x : Int[], y : Int[], h : Int[], k : Int[]) : Bool {
        if (Tag(h) == 3 and Tag(k) == 3 and (ProofHead(db,h) or ProofHead(db,k))
            and ProofEq(db,x,y)) { return true; }
        let a = DeltaHeight(db,h);
        let b = DeltaHeight(db,k);
        mutable u = Nil();
        mutable v = Nil();
        if (a == 0) { set u = Reduce(db,x); }
        if (b == 0) { set v = Reduce(db,y); }
        if (Tag(u) == 0 and Tag(v) == 0) {
            if (a > 0 and a >= b) { set u = Reduce(db,x); }
            if (b > 0 and b >= a) { set v = Reduce(db,y); }
        }
        if (Tag(u) != 0 and Tag(v) != 0) { return Equal(db,u,v); }
        if (Tag(u) != 0) { return Equal(db,u,y); }
        if (Tag(v) != 0) { return Equal(db,x,v); }
        return ProofEq(db,x,y) or Eta(db,x,y);
    }
    // Congruence without delta reduction is a sufficient condition only.
    function Quick(db : Int[][], a : Int[], b : Int[]) : Bool {
        if (Same(a,b)) { return true; }
        let x = Force(db,a);
        let y = Force(db,b);
        if (Same(x,y)) { return true; }
        if (Tag(x) != Tag(y)) { return false; }
        if (Tag(x) == 4) { return Quick(db,L(x),L(y)) and Quick(db,R(x),R(y)); }
        if (Tag(x) == 3) { return A(x) == A(y) and ListUEq(db,L(x),L(y)); }
        if (Tag(x) == 2) { return UEq(db,L(x),L(y)); }
        if (Tag(x) == 8) { return A(x) == A(y) and B(x) == B(y) and Quick(db,L(x),L(y)); }
        return false;
    }
    // Saturated HMul.hMul: comparing arguments first can unfold unused
    // recursors in instances. Observe the products by ordinary reduction.
    // Only equal canonical magnitudes of the same constructor may succeed.
    function SameProduct(db : Int[][], x : Int[], y : Int[]) : Bool {
        let u = Whnf(db,x);
        let v = Whnf(db,y);
        mutable a = u;
        mutable b = v;
        if (Tag(u) == 4 and Tag(L(u)) == 3
            and (A(L(u)) == db[4][12] or A(L(u)) == db[4][13])) {
            if (Tag(v) != 4 or not Same(L(u),L(v))) { return false; }
            set a = R(u);
            set b = R(v);
        }
        let m = AsNat(db,a);
        if (Tag(m) != 9) { return false; }
        let n = AsNat(db,b);
        return Tag(n) == 9 and ValueOf(m) == ValueOf(n);
    }
    function Equal(db : Int[][], a : Int[], b : Int[]) : Bool {
        if (Same(a,b)) { return true; }
        let x = Force(db,a);
        let y = Force(db,b);
        if (Same(x,y)) { return true; }
        let act = Rule(3,Tag(x),Tag(y));
        if (act == 1) { return UEq(db,L(x),L(y)); }
        if (act == 2) { return false; }
        if (act == 3) { return TextEq(db,A(x),A(y)); }
        if (act == 4) {
            if (not Equal(db,L(x),L(y))) { return false; }
            let z = Fresh(L(x),x,y);
            return Equal(db,OpenBody(db,x,z),OpenBody(db,y,z));
        }
        if (Quick(db,x,y)) { return true; }
        let h = Head(x);
        let k = Head(y);
        if (SameHead(db,h,k)) {
            let xs = Args(x);
            let ys = Args(y);
            if (Tag(h) == 3 and A(h) == db[4][14] and Size(xs) == 6 and Size(ys) == 6
                and SameProduct(db,x,y)) { return true; }
            if (Tag(h) == 3 and db[1][16*A(h)+1] == 7
                and (Tag(Reduce(db,x)) != 0 or Tag(Reduce(db,y)) != 0)) {
                return ComputeEq(db,x,y,h,k) or Congruent(db,xs,ys);
            }
            if (Congruent(db,xs,ys)) { return true; }
        }
        return ComputeEq(db,x,y,h,k);
    }
}
