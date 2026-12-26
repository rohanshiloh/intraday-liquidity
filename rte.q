/ rte.q - the engine, live: subscribes to payments, keeps every balance and low point, publishes them as `liq and `alert.
/ On start it replays the tickerplant log first, without publishing, so a restart rebuilds the state where it stopped.
/ usage: q rte.q :5060 -p 5062
system"l desk.q"; system"l met.q";                                              / the desk, and its /metrics page
.dk.reset[]; .rt.run:`; .rt.n:0; .rt.pub:0b;
.rt.h:hopen`$":",first .z.x;
.rt.send:{[t;x] neg[.rt.h](".u.upd";t;x)};
.rt.one:{[r] if[not .rt.run~r`run; .dk.reset[]; `.rt.run set r`run; `.rt.n set 0];   / a new session starts clean
  A:.dk.on `d`t`acct`cp`typ`amt`dl`ref!(.liq.TD;r`t;r`sym;r`cp;r`typ;r`amt;r`dl;r`ref); `.rt.n set 1+.rt.n;
  if[.rt.pub; a:r`sym; b:.liq.bal a; .rt.send[`liq;(a;.rt.run;r`t;b;.liq.low a;b+.dk.av a)];
    {[x] .rt.send[`alert;(x`acct;.rt.run;x`t;x`kind;x`bal;x`lim)]} each A];
  if[.rt.pub&count A; {[x] -1 "  " sv (string x`t;string x`acct;string x`kind;string "j"$x`bal)} each A];}
.rt.tab:{[x] $[98=type x;x;0>type first x;enlist .rt.cols!x;flip .rt.cols!x]}   / live: a table; from the log: lists
upd:{[t;x] if[t=`pay; .rt.one each .rt.tab x];}
.rt.start:{[] s:.rt.h"(.u.sub[`pay;`];.u.i;.u.L)"; .rt.cols:cols last s 0;
  if[not null s 2; -11!(s 1;s 2)]; `.rt.pub set 1b;
  -1 "rte: replayed ",string[.rt.n]," payments of the last session from the log; live from here";}
.rt.start[];
