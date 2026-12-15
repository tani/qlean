namespace QLean {
    // A clean oracle for the complete finite test set of one level identity.
    // The static outer arrays contain baseline, then one hot probe per variable.
    operation EveryPoint(programs : Int[][], left : Int[][], right : Int[][],
                         n : Int, flags : Qubit[]) : Unit is Adj {
        for h in 0..n {
            let p = programs[h];
            use wire = Qubit[2+n+Length(p)/3];
            for m in 0..(1 <<< n)-1 {
                if h == 0 or ((m >>> (h-1)) &&& 1) == 1 {
                    let shift = h == 0 ? 0 | h-1;
                    let low = (1 <<< shift) - 1;
                    let compressed = (m &&& low) + ((m >>> h) <<< shift);
                    let i = h == 0 ? m | (1 <<< n) + ((h-1) <<< (n-1)) + compressed;
                    within {
                        for j in 0..n-1 {
                            if ((m >>> j) &&& 1) == 1 { X(wire[2+j]); }
                        }
                    } apply {
                        X(flags[i]);
                        Disagree(p,n,left[h],right[h],wire,flags[i]);
                    }
                }
            }
        }
    }
    // One phase kickback from the AND of all flags. Undo the full
    // computation before interference. No intermediate measurement.
    operation LevelIdentity(programs : Int[][], left : Int[][], right : Int[][],
                            n : Int) : Result {
        let size = n == 0 ? 1 | (1 <<< n) + (n <<< (n-1));
        use flags = Qubit[size];
        use probe = Qubit();
        H(probe);
        within {
            EveryPoint(programs,left,right,n,flags);
        } apply {
            Controlled Z(flags,probe);
        }
        H(probe);
        let r = M(probe);
        Reset(probe);
        return r;
    }
}
