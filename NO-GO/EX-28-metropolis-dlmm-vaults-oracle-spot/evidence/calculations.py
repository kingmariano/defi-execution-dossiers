#!/usr/bin/env python3
"""EX-28 Metropolis DLMM Vaults live-state arithmetic (Sonic pin 84435990). No network calls."""
from decimal import Decimal, getcontext
import math, json, statistics
getcontext().prec = 50

# Live vault state at 84435990 (see rpc_reads.json / fork log)
X_sats = Decimal(2958449)                    # strategy WBTC balance (sats)
Y_usd  = Decimal('212097744793432018053') / Decimal(10**18)  # USSD
FAIR_USSD_PER_WBTC = Decimal('44829.34909772011018')  # from lens at pin (PoC log startVal)
X_usd = X_sats / Decimal(10**8) * FAIR_USSD_PER_WBTC
V_total = X_usd + Y_usd
RATIO = Decimal('0.9570')  # max guard-passing lens WBTC ratio at 9000 sats; 10000 sats=0.9512 fails
DELTA = (Decimal(1) - RATIO) * X_usd
R_AUM = Decimal('0.05') / Decimal(365)  # 500 bps annual, capped at 1 day (0.05/365 per rebalance max)

def attack_net(d):
    """Net attack P&L in USSD after 1-day-max AUM fee, before bridge/exit."""
    Vp = V_total - DELTA
    return (Decimal(1) - R_AUM) * DELTA * d / (Vp + d) - R_AUM * d

def out_ussd(d):
    Vp = V_total - DELTA
    return (d / (Vp + d)) * (Y_usd + d)

def out_wbtc_sats(d):
    Vp = V_total - DELTA
    return (d / (Vp + d)) * X_sats

print('== Live target vault ==')
print('X WBTC sats:', X_sats, 'X value USSD:', X_usd)
print('Y USSD:', Y_usd, 'Total value USSD:', V_total)
print('Max guard-passing drop (9570 bps):', DELTA, 'USSD')
print('1-day-max AUM fee rate:', R_AUM)
print()

print('== Fork-proven sizes (attack-only net, 1-day max fee) ==')
for d, fork in [(Decimal(300), Decimal('9.516271673963804498')), (Decimal(500), Decimal('14.272819738056206193')), (Decimal(7000), Decimal('46.035435760509009523')), (Decimal(20000), Decimal('50.278458428492761780'))]:
    print(f'd={d}: model={attack_net(d):.6f} USSD, fork={fork} USSD, outY={out_ussd(d):.2f} USSD, outX={out_wbtc_sats(d):.0f} sats')
print()
print('Negative control (no manipulation, d=20000): -2.740608918860675944 USSD (fork-proven; AUM fee only)')
print()

# optimize size without exit cap
Vp = V_total - DELTA
dstar = Decimal(str(math.sqrt(float((Decimal(1)-R_AUM)*DELTA*Vp/R_AUM)))) - Vp
print('== Model optimum (no exit-liquidity cap) ==')
print('d*:', dstar, 'attack-only net:', attack_net(dstar))
print('At d=20,000 outY=18,816 USSD -> exceeds USSD/USDC pair exit (20,000 USDC buy and 18,816 USSD sell revert out-of-liquidity)')
print('At d=7,000 outY=5,952 USSD -> primary pair sold 5,953 USSD for ~5,951 USDC in fork (0.036% loss)')
print()

# Bridge/exit estimates from Relay quotes JSON (summary constants)
print('== Bridge/exit cost model (live Relay quotes 2026-12-22) ==')
RS = json.load(open('evidence/relay_quotes.json')) if __import__('os').path.exists('evidence/relay_quotes.json') else {}
if not RS:
    RS = json.load(open('[local-workspace]/execution-campaign/reports/EX-28-metropolis-dlmm-vaults-oracle-spot/evidence/relay_quotes.json'))
for k in ['usdc_eth_to_sonic_200','usdc_eth_to_sonic_300','usdc_eth_to_sonic_20000','usdc_sonic_to_eth_200','usdc_sonic_to_eth_300','usdc_sonic_to_eth_50','usdc_sonic_to_eth_20000','wbtc_eth_to_sonic_10000sats','wbtc_sonic_to_eth_10000sats','wbtc_sonic_to_eth_500000sats','wbtc_sonic_to_eth_2400000sats']:
    if k in RS:
        r=RS[k]; print(k, 'impact $', r['totalImpactUsd'], '(', r['totalImpactPct'], '%) timeEstimate', r['timeEstimate'])
print()

def wbtc_exit_cost(sats):
    usd = (sats + Decimal(9000)) / Decimal(10**8) * Decimal('44972')
    # approximations from Relay quotes: ~4% at $4.5, 1.07% at $225, 1.13% at $135, 1.93% at $1080
    if usd < Decimal('10'): return usd * Decimal('0.04')
    if usd < Decimal('300'): return usd * Decimal('0.011')
    if usd < Decimal('700'): return usd * Decimal('0.012')
    return usd * Decimal('0.019')

def allin_net(d):
    a = attack_net(d)
    inbound = Decimal('0.000965') * d + Decimal('0.03') + Decimal('0.00037') * d
    ussd_out = out_ussd(d)
    exit_cost = (Decimal('0.00037') * ussd_out           # Metropolis USSD->USDC swap loss (~0.036%)
                 + Decimal('0.00095') * ussd_out + Decimal('0.04')  # Relay USDC Sonic->ETH
                 + wbtc_exit_cost(out_wbtc_sats(d))       # Relay WBTC Sonic->ETH
                 + Decimal('0.0005') * (out_wbtc_sats(d) / Decimal(10**8) * Decimal('44972')))
    return a - inbound - exit_cost, a, inbound, exit_cost

print('== All-in net estimate after bridge/exit costs ==')
for d in [150,200,224,250,300,400,480,500,1000,2000,2687,5000,7000,10000,12000,14000,23350]:
    n,a,ib,ex = allin_net(Decimal(d))
    print(f'd={d}: attack={a:.2f}, inbound={ib:.2f}, exit={ex:.2f}, all-in net={n:.2f} USSD/USD, outY={out_ussd(Decimal(d)):.0f}')
lo, hi = Decimal(1), Decimal(1000)
for _ in range(100):
    mid = (lo + hi) / 2
    if allin_net(mid)[0] > 5: hi = mid
    else: lo = mid
print('Min deposit for all-in net > $5 (estimated):', round(float(hi), 2), 'USSD; + 9000 sats WBTC ($4.03) + fees -> ~$', round(float(hi) + 4.4, 2))
print()

# Rebalance history stats
rb = json.load(open('[local-workspace]/execution-campaign/reports/EX-28-metropolis-dlmm-vaults-oracle-spot/evidence/rebalances.json'))
ts = [r['timestamp'] for r in rb]
gaps = [(ts[i]-ts[i-1])/3600 for i in range(1, len(ts))]
print('== Operator rebalance history (RangeSet logs) ==')
print('count:', len(rb), 'last:', ts[-1], 'avg gap h:', round(sum(gaps)/len(gaps), 2), 'median h:', round(statistics.median(gaps), 2), 'max h:', round(max(gaps), 2))
print('gap hours sorted:', [round(g,2) for g in sorted(gaps)])
