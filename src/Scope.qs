namespace QLean {
    // Gate-level model for small graphs. The large-graph simulator packs
    // equal, OR and XOR into the 32-bit gates generated from ALU.qs.
    operation OrInto(a : Qubit, b : Qubit, dst : Qubit) : Unit is Adj {
        CNOT(a,dst);
        CNOT(b,dst);
        CCNOT(a,b,dst);
    }

    operation WriteFree(e : Int[], w : Int, nodes : Qubit[]) : Unit is Adj {
        for i in 0..Length(e)/5-1 {
            let tag = e[5*i];
            let x = e[5*i+1];
            let y = e[5*i+2];
            let z = e[5*i+3];
            let off = i*w;
            if tag == 1 {
                X(nodes[off+x]);
            } elif tag >= 4 and tag <= 8 {
                for j in 0..w-1 {
                    let dst = nodes[off+j];
                    if tag == 8 {
                        CNOT(nodes[z*w+j],dst);
                    } elif tag == 4 {
                        if x == y { CNOT(nodes[x*w+j],dst); }
                        else { OrInto(nodes[x*w+j],nodes[y*w+j],dst); }
                    } elif tag == 7 {
                        use tmp = Qubit();
                        within {
                            if x == y { CNOT(nodes[x*w+j],tmp); }
                            else { OrInto(nodes[x*w+j],nodes[y*w+j],tmp); }
                        } apply {
                            if j+1 == w { CNOT(tmp,dst); }
                            else { OrInto(tmp,nodes[z*w+j+1],dst); }
                        }
                    } elif j+1 == w {
                        CNOT(nodes[x*w+j],dst);
                    } else {
                        OrInto(nodes[x*w+j],nodes[y*w+j+1],dst);
                    }
                }
            }
        }
    }

    operation Closed(e : Int[], roots : Int[], w : Int) : Bool {
        use nodes = Qubit[w*(Length(e)/5)];
        use prefix = Qubit[1+w*Length(roots)];
        use bit = Qubit();
        within {
            WriteFree(e,w,nodes);
            for i in 0..Length(roots)-1 {
                for j in 0..w-1 {
                    let k = i*w+j;
                    OrInto(prefix[k],nodes[roots[i]*w+j],prefix[k+1]);
                }
            }
        } apply {
            X(bit);
            CNOT(prefix[Length(prefix)-1],bit);
        }
        let res = M(bit);
        Reset(bit);
        return res == One;
    }
}
