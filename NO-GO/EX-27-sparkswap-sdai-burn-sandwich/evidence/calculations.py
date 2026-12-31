#!/usr/bin/env python3
"""EX-27 Sparkswap live-state arithmetic (PulseChain pin 28367912). No network calls."""
from decimal import Decimal, getcontext
getcontext().prec = 60

# Live pinned reserves (see rpc_reads.json)
X = Decimal('44322655.445592306579002479')   # SPARK in SPARK/WPLS pair 0x3320...
Y = Decimal('365029453.095159824212528836')  # WPLS in SPARK/WPLS pair 0x3320...
V = Decimal('404151.769779602760178365')     # SPARK sold by trigger 0xe1423962
F = Decimal('0.995')                         # SparkSwap pair fee=50 -> 0.5%
# WPLS/DAI PulseX pair 0xE560... reserves at pin
R_WPLS = Decimal('64684707213681250783153224679') / Decimal(10**18)
R_DAI  = Decimal('308721794313184260101157') / Decimal(10**18)
SPARK_USD_DEXSCREENER = Decimal('0.00004028')

def amm_out(amount_in, reserve_in, reserve_out, fee=F):
    return fee * amount_in * reserve_out / (reserve_in + fee * amount_in)

def sandwich(A):
    """Attacker holds A SPARK, sells A, trigger sells V, attacker buys back with all WPLS."""
    w = amm_out(A, X, Y)
    x_after_attacker = X + A
    y_after_attacker = Y - w
    v_out = amm_out(V, x_after_attacker, y_after_attacker)
    x_after_victim = x_after_attacker + V
    y_after_victim = y_after_attacker - v_out
    spark_back = amm_out(w, y_after_victim, x_after_victim)  # WPLS in, SPARK out
    profit_spark = spark_back - A
    # reserves after attacker buy-back
    x_buyback = x_after_victim - spark_back
    y_buyback = y_after_victim + w
    # exit profit SPARK back through SPARK/WPLS
    exit_wpls = amm_out(profit_spark, x_buyback, y_buyback) if profit_spark > 0 else Decimal(0)
    return profit_spark, w, v_out, exit_wpls

def wpls_to_dai(w, fee=Decimal('0.9975')):
    """PulseX WPLS/DAI exit; 0.25% pair fee assumed (not read on-chain; see UNVERIFIED)."""
    return fee * w * R_DAI / (R_WPLS + fee * w)

def full_cycle_from_wpls(A):
    """Start with WPLS, buy A SPARK from the same pool, sandwich, sell all SPARK back."""
    win = A * Y / (F * (X - A))
    x1, y1 = X - A, Y + win
    w = amm_out(A, x1, y1)
    xa, ya = x1 + A, y1 - w
    vo = amm_out(V, xa, ya)
    xv, yv = xa + V, ya - vo
    s = amm_out(w, yv, xv)
    xb, yb = xv - s, yv + w
    wout = amm_out(s, xb, yb)
    return wout - win, win, wout

A_dossier = Decimal('2020758.8488980138')
p, w, vo, we = sandwich(A_dossier)
dai = wpls_to_dai(we)
print('== Dossier-size sandwich (A=2,020,758.8488980138 SPARK) ==')
print('WPLS from front sell       :', w)
print('Treasury WPLS (with sandwich):', vo)
print('Treasury WPLS (no sandwich) :', amm_out(V, X, Y))
print('Profit SPARK               :', p)
print('Exit WPLS (profit SPARK->WPLS):', we)
print('Exit DAI (0.25% PulseX fee) :', dai)
print('Profit USD @ DexScreener SPARK $0.00004028:', p * SPARK_USD_DEXSCREENER)
print()

# Dossier claimed 26.7008 DAI: it is actually 26.7008 sDAI; sDAI/DAI pool shows ~0.02229 DAI/sDAI
print('== Dossier valuation error ==')
print('sDAI/SPARK spot (SPARK per sDAI):', Decimal('404151.769779602760178365') / Decimal('723.091429452209598196'))
print('sDAI/DAI    spot (DAI per sDAI) :', Decimal('96454349853077776522') / Decimal('4327008657505009358889'))
print('26.7008 sDAI in DAI             :', Decimal('26.700811956286514422') * Decimal('96454349853077776522') / Decimal('4327008657505009358889'))
print()

