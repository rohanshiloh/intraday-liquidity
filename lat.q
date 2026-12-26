/ lat.q - how long a payment takes. Run: q lat.q   (writes lat.json, which the paper reads)
system"l desk.q";
tm:{[f;x] a:.z.n; f x; "j"$.z.n-a};                                            / one call, in nanoseconds
pct:{[p;x] asc[x] -1+ceiling p*count x};                                       / nearest rank
D:.dk.day`crash; .dk.run`crash;                                                / warm up
go:{[D] .dk.reset[]; {[r] n:.liq.re; x:tm[.dk.on;r]; (x;.liq.re>n)} each D};   / time, and whether it forced a re-sort
L:raze go each 20#enlist D; ns:L[;0]; re:L[;1]; pq:.5 .9 .99 .999;
R:`all`inorder`late`n`nlate`version!(pct[pq;ns],max ns;pct[pq;ns where not re],max ns where not re;pct[pq;ns where re],max ns where re;count ns;sum re;.z.K);
`:lat.json 0: enlist .j.j R;
-1 "ns per payment, p50 p90 p99 p99.9 max";
-1 "  all      ",-3!R`all; -1 "  in order ",-3!R`inorder; -1 "  late     ",-3!R`late;
exit 0
