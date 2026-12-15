namespace QLean {
    // Mandatory type conversions. Flexible heads retain the usual reduction
    // strategy. Rigid types cannot change their outer symbol by unfolding.
    function Rigid(db : Int[][], h : Int[]) : Bool {
        if (Tag(h) == 2 or PiLike(h) or Tag(h) == 20) { return true; }
        if (Tag(h) != 3) { return false; }
        let k = db[1][16*A(h)+1];
        return k == 1 or k == 3 or k == 4 or k == 5 or k == 6 or k == 8 or k == 9;
    }
    function Symbol(h : Int[]) : Int {
        if (Tag(h) == 3 or Tag(h) == 20) { return A(h); }
        return 0;
    }
    // Reference semantics. The hybrid build links this call directly to
    // CompareHeads, which also performs the 21 -> 6 normalization.
    function HeadMatch(t : Int, a : Int, n : Int, u : Int, b : Int, m : Int) : Bool {
        let pi = (t == 6 or t == 21) and (u == 6 or u == 21);
        return (t == u or pi) and a == b and n == m;
    }
    function ConvertType(db : Int[][], s : Int[], t : Int[]) : Bool {
        let x = Force(db,s);
        let y = Force(db,t);
        let h = Head(x);
        let k = Head(y);
        if (not Rigid(db,h) or not Rigid(db,k)) { return Equal(db,x,y); }
        let xs = Args(x);
        let ys = Args(y);
        if (not HeadMatch(Tag(h),Symbol(h),Size(xs),Tag(k),Symbol(k),Size(ys))) {
            return false;
        }
        if (PiLike(h)) {
            if (not Equal(db,L(h),L(k))) { return false; }
            let z = Fresh(L(h),h,k);
            return ConvertType(db,OpenBody(db,h,z),OpenBody(db,k,z));
        }
        if (Tag(h) == 2) { return UEq(db,L(h),L(k)); }
        if (Tag(h) == 3 and not ListUEq(db,L(h),L(k))) { return false; }
        if (Tag(h) == 20 and not Same(L(h),L(k))) { return false; }
        return Congruent(db,xs,ys);
    }
}
