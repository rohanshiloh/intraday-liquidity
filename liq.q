/ liq.q - intraday liquidity: the running balance of every account, and the low point of its day, in q.
/ VaR was a quantile of a day's P&L, xVA an expectation over a trade's life, pre-trade risk a yes or no per order, and
/ Path a distribution over orderings. Cash is where they all settle: a sum in time order, and its minimum.
/ Needs var.q (the generator and the quantile, from var-agg) beside it. All flows, balances and limits are synthetic.
system"l var.q";

/ ======================= accounts, sources, counterparties =======================
.liq.H:3600000;                                                                / an hour, in ms; times are Toronto's
.liq.AC:`LYNX`FEDW`EURN`GBPN; .liq.NA:4;                                       / CAD and USD direct; EUR and GBP through nostros
.liq.OP:25200000 28800000 9000000 3600000;                                     / the busy hours open: 07:00 08:00 02:30 01:00
.liq.CL:64800000 66600000 43200000 46800000;                                   / and close:           18:00 18:30 12:00 13:00
.liq.MED:1.2e6 1.5e6 8e5 5e5;                                                  / median payment
.liq.SRC:`res`coll`hc`com`unc!(7e7 6e7 2e7 1.2e7;                              / reserves, or the nostro's opening balance
  1.2e8 1e8 0 0; .05 .04 0 0;                                                  / collateral pledged, and its haircut
  0 4e7 6e7 4e7; 0 2e7 4e7 2.5e7);                                             / lines: committed, uncommitted
.liq.CP:`ACME`BOREAL`CORVO`DELTA`ESTER`FJORD`GALEN`HALDE`IONIC`JUNO`KESTREL`LUMEN;   / the first three are the xVA paper's
.liq.D:250; .liq.N:200; .liq.TD:249;                                           / days; payments per account per day; today
/ the timed obligations, every day: CLS pay-ins and margin calls with deadlines, then what CLS pays out at 06:00
.liq.TM:([] acct:(raze 3#'.liq.AC),`LYNX`FEDW`LYNX`FEDW`EURN`GBPN; typ:(12#`cls),(2#`marg),4#`cls;
  cp:(12#`CLS),(2#`CCP),4#`CLS; hr:(12#2 3 4f),10.5 9 6 6 6 6;
  am:-15e6 -10e6 -5e6 -20e6 -15e6 -10e6 -10e6 -8e6 -6e6 -6e6 -4e6 -3e6 -8e6 -15e6 30e6 45e6 24e6 13e6);

/ ======================= the payment stream =======================
/ one row per payment: day, time, account, counterparty, type, signed amount (out is negative), deadline if any, reference
/ fund: treasury squares each account a quarter-hour after its close, so every day ends flat
.liq.fund:{[p] p:select from p where typ<>`fund; n:0!select amt:neg sum amt by d,acct from p;
  f:select d,t:"t"$900000+.liq.CL .liq.AC?acct,acct,cp:`TSY,typ:`fund,amt,dl:0Nt,ref:1000000+(.liq.NA*d)+.liq.AC?acct from n;
  `d`t`ref xasc p,f}
/ gen: lognormal amounts, half out and half in; outflows lean early in the day, inflows late
.liq.gen:{[] M:.liq.D*.liq.NA*.liq.N; i:til M; U:M cut .var.u[29;4*M]; Z:.var.z[31;M];
  a:(i div .liq.N) mod .liq.NA; o:U[0]<.5; v:?[o;U 1;1-U 1]; w:.5*v+v*v; w:?[o;w;1-w];
  X:([] d:i div .liq.NA*.liq.N; t:"t"$.liq.OP[a]+floor w*.liq.CL[a]-.liq.OP a; acct:.liq.AC a; cp:.liq.CP floor 12*U[3]*U 3;
    typ:`cust`corr`fin`repo sum U[2]>=/:.45 .65 .9; amt:?[o;-1f;1f]*floor .5+.liq.MED[a]*exp Z; dl:M#0Nt; ref:i);
  K:count .liq.TM; n:.liq.D*K; T:.liq.TM n#til K; V:n cut .var.u[37;2*n]; dd:"j"$.liq.H*T`hr;
  s:dd+?[V[1]<.004;floor 1800000*V 0;neg floor .liq.H*V 0];                    / released within the hour before; a few late
  Y:([] d:(til n) div K; t:"t"$s; acct:T`acct; cp:T`cp; typ:T`typ; amt:"f"$floor .5+T[`am]*exp .25*.var.z[41;n];
    dl:?[T[`am]<0;"t"$dd;0Nt]; ref:M+til n);
  .liq.fund X,Y}
.liq.P:.liq.gen[]; .liq.TP:select from .liq.P where d=.liq.TD;                  / every day; today

/ ======================= the running balance and its low point =======================
.liq.use:{[p] select peak:0|neg min sums amt,surplus:0|max sums amt,at:{[t;s] t s?min s}[t;sums amt] by d,acct from p}
.liq.U:.liq.use .liq.P;
.liq.avail:{[s] s[`unc]+s[`com]+s[`res]+s[`coll]*1-s`hc}                       / what the account can draw on at the open
.liq.ix:{[k;c] (k ([] acct:.liq.AC)) c}                                        / a column of a table keyed on acct, in account order

/ ======================= the BCBS 248 tools =======================
.liq.month:{[u] select top3:3#desc peak,av:avg peak by acct from u where d>.liq.TD-21}   / the three largest, and the average
.liq.day:{[p] select sent:neg sum amt*amt<0,recd:sum amt*amt>0,timed:sum abs amt*not null dl,
  onbehalf:neg sum amt*(amt<0)&typ=`corr by acct from p where typ<>`fund}       / total payments, timed, for correspondents
.liq.thru:{[p;a;cs] x:select d,t,w:neg amt from p where acct=a,amt<0,typ<>`fund;
  {[x;c] avg value exec (sum w*t<=c)%sum w by d from x}[x] each cs}            / share of the day's value sent by each time
.liq.cust:{[p;a] select peak:0|neg min sums amt by cp from p where acct=a,typ=`corr}   / credit extended to customer banks
.liq.eff:{[p] u:select pk:sum peak by acct from .liq.use p;
  s:select sent:neg sum amt by acct from p where amt<0,typ<>`fund; select acct,eff:pk%sent from 0!u lj s}   / peak usage as a share of value sent
.liq.exc:{[p] select from p where not null dl,t>dl}                            / timed obligations settled late

/ ======================= who causes the peak =======================
/ who: net flow up to the low point, by any column g. The parts add to the peak exactly, as part I's Euler allocation does
.liq.who:{[p;a;g] x:select from p where acct=a,typ<>`fund; s:sums x`amt; k:$[0>min s;1+s?min s;0];
  ?[k#x;();(enlist g)!enlist g;(enlist`part)!enlist(neg;(sum;`amt))]}
/ worst: the same by type, averaged over the account's n worst days, because one day's split is one day's accident
.liq.worst:{[a;n] w:n#`peak xdesc select d,peak from .liq.U where acct=a;
  x:raze {[a;j] 0!.liq.who[select from .liq.P where d=j;a;`typ]}[a] each w`d; select part:(sum part)%n by typ from x}

/ ======================= forecast against actual =======================
.liq.B:1800000; .liq.NB:48;                                                    / half-hour buckets
.liq.fil:{[k;s] sums @[.liq.NB#0f;k;:;s]}                                      / net flow by bucket to a full day's balance
.liq.grid:{[p] b:0!select s:sum amt by d,acct,k:("j"$t) div .liq.B from p; 0!select g:.liq.fil[k;s] by d,acct from b}
.liq.G:.liq.grid .liq.P;
.liq.curve:{[w] select g:(sum g)%count g by acct from .liq.G where d within (.liq.TD-w;.liq.TD-1)}   / the average day
.liq.mpk:{[w] select mp:avg 0|neg min each g by acct from .liq.G where d within (.liq.TD-w;.liq.TD-1)}   / the average low point
/ what the desk knew this morning: the interbank and timed payments, some mistimed, misquoted, unknown or never to come
.liq.expect:{[] k:select from .liq.TP where typ in `fin`repo`cls`marg; n:count k; U:n cut .var.u[43;2*n]; q:U 0; h:U 1;
  te:?[q<.2;"t"$0|("j"$k`t)+floor 4*.liq.H*h-.5;k`t]; ea:?[(q>=.2)&q<.3;"f"$floor .5+k[`amt]*1+.2*h-.5;k`amt];
  E:([] ref:k`ref; acct:k`acct; te:te; ea:ea);
  (k;(E where not (q>=.3)&q<.33),update ref:ref+2000000 from (E where (q>=.33)&q<.36))}
.liq.KE:.liq.expect[]; .liq.KA:.liq.KE 0; .liq.EX:.liq.KE 1;                   / known payments: actual, expected
/ actual minus expected at time c: timing + amount + missing + unexpected, exactly, at every c
.liq.explain:{[c] x:.liq.KA lj `ref xkey select ref,te,ea from .liq.EX;
  a:select tot:sum amt*t<=c,timing:sum 0^ea*(t<=c)-te<=c,amount:sum (t<=c)*0^amt-ea,unexpected:sum amt*(t<=c)&null te by acct from x;
  e:select ex:sum ea*te<=c by acct from .liq.EX;
  m:select missing:neg sum ea*te<=c by acct from .liq.EX where not ref in .liq.KA`ref;
  r:update ex:0^ex,missing:0^missing from (a lj e) lj m;
  `acct xkey select acct,total:tot-ex,timing,amount,missing,unexpected from 0!r}

/ at time c: headroom now, the expected items still unsettled, those already overdue, and headroom if we pay all and receive none
.liq.ahead:{[c] b:select bal:sum amt by acct from .liq.TP where t<=c;
  u:select from .liq.EX where not ref in (exec ref from .liq.KA where t<=c);
  o:select due:neg sum ea*ea<0,owed:sum ea*ea>0,overdue:sum abs ea*te<=c by acct from u;
  r:([] acct:.liq.AC; head:(.liq.avail .liq.SRC)+0^.liq.ix[b;`bal]),'0^o ([] acct:.liq.AC);
  `acct xkey update worst:head-due from r}

/ ======================= matching when references break =======================
/ one: match one payment to the unused expected item nearest in time, within tol of its amount and win ms. State: unused, matches
.liq.one:{[tol;win;s;r] u:s 0; E:.liq.EX; dt:abs ("j"$E`te)-"j"$r`t;
  j:where u&(E[`acct]=r`acct)&((tol*abs r`amt)>=abs E[`ea]-r`amt)&win>=dt;
  $[count j;[k:j first iasc dt j;(@[u;k;:;0b];(s 1),k)];(u;(s 1),0N)]}
/ recon: exact amounts first, then the rest within tol and win. Each expected item is used once
.liq.recon:{[tol;win] A:.liq.KA; s:.liq.one[0f;0W]/[((count .liq.EX)#1b;`long$());A]; m:s 1; i:where null m;
  z:.liq.one[tol;win]/[(s 0;`long$());A i]; m[i]:z 1; `exact`match`open!(count[m]-count i;m;where z 0)}
.liq.right:{[r] m:r`match; b:not null m; (sum b&(.liq.EX[`ref] m)=.liq.KA`ref;sum b)}   / how many are right, of how many made

/ ======================= early warning: a band for every half-hour =======================
.liq.bd:{[a;g] (asc each flip g)[;-1+.var.m[1-a;count g]]}                     / the a-quantile of each bucket over the days
.liq.band:{[a] select b:.liq.bd[a;g] by acct from .liq.G where d<.liq.TD}
.liq.fires:{[a] select f:avg any each g<\:.liq.bd[a;g] by acct from .liq.G where d<.liq.TD}   / days that touch it at least once

/ ======================= the queue: release now, or wait =======================
/ state: balance, low point, waiting rows, release times. Timed payments always go. Others go if the balance stays above -cap.
/ sk 1b passes over a payment that doesn't fit and tries the next; 0b waits behind it (first in, first out)
.liq.qs:{[cap;sk;w;f;t;s;i] b:s 0; l:s 1; k:s 2; r:s 3;
  $[(w[i]>0)|f i;[b+:w i; l:l&b];k:k,i];
  if[count k;
    c:$[sk;{[cap;b;x] $[(b+x)>=neg cap;b+x;b]}[cap]\[b;w k];b+sums w k];       / the balance after each waiting payment
    g:$[sk;c<-1_b,c;mins c>=neg cap];                                          / which of them went
    if[any g; b:last c where g; r[k where g]:t i; k:k where not g; l:l&b]];
  (b;l;k;r)}
.liq.queue:{[p;a;sk;cap] p:select from p where acct=a,typ<>`fund; w:p`amt; t:"j"$p`t;
  s:.liq.qs[cap;sk;w;not null p`dl;t]/[(0f;0f;`long$();t);til count w];
  r:s 3; r[s 2]:.liq.CL .liq.AC?a; l:(s 1)&(s 0)+sum w s 2;                    / whatever still waits goes at the close
  o:where (w<0)&null p`dl; v:neg w o; y:(r-t) o;
  `cap`peak`delay`held`left!(cap;neg l;(v wsum y)%60000*sum v;"j"$sum y>0;count s 2)}   / delay: value-weighted minutes
/ gridlock: the largest first-in-first-out set that settles at once. Any bank left short drops its last payment; repeat
.liq.lock:{[bal;f;t;w] n:{[bal;f;t;w;a] @[@[bal;f;-;w*a];t;+;w*a]}[bal;f;t;w];
  a:{[n;f;a] s:where 0>n a; $[count s;@[a;{[f;a;j] last where a&f=j}[f;a] each s;:;0b];a]}[n;f]/[(count w)#1b]; (a;n a)}

/ the timing game: two banks owe each other one payment, each sent in the morning or the afternoon. Cost to me: my choice x theirs
.liq.coll:{[c;w] (c,2*c;w,c+w)}                                                / collateral costs c for each half-day it is tied up; waiting costs w
.liq.fee:{[f;w] (0,f;w,w)}                                                     / a fee f on an overdraft at midday; waiting costs w
.liq.nash:{[g] b:g=\:min g; `morning`afternoon where (b 0;b 1)@'0 1}           / symmetric equilibria: my best answer to a choice is that choice

/ ======================= stress, and the buffer =======================
.liq.SC:`base`own`cpty`cust`mkt;                                               / the four BCBS 248 scenarios, after the base
.liq.hold:{[p;k;h] c:"t"$.liq.CL .liq.AC?p`acct; update t:?[k;c&t+h;t] from p}   / rows k arrive h ms later, or at the close
.liq.stress:{[n] .liq.sq[.liq.P;.liq.SRC;n]}                                    / one scenario, or several at once
.liq.sq:{[p;s;n] n:(),n; i:p[`amt]>0;                                          / the same, for any stream p and sources s
  if[`own in n; p:.liq.hold[p;i&p[`typ] in `fin`repo;2*.liq.H]; s[`unc]:0f*s`unc];   / banks pay us late and pull their lines
  if[`cpty in n; p:.liq.hold[p;i&p[`cp]=`ACME;24*.liq.H]];                        / the largest counterparty pays at the close
  if[`cust in n; p:.liq.hold[p;i&p[`typ]=`corr;3*.liq.H]];                        / customer banks' receipts dry up
  if[`mkt in n; p:update amt:amt*1+2*typ=`marg from p; s[`hc]:s[`hc]+.15*s[`coll]>0];   / margin triples, haircuts rise
  (.liq.fund p;s)}
/ the buffer is the VaR paper's quantile, taken over days of peaks: the third worst of 250
.liq.buf:{[n] x:.liq.stress n; u:.liq.use x 0; v:.liq.AC!.liq.avail x 1;
  r:0!select buf:.var.var[.99;neg peak],md:(asc peak) 124,today:last peak by acct from u;
  `acct xkey update room:av-buf from update av:v acct from r}

.liq.PR:(`own`cpty;`own`cust;`own`mkt;`cpty`cust;`cpty`mkt;`cust`mkt;`own`cpty`cust`mkt);   / two at once, then all four

/ how sure is the buffer? Draw 250 days from the 250, with replacement, R times, and take the quantile of each draw
.liq.pks:{exec peak from .liq.U where acct=x} each .liq.AC;                    / a year of peaks per account
.liq.boot:{[a;R] J:floor .liq.D*.liq.D cut .var.u[59;R*.liq.D]; {[a;J;x] {[a;x;j] .var.var[a;neg x j]}[a;x] each J}[a;J] each .liq.pks}

/ ======================= funding: which account gets the next million =======================
/ cash placed in an account costs CO bp a year; a peak above it is drawn on a line at LN bp. Rates and FX are assumptions
.liq.FX:1 1.4 1.6 1.85; .liq.CO:20 35 60 50f; .liq.LN:150 200 300 250f;        / to CAD; cost of cash; cost of a line
.liq.X:.liq.FX*{exec peak from .liq.U where acct=x} each .liq.AC;              / a year of peaks per account, in CAD
.liq.cost:{[F] (sum (.liq.CO*F)+.liq.LN*avg each 0|.liq.X-F)%1e4*252}          / expected cost of a day, in CAD
/ alloc: the next st goes where it saves most, LN times the chance it is used less CO, until the budget b or the gain runs out
.liq.alloc:{[b;st] {[st;F] g:(.liq.LN*avg each .liq.X>F)-.liq.CO; $[0<max g;@[F;g?max g;+;st];F]}[st]/["j"$b%st;4#0f]}

/ ======================= Path: the same payments, dealt in another order =======================
.liq.shuf:{[R;a] p:select from .liq.TP where acct=a,typ<>`fund; i:where p[`typ] in `cust`corr`fin`repo; n:count i;
  {[w;i;u] 0|neg min sums @[w;i;:;w[i] iasc u]}[p`amt;i] each n cut .var.u[47;R*n]}

/ ======================= Day and Order: the crash becomes a margin call =======================
.liq.CLIENT:(991760+944265+121719739)-282434+2060433+424182;                   / the Order paper's clients: losses less gains
.liq.HOUSE:866988;                                                             / the Day paper's firm P&L
.liq.crash:{[] e:([] d:2#.liq.TD; t:10:00:00.000 15:00:00.000; acct:2#`FEDW; cp:`CCP`PORT; typ:2#`marg;
    amt:"f"$(neg .liq.CLIENT+.liq.HOUSE;.liq.CLIENT); dl:(10:00:00.000;0Nt); ref:3000000 3000001);
  .liq.fund .liq.P,e}                                                          / paid at ten, collected from the clients at three

/ the contingency plan: at the trigger, start every action; each brings its cash after its lag. How close does it get?
.liq.AN:([] act:`pledge`fxswap; amt:1.5e7 2.5e7; lag:60 120);                  / spare collateral; CAD swapped to USD. minutes
.liq.plan:{[p;a;tr;ac] x:select t,b:sums amt from p where d=.liq.TD,acct=a,typ<>`fund; l:(.liq.AC!.liq.avail .liq.SRC) a;
  t0:first exec t from x where b<neg tr*l; if[null t0; :`trigger`before`after!(t0;l+min x`b;l+min x`b)];
  c:l+sum ac[`amt]*(x`t)>=/:t0+60000*ac`lag;                                   / capacity at each payment
  `trigger`before`after!(t0;l+min x`b;min c+x`b)}

/ ======================= the second line: does the buffer hold on days it has not seen =======================
/ fit the buffer on the first n days, count the later days that break it, and test the count with the VaR paper's Kupiec
.liq.fit:{[a;n;k;d] .var.var[a;neg k where d<n]}                               / the buffer, from the peaks k of days before n
.liq.miss:{[n;b;k;d] sum b<k where d>=n}                                       / days from n on that went over it
.liq.bt:{[a;n] r:0!select buf:.liq.fit[a;n;peak;d],k:peak,d by acct from .liq.U;
  r:select acct,buf,days:.liq.D-n,hits:.liq.miss[n]'[buf;k;d] from r;
  `acct xkey update lr:.bt.kupiec[1-a]'[hits;days] from r}
.liq.conc:{[p;a] r:select recd:sum amt by cp from p where acct=a,amt>0,typ<>`fund; `share xdesc update share:recd%sum recd from r}   / who funds us

/ ======================= new business: a client asks for an account =======================
/ new: a year of a correspondent bank's payments, 20 a day on LYNX and on FEDW, half out and half in, paying early and paid late
.liq.new:{[] n:20; M:.liq.D*2*n; i:til M; U:M cut .var.u[61;2*M]; a:(i div n) mod 2; o:0=i mod 2;
  v:?[o;U 0;1-U 0]; w:.5*v+v*v; w:?[o;w;1-w];
  ([] d:i div 2*n; t:"t"$.liq.OP[a]+floor w*.liq.CL[a]-.liq.OP a; acct:.liq.AC a; cp:M#`NOVA; typ:M#`corr;
    amt:?[o;-1f;1f]*floor .5+.liq.MED[a]*exp .var.z[67;M]; dl:M#0Nt; ref:4000000+i)}
.liq.N1:.liq.new[];
/ room: what the account can draw on, less its buffer, for any stream and sources
.liq.room:{[a;x] u:.liq.use x 0; (.liq.avail x 1)-{[a;u;c] .var.var[a;neg exec peak from u where acct=c]}[a;u] each .liq.AC}
/ wait: one day of the client on one account, its payments held whenever its own balance with us would pass -cap
.liq.wait:{[cap;x] t:"j"$x`t; s:.liq.qs[cap;1b;x`amt;(count x)#0b;t]/[(0f;0f;`long$();t);til count x];
  r:s 3; r[s 2]:.liq.CL .liq.AC?first x`acct; update t:"t"$r from x}
.liq.capped:{[cap;p] n:p[`cp]=`NOVA; x:p where n; .liq.fund (p where not n),raze .liq.wait[cap] each x value group select d,acct from x}
.liq.try:{[cap;n] x:.liq.sq[.liq.P,.liq.N1;.liq.SRC;n]; .liq.room[.99;(.liq.capped[cap;x 0];x 1)]}   / the room in scenario n, with the client capped

/ ======================= which assumption moves the room most =======================
/ as: the room on an ordinary year with one assumption k set to v, and everything else as the paper has it
.liq.as:{[k;v] p:.liq.P; s:.liq.SRC; l:.99; o:p[`typ] in `cust`corr`fin`repo;
  if[k=`lvl; l:v]; if[k=`days; p:select from p where d>=.liq.D-v];             / the quantile; the days of history behind it
  if[k=`hc; s[`hc]:0|(s[`hc]+v)*s[`coll]>0]; if[k=`unc; s[`unc]:v*s`unc];      / points on the haircut; share of uncommitted lines
  if[k=`size; p:update amt:amt*?[o;v;1f] from p];                              / every general payment larger or smaller
  if[k=`late; p:.liq.hold[p;o&p[`amt]>0;"j"$v*.liq.H]];                        / every general receipt v hours later
  .liq.room[l;(.liq.fund p;s)]}
.liq.AR:([] k:`lvl`days`hc`unc`size`late; lo:.975 125 -1 0 .9 -1; hi:.995 250 .1 1 1.1 1);   / the range each one is tried over
.liq.rank:{[] r:{[k;v;w] 100*abs[.liq.as[k;w]-.liq.as[k;v]]%.liq.avail .liq.SRC}'[.liq.AR`k;.liq.AR`lo;.liq.AR`hi];
  `swing xdesc update swing:avg each r from ([] k:.liq.AR`k),'flip .liq.AC!flip r}   / how far the room moves, % of what is available

/ ======================= live: one message at a time, some of them late =======================
.liq.reset:{[] `.liq.bal set .liq.AC!4#0f; `.liq.low set .liq.AC!4#0f; `.liq.nv set .liq.AC!4#0f;
  `.liq.lt set .liq.AC!4#-0Wt; `.liq.re set 0; `.liq.L set 0#.liq.P; {x set .liq.AC!4#enlist 6#0f} each `.liq.net`.liq.part;}
.liq.KT:`cust`corr`fin`repo`cls`marg;                                          / the businesses: net so far, and what each had taken at the low
.liq.cut:{[y] s:sums y`amt; k:$[0>min s;1+s?min s;0]; neg @[6#0f;.liq.KT?k#y`typ;+;k#y`amt]}   / the split at the low point, from a sorted day
/ on: a balance is a sum, so order doesn't matter; its low point does. In time order it is O(1); a late message sorts again
.liq.on:{[r] a:r`acct; `.liq.L upsert r; @[`.liq.bal;a;+;r`amt]; b:.liq.bal a; @[`.liq.nv;a;&;b]; .[`.liq.net;(a;.liq.KT?r`typ);+;r`amt];
  $[r[`t]>.liq.lt a;
    [if[b<.liq.low a; @[`.liq.part;a;:;neg .liq.net a]]; @[`.liq.low;a;&;b]; @[`.liq.lt;a;:;r`t]];
    [`.liq.re set 1+.liq.re; y:`t`ref xasc select t,ref,typ,amt from .liq.L where acct=a; @[`.liq.low;a;:;0&min sums y`amt]; @[`.liq.part;a;:;.liq.cut y]]];}
.liq.arr:{[] k:select from .liq.TP where typ<>`fund; k iasc ("j"$k`t)+600000*.02>.var.u[53;count k]}   / 2% arrive ten minutes late
upd:{[tb;x] if[tb=`pay; .liq.on each x];}                                      / the tickerplant's handler; -11! calls it too
.liq.wlog:{[f;x] f set (); h:hopen f; {[h;r] h enlist(`upd;`pay;enlist r)}[h] each x; hclose h; f}
.liq.state:{[] (.liq.bal;.liq.low;.liq.lt;.liq.net;.liq.part;.liq.L)}                             / everything a replay must rebuild
