# EX-83 ION DAO — arithmetic and live-state calculations

Pinned head 78714025 (2026-12-22T01:38:18.093642977Z; hash l3TrfpcSPUwwpkIDKkxKVNUCoENwZOZlOD3qm2/VJ3U=); state reads on Osmosis LCD at heights 78714025–78714027. Prices: DefiLlama osmosis:uion $3.567802896174644 (ts 1797898078), osmosis:uosmo $0.02148069548571958 (ts 1797902585), coingecko:ethereum $1477.49401475 (ts 1797902962); CoinGecko ION $3.80 (01:24:49Z); Osmosis pool 2 spot $3.801323/ION.

## Quorum / minimum stake
- Live `stake.total_value` = `1,722,266,657` uion; `total_power_at_height()` = `1,722,266,657`; therefore 1 uion staked = 1 voting share.
- `is_passed`: quorum requires `votes.total() >= ceil(0.3 * total_weight)`.
- At proposal creation `total_weight = S + X` where `S = 1,722,266,657`, `X` = attacker stake. With only attacker abstain: `X >= ceil(0.3*(S+X))` ⇒ `X >= ceil(3S/7)`.
- `3 * 1,722,266,657 = 5,166,799,971`; `/7 = 738,114,281.571...` ⇒ `Xmin = 738,114,282 uion = 738.114282 ION`.
- `0.3 * (S + Xmin) = 0.3 * 2,460,380,939 = 738,114,281.7` ⇒ `ceil = 738,114,282 = Xmin`. `Xmin - 1 = 738,114,281` fails quorum (verified `controls.log`).
- Proposal deposit: `500,000 uion = 0.5 ION` (retained; refundable after execute via `claim_deposit`). Total uion needed in wallet before `propose`: `738,614,282 uion = 738.614282 ION`.

## Nominal capital floor (NOT executable on DEX)
- Principal + deposit at DefiLlama $3.567802896174644/ION: `738.614282 * 3.567802896174644 = $2,635.230174475555`.
- ETH funding gas at 21,000 * 60,514,227 wei = `0.0000012708 ETH = $0.0018776`.
- Binance spot trade fee 0.1% (ETH→USDT→OSMO): `$2.63523`.
- Binance OSMO withdrawal fee `0.6 OSMO = $0.012888` (min 5 OSMO = $0.1074, minConfirm 1, enabled).
- Nominal Osmosis pool swap fee 0.5% (at spot, ignoring price impact): `$13.17615`.
- Nominal all-in floor ex-price-impact = **$2,651.0563**; shortfall vs $500 = **$2,151.0563**. Actual DEX acquisition impossible (next section), so true minimum is unbounded/not finite.

## Live DEX liquidity scan (all 2,096 GAMM + 1,315 CL pools; 61 GAMM + 5 CL contain `uion`)
- Total uion reserves across every Osmosis GAMM+CL pool = `734,386,434` raw = **734.386434 ION** (liquidity_scan.json).
- Minimum stake + deposit needed = **738.614282 ION**; shortfall at 100% of ALL pool reserves = **4.227848 ION** (shortfall vs stake alone = 3.727848 ION). It is therefore impossible to acquire the required ION from Osmosis AMM liquidity at any price.
- Dominant pools: GAMM #2 (400.038176 ION / 17,698.150991 OSMO, 80/20, 0.5% fee, paired USD $380.17); CL #2252 (249.482092 ION / 630.099921 LAB, 2.5% spread; LAB spot $1.4823 from GAMM #1658 but pool #1658 holds only 35.710427 OSMO = $0.77, so LAB side is not liquidatable); CL #1100 (55.211697 ION / 7,973.892841 OSMO = $171.28); GAMM #1013 (28.670596 ION / 5,036.615320 OSMO = $108.19); all others < $8.
- Direct non-LAB paired reserve value = **$670.6888**. LAB side paper value = $934.02 but exit via LAB/OSMO pool #1658 yields only **$0.766**.
- Simulated dump of the full 1,931.931671 ION treasury into all pools (GAMM weighted formula with fees; CL paired balance upper bound): **$668.9744 gross** . Treasury nominal paper value at DefiLlama $3.5678 = **$6,892.7514** (at $3.80 = $7,341.34). Realizable exit is ~10.3× lower than paper.
- To buy $500 of ION only via GAMM #2 (best pool): x = 500/0.0214807*(1-0.005) ≈ 23,158 OSMO in; ION out = 400.038*(1-(17,698.15/(17,698.15+23,158))^(0.8/0.2)) ≈ 75.6 ION — far short of 738.6. (Exact pool math in liquidity_scan.json; all other pools add <90 ION reachable at sane size.)

## Timing / locks
- `voting_period = {time: 604800}` = **7 days**; `deposit_period = 604800`; threshold 0.5, quorum 0.3, veto 0.3.
- Voting opens immediately in `propose` because retained deposit (`500,000`) == `proposal_deposit` (`500,000`). Vote weight snapshot = `vote_starts_at.height`.
- `unstaking_duration = {time: 1,209,600}` = 14 days, BUT the same passed proposal can include `WasmMsg::Execute` on the staking contract `{"update_config":{"admin":null,"duration":null}}` because `stake.config.admin == DAO`; after execution `unstaking_duration` is `None`, so `Unstake` immediately sends principal (verified in `unlock_control.log`). Therefore best-case lock is **7 days** (proposal vote period), not 14 days.
- From pinned time 2026-12-22T01:38:18Z: earliest proposal execution = **2026-12-29T01:38:18Z** (7 days); if `update_config` included and attacker unstaked immediately after execution, principal returns same/next block. If not included, earliest claim 2027-01-05T01:38:18Z (14 days from unstake).
- `maturity_days` in verdict = 7.0 (optimized with update_config); 14.0 if using dossier-only two-step (unstake after propose without config update).

## Net if somehow acquired at nominal spot (illustrative, not executable)
- Exit cap for all 2,670.545953 ION (treasury + returned stake + deposit) ≈ $669.0 (pool paired reserves; same cap as treasury dump).
- Cost at nominal spot $2,635.23 ⇒ **-$1,966.26** before fees; **-$1,982.08** including nominal fees. If ION were already held (zero acquisition cost), max gross liquidation of treasury = **$668.97**, but selling the treasury drains the same ~$670 pool liquidity that gives pre-existing 738 ION its exit value, so incremental realizable gain is ~$1–2 at best; no valid path to $5+ net.
- `expected_profit_now_usd` in verdict.json = 0 (no executable path: required stake not acquirable); `max_profit_usd` = 668.97 (live-liquidity-capped gross treasury liquidation before unattainable acquisition cost).
