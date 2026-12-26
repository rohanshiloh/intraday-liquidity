/ mon.q - the desk's console: room, alerts, what is overdue, what a cap would have done, the plan, and live = batch.
/ usage: q mon.q      (TP 5060, RDB 5061, RTE 5062)
rte:hopen`::5062;
room:{rte".dk.head[]"}                                                         / every account, now
alerts:{rte".dk.A"}                                                            / this session's alerts
due:{rte".dk.due[]"}                                                           / expected by now, not seen
cap:{[a;c] rte(`.dk.cap;a;c)}                                                  / cap[`LYNX;4e7]: no cap, then each cap, on today so far
plan:{[a;tr] rte({.liq.plan[.dk.seen[];x;y;.liq.AN]};a;tr)}                    / plan[`FEDW;.7]: the contingency actions, had they started
pays:{[n] rte({(neg x) sublist .dk.seen[]};n)}                                 / the last n payments, in settlement order
same:{[] system"l desk.q"; s:rte"(.rt.run;.rt.n;(.liq.bal;.liq.low;.dk.A))";    / the live session, against the same day run offline
  m:`$first "." vs string s 0; n:count .dk.day m;
  if[n<>s 1; :"the ",string[m]," day is still playing: ",string[s 1]," of ",string n];
  b:.dk.run m; $[all b~'s 2;"live = batch: ",string[n]," payments, every balance, low point and alert (",string[count .dk.A],")";
    "live and batch differ in: ",", " sv ("balances";"low points";"alerts") where not b~'s 2]}
-1 "mon: room[]  alerts[]  due[]  cap[`LYNX;4e7]  plan[`FEDW;.7]  pays 10  same[]";
