namespace QLean {
    // Least significant limb first, radix 10^9. Nil is never a numeral.
    function Num(z : BigInt) : Int[] {
        if (z < 1000000000L) { return Leaf(9,Narrow(z)); }
        return Node(9,Narrow(z % 1000000000L),0,Num(z / 1000000000L),Nil(),Nil());
    }
    function ReadNum(db : Int[][], p : Int) : Int[] {
        mutable i = db[3][p];
        mutable z = 0L;
        while (i > 0) {
            set z = z * 1000000000L + Wide(db[3][p+i]);
            set i -= 1;
        }
        return Num(z);
    }
    function ValueOf(v : Int[]) : BigInt {
        if (Tag(v) == 0) { return 0L; }
        return Wide(A(v)) + 1000000000L * ValueOf(L(v));
    }
    function Unpack(db : Int[][], x : Int[]) : Int[] {
        if (Tag(x) == 9) {
            let z = ValueOf(x);
            if (z == 0L) { return Builtin(db,1); }
            return App(Builtin(db,2),Num(z-1L));
        }
        let ch = Builtin(db,4);
        let us = Cons(ZeroU(),Nil());
        let cons = App(Global(db,db[4][7],us),ch);
        mutable xs = App(Global(db,db[4][6],us),ch);
        let p = A(x);
        mutable i = db[3][p];
        while (i > 0) {
            let c = App(Builtin(db,5),Num(Wide(db[3][p+i])));
            set xs = App(App(cons,c),xs);
            set i -= 1;
        }
        return App(Builtin(db,8),xs);
    }
    function TextEq(db : Int[][], p : Int, q : Int) : Bool {
        if (db[3][p] != db[3][q]) { return false; }
        mutable i = db[3][p];
        while (i > 0) {
            if (db[3][p+i] != db[3][q+i]) { return false; }
            set i -= 1;
        }
        return true;
    }
    function Calc(db : Int[][], op : Int, x : BigInt, y : BigInt) : Int[] {
        if (op == 1) { return Num(x+y); }
        if (op == 2) {
            if (x < y) { return Num(0L); }
            return Num(x-y);
        }
        if (op == 3) { return Num(x*y); }
        if (op == 4) {
            if (y == 0L) { return Num(0L); }
            return Num(x/y);
        }
        if (op == 5) {
            if (y == 0L) { return Num(x); }
            return Num(x%y);
        }
        if (op == 6) {
            mutable a = x;
            mutable b = y;
            while (b != 0L) {
                let r = a%b;
                set a = b;
                set b = r;
            }
            return Num(a);
        }
        if (op >= 7 and op <= 9 and y > 1000000L) { fail "numeric budget"; }
        if (op == 7) { return Num(Pow(x,Narrow(y))); }
        if (op == 8) { return Num(x <<< Narrow(y)); }
        if (op == 9) { return Num(x >>> Narrow(y)); }
        if (op == 10) { return Num(x &&& y); }
        if (op == 11) { return Num(x ||| y); }
        if (op == 12) { return Num(x ^^^ y); }
        if ((op == 13 and x == y) or (op == 14 and x <= y)) { return Builtin(db,10); }
        return Builtin(db,9);
    }
}
