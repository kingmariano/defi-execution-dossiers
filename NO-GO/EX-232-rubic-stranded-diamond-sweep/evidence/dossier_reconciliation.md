# EX-232 dossier vs fresh live state (2026-12-30)

Dossier pins: Hemi 6045405, Metis 23694528, Scroll 37292620, Manta 10418761, Taiko 15883369, Linea 33011765, Bera 30698524, Flare 77824060, Pulse 28417480, zkEVM 33391890.
Fresh pins (raw in `live_fresh_reads.json` / `pins.json`): Hemi 6060654, Metis 23707052, Scroll 37384098, Manta 10437061, Taiko 15974785, Linea 33034439, Bera 30789828, Flare 77987466, Pulse 28435168, zkEVM 33391890 (unchanged chain head; timestamp 2026-07-03T15:55:44Z).

Dossier said X at block B; live observation at block C; difference:
| Item | Dossier | Fresh live | Reconciliation |
|---|---|---|---|
| Diamond codehash (all 10) | 0x7afba65d…9695 | identical on all 10 | No upgrade/fix |
| Owner (all 10) | 0x00009cc2…eE8e | identical on all 10 | No admin change |
| Zero-fee integrator 0x51c2… | [true,0,0,0,0] | raw `integratorToFeeInfo` 5-word return: word0=1, words1-4=0 on every chain | Fee gate still open |
| Token/native balances | listed totals | identical raw balances on every chain (all 19 token lots + 1100 PLS) | Nobody has swept; state still vulnerable |
| Sweep reachability | 11/11 CI fork tests at dossier pins | Fresh `eth_call` succeeds for all 18 ERC-20 lots + Pulse native; fresh fork Hemi/Metis 3/3 PASS incl. integrator control | Still reachable |
| zkEVM chain status | reachable via drpc | Head frozen at 33391890 since 2026-07-03T15:55:44Z; fresh stMATIC eth_call succeeded, ATF eth_call timed out (RPC timeout, same state/code as prior fork PASS); balances static | Chain appears halted; dossier did not note this |
| Gross economics | $2.2064 nominal | Nominal $2.8059 at fresh DefiLlama marks; Flare nominal $0.8103 vs on-chain DEX exit ~$0.1814 (48.6004 WFLR @ $0.003732); exit-adjusted gross $2.1770 | Dossier used DEX quote for Flare ($0.1915) and nominal marks for other chains; Flare nominal overstates by 4.5× |
| Gas USD | $0.0423 | $0.1373 using fresh eth_gasPrice (Linea 480,000,000 wei → $0.1148 vs dossier $0.0193; Linea net = -$0.0796) | Dossier gas stale/mispriced on Linea; Linea should be skipped |
| Net | $2.1641 | Exit-adjusted net $2.0397 all 10; optimal local net skipping Linea $2.1193; nominal-upper-bound net skipping Linea $2.7482 | Still <$5 GO floor before any bridge/repatriation; all-in ETH-treasury net ≤ $0 |
| Pulse price | PLS $4.1077e-6 | WPLS $4.8967e-6 (DefiLlama) / coingecko PLS $1.139e-5 | Fresh valuation $0.0061 nominal, still dust |
| Flare DEX quote | 48.600413160306505598 WFLR | Fresh getAmountsOut(USDC.e 0.139051)=31.86004857311844559 WFLR; fresh WETH/USDT calls timed out on public RPC (UNVERIFIED fresh, dossier pin quote used) | Exit value ~$0.18, not nominal $0.81 |
| ATF price | $0.050351139 | No fresh DefiLlama price; dossier mark carried as UNVERIFIED | $0.1295 nominal; even zeroed total remains <$5 |
