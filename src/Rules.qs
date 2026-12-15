namespace QLean {
    // Reference decoder for classical differential testing.
    function Rule(page : Int, a : Int, b : Int) : Int {
        if (page == 0) {
            if (a >= 5 and a <= 7) { return a+4; }
            if (a >= 8) { return a-3; }
            return a;
        }
        if (page == 1) {
            if (a == 19) { return 1; }
            if (a == 4 and b == 5) { return 3; }
            if (a == 4) { return 2; }
        }
        if (page == 2) {
            if (a == 8) { return 1; }
            if (a != 3) { return 0; }
            if (b == 2) { return 2; }
            if (b == 7) { return 3; }
            if (b == 10 or b == 11) { return b-6; }
        }
        if (page == 3) {
            if (a == 2 and b == 2) { return 1; }
            if (a == 9 and b == 9) { return 2; }
            if (a == 10 and b == 10) { return 3; }
            if ((a == 5 and b == 5) or ((a == 6 or a == 21) and (b == 6 or b == 21))) { return 4; }
        }
        if (page == 4) {
            if (a == 7 and b == 1) { return 4; }
            if (a == 4 and b == 0) { return 3; }
            if ((a == 2 or a == 3) and b == 0) { return 1; }
        }
        if (page == 5) {
            if (a == 19 or a == 20) { return a-18; }
            if (a == 21) { return 7; }
            if (a >= 2 and a <= 6) { return a+1; }
            if (a >= 8 and a <= 10) { return a; }
        }
        return 0;
    }
}
