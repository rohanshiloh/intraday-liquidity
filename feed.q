/ feed.q - plays a day of payments into the tickerplant, in arrival order, late messages included.
/ usage: q feed.q :5060 [-day base|crash] [-speed 600]      speed 600 plays the day in under two minutes
system"l desk.q";
o:.Q.opt .z.x; .f.m:$[`day in key o;`$first o`day;`base]; .f.sp:$[`speed in key o;"J"$first o`speed;600];
if[not .f.m in`base`crash; -2 "feed: -day is base or crash"; exit 1];
.f.D:.dk.day .f.m; .f.n:count .f.D; .f.i:0; .f.a0:first .f.D`at;
.f.run:`$string[.f.m],".",string "j"$.z.t;                                     / the session's name: its day, and when it started
.f.h:hopen`$":",first .z.x; .f.t0:.z.p;
.f.s:{[r] neg[.f.h](".u.upd";`pay;(r`acct;.f.run;r`t;r`cp;r`typ;r`amt;r`dl;r`ref))};
.z.ts:{now:.f.a0+.f.sp*("j"$.z.p-.f.t0) div 1000000; j:(.f.D`at) bin now;       / the day's clock, ms, and the last message due by then
  if[j>=.f.i; .f.s each .f.D .f.i+til 1+j-.f.i; .f.i:j+1];
  if[.f.i>=.f.n; system"t 0"; .f.h"::"; -1 "feed: day done, ",string[.f.n]," payments"; exit 0]}   / a sync call flushes the async queue before exit
-1 "feed: ",string[.f.run],", ",string[.f.n]," payments at ",string[.f.sp],"x";
\t 10
