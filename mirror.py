"""liq.q in NumPy, step for step: every figure in the paper. Needs no q.
The draws are the VaR paper's (Park-Miller, Box-Muller). Amounts are whole units of currency, so every sum is exact.
All flows, balances and limits are synthetic. Run: python3 mirror.py   (writes res.json)"""
import numpy as np, json, math

# ======================= lab data: the VaR paper's generator and its quantile =======================
def u(s, n):
    o = np.empty(n); x = s
    for i in range(n): x = 16807*x % 2147483647; o[i] = x
    return o/2147483647
def z(s, n): v = u(s, 2*n); return np.sqrt(-2*np.log(v[:n]))*np.cos(2*math.acos(-1)*v[n:])
def m(a, n): return math.ceil(-1e-9 + n*(1 - a))
def var(a, x): return -np.sort(x)[m(a, len(x)) - 1]
def rnd(x): return np.floor(.5 + x)

# ======================= accounts, sources, counterparties =======================
H = 3600000                                                                  # an hour, in milliseconds; times are Toronto's
AC = ['LYNX', 'FEDW', 'EURN', 'GBPN']; NA = 4                                # CAD and USD direct; EUR and GBP through nostros
OP = np.array([7*H, 8*H, 5*H//2, H]); CL = np.array([18*H, 37*H//2, 12*H, 13*H])
MED = np.array([1.2e6, 1.5e6, 8e5, 5e5])                                     # median payment
SRC = dict(res=np.array([7e7, 6e7, 2e7, 1.2e7]), coll=np.array([1.2e8, 1e8, 0, 0]), hc=np.array([.05, .04, 0, 0]),
           com=np.array([0, 4e7, 6e7, 4e7]), unc=np.array([0, 2e7, 4e7, 2.5e7]))
CP = ['ACME', 'BOREAL', 'CORVO', 'DELTA', 'ESTER', 'FJORD', 'GALEN', 'HALDE', 'IONIC', 'JUNO', 'KESTREL', 'LUMEN', 'CLS', 'CCP', 'TSY']
TY = ['cust', 'corr', 'fin', 'repo', 'cls', 'marg', 'fund']; TI = {k: i for i, k in enumerate(TY)}
D = 250; N = 200; TD = D - 1                                                 # days, payments per account per day, today
# the timed obligations: account, type, counterparty, deadline (hours), amount; then what CLS pays out
TM = [(0,4,12,2,-15e6),(0,4,12,3,-10e6),(0,4,12,4,-5e6),(1,4,12,2,-20e6),(1,4,12,3,-15e6),(1,4,12,4,-10e6),
      (2,4,12,2,-10e6),(2,4,12,3,-8e6),(2,4,12,4,-6e6),(3,4,12,2,-6e6),(3,4,12,3,-4e6),(3,4,12,4,-3e6),
      (0,5,13,10.5,-8e6),(1,5,13,9,-15e6),(0,4,12,6,30e6),(1,4,12,6,45e6),(2,4,12,6,24e6),(3,4,12,6,13e6)]
C = ['d', 't', 'a', 'cp', 'ty', 'amt', 'dl', 'ref']

# ======================= the payment stream =======================
def srt(p): i = np.lexsort((p['ref'], p['t'], p['d'])); return {c: p[c][i] for c in p}
def take(p, i): return {c: p[c][i] for c in p}
def cat(*ps): return {c: np.concatenate([p[c] for p in ps]) for c in C}
def funded(p):
    """Treasury squares each account a quarter-hour after its close: every day ends flat."""
    p = take(p, p['ty'] != 6); n = np.zeros((D, NA)); np.add.at(n, (p['d'], p['a']), p['amt'])
    d, a = [x.ravel() for x in np.indices((D, NA))]; k = D*NA
    return srt(cat(p, dict(d=d, t=CL[a] + 900000, a=a, cp=np.full(k, 14), ty=np.full(k, 6), amt=-n[d, a],
                           dl=np.full(k, -1), ref=10**6 + np.arange(k))))
def gen():
    M = D*NA*N; i = np.arange(M); U = u(29, 4*M).reshape(4, M); Z = z(31, M)
    d = i//(NA*N); a = (i//N) % NA; out = U[0] < .5; v = np.where(out, U[1], 1 - U[1])
    w = .5*(v + v*v); w = np.where(out, w, 1 - w)                            # outflows lean early, inflows late
    X = dict(d=d, t=OP[a] + np.floor(w*(CL[a] - OP[a])).astype(int), a=a, cp=np.floor(12*(U[3]*U[3])).astype(int),
             ty=(U[2] >= .45).astype(int) + (U[2] >= .65) + (U[2] >= .9), amt=np.where(out, -1, 1)*rnd(MED[a]*np.exp(Z)),
             dl=np.full(M, -1), ref=i)
    T = np.array(TM); K = len(TM); n = D*K; j = np.arange(n) % K; V = u(37, 2*n).reshape(2, n); dl = (T[j, 3]*H).astype(int)
    late = V[1] < .004
    Y = dict(d=np.arange(n)//K, t=np.where(late, dl + np.floor(1800000*V[0]).astype(int), dl - np.floor(H*V[0]).astype(int)),
             a=T[j, 0].astype(int), cp=T[j, 2].astype(int), ty=T[j, 1].astype(int), amt=rnd(T[j, 4]*np.exp(.25*z(41, n))),
             dl=np.where(T[j, 4] < 0, dl, -1), ref=M + np.arange(n))
    return funded(cat(X, Y))
P = gen(); TP = take(P, P['d'] == TD)

# ======================= the running balance and its low point =======================
def usage(p):
    pk, sp, at = np.zeros((D, NA)), np.zeros((D, NA)), np.zeros((D, NA), int)
    o = np.lexsort((np.arange(len(p['d'])), p['a'], p['d'])); q = take(p, o); g = q['d']*NA + q['a']
    for k in np.unique(g):
        s0, s1 = np.searchsorted(g, k), np.searchsorted(g, k, 'right'); s = np.cumsum(q['amt'][s0:s1]); i = s.argmin()
        pk[k//NA, k % NA] = max(0, -s[i]); sp[k//NA, k % NA] = max(0, s.max()); at[k//NA, k % NA] = q['t'][s0 + i]
    return pk, sp, at
PK, SP, AT = usage(P)
def avail(s): return s['res'] + s['coll']*(1 - s['hc']) + s['com'] + s['unc']

# ======================= the BCBS 248 tools =======================
def tools():
    s = P['amt'] < 0; f = P['ty'] != 6; r = {}
    r['top3'] = [np.sort(PK[-21:, a])[::-1][:3].tolist() for a in range(NA)]; r['avg'] = PK[-21:].mean(0).tolist()
    r['avail'] = avail(SRC).tolist()
    by = lambda k: [float(np.abs(TP['amt'][k(TP) & (TP['a'] == a)]).sum()) for a in range(NA)]
    r['sent'] = by(lambda p: (p['amt'] < 0) & (p['ty'] != 6)); r['recd'] = by(lambda p: (p['amt'] > 0) & (p['ty'] != 6))
    r['timed'] = by(lambda p: p['dl'] >= 0); r['corr'] = by(lambda p: (p['amt'] < 0) & (p['ty'] == 1))
    r['late'] = int(((P['dl'] >= 0) & (P['t'] > P['dl'])).sum())
    k = s & f & (P['a'] == 0); d, t, w = P['d'][k], P['t'][k], -P['amt'][k]; tot = np.bincount(d, w)
    r['thru'] = [float((np.bincount(d, w*(t <= c), minlength=D)/tot).mean()) for c in (10*H, 13*H, 33*H//2)]
    w = np.zeros((D, NA)); np.add.at(w, (P['d'][s & f], P['a'][s & f]), -P['amt'][s & f]); r['eff'] = (PK.sum(0)/w.sum(0)).tolist()
    # credit extended to each correspondent customer today on LYNX: the low point of its own running balance with us
    c = {}
    for j in range(12):
        x = TP['amt'][(TP['a'] == 0) & (TP['ty'] == 1) & (TP['cp'] == j)]
        if len(x): c[CP[j]] = float(max(0, -np.cumsum(x).min()))
    r['cust'] = c; return r

# ======================= who causes the peak =======================
def who(p, a, g='ty', n=6):
    """Net flow up to the low point, by type or counterparty: the parts add to the peak exactly."""
    x = take(p, (p['a'] == a) & (p['ty'] != 6)); c = np.cumsum(x['amt']); k = c.argmin() + 1 if c.min() < 0 else 0
    return np.bincount(x[g][:k], -x['amt'][:k], n)
def worst(a, n):
    """The same, averaged over the account's n worst days."""
    d = np.argsort(-PK[:, a], kind='stable')[:n]; return np.mean([who(take(P, P['d'] == j), a) for j in d], 0)

# ======================= forecast against actual =======================
B = 1800000; NB = 48
def grid(p):
    g = np.zeros((D, NA, NB)); np.add.at(g, (p['d'], p['a'], p['t']//B), p['amt']); return np.cumsum(g, 2)
G = grid(P)
def curve(w=60): return G[TD - w:TD].mean(0)                                 # the average day so far, by half-hour
def expected():
    k = take(TP, np.isin(TP['ty'], [2, 3, 4, 5])); n = len(k['t']); U = u(43, 2*n).reshape(2, n); q, h = U
    t = np.where(q < .2, np.maximum(0, k['t'] + np.floor((h - .5)*4*H).astype(int)), k['t'])
    e = np.where((q >= .2) & (q < .3), rnd(k['amt']*(1 + .2*(h - .5))), k['amt'])
    r = np.where((q >= .33) & (q < .36))[0]; keep = ~((q >= .3) & (q < .33))
    E = dict(ref=np.concatenate([k['ref'][keep], 2*10**6 + k['ref'][r]]), a=np.concatenate([k['a'][keep], k['a'][r]]),
             te=np.concatenate([t[keep], t[r]]), ea=np.concatenate([e[keep], k['amt'][r]]))
    return k, E
KA, EX = expected()
def explain(c):
    """Actual minus expected at time c, by account: timing + amount + missing + unexpected, exactly."""
    e = {r: (a, t, x) for r, a, t, x in zip(EX['ref'], EX['a'], EX['te'], EX['ea'])}; o = np.zeros((5, NA)); seen = set()
    for r, a, t, x in zip(KA['ref'], KA['a'], KA['t'], KA['amt']):
        if r in e:
            _, te, ea = e[r]; seen.add(r); o[1, a] += ea*(int(t <= c) - int(te <= c)); o[2, a] += (x - ea)*(t <= c)
        else: o[4, a] += x*(t <= c)
        o[0, a] += x*(t <= c)
    for r, (a, te, ea) in e.items():
        if r not in seen: o[3, a] -= ea*(te <= c)
        o[0, a] -= ea*(te <= c)
    return o                                                                 # total, timing, amount, missing, unexpected

def ahead(c):
    """Per account at c: headroom, expected items unsettled out and in, overdue, and headroom if all is paid and none received."""
    k = TP['t'] <= c; h = avail(SRC) + np.bincount(TP['a'][k], TP['amt'][k], NA); u = ~np.isin(EX['ref'], KA['ref'][KA['t'] <= c])
    a, x, t = EX['a'][u], EX['ea'][u], EX['te'][u]; f = lambda w: np.bincount(a, w, NA)
    return np.array([h, f(-x*(x < 0)), f(x*(x > 0)), f(np.abs(x)*(t <= c)), h - f(-x*(x < 0))])

def onepass(A, u, tol, win):
    """One pass over the actual payments in time order: the unused expected item nearest in time, within tol of the amount and win ms."""
    o = []
    for a, t, x in A:
        j = np.where(u & (EX['a'] == a) & (tol*abs(x) >= np.abs(EX['ea'] - x)) & (win >= np.abs(EX['te'] - t)))[0]
        if len(j): k = j[np.argsort(np.abs(EX['te'][j] - t), kind='stable')[0]]; u[k] = False; o.append(int(k))
        else: o.append(-1)
    return o
def recon(tol=.1, win=300000):
    """Match without references: exact amount first, then within tol and win. Returns the match per actual, and what is left expected."""
    A = list(zip(KA['a'], KA['t'], KA['amt'])); u = np.ones(len(EX['ref']), bool); m = np.array(onepass(A, u, 0., 1 << 62)); first = int((m >= 0).sum())
    i = np.where(m < 0)[0]; m[i] = onepass([A[k] for k in i], u, tol, win); return m, u, first

# ======================= early warning: a band for every half-hour =======================
def band(a): h = np.sort(G[:TD], 0); return h[m(1 - a, TD) - 1]             # nearest rank, day before day
def fires(a): b = band(a); return (G[:TD] < b).any(2).mean(0)                # days with at least one breach

# ======================= the queue: release now, or wait =======================
def queue(cap, skip, p=None, acct=0, rel=False):
    p = TP if p is None else p; p = take(p, (p['a'] == acct) & (p['ty'] != 6)); w, t = p['amt'], p['t']
    b = l = 0.; k = []; r = t.copy()
    for i in range(len(w)):
        if w[i] > 0 or p['dl'][i] >= 0: b += w[i]; l = min(l, b)
        else: k.append(i)
        q = []; stop = False
        for j in k:
            if not stop and b + w[j] >= -cap: b += w[j]; r[j] = t[i]
            else: q.append(j); stop = stop or not skip
        k = q; l = min(l, b)
    r[k] = CL[acct]; b += w[k].sum(); l = min(l, b); s = (w < 0) & (p['dl'] < 0)
    if rel: return w, r
    return -l, float((-w[s]*(r[s] - t[s])).sum()/-w[s].sum()/60000), int((r[s] > t[s]).sum()), len(k)
def gridlock(bal, f, t, w):
    """The largest first-in-first-out set that can settle at once: drop the last payment of any bank left short."""
    a = np.ones(len(w), bool)
    while True:
        n = bal - np.bincount(f, w*a, len(bal)) + np.bincount(t, w*a, len(bal)); s = np.where(n < 0)[0]
        if not len(s): return a, n
        for j in s: a[np.where(a & (f == j))[0][-1]] = False
GL = (np.array([5., 5, 5, 5]), np.array([0, 1, 2, 3, 0, 2]), np.array([1, 2, 3, 0, 2, 1]), np.array([30., 28, 31, 29, 10, 6]))

def coll(c, w): return np.array([[c, 2*c], [w, c + w]])                       # cost to me: rows my choice, columns theirs
def fee(f, w): return np.array([[0, f], [w, w]])
def nash(g): return [n for i, n in enumerate(['morning', 'afternoon']) if g[i, i] == g[:, i].min()]

# ======================= stress, and the buffer =======================
SC = ['base', 'own', 'cpty', 'cust', 'mkt']
def stress(n, P0=None):
    n = (n,) if isinstance(n, str) else n                                    # one scenario, or several at once
    P1 = P if P0 is None else P0; p = {c: P1[c].copy() for c in P1}; s = {c: SRC[c].copy() for c in SRC}; c = CL[p['a']]; i = p['amt'] > 0
    if 'own' in n: k = i & np.isin(p['ty'], [2, 3]); p['t'] = np.where(k, np.minimum(c, p['t'] + 2*H), p['t']); s['unc'] *= 0
    if 'cpty' in n: k = i & (p['cp'] == 0); p['t'] = np.where(k, c, p['t'])
    if 'cust' in n: k = i & (p['ty'] == 1); p['t'] = np.where(k, np.minimum(c, p['t'] + 3*H), p['t'])
    if 'mkt' in n: p['amt'] = p['amt']*np.where(p['ty'] == 5, 3, 1); s['hc'] = s['hc'] + .15*(s['coll'] > 0)
    return funded(p), s
PAIRS = [('own', 'cpty'), ('own', 'cust'), ('own', 'mkt'), ('cpty', 'cust'), ('cpty', 'mkt'), ('cust', 'mkt'), ('own', 'cpty', 'cust', 'mkt')]
def buffers(L=SC):
    o = {}
    for n in L:
        p, s = stress(n); pk = usage(p)[0]; b = np.array([var(.99, -pk[:, a]) for a in range(NA)])
        o[n] = dict(buf=b.tolist(), med=np.sort(pk, 0)[124].tolist(), today=pk[TD].tolist(), av=avail(s).tolist(), room=(avail(s) - b).tolist())
    return o

def room(p, s, a=.99, n=D):
    """What is left over the buffer, per account, for any stream and sources; the buffer is fitted on the last n days."""
    k = usage(p)[0][D - n:]; return avail(s) - np.array([var(a, -k[:, j]) for j in range(NA)])

def boot(a, R=1000):
    """Draw 250 days from the 250, with replacement, R times; the buffer of each draw, per account."""
    J = np.floor(D*u(59, R*D).reshape(R, D)).astype(int); return [np.array([var(a, -PK[j, k]) for j in J]) for k in range(NA)]

# ======================= funding: which account gets the next million =======================
FX = np.array([1, 1.4, 1.6, 1.85]); CO = np.array([20., 35, 60, 50]); LN = np.array([150., 200, 300, 250])   # assumptions
X = FX[:, None]*PK.T                                                         # a year of peaks per account, in CAD
def cost(F): return float((CO*F + LN*np.maximum(0, X - F[:, None]).mean(1)).sum()/(1e4*252))
def alloc(b, st=1e6):
    F = np.zeros(NA)
    for _ in range(round(b/st)):
        g = LN*(X > F[:, None]).mean(1) - CO
        if g.max() > 0: F[g.argmax()] += st
    return F

# ======================= Path: the same payments, dealt in another order =======================
def shuffle(R=1000, acct=0):
    p = take(TP, (TP['a'] == acct) & (TP['ty'] != 6)); i = np.where(p['ty'] < 4)[0]; n = len(i)
    U = u(47, R*n).reshape(R, n); w = np.repeat(p['amt'][None], R, 0); w[:, i] = p['amt'][i][np.argsort(U, 1, kind='stable')]
    return np.maximum(0, -np.cumsum(w, 1).min(1))

# ======================= Day, Life, Order: the crash becomes a margin call =======================
CLIENT = 991760 + 944265 + 121719739 - (282434 + 2060433 + 424182); HOUSE = 866988     # the Order and Day papers' crash P&L
def crash(paid=10*H, back=15*H):
    e = dict(d=np.full(2, TD), t=np.array([paid, back]), a=np.ones(2, int), cp=np.array([13, 5]), ty=np.full(2, 5),
             amt=np.array([-(CLIENT + HOUSE), CLIENT], float), dl=np.array([paid, -1]), ref=np.array([3*10**6, 3*10**6 + 1]))
    return funded(cat(P, e))

def crash_today(): p = crash(); return take(p, p['d'] == TD)

AN = dict(amt=np.array([1.5e7, 2.5e7]), lag=np.array([60, 120]))               # spare collateral; an FX swap. minutes to arrive
def plan(p, a, tr, ac=AN):
    x = take(p, (p['d'] == TD) & (p['a'] == a) & (p['ty'] != 6)); b = np.cumsum(x['amt']); l = avail(SRC)[a]; k = np.where(b < -tr*l)[0]
    if not len(k): return None, float(l + b.min()), float(l + b.min())
    t0 = x['t'][k[0]]; c = l + (ac['amt'][:, None]*(x['t'][None] >= t0 + 60000*ac['lag'][:, None])).sum(0)
    return int(t0), float(l + b.min()), float((c + b).min())

# ======================= the second line: does the buffer hold on days it has not seen =======================
def xlogy(x, y): return 0. if x == 0 else x*math.log(y)
def kupiec(p, x, n): q = x/n; return 2*(xlogy(n - x, 1 - q) + xlogy(x, q) - xlogy(n - x, 1 - p) - xlogy(x, p))
def bt(a, n):
    b = np.array([var(a, -PK[:n, k]) for k in range(NA)]); o = (PK[n:] > b).sum(0)
    return b.tolist(), o.tolist(), [kupiec(1 - a, int(x), D - n) for x in o]
def conc(a):
    k = (P['a'] == a) & (P['amt'] > 0) & (P['ty'] != 6); w = np.bincount(P['cp'][k], P['amt'][k], 15); return (w/w.sum()).tolist()

# ======================= new business: a client asks for an account =======================
def client(n=20):
    """A year of a correspondent bank's payments: n a day on LYNX and on FEDW, half out and half in, paying early and paid late."""
    M = D*2*n; i = np.arange(M); U = u(61, 2*M).reshape(2, M); a = (i//n) % 2; out = i % 2 == 0
    v = np.where(out, U[0], 1 - U[0]); w = .5*(v + v*v); w = np.where(out, w, 1 - w)
    return dict(d=i//(2*n), t=OP[a] + np.floor(w*(CL[a] - OP[a])).astype(int), a=a, cp=np.full(M, 15), ty=np.full(M, 1),
                amt=np.where(out, -1, 1)*rnd(MED[a]*np.exp(z(67, M))), dl=np.full(M, -1), ref=4*10**6 + i)
NEW = client()
def capped(cap, p):
    """The client's payments wait in a queue of its own whenever its balance with us would pass -cap."""
    p = {c: p[c].copy() for c in p}; i = np.where(p['cp'] == 15)[0]; g = p['d'][i]*NA + p['a'][i]
    for k in np.unique(g): j = i[g == k]; p['t'][j] = queue(cap, True, take(p, j), k % NA, True)[1]
    return funded(p)
def trial(cap, n): p, s = stress(n, cat(P, NEW)); return room(capped(cap, p), s)
def waits(cap):
    """The client's cost of the cap: value-weighted minutes its payments wait, in the base."""
    p = funded(cat(P, NEW)); q = capped(cap, p); f = lambda x: take(x, x['cp'] == 15); a, b = f(p), f(q)
    a, b = [take(x, np.argsort(x['ref'])) for x in (a, b)]; o = a['amt'] < 0
    return [float((-a['amt']*(b['t'] - a['t']))[o & (a['a'] == j)].sum()/-a['amt'][o & (a['a'] == j)].sum()/60000) for j in (0, 1)]

# ======================= which assumption moves the room most =======================
AR = [('lvl', .975, .995), ('days', 125, 250), ('hc', -1, .1), ('unc', 0, 1), ('size', .9, 1.1), ('late', -1, 1)]
def assume(k, v):
    p = {c: P[c].copy() for c in P}; s = {c: SRC[c].copy() for c in SRC}; o = p['ty'] < 4; l = .99; n = D
    if k == 'lvl': l = v
    if k == 'days': n = v
    if k == 'hc': s['hc'] = np.maximum(0, (s['hc'] + v)*(s['coll'] > 0))
    if k == 'unc': s['unc'] = s['unc']*v
    if k == 'size': p['amt'] = p['amt']*np.where(o, v, 1.)
    if k == 'late': p['t'] = np.where(o & (p['amt'] > 0), np.minimum(CL[p['a']], p['t'] + v*H), p['t'])
    return room(funded(p), s, l, n)

# ======================= live: one message at a time, some of them late =======================
def arrivals():
    k = TP['ty'] != 6; p = take(TP, k); late = u(53, k.sum()) < .02; return take(p, np.argsort(p['t'] + 600000*late, kind='stable')), int(late.sum())
def live():
    A, nl = arrivals(); bal, low, lt = np.zeros(NA), np.zeros(NA), np.full(NA, -1); naive = np.zeros(NA); re = 0; seen = [[] for _ in range(NA)]
    for i in range(len(A['t'])):
        a, t, x = A['a'][i], A['t'][i], A['amt'][i]; seen[a].append((t, A['ref'][i], x)); bal[a] += x; naive[a] = min(naive[a], bal[a])
        if t > lt[a]: low[a] = min(low[a], bal[a]); lt[a] = t
        else: re += 1; low[a] = min(0, np.cumsum([y[2] for y in sorted(seen[a])]).min())
    return dict(peak=(-low).tolist(), naive=(-naive).tolist(), late=nl, recomputed=re, n=len(A['t']))

# ======================= the desk: what it would be told, message by message =======================
def day(mode):
    """The day's messages in arrival order: 2% are ten minutes late."""
    p = crash() if mode == 'crash' else P; p = take(p, (p['d'] == TD) & (p['ty'] != 6))
    at = p['t'] + 600000*(u(53, len(p['t'])) < .02); i = np.argsort(at, kind='stable'); return take(p, i), at[i]
def desk(mode, tr=.7):
    p, _ = day(mode); av = avail(SRC); b5, b1 = band(.05), band(.01); bal = np.zeros(NA); lv = [0]*NA; k = c = 0; out = []
    for i in range(len(p['t'])):
        t, a = int(p['t'][i]), int(p['a'][i]); c = max(c, t)
        while k < c//B:                                                      # a half-hour has closed: hold every balance against its band
            for j in range(NA):
                if bal[j] < b5[j, k]: s = bal[j] < b1[j, k]; out.append((B*(k + 1), AC[j], 'band1' if s else 'band5', bal[j], (b1 if s else b5)[j, k]))
            k += 1
        bal[a] += p['amt'][i]; x = -bal[a]/av[a]; l = 2 if x > 1 else 1 if x > tr else 0
        if l > lv[a]: out.append((c, AC[a], ['', 'trigger', 'empty'][l], bal[a], -av[a]*(1 if l == 2 else tr))); lv[a] = l
        elif l == 0 and lv[a]: out.append((c, AC[a], 'clear', bal[a], -av[a]*tr)); lv[a] = 0
    return out, len(p['t'])

if __name__ == '__main__':
    R = dict(n=len(P['t']), today=len(TP['t']), peak=PK[TD].tolist(), surplus=SP[TD].tolist(), at=AT[TD].tolist(), tools=tools())
    c = curve(); R['curve'] = dict(trough=np.maximum(0, -c.min(1)).tolist(), meanpeak=np.maximum(0, -G[TD-60:TD].min(2)).mean(0).tolist())
    R['known'] = dict(actual=len(KA['t']), expected=len(EX['ref'])); R['explain'] = {str(h): explain(h*H).tolist() for h in (4, 11, 14, 24)}
    R['band'] = dict(b11=band(.05)[:, 21].tolist(), fires5=fires(.05).tolist(), fires1=fires(.01).tolist(), today=(G[TD] < band(.05)).sum(1).tolist())
    R['queue'] = {f'{int(x/1e6)}': dict(bypass=queue(x, True), fifo=queue(x, False)) for x in (1e6, 1e7, 2e7, 3e7, 4e7, 5e7, 6e7, 8e7, 1e9)}
    a, n = gridlock(*GL); R['gridlock'] = dict(settled=a.tolist(), value=float(GL[3][a].sum()), net=n.tolist())
    R['stress'] = buffers(); R['pairs'] = [[list(k), v] for k, v in buffers(PAIRS).items()]; s = shuffle(); R['shuffle'] = dict(p50=float(np.sort(s)[499]), p95=float(np.sort(s)[949]), below=float((s < PK[TD, 0]).mean()))
    y = crash(); R['plan'] = {str(t): plan(y, 1, t) for t in (.5, .6, .7, .8, .9)}; R['bt'] = {str(c): bt(c, 125) for c in (.95, .99)}; R['conc'] = [conc(a) for a in range(NA)]
    R['ahead'] = ahead(9*H).tolist()
    R['boot'] = {str(c): [[float(v) for v in (np.sort(b)[49], np.sort(b)[949], (b > avail(SRC)[k]).mean())] for k, b in enumerate(boot(c))] for c in (.99, .95)}
    R['who'] = [who(TP, a).tolist() for a in range(NA)]; R['worst'] = [worst(a, 10).tolist() for a in range(NA)]
    R['client'] = dict(before=[room(*stress(n)).tolist() for n in SC], alone=[var(.99, -x) for x in usage(funded(NEW))[0].T[:2]],
        caps={str(int(c/1e6)): dict(room=[trial(c, n).tolist() for n in SC], wait=waits(c)) for c in (5e6, 1e7, 2e7, 1e12)})
    R['assume'] = {k: [assume(k, lo).tolist(), assume(k, hi).tolist()] for k, lo, hi in AR}; R['whocrash'] = who(crash_today(), 1).tolist()
    A = alloc(3e8); U0 = alloc(1e9); w = X.mean(1); R['fund'] = dict(best=A.tolist(), cost=cost(A), free=U0.tolist(), freecost=cost(U0), mean=w.tolist(),
        even=cost(np.full(NA, 7.5e7)), prorata=(3e8*w/w.sum()).tolist(), pcost=cost(3e8*w/w.sum()), none=cost(np.zeros(NA)), hit=(X > U0[:, None]).mean(1).tolist(), hitb=(X > A[:, None]).mean(1).tolist())
    x = usage(crash()); R['crash'] = dict(call=CLIENT + HOUSE, before=float(PK[TD, 1]), after=float(x[0][TD, 1]), at=int(x[2][TD, 1]), avail=float(avail(SRC)[1]))
    R['desk'] = {k: [[int(t), a, w, float(x), float(y)] for t, a, w, x, y in desk(k)[0]] for k in ('base', 'crash')}
    R['live'] = live(); json.dump(R, open('res.json', 'w'), indent=1)
    np.set_printoptions(suppress=True); print(json.dumps(R))
