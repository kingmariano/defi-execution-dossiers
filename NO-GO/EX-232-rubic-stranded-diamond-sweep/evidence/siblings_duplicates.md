# EX-232 siblings / duplicates (checked 2026-12-30)

- `pocs/INDEX.csv`: only EX-232 matches Rubic (no other dossier for this protocol). `execution-campaign/reports/EX-01..EX-223`: no prior Rubic report. Related method (stranded-balance sweep) appears in EX-220 Guave (different protocol/chain/contract; NO-GO), not a duplicate target.
- Same protocol / same bytecode: 47 live Rubic diamonds share code families; dossier lineage `research/campaigns/remaining-defi-categories/addresses/rubic.json`. We freshly re-verified the 10 value-bearing chains below (all codehash 0x7afba65d…9695, same owner, same zero-fee integrator):
  - Hemi 0xDEDC96a5…3BB228: USDC.e+USDT $0.9772 exit-adjusted, sweep eth_call OK, fork PASS, est. extractable $0.977 local (negative after bridge).
  - Metis 0xAf14797C…edBA1: WETH+USDT $0.2867, sweep OK, fork PASS, est. $0.275 local net.
  - Scroll 0xAf14797C…edBA1: sETHFI+WBTC+USDT $0.0566, sweep OK, est. $0.057 local net.
  - Manta 0xAf14797C…edBA1: USDC $0.2120, sweep OK, est. $0.212 local net.
  - Taiko 0xAf14797C…edBA1: USDC.e+USDT $0.1755, sweep OK, est. $0.171 local net.
  - Linea 0xAf14797C…edBA1: WBTC $0.0352, sweep OK, gas $0.1148 → net -$0.0796 (skip).
  - Berachain 0xAf14797C…edBA1: WETH $0.0387, sweep OK, est. $0.039 local net.
  - Flare 0xAf14797C…edBA1: WETH+USDC.e+USDT exit quote ~$0.1814, sweep OK, est. $0.179 local net.
  - PulseChain 0x6AA981bF…E8d3: 1100 PLS + DAI $0.0061, native+DAI sweep OK, est. $0.005 local net.
  - Polygon zkEVM 0x6AA981bF…E8d3: ATF+stMATIC $0.2076 nominal (ATF mark UNVERIFIED fresh), stMATIC sweep OK; head frozen at 33391890.
- Other Rubic deployments (mainnet, Base, Arbitrum, Optimism, Polygon, BSC, zkSync, etc.): dossier excluded them after full scan (dust only; mainnet AIT/KNINE/WEPE/HEX ~$0.039, Base 48 dust <$0.001, Optimism 0, others 0/1-wei). We did not re-enumerate all 47 non-value chains; dossier evidence `core_chain_scan.json` and `rubic_mainnet_diamond_balances.json`. Mainnet sweep gas > $1 vs $0.039 dust; not viable.
- Mainnet ERC20Proxy 0x3335733c…: holds accidental tokens (~$4 earlier) but no public sweep/withdraw (only startViaRubic/owner setDiamond); not part of this path.
- Bound on total: fixed current balances on all 10 chains; no repeatable emission/epoch. After sweep diamond balances are zero; future accidental transfers only.
