/ intraday-liquidity : the tickerplant's schema. tick.q loads it from tick/sym.q (a link to this file).
/ Every table opens with `time`sym; the tickerplant stamps time on receipt, so publishers send every column except time.
/ sym is the account. run names the session, so a second run on the same day starts clean. t is the payment's own settlement time.
pay:([]                                     / payments, in the order they arrive
  time:`timespan$(); sym:`g#`symbol$(); run:`symbol$(); t:`time$(); cp:`symbol$(); typ:`symbol$();
  amt:`float$(); dl:`time$(); ref:`long$() )
liq:([]                                     / one row per payment, from the engine: balance, low point, room left
  time:`timespan$(); sym:`g#`symbol$(); run:`symbol$(); t:`time$(); bal:`float$(); low:`float$(); room:`float$() )
alert:([]                                   / trigger, empty, clear, band5, band1
  time:`timespan$(); sym:`g#`symbol$(); run:`symbol$(); t:`time$(); kind:`symbol$(); bal:`float$(); lim:`float$() )
