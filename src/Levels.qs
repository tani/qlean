namespace QLean {
    function ZeroU() : Int[] { return Leaf(14,0); }
    function SuccU(u : Int[]) : Int[] { return Pair(16,u,Nil()); }
    function Positive(u : Int[]) : Bool {
        if (Tag(u) == 17) { return Positive(L(u)) or Positive(R(u)); }
        if (Tag(u) == 18) { return Positive(R(u)); }
        return Tag(u) == 16;
    }
    function Join(t : Int, x : Int[], y : Int[]) : Int[] {
        if (Tag(x) == 14 or Same(x,y)) { return y; }
        if (Tag(y) == 14) {
            if (t == 18) { return y; }
            return x;
        }
        if (t == 18 and not Positive(y)) { return Pair(18,x,y); }
        return Pair(17,x,y);
    }
    function Subst(db : Int[][], g : Int[], i : Int) : Int[] {
        if (i == 0) { return ZeroU(); }
        let k = db[2][3*i];
        let a = db[2][3*i+1];
        if (k == 15) {
            let root = RootOf(g);
            let p = A(root);
            mutable j = 0;
            while (j < db[3][p]) {
                if (db[3][p+1+j] == a) { return Nth(L(root),j); }
                set j += 1;
            }
            fail "unbound universe";
        }
        let x = Subst(db,g,a);
        if (k == 16) { return SuccU(x); }
        return Join(k,x,Subst(db,g,db[2][3*i+2]));
    }
    function Levels(db : Int[][], g : Int[], p : Int) : Int[] {
        mutable xs = Nil();
        mutable j = db[3][p];
        while (j > 0) {
            set xs = Cons(Subst(db,g,db[3][p+j]),xs);
            set j -= 1;
        }
        return xs;
    }
    // Within each zero/nonzero region a level is max(c, u_i + d_i, ...).
    // Column -1 gives the minimum, other columns the individual offsets.
    function Column(u : Int[], mask : Int, col : Int) : Int {
        let k = Tag(u);
        if (k == 14) {
            if (col < 0) { return 0; }
            return -1;
        }
        if (k == 15) {
            if (col < 0) { return (mask >>> A(u)) &&& 1; }
            if (col == A(u)) { return 0; }
            return -1;
        }
        let a = Column(L(u),mask,col);
        if (k == 16) {
            if (a < 0) { return -1; }
            return a+1;
        }
        if (k == 18 and Column(R(u),mask,-1) == 0) {
            if (col < 0) { return 0; }
            return -1;
        }
        return MaxI(a,Column(R(u),mask,col));
    }
    function UEq(db : Int[][], x : Int[], y : Int[]) : Bool {
        if (Same(x,y)) { return true; }
        let n = db[5][1];
        if (n > 16) { fail "universe comparison budget"; }
        mutable mask = 0;
        while (mask < (1 <<< n)) {
            if (Column(x,mask,-1) != Column(y,mask,-1)) { return false; }
            mutable j = 0;
            while (j < n) {
                if (((mask >>> j) &&& 1) == 1 and Column(x,mask,j) != Column(y,mask,j)) {
                    return false;
                }
                set j += 1;
            }
            set mask += 1;
        }
        return true;
    }
    function ListUEq(db : Int[][], xs : Int[], ys : Int[]) : Bool {
        if (Same(xs,ys)) { return true; }
        if (Tag(xs) == 0 or Tag(ys) == 0) { return false; }
        return UEq(db,L(xs),L(ys)) and ListUEq(db,R(xs),R(ys));
    }
}
