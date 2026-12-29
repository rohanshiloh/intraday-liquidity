/ met.q - the engine's /metrics page, in Prometheus text format. rte.q loads it; curl -s localhost:5062/metrics
/ Amounts are whole units of the account's currency and go out as longs, because string on a float keeps only 7 digits.
.mt.cc:("CAD";"USD";"EUR";"GBP"); .mt.kd:`trigger`empty`clear`band5`band1;
.mt.la:{"{acct=\"",x,"\",ccy=\"",y,"\"}"}'[string .liq.AC;.mt.cc];             / one label string per account
.mt.pr:.liq.AC cross .mt.kd; .mt.lk:{"{acct=\"",string[x 0],"\",kind=\"",string[x 1],"\"}"} each .mt.pr;   / account x kind
.mt.pt:{"{acct=\"",string[x 0],"\",type=\"",string[x 1],"\"}"} each .liq.AC cross .liq.KT;            / account x business
.mt.g:{[n;t;h;l;v] ("# HELP ",n," ",h;"# TYPE ",n," ",t),n,/:l,'" ",/:v}      / a metric: name, type, help, labels, values
.mt.a:{[n;t;h;v] .mt.g[n;t;h;.mt.la;string "j"$v]}                             / one value per account
.mt.one:{[n;t;h;v] .mt.g[n;t;h;enlist"";enlist string "j"$v]}
.mt.page:{[] b:.liq.bal .liq.AC; a:.dk.av .liq.AC; k:.dk.k&.liq.NB-1; o:exec sum neg amt*amt<0 by acct from .liq.L; i:exec sum amt*amt>0 by acct from .liq.L;
  "\n" sv raze[(
    .mt.a["liq_balance";"gauge";"running balance since the start of the day";b];
    .mt.a["liq_low";"gauge";"lowest balance so far today";.liq.low .liq.AC];
    .mt.g["liq_low_part";"gauge";"who caused the low point: net paid out by each business up to it";.mt.pt;string "j"$raze .liq.part .liq.AC];
    .mt.a["liq_available";"gauge";"what the account could draw on at the open";a];
    .mt.g["liq_used_ratio";"gauge";"share of the available liquidity in use";.mt.la;.Q.f[4] each (0|neg b)%a];
    .mt.a["liq_level";"gauge";"0 ok, 1 past the trigger, 2 past everything available";.dk.lv .liq.AC];
    .mt.a["liq_band5";"gauge";"5% band at this half-hour";.dk.b5[;k]];
    .mt.a["liq_band1";"gauge";"1% band at this half-hour";.dk.b1[;k]];
    .mt.a["liq_sent_total";"counter";"value sent today";0f^o .liq.AC];
    .mt.a["liq_received_total";"counter";"value received today";0f^i .liq.AC];
    .mt.g["liq_alerts_total";"counter";"desk alerts today";.mt.lk;string {[x] sum (x[0]=.dk.A`acct)&x[1]=.dk.A`kind} each .mt.pr];
    .mt.one["liq_payments_total";"counter";"payments today";count .liq.L];
    .mt.one["liq_resorts_total";"counter";"payments that arrived behind a later one";.liq.re];
    .mt.one["liq_overdue";"gauge";"payments expected by now and not seen";count .dk.due[]];
    .mt.one["liq_clock_seconds";"gauge";"the day's own clock, in seconds since midnight";("j"$.dk.c) div 1000])],enlist ""}
.z.ph:{$["metrics"~first "?" vs x 0;.h.hy[`txt;.mt.page[]];.h.hn["404 Not Found";`txt;"only /metrics here"]]};
