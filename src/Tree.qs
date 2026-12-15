namespace QLean {
    // Portable flat encoding of a ternary tree. The empty array is Nil.
    // The native backend interns exactly these tuples, including both payloads.
    function Nil() : Int[] { return []; }
    function Node(k : Int, a : Int, b : Int, x : Int[], y : Int[], z : Int[]) : Int[] {
        return [k, a, b, Length(x), Length(y)] + x + y + z;
    }
    function Tag(v : Int[]) : Int {
        if Length(v) == 0 { return 0; }
        return v[0];
    }
    function A(v : Int[]) : Int { return v[1]; }
    function B(v : Int[]) : Int { return v[2]; }
    function L(v : Int[]) : Int[] { return v[5..4+v[3]]; }
    function R(v : Int[]) : Int[] { return v[5+v[3]..4+v[3]+v[4]]; }
    function D(v : Int[]) : Int[] { return v[5+v[3]+v[4]...]; }
    function Same(x : Int[], y : Int[]) : Bool {
        if Length(x) != Length(y) { return false; }
        for i in 0..Length(x)-1 { if x[i] != y[i] { return false; } }
        return true;
    }
    function Wide(n : Int) : BigInt { return Std.Convert.IntAsBigInt(n); }
    function Narrow(n : BigInt) : Int { return Std.Convert.BigIntAsInt(n); }
    function Pow(x : BigInt, y : Int) : BigInt { return x ^ y; }
}
