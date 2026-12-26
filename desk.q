/ desk.q - what the desk is told, message by message. The live engine (rte.q) and the tests (dump.q) run this same code.
/ Three things are watched: usage of what the account can draw on, the half-hour bands, and the clock.
system"l liq.q"; system"l limits.q";
.dk.av:.liq.AC!.liq.avail .liq.SRC; .dk.tr:.7;                                 / available at the open; the trigger, as a share of it
.dk.b5:.liq.ix[.liq.band .05;`b]; .dk.b1:.liq.ix[.liq.band .01;`b];            / the bands: accounts x half-hours
.dk.A0:([] t:`time$(); acct:`symbol$(); kind:`symbol$(); bal:`float$(); lim:`float$());
.dk.reset:{[] .liq.reset[]; `.dk.lv set .liq.AC!4#0; `.dk.k set 0; `.dk.c set 00:00:00.000; `.dk.A set .dk.A0;}   / level, half-hour, clock, alerts
/ when half-hour j closes, hold every balance against its band; band1 is the 1% line, band5 the 5%
.dk.shut:{[j] b:.liq.bal .liq.AC; u:.dk.b1[;j]; v:.dk.b5[;j]; i:where b<v; s:b[i]<u i;
  ([] t:(count i)#"t"$.liq.B*1+j; acct:.liq.AC i; kind:`band5`band1 s; bal:b i; lim:?[s;u i;v i])}
.dk.say:{[k;a;l] enlist cols[.dk.A0]!(.dk.c;a;k;.liq.bal a;neg l*.dk.av a)}     / one alert, at the clock
/ on: one payment in, a table of new alerts out. Level 1 is past the trigger, 2 is past everything available. A level is
/ told once on the way up, and cleared when usage is back under the trigger, so a balance on the line can't chatter
.dk.on:{[r] A:.dk.A0; a:r`acct; `.dk.c set .dk.c|r`t; k:("j"$.dk.c) div .liq.B;
  if[k>.dk.k; A:A,raze .dk.shut each .dk.k+til k-.dk.k; `.dk.k set k];
  .liq.on cols[.liq.P]#r; x:(neg .liq.bal a)%.dk.av a; l:$[x>1;2;x>.dk.tr;1;0]; p:.dk.lv a;
  if[l>p; A:A,.dk.say[`trigger`empty l-1;a;(.dk.tr;1f) l-1]; @[`.dk.lv;a;:;l]];
  if[(l=0)&p>0; A:A,.dk.say[`clear;a;.dk.tr]; @[`.dk.lv;a;:;0]];
  `.dk.A set .dk.A,A; A}
/ day: a day's messages in arrival order, 2% of them ten minutes late; at is when each arrives, in ms
.dk.day:{[m] p:$[m=`crash;.liq.crash[];.liq.P]; k:select from p where d=.liq.TD,typ<>`fund;
  `at xasc update at:("j"$t)+600000*.02>.var.u[53;count k] from k}
.dk.run:{[m] .dk.reset[]; .dk.on each .dk.day m; (.liq.bal;.liq.low;.dk.A)}    / the whole day, offline
/ the console's questions, asked of the live state
.dk.head:{[] ([] acct:.liq.AC; bal:.liq.bal .liq.AC; low:.liq.low .liq.AC; available:.dk.av .liq.AC;
  room:.dk.av[.liq.AC]+.liq.bal .liq.AC; used:(0|neg .liq.bal .liq.AC)%.dk.av .liq.AC; level:`ok`trigger`empty .dk.lv .liq.AC)}
.dk.due:{[] select from .liq.EX where te<=.dk.c,not ref in .liq.L`ref}          / expected by now, not seen
.dk.seen:{[] `t`ref xasc .liq.L}                                               / today so far, in settlement order
.dk.cap:{[a;c] .liq.queue[.dk.seen[];a;1b] each 0w,"f"$c}   / what a cap would have done to today so far
/ the governance record for the crash day, made up like the rest. At 10:12, twelve minutes after the breach, someone raises
/ FEDW's trigger to 80%, dates it 09:55, and no one approves it. The desk acknowledged the first alert and not the second
.dk.LL:([] rec:(4#00:00:00.000),10:12:00.000; eff:(4#00:00:00.000),09:55:00.000; id:.liq.AC,`FEDW; lim:5#`trigger;
  val:.7 .7 .7 .7 .8; who:(4#`treasury),`desk1; ok:(4#`alco),`; why:(4#`policy),`raised);
.dk.AK:([] t:enlist 10:00:00.000; acct:enlist`FEDW; kind:enlist`trigger; who:enlist`desk1; seen:enlist 10:04:00.000; did:enlist`plan);
.dk.asked:{[A] select id:acct,lim:`trigger,t,used:(neg bal)%.dk.av acct from A where kind=`trigger}   / alerts, as questions for the log
.dk.open:{[A;K] select t,acct,kind from (A lj `t`acct`kind xkey K) where kind in `trigger`empty,null who}   / alerts no one answered
