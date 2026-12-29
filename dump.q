/ dump.q - the tests. Run: q dump.q   (var.q beside it; desk.q loads liq.q). Expected values are mirror.py's, unless the test is an identity
system"l desk.q"; system"l met.q";
.t.F:0; .t.N:0;
.t.run:{[name;f;tol] r:@[{(1b;x[])};f;{(0b;x)}]; e:$[r 0;"f"$r 1;0w]; p:(e<=tol)&not null e;
  .t.F+:not p; .t.N+:1; -1 (60$name),$[p;"PASS  ";"FAIL  "],$[r 0;string e;"'",r 1];}
.t.v:{[a;b] max abs ("f"$a)-"f"$b};                                            / largest gap between two vectors
.t.ms:{"j"$"t"$x};                                                             / a time as milliseconds
TU:.liq.U ([] d:4#.liq.TD; acct:.liq.AC);                                      / today's usage, in account order

/ ---- the stream
.t.run["stream: 205,500 rows, 822 today";{abs[205500-count .liq.P]+abs 822-count .liq.TP};0];
.t.run["stream: in time order within each day";{$[all 0<=1_deltas ("j"$.liq.P`t)+86400000*.liq.P`d;0f;1f]};0];
.t.run["stream: references unique";{abs (count .liq.P)-count distinct .liq.P`ref};0];
.t.run["stream: every account ends every day flat";{max abs exec s from select s:sum amt by d,acct from .liq.P};0];
.t.run["stream: amounts are whole units, none zero";{max (0=.liq.P`amt)|not .liq.P[`amt]=floor .liq.P`amt};0];
.t.run["stream: 13 timed obligations settled late in the year";{abs 13-count .liq.exc .liq.P};0];

/ ---- the low point
.t.run["peak: today, four accounts, as the mirror";{.t.v[TU`peak;80596297 120975279 54484578 37913952]};0];
.t.run["surplus: today, as the mirror";{.t.v[TU`surplus;13349134 3438131 31162764 6674138]};0];
.t.run["peak: its time of day, as the mirror";{.t.v["j"$TU`at;45547590 60045035 25622355 19392678]};0];
.t.run["avail: sources less haircuts, plus lines";{.t.v[.liq.avail .liq.SRC;1.84e8 2.16e8 1.2e8 7.7e7]};1e-6];

/ ---- the BCBS 248 tools
M:.liq.month .liq.U; DY:.liq.day .liq.TP;
.t.run["A(i): three largest peaks of the month, LYNX";{.t.v[first .liq.ix[M;`top3];119282134 110926177 109480889]};0];
.t.run["A(i): average peak of the month";{.t.v[.liq.ix[M;`av];73007003.04761904 106062099.28571428 57436284.14285714 33322837.38095238]};1e-6];
.t.run["A(iii): payments sent today";{.t.v[.liq.ix[DY;`sent];227310732 313042206 169097321 87751283]};0];
.t.run["A(iii): payments received today";{.t.v[.liq.ix[DY;`recd];195534841 259579516 200260085 93667244]};0];
.t.run["A(iv): time-specific obligations today";{.t.v[.liq.ix[DY;`timed];45118941 57922694 26007652 11978840]};0];
.t.run["B(i): sent for correspondent customers today";{.t.v[.liq.ix[DY;`onbehalf];31724075 58530330 32757153 7194709]};0];
.t.run["B(ii): credit extended to customer banks, LYNX";{c:.liq.cust[.liq.TP;`LYNX]; .t.v[(c ([] cp:`ACME`BOREAL`ESTER`GALEN))`peak;6493398 1600867 7671894 6129178]};0];
.t.run["C(i): throughput by 10:00, 13:00 and 16:30, LYNX";{.t.v[.liq.thru[.liq.P;`LYNX;10:00:00.000 13:00:00.000 16:30:00.000];0.4733652944907568 0.7124229139322091 0.925287108810129]};1e-12];

.t.run["efficiency: the year's peaks over the year's payments";{.t.v[.liq.ix[`acct xkey .liq.eff .liq.P;`eff];0.30960345 0.31561659 0.37306446 0.37849831]};1e-8];

.t.run["who: the parts add to the peak, by type and by counterparty";{max abs raze {[g] (TU`peak)-{[g;a] exec sum part from .liq.who[.liq.TP;a;g]}[g] each .liq.AC} each `typ`cp};0];
.t.run["who: LYNX today, by type, as the mirror";{.t.v[(.liq.who[.liq.TP;`LYNX;`typ] ([] typ:`cust`corr`fin`repo`cls`marg))`part;49350474 17114833 18919205 -2670096 -13349134 11231015]};0];
.t.run["who: FEDW's ten worst days, by type, as the mirror";{.t.v[(.liq.worst[`FEDW;10] ([] typ:`cust`corr`fin`repo`cls`marg))`part;67624413.5 34849418 41859846 21657598.4 5756091.5 15012588.6]};1e-6];

/ ---- forecast against actual
.t.run["curve: the average day's low point";{.t.v[0|neg min each .liq.ix[.liq.curve 60;`g];54368244 81314896.45 48098174.233333334 30669620.9]};1e-6];
.t.run["curve: the average of the low points";{.t.v[.liq.ix[.liq.mpk 60;`mp];70448274.9 100869248.6 53494425.61666667 33942125.85]};1e-6];
.t.run["curve: averaging first always understates";{$[all (0|neg min each .liq.ix[.liq.curve 60;`g])<=.liq.ix[.liq.mpk 60;`mp];0f;1f]};0];
.t.run["known: 279 payments came, 281 were expected";{abs[279-count .liq.KA]+abs 281-count .liq.EX};0];
.t.run["explain: four parts add to the total, every half-hour";{max {r:0!.liq.explain "t"$.liq.B*x; max abs r[`total]-r[`unexpected]+r[`missing]+r[`timing]+r`amount} each 1+til 47};0];
.t.run["explain: LYNX at 11:00, as the mirror";{r:.liq.explain 11:00:00.000; .t.v[first each .liq.ix[r] each `total`timing`amount`missing`unexpected;-13428724 0 0 982217 -14410941]};0];
.t.run["explain: timing is zero by the end of the day";{max abs (0!.liq.explain 23:59:59.999)`timing};0];

.t.run["ahead: 09:00, headroom if all is paid and none received";{.t.v[.liq.ix[.liq.ahead 09:00:00.000;`worst];99163154 78740237 77662850 45148884]};1e-6];
.t.run["ahead: 09:00, overdue";{.t.v[.liq.ix[.liq.ahead 09:00:00.000;`overdue];0 926981 2367924 2042287]};0];

RC:.liq.recon[.1;300000];
.t.run["recon: 246 exact, 273 in all, every one right";{.t.v[RC[`exact],.liq.right RC;246 273 273]};0];
.t.run["recon: what is left is 6 unexpected and 8 missing";{.t.v[(sum null RC`match;count RC`open;sum 2000000<=.liq.EX[`ref] RC`open);6 8 8]};0];
.t.run["recon: a looser rule makes a match that is wrong";{r:.liq.right .liq.recon[.25;7200000]; .t.v[r;273 274]};0];

/ ---- early warning
.t.run["band: 5% at 11:00, as the mirror";{.t.v[.liq.ix[.liq.band .05;`b][;21];-98420730 -121669351 -62084899 -37987322]};0];
.t.run["band: days a 5% band fires at least once";{.t.v[.liq.ix[.liq.fires .05;`f];0.27710843373493976 0.2931726907630522 0.26104417670682734 0.20481927710843373]};1e-12];
.t.run["band: days a 1% band fires at least once";{.t.v[.liq.ix[.liq.fires .01;`f];0.08433734939759036 0.07630522088353414 0.060240963855421686 0.040160642570281124]};1e-12];

/ ---- the queue
Q:.liq.queue[.liq.TP;`LYNX];
.t.run["queue: no cap is no queue";{r:Q[1b;1e9]; abs[r[`peak]-80596297]+r[`delay]+r`held};0];
.t.run["queue: cap 40m, passing over";{r:Q[1b;4e7]; .t.v[r`peak`held`left;51121838 62 0]};0];
.t.run["queue: cap 40m, passing over, minutes of delay";{abs 62.133644176851156-Q[1b;4e7]`delay};1e-9];
.t.run["queue: cap 40m, first in first out";{r:Q[0b;4e7]; .t.v[r`peak`held`left;49792234 73 0]};0];
.t.run["queue: cap 40m, first in first out, minutes";{abs 63.76658200752835-Q[0b;4e7]`delay};1e-9];
.t.run["queue: the floor is the timed obligations' own low point";{f:exec 0|neg min sums amt from .liq.TP where acct=`LYNX,typ in `cls`marg;
  abs[33887926-Q[1b;1e6]`peak]+0f|f-Q[1b;1e6]`peak};0];
G:.liq.lock[5 5 5 5f;0 1 2 3 0 2;1 2 3 0 2 1;30 28 31 29 10 6f];
.t.run["gridlock: 118 settles on balances of 20";{abs 118-sum 30 28 31 29 10 6f*G 0};0];
.t.run["gridlock: no bank ends short";{$[all 0<=G 1;.t.v[G 1;4 7 2 7];1f]};0];

.t.run["game: on collateral, both wait, and both pay 3 not 2";{g:.liq.coll[2;1]; $[.liq.nash[g]~enlist`afternoon;abs[3-g[1;1]]+abs 2-g[0;0];1f]};0];
.t.run["game: on a fee, both early and both late are stable";{$[.liq.nash[.liq.fee[2;1]]~`morning`afternoon;0f;1f]};0];

/ ---- stress and the buffer
S:.liq.SC!.liq.buf each .liq.SC;
{[n;v] .t.run["buffer: ",(string n),", as the mirror";{[n;v;x] .t.v[.liq.ix[S n;`buf];v]}[n;v];0]}'[.liq.SC;
  (169603783 196524035 107936310 68126395;177317801 205350114 113858745 71547671;195000298 224587916 116471552 75754410;
   171260689 206771391 110159049 70488189;186676393 228548273 107936310 68126395)];
.t.run["room: own stress leaves only LYNX covered";{.t.v[.liq.ix[S`own;`room];6682199 -9350114 -33858745 -19547671]};1e-6];
.t.run["room: a late ACME breaks both direct accounts";{.t.v[.liq.ix[S`cpty;`room];-11000298 -8587916 3528448 1245590]};1e-6];
.t.run["stress: a delay never lowers a peak";{$[all raze {[n] ((0!.liq.use (.liq.stress n) 0)`peak)>=(0!.liq.U)`peak} each `own`cpty`cust;0f;1f]};0];

PS:.liq.buf each .liq.PR;
.t.run["pairs: seven combined buffers, as the mirror";{.t.v[raze .liq.ix[;`buf] each PS;raze (199626745 228207080 126992327 79175686;182907682 214118151 116081484 74083161;198323386 237374352 113858745 71547671;196021961 227867115 119638853 78536362;216322166 265979298 116471552 75754410;188096731 237182405 110159049 70488189;221970276 285860125 130995440 81599252)]};0];
.t.run["pairs: GBPN survives cpty and cust, but not both";{g:{last .liq.ix[x;`room]} each (S`cpty;S`cust;PS 3); $[(g>0)~110b;abs 1536362+g 2;1f]};1e-6];

BO:.liq.boot[.99;1000];
.t.run["boot: 5th and 95th percentile of 1,000 buffers";{.t.v[raze flip {(asc x) 49 949} each BO;146641372 174161573 92887343 63475277 181556722 232706741 120876981 71704837]};0];
.t.run["boot: FEDW's buffer tops its 216m in 72 draws of 1,000";{abs 72-sum (BO 1)>(.liq.avail .liq.SRC) 1};0];

/ ---- Path: the order of payments
H:.liq.shuf[1000;`LYNX];
.t.run["shuffle: median and 95th percentile, as the mirror";{.t.v[(asc H) 499 949;39704654 58159587]};0];
.t.run["shuffle: today's peak beats 999 of 1,000 orderings";{abs 999-sum H<first TU`peak};0];

/ ---- the crash
C:(.liq.use .liq.crash[]) ([] d:enlist .liq.TD; acct:enlist `FEDW);
.t.run["crash: the call is 121,755,703";{abs 121755703-.liq.CLIENT+.liq.HOUSE};0];
.t.run["crash: FEDW peaks at 222,414,148, over its 216m";{abs 222414148-first C`peak};0];
.t.run["crash: at 14:53:15.200, before the clients pay";{abs 53595200-"j"$first C`at};0];

.t.run["plan: a 70% trigger starts at 10:00, room 15,157,538";{r:.liq.plan[.liq.crash[];`FEDW;.7;.liq.AN]; .t.v["f"$("j"$r`trigger),r`before`after;36000000 -6414148 15157538]};1e-6];
.t.run["plan: an 80% trigger leaves 157,538";{r:.liq.plan[.liq.crash[];`FEDW;.8;.liq.AN]; .t.v["f"$("j"$r`trigger),r`before`after;37954241 -6414148 157538]};1e-6];

/ ---- funding
F:.liq.alloc[3e8;1e6];
.t.run["funding: 300m, as the mirror";{.t.v[F;4.2e7 1.09e8 8.8e7 6.1e7]};0];
.t.run["funding: its cost a day, and that of an even split";{.t.v[(.liq.cost F;.liq.cost 4#7.5e7);12619.600112892856 13640.682459841271]};1e-6];
.t.run["funding: with no budget, each account stops at CO%LN";{h:avg each .liq.X>.liq.alloc[1e9;1e6]; max 0|h-.liq.CO%.liq.LN};0];

/ ---- the second line
BT:.liq.bt[.95;125];
.t.run["backtest: 95% buffer, days over it in the later 125";{.t.v[.liq.ix[BT;`hits];6 8 9 6]};0];
.t.run["backtest: Kupiec, as the mirror";{.t.v[.liq.ix[BT;`lr];0.010662012590280767 0.47567834752768334 1.1277576250368284 0.010662012590280767]};1e-9];
.t.run["concentration: ACME is the largest payer everywhere";{$[all `ACME={first exec cp from .liq.conc[.liq.P;x]} each .liq.AC;0f;1f]};0];

/ ---- the second line: a new client, and the assumptions
.t.run["client: LYNX and FEDW buffers if it stood alone";{.t.v[{[u;c] .var.var[.99;neg exec peak from u where acct=c]}[.liq.use .liq.fund .liq.N1] each `LYNX`FEDW;45670296 56191085]};0];
.t.run["client: room in five scenarios, uncapped, as the mirror";{.t.v[raze .liq.try[0w] each .liq.SC;3521222 5174710 12063690 8873605 -3767943 -22425559 -33858745 -19547671 -19796995 -25416698 3528448 1245590 -6030620 -12618693 9840951 6511811 -38463364 -45813936 12063690 8873605]};1e-3];
.t.run["client: with a 5m cap, as the mirror";{.t.v[raze .liq.try[5e6] each .liq.SC;11173560 26058882 12063690 8873605 3459542 -3163426 -33858745 -19547671 -12585072 -9912772 3528448 1245590 7794512 5389240 9840951 6511811 -24648338 -27456838 12063690 8873605]};1e-3];
.t.run["client: at 5m, whatever passed before still passes";{b:0<raze {.liq.room[.99;.liq.stress x]} each .liq.SC; "f"$sum b&0>=raze .liq.try[5e6] each .liq.SC};0];
.t.run["assume: six assumptions, low and high, as the mirror";{.t.v[raze {.liq.as[x`k;x`lo],.liq.as[x`k;x`hi]} each .liq.AR;37358628 41838427 27112657 16462182 14159649 6046600 1878948 7839534 28908707 30607553 21545212 8920626 14396217 19475965 12063690 8873605 20396217 23475965 12063690 8873605 2396217 9475965 12063690 8873605 14396217 -524035 -27936310 -16126395 14396217 19475965 12063690 8873605 30374035.1 36523325.3 20072482.5 14317116.5 -1578949.4 2428604.7 4054897.5 2156877.9 44383014 43814576 21148413 13835308 -2075840 8717859 4950491 6266833]};1e-3];

/ ---- live
A:.liq.arr[]; .liq.reset[]; .liq.on each A;
.t.run["live: 818 messages, 17 of them late, 16 re-sorted";{abs[818-count A]+abs 16-.liq.re};0];
.t.run["live: low points = the batch";{.t.v[neg .liq.low .liq.AC;TU`peak]};0];
.t.run["live: balances = the day's net";{.t.v[.liq.bal .liq.AC;.liq.ix[select s:sum amt by acct from .liq.TP where typ<>`fund;`s]]};0];
.t.run["live: who caused each low point = the batch";{.t.v[raze .liq.part .liq.AC;raze {0f^(.liq.who[.liq.TP;x;`typ] ([] typ:.liq.KT))`part} each .liq.AC]};0];
.t.run["replay: -11! rebuilds the state";{Z:.liq.state[]; f:.liq.wlog[`:liq.log;A]; .liq.reset[]; -11!f; $[Z~.liq.state[];0f;1f]};0];
.t.run["recovery: replay 400, then go live";{Z:.liq.state[]; .liq.reset[]; -11!(400;`:liq.log); .liq.on each 400_A; $[Z~.liq.state[];0f;1f]};0];
@[hdel;`:liq.log;::];

/ ---- the desk: the code the live engine runs, on whole days
DB:.dk.run`base; NB:count .dk.due[]; CB:.dk.cap[`LYNX;40000000]; DC:.dk.run`crash; AC:DC 2;
.t.run["desk: the quiet day raises no alerts";{count DB 2};0];
.t.run["desk: the quiet day's low points = the batch";{.t.v[neg DB[1] .liq.AC;TU`peak]};0];
.t.run["desk: 8 expected payments never came";{abs 8-NB};0];
.t.run["desk: a 40m cap, asked of the live state";{.t.v[CB`peak;80596297 51121838]};0];
.t.run["desk: the crash raises 13 alerts, all on FEDW";{$[all `FEDW=AC`acct;abs 13-count AC;1f]};0];
.t.run["desk: trigger, ten 1% bands, empty, clear, in order";{$[AC[`kind]~`trigger,(4#`band1),`empty,(6#`band1),`clear;0f;1f]};0];
.t.run["desk: their times, as the mirror";{.t.v["j"$AC`t;36000000 37800000 39600000 41400000 43200000 44687312 45000000 46800000 48600000 50400000 52200000 54000000 54448902]};0];
.t.run["desk: the trigger fires on the call, at 162,777,227";{.t.v[first AC`bal;-162777227]};0];
.t.run["desk: stop at message 500, replay, carry on, same end";{D:.dk.day`crash; .dk.reset[]; .dk.on each 500#D; .dk.reset[]; .dk.on each 500#D; .dk.on each 500_D;
  $[DC~(.liq.bal;.liq.low;.dk.A);0f;1f]};0];

/ ---- the limits log, on the crash day's alerts
LB:.lm.both[.dk.LL;.dk.asked AC];
.t.run["limits: the 10:00 breach was one then, and is not now";{r:first LB; $[(1=count LB)&r[`over0]&not r`over1;abs[.7-r`was]+abs .8-r`is;1f]};1e-12];
.t.run["limits: one odd change, backdated and unapproved";{r:.lm.odd .dk.LL; $[1=count r;$[(`FEDW=first r`id)&(first r`late)&first r`alone;0f;1f];1f]};0];
.t.run["limits: no limit on file counts as over";{r:first .lm.both[.dk.LL;([] id:enlist`NONE; lim:enlist`trigger; t:enlist 10:00:00.000; used:enlist .01)]; $[r`over0;0f;1f]};0];
.t.run["acks: the empty alert at 12:24 was never answered";{r:.dk.open[AC;.dk.AK]; $[(1=count r)&`empty=first r`kind;0f;1f]};0];

/ ---- the /metrics page, after the crash day
PG:"\n" vs .mt.page[];
.t.run["metrics: FEDW's balance goes out in full, not as 7 digits";{$[any PG~\:"liq_balance{acct=\"FEDW\",ccy=\"USD\"} -54329678";0f;1f]};0];
.t.run["metrics: the counters agree with the desk";{$[all (("liq_alerts_total{acct=\"FEDW\",kind=\"band1\"} 10";"liq_payments_total 820";"liq_overdue 8")) in PG;0f;1f]};0];
.t.run["metrics: the crash low point, by business, adds up";{x:PG where PG like "liq_low_part{acct=\"FEDW\"*"; abs[6-count x]+abs 222414148-sum "J"$last each " " vs' x};0];
.t.run["metrics: every line is a comment or a name and a number";{x:-1_PG; sum not (x like "# *")|not null "F"$last each " " vs' x};0];
-1 $[.t.F;string[.t.F]," of ",string[.t.N]," FAILED";"all ",string[.t.N]," passed"];
exit .t.F