# Optimize A
best = (Decimal('-1'), None)
for i in range(1, 2000):
    A = X * Decimal(i) / Decimal(2000)
    pp, _, _, _ = sandwich(A)
    if pp > best[0]:
        best = (pp, A)
lo, hi = best[1] * Decimal('0.98'), min(best[1] * Decimal('1.02'), X * Decimal('0.999'))
for _ in range(100):
    m1 = lo + (hi - lo) / 3
    m2 = hi - (hi - lo) / 3
    if sandwich(m1)[0] < sandwich(m2)[0]:
        lo = m1
    else:
        hi = m2
A_opt = (lo + hi) / 2
p_opt, _, _, we_opt = sandwich(A_opt)
print('== Free-inventory theoretical maximum ==')
print('A_opt (SPARK) :', A_opt)
print('Profit SPARK  :', p_opt)
print('Profit USD @ $0.00004028:', p_opt * SPARK_USD_DEXSCREENER)
print('Exit WPLS     :', we_opt)
print('Exit DAI      :', wpls_to_dai(we_opt))
print()

print('== On-market acquisition full cycle (start with WPLS) ==')
for A in [Decimal('500000'), A_dossier]:
    pnl, win, wout = full_cycle_from_wpls(A)
    print(f'A={A}: WPLS in {win:.6f}, WPLS out {wout:.6f}, PnL WPLS {pnl:.6f} = DAI {pnl*(R_DAI/R_WPLS):.4f} (spot)')
print()

print('== Sibling trigger 0x13ef2625 (DAI->USDC ~96.45 DAI into ~$102.7k pool) ==')
x2 = Decimal('102704.260224355882435183')
y2 = Decimal('102621.911775')
v2 = Decimal('96454349853077776521') / Decimal(10**18)
def run2(A):
    w2 = amm_out(A, x2, y2)
    xa, ya = x2 + A, y2 - w2
    vo2 = amm_out(v2, xa, ya)
    xv, yv = xa + v2, ya - vo2
    s2 = amm_out(w2, yv, xv)
    return s2 - A
best2 = max(run2(x2 * Decimal(i) / 1000) for i in range(1, 1000))
print('Max gross sandwich profit USDC (all A sampled):', best2, '(negative -> no profitable sandwich)')
print()

print('== Sibling trigger 0x4615cbbd (bSpark/WPLS forced sale 2,583,352.90 WPLS) ==')
xb = Decimal('899448484077228523130667168217290') / Decimal(10**18)
yb = Decimal('4913937500335979297732047') / Decimal(10**18)
vb = Decimal('1000000000000000000000000000000000') / Decimal(10**18)
total_b = Decimal('1000000016126630837136601752681063') / Decimal(10**18)
outside_b = total_b - xb
print('bSpark pair reserve:', xb, 'totalSupply:', total_b, 'outside pair:', outside_b, f'({outside_b/xb*100:.2f}% of reserve)')
def free_inv_b(A):
    wb = amm_out(A, xb, yb)
    xa, ya = xb + A, yb - wb
    vob = amm_out(vb, xa, ya)
    xv, yv = xa + vb, ya - vob
    s = amm_out(wb, yv, xv)
    prof = s - A
    if prof <= 0:
        return prof, Decimal(0)
    xaf, yaf = xv - s, yv + wb
    return prof, amm_out(prof, xaf, yaf)
p_out, w_out = free_inv_b(outside_b)
print('Max realized if ALL outside-pair bSpark inventory (unattainable) were free:', w_out, 'WPLS =', w_out * Decimal('0.000004773'), 'USD')
# Full cycle acquisition from same pool at A=outside
A = outside_b
win = A * yb / (F * (xb - A))
x1, y1 = xb - A, yb + win
wb = amm_out(A, x1, y1)
xa, ya = x1 + A, y1 - wb
vob = amm_out(vb, xa, ya)
xv, yv = xa + vb, ya - vob
s = amm_out(wb, yv, xv)
xaf, yaf = xv - s, yv + wb
wout = amm_out(s, xaf, yaf)
print('Full cycle from same pool (A=all outside supply) PnL WPLS:', wout - win)
