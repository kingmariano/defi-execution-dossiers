# EX-46 — Token Mill — Solana (V1 pending-staking-fee first-staker capture)

**Verdict:** **NO-GO** · **Category:** `no_go` · **Confidence:** HIGH
**State checked at:** 2026-12-22 UTC — inventory slots **484,400,329..484,400,528**; live preflight slot **484,406,802** (epoch 1121); verification slots 484,406,177..251; dossier pin slots 484,266,754..931
**Dossier:** `extractables/executable_now/EX-46-token-mill-solana-v1-staking-fee-capture.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- **Bug/path is real and live.** Token Mill Solana V1 (`JoeaR...`) accumulates trade staking fees in `Market.pending_staking_fees` while no `MarketStaking` accumulator exists. Any permissionless first staker on a fresh market can `create_staking` + `create_stake_position` + `deposit` + `claim_staking_rewards` to capture all previously accrued staking fees, then withdraw/sell and recover capital. Fresh simulation on exact mainnet deployed program reproduces the dossier's numbers bit-for-bit: top market `9MGmh...dWdFM` pending `2,290,908` lamports → gross `2,290,906` → **net `1,152,906` lamports = 0.001152906 SOL = $0.06696** (SOL $58.08).
- **Inventory is unchanged since the dossier**: 604 V1 markets; 218 with pending staking fees; **127 fresh capturable** (124 no staking account + 3 existing empty accumulator); total pending across them **71,839,618 lamports = 0.071839618 SOL = $4.172**; **25 net-positive** after non-recoverable rent + 5,000-lamport fee; total net **11,018,739 lamports = 0.011018739 SOL = $0.63997**.
- **Decisive blocker:** absolute profit is **< $5** at every level — even the **gross** pending fees across all 127 capturable markets are **$4.17 < $5**, and net after unavoidable rents is **$0.64** total (top market $0.067). The opportunity is also an intended-looking bootstrap behavior per the dossier-cited EVM sibling comment and is highly race-sensitive (first claim wins).
- **Minimum capital:** top market all-in temporary capital **3,646,950 lamports = 0.00364695 SOL = $0.2118** (only **1,138,000 lamports = $0.0661** non-recoverable rent+fee); all 25 markets **29,928,950 lamports = 0.02992895 SOL = $1.7383** (non-recoverable 27,420,000 = $1.5926). Fits $500 with no shortfall. Funding via ETH→Solana bridge works cheaply (0.002 ETH → 0.05057 SOL, ~$0.044 fees/gas; return 0.06 SOL → 0.002298 ETH, ~$0.012 fees/gas) but bridge pages cannot change the $5 profit cap.
- **Verdict:** **NO-GO (`no_go`)**, not `executable_within_budget`: economics below the brief's $5 floor, below meaningful bridge/L1 gas complexity, race/design ambiguity. Complete guarded broadcast package is still provided.

## 1. Dossier re-derivation against live state

- **Protocol / chain / program:** Token Mill V1, Solana mainnet-beta. V1 program `JoeaRXgtME3jAoz5WuFXGEndfv4NPH9nBxsLq44hk9J` (upgradeable BPFLoaderUpgradeable); ProgramData `6zsGWJiR7AB2Fvb3WB2GpY6UVQLy5p4UCo34fprSiuTk`; upgrade authority `3pWygYMy67eX2goU3CBxRTPYD8mxr9g5EvyoZC1Z74qt`; upgrade slot **324,773,385**; ELF **895,200 bytes**, SHA-256 **`c83bab75bf6c8665cf549a2bd0f35c18a993e5027590834e4a92a2eb2c0a3b21`** — identical to dossier (`evidence/v1_programdata.json`, re-fetched live `dry_run_top_market.json` hash check ok).
- **Config PDA:** `EVEVHBNUQ1gVG3LEMuJJov563CghdPdBB5nXNDHpHEA1`, owner V1 program (raw in `evidence/live_state_and_rents.json`).
- **Top market:** `9MGmhgXyza4K12y9v2Mxowd8paVGY9RJkSXqgRckWdFM`; owner V1 program; data len 368; base mint `EqcEv4eVzeXMKAwp1szsCmqZe5kcBqbqE62vi3QMVktM` (Token-2022), quote mint WSOL `So11111111111111111111111111111111111111112`; staking share 6,000 bps, creator share 2,000 bps; `pending_staking_fees = 2,290,908` at offset 344; quote ATA `Ea2WZFiU4FJwGpkW28nDH5sx591Zda92AMgcQubWAaoD` balance **2,290,910** lamports (= reserve 2 + pending 2,290,908); `MarketStaking` PDA `Ai96KJDYznaGSxw321h5urHVgF36cVgRze2SKmC5CU5i` **absent**.
- **Exact bug path (deployed program verified by simulation):** Token Mill V1 splits trade fee into protocol/creator/staking; staking share is booked to `Market.pending_staking_fees` while no accumulator exists. On a fresh market (no `MarketStaking`, or existing with `amount_staked=0,total_amount_vested=0,acc_reward_amount_per_share=0`), the first user to call `create_staking` (if absent), `create_stake_position`, `deposit`, then `claim_staking_rewards`, receives all pre-existing pending fees. No role, whitelist, signature, minimum stake, or victim action. Discriminators as in dossier: Swap `0xf8c69e91e17587c8`, create_staking `0xb8db3d428cd47085`, create_stake_position `0x5ca860856679568a`, deposit `0xf223c68952e1f2b6`, claim `0xe58daa456f5e0648`, withdraw `0xb712469c946da122`. Path is permissionless and reaches `claim` in one tx.
- **Live re-derivation:** Re-ran the deployed-program capture path at fresh slots 484,400,329..484,400,528 (`evidence/solana_v1_capture_fresh.json/.log`) and dry-run at preflight slot 484,406,802:
  - `pending_before=2,290,908`; 1-lamport buy → `base_out_raw=26,967,994`; `user_wsol_after=3,290,906`; `pending_after=0`; `gross=2,290,906`; locked rents `515,000 + 618,000 = 1,133,000`; tx fee 5,000; **net 1,152,906 lamports**; `simulation_err=null`; `unitsConsumed=251,168`; message 892 bytes / wire ~957 bytes (fits 1232).
  - Independent negative controls (`evidence/verify_controls.py`, `negative_controls.json`, log):
    - existing non-empty accumulator market `3VXW9GaPFaHYmCy9gdoqqgogMbMZhtJb661stYo2f5tR` (pending 1,500,000): `fresh=false`, **gross=-1 lamport, net=-623,001** (new depositor captures 0; loses existing-account rent 618,000 + fee 5,000 + 1 lamport).
    - existing empty accumulator `QLsJj31Yv9LtgJB2u6kbL6tNsqZkCawaSgYX9SB9gvV` (785,453 pending): `fresh=true`, gross 785,451, net **162,451** (positive control; no staking rent).
    - zero-pending fresh market: `fresh=true`, **gross=-1, net=-1,138,001** (no profit; rent dominates).
    - duplicate `claim_staking_rewards` in same tx: gross **2,290,906 identical** to single claim; second claim pays 0 (proves no double-pay loop).
    - plain buy+sell roundtrip on top market (100,000 lamports in, wrap 2,000,000): final WSOL 1,998,909 → **profit -1,091 lamports** (no direct curve drain).
- **Design ambiguity:** dossier quotes EVM sibling `TMStaking.sol` lines 211/285: "the first deposit / vesting will receive all the fees accumulated until that point." Exact source is **not present in the workspace** (UNVERIFIED exact line numbers/source; dossier `results/token-mill.json` notes). If intended design, this is not even a bug; regardless it is executable permissionless value transfer but too small.

### Difference table (dossier vs live)

| Item | Dossier at slots 484,266,754..931 | Live at slots 484,400,329..528 / preflight 484,406,802 | Difference |
|---|---|---|---|
| V1 ProgramData ELF SHA-256 | c83bab75...a3b21 | c83bab75...a3b21 (same) | none |
| V1 markets / staking accounts / stake positions | 604 / 382 / 2,139 | 604 / 382 / 2,139 | identical |
| Markets pending>0 / fresh capturable | 218 / 127 (124 no acct + 3 empty) | 218 / 127 (124 + 3) | identical |
| Capturable pending total | 71,839,618 lamports | 71,839,618 lamports | identical |
| Est. net-positive markets / total net | 25 / 11,018,739 lamports | 25 / 11,018,739 lamports | identical |
| Top market pending / quote balance | 2,290,908 / 2,290,910 | 2,290,908 / 2,290,910 | identical |
| Top gross / net | 2,290,906 / 1,152,906 lamports | 2,290,906 / 1,152,906 lamports | identical |
| SOL price / top net USD / total net USD | $57.598 / $0.0664 / $0.6347 | **$58.08** / **$0.06696** / **$0.63997** | price +0.8% |
| Rent 72/112 B / ATA 165 B | 515,000 / 618,000 / base ATA 767,350, WSOL 754,475 | **515,000 / 618,000 / ATA 754,475 each** | live ATA rent 754,475 (dossier base ATA 767,350 wrong/outdated; ATA rent recoverable by close, net unaffected) |
| Top staking account exists? | no | no | identical |
| Dossier design-ambiguity comment | cited lines 211/285 | source not in workspace | UNVERIFIED exact source |

## 2. Cross-chain funding and repatriation (ETH treasury)

Quotes via LiFi aggregator API 2026-12-22 (`evidence/lifi_quotes_*.json`). Solana has no canonical Ethereum bridge; routes are third-party/aggregator.

| Route | Protocol/contract | Asset | Fee | Time | Minimum | Failure modes |
|---|---|---|---|---|---|---|
| ETH → Solana primary | LiFi Diamond `0x1231DEB6f5749EF6cE6943a275A1D3E7486F4EaE` on Ethereum; tool `relaydepository` (Relay) | ETH→SOL | 0.002 ETH ($2.972)→0.050573563 SOL ($2.937); fees $0.0309 (LiFi fixed $0.0074 + Relay gas $0.0001 + service $0.0234) + L1 gas $0.0135 = **$0.0444** | 1 s quote | no min observed at $2.97; 0.0012 ETH ($1.783)→0.030289434 SOL with fees $0.0267 + gas $0.0167 (tight buffer over 0.02993 SOL min) | aggregator/relayer counterparty, quote/slippage, Solana congestion, route change |
| ETH → Solana fallback | Wormhole Portal (wSOL/ETH), deBridge, or CEX withdrawal (Binance/Coinbase/Kraken → Solana) | ETH/USDC→SOL | Wormhole/deBridge variable + gas; CEX withdrawal fee/min + KYC | minutes–hours | exchange minimums | smart-contract/guardian risk, wrapped asset, CEX KYC/counterparty freeze |
| Gas token acquisition | Same ETH→SOL bridge delivers native SOL (0.0506 SOL from 0.002 ETH) | ETH→SOL | included above | 1 s | above | no separate swap needed; SOL pays rent + fees; WSOL wrapped/unwrapped inside capture tx |
| Solana → ETH primary | LiFi route tool `gasZipBridge` (GasZip) | SOL→ETH | 0.06 SOL→0.002298337388 ETH ($3.4155 at $1486.06); fee $0.0087 + gas $0.0031; 0.012 SOL→0.000459578 ETH ($0.6830), fee $0.0017 + gas $0.0024; 0.04 SOL→0.001536111 ETH, fee $0.0058 + gas $0.0024 | 9 s quote | 0.00071 SOL returned 404 (no route); accumulate ≥~0.01 SOL | relayer/LP counterparty, fixed fee, Solana finality/confirmation, price slippage |
| Solana → ETH fallback | Wormhole Portal (wSOL→ETH), deBridge, CEX | SOL→ETH/USDC | protocol/bridge variable; CEX fees/KYC | minutes–hours | bridge/exchange minimums | wrapped asset, relayer/CEX counterparty |

- **Net repatriated arithmetic:** Start 0.002 ETH = **$2.972** → bridge in fees $0.0444 → **0.050573563 SOL** ($2.9373). Execute all 25 markets sequentially (requires ~0.02993 SOL temporary; 0.05057 covers with buffer): non-recoverable rents+fees 0.02742 SOL, gross collected 0.038438739 SOL, net +0.011018739 SOL → final **0.061592302 SOL** ($3.5773). Bridge back 0.06 SOL via GasZip → **0.002298337388 ETH** ($3.4155) + ~0.001592302 SOL dust ($0.0925); total value ≈ **$3.508**; **net profit after bridge fees/quote costs ≈ $0.53–$0.58** (vs $0.63997 on-chain net). Still **< $5**.
- **Minimum capital + bridge:** all-in temporary on-chain capital for top market $0.2118 (or all 25 $1.7383); recommended ETH funding 0.002 ETH ($2.972) covers all 25 with buffer. Return requires accumulating ≥~0.012 SOL for a route; current profit alone 0.01102 SOL returns ~0.00045 ETH (~$0.68) minus $0.0041 fees; no route below ~0.001 SOL.
- **Repatriation conclusion:** profit asset (SOL/WSOL) is acquirable and repatriable at low cost, unlike a no-exit token, but absolute profit stays **$0.64 gross net / ~$0.55 all-in**, below $5; bridge does not push it negative, so the decisive blocker is simply tiny absolute value (+ race/design).

## 3. Private mempool / front-running (non-EVM)

- **No general private mempool on Solana.** Transactions propagate via TPU/gossip and are ordered by the scheduled leader; there is no Ethereum-style Flashbots public mempool, and no guaranteed privacy.
- **Mitigation:** (1) keep the entire deposit→claim→withdraw→sell path in **one atomic transaction** (package does; 957 wire bytes; `ComputeBudget::SetComputeUnitLimit(400,000)` since simulation uses 251,168 CU > default 200k); (2) submit via own/direct RPC or stake-weighted TPU/staked connection where available; (3) optionally use a **Jito bundle** private relay with tip (exact current Jito block-engine endpoint/tip accounts not hardcoded/verified here — verify before use); (4) set `PRIORITY_FEE_MICROLAMPORTS` (e.g. 10,000 ⇒ ~4,000 lamports at 400k CU) to compete for inclusion; (5) monitor leader schedule/timing, do not announce target; (6) **do not split** deposit and claim into separate txs—the open `MarketStaking` between them is stealable.
- **Copycat/front-run analysis:** all 604 `Market` accounts and `pending_staking_fees` are public; indexers/searchers can see the same 127/25 target set. Any first staker who lands a tx on a market captures its pending fees. If a copycat wins, our transaction simulated at preflight would revert on claim/rent checks or land with gross 0 and lose 1,133,000 rent + 5,000 fee (~$0.066); the copycat is atomic so mid-tx theft is not needed—only first-inclusion. A Jito bundle/private path reduces visibility but leader/orderflow can still see; race risk is **H** and the 25-market set can shrink between inventory and execution.

## 4. Flashloan feasibility

- **Atomic flashloan of required capital:** unnecessary — total temporary capital is **0.00365 SOL ($0.21)** for the top market and **0.02993 SOL ($1.74)** for all 25; rent must be paid in native SOL to system accounts. A flashloan would have to source native SOL/wSOL and cover non-recoverable rents (1,133,000/market) from gross profit (2,290,906 top); in principle solvable with a lender that flash-lends native SOL/wSOL and a program receiver, but no native-SOL flashloan is identified and standard Solana lending flashloans are pool-token based; fee/transaction overhead exceeds the $0.06 top-market dust profit and user still needs priority/rent buffer. **Unnecessary; not used.**
- **Acquisition-only flashloan:** not relevant — base token is bought from the market with 1 lamport of the wrapped 1,000,000 (recovered); no external token inventory to acquire.
- **LP/receipt/PT token flashloan:** none — WSOL working capital is wrapped from SOL and recovered in-cycle; no LP/receipt token needed; no market for `MarketStaking`/`StakePosition` receipts.
- **Collateralized loop:** no leverage/lending/collateral market for Token Mill staking positions; not applicable.
- **Non-atomic substitute:** EOA can send WSOL wrap/buy/deposit/claim/withdraw/sell in separate txs, but that exposes the first-staker window and adds fees; atomic single tx is strictly better; no funding benefit beyond own dust SOL.
- **Verdict:** **flashloan unnecessary (capital is dust: $0.21 top / $1.74 all 25); no flashloan provider needed.**

## 5. Minimum capital and loopability

- **All-in minimum capital (live rents: 72B staking 515,000; 112B position 618,000; 165B ATA 754,475):**
  - Top market (`9MG...`, no staking account): WSOL working 1,000,000 (recovered in-cycle) + locked staking 515,000 + locked position 618,000 + tx base fee 5,000 + ATA rents 2×754,475 = **3,646,950 lamports = 0.00364695 SOL = $0.2118**. Non-recoverable = 1,138,000 lamports = **$0.06608** (plus optional priority fee; e.g. 4,000 lamports at 10k micro-lamports). With both ATAs already existing, temporary capital drops to 2,138,000 lamports ($0.124).
  - All 25 positive markets: one reusable WSOL ATA + one base ATA at a time (close/reopen per market): 1,000,000 working + 27,295,000 locked rents (23×1,133,000 + 2×618,000) + 125,000 tx fees + 1,508,950 ATA rents = **29,928,950 lamports = 0.02992895 SOL = $1.7383**. Non-recoverable = 27,420,000 lamports = **$1.59255**. Fits **$500** with no shortfall (uses <0.4% of budget). Including the quoted ETH→SOL funding bridge (0.0012 ETH = $1.7833 → 0.030289434 SOL), all-in ETH-funded capital for all 25 markets is **~$1.78**; top-market-only on-chain minimum is **$0.2118** (profit $0.06696).
- **Loopability:** **one-shot per market; not loopable.** Claim zeroes `Market.pending_staking_fees`; duplicate claim same tx pays 0 extra (gross identical 2,290,906); second claim reverts/no-op; only 25 positive markets exist; remaining 102 fresh capturable markets are net-negative due 1,133,000 rent (or 618,000 existing-empty) vs pending; 477 markets non-fresh/no pending. New fees accrue only from new trading; no way to self-generate profit (buy/sell roundtrip -1,091 lamports). Decay: opportunity disappears instantly when any staker claims or market trades; 25-set can shrink; stop condition pending=0/claim=0/net<`MIN_NET_LAMPORTS`. Cumulative max = 11,018,739 lamports ($0.63997).

## 6. Maximum profit and siblings

- **Live inventory (fresh, slots 484,400,329..484,400,528):** 604 V1 markets; 218 pending>0; **127 fresh capturable** total pending **71,839,618 lamports = 0.071839618 SOL = $4.1724**; **25 net-positive** total net **11,018,739 lamports = 0.011018739 SOL = $0.63997**. No significant liquidity/price-impact cap: buy is 1 lamport, sells ~26.97M raw base back to WSOL; gross profit is fixed by pending fees; top market quote balance 2,290,910 lamports; each market's base pool is tiny but roundtrip simulation succeeds.
- **Optimized target:** the max is fixed by pending fees (can't choose larger size to extract more; only way to increase is accrue more fees). Top 25 table (all amounts lamports; USD at $58.08/SOL):

| # | Market | Pending staking | Gross | Locked rent | Net | Net USD | Staking state |
|---:|---|---:|---:|---:|---:|---:|---|
| 1 | `9MGmhgXyza4K12y9v2Mxowd8paVGY9RJkSXqgRckWdFM` | 2,290,908 | 2,290,906 | 1,133,000 | 1,152,906 | 0.0670 | new |
| 2 | `GTnR9TNasHJitupY4XHEgSnBLkJJb6vQsmRkqYGjftcU` | 2,000,000 | 1,999,998 | 1,133,000 | 861,998 | 0.0501 | new |
| 3 | `C3qv4hgCE29oPM346F2G96fB29fPnUoWixXLyNLzmtt6` | 1,767,271 | 1,767,269 | 1,133,000 | 629,269 | 0.0365 | new |
| 4 | `DpqwssxBt7kbcVZfYKeyoXp8wN9nqwVGCAXSPKRmG6WG` | 1,664,100 | 1,664,098 | 1,133,000 | 526,098 | 0.0306 | new |
| 5 | `3Fy2uvp9rCqWBZB4XL6BYUwD9KeWE8oqDi1mjSg7sd5C` | 1,636,363 | 1,636,361 | 1,133,000 | 498,361 | 0.0289 | new |
| 6 | `4NU3zHfuW6THwwYEeTBkf565zDNHoDrjJTe2btQCi5jK` | 1,636,363 | 1,636,361 | 1,133,000 | 498,361 | 0.0289 | new |
| 7 | `5PPFesJxr4AJ4wHDULAiXMsMWCGQsiJfR6JV9B4dGZrn` | 1,636,363 | 1,636,361 | 1,133,000 | 498,361 | 0.0289 | new |
| 8 | `5QjgotXuCQxeFMeBRoiUgoeD4uyJGPRPkWosrdDFhs9x` | 1,636,363 | 1,636,361 | 1,133,000 | 498,361 | 0.0289 | new |
| 9 | `73tSTt3RZq583XETVpzxwucu9VKpYohF1vxQQhtCyNdF` | 1,636,363 | 1,636,361 | 1,133,000 | 498,361 | 0.0289 | new |
| 10 | `88baRZPoPzUEMrZrEP9qKhmRW1WDksprDA2vzFSxYSWG` | 1,636,363 | 1,636,361 | 1,133,000 | 498,361 | 0.0289 | new |
| 11 | `CXHuDe8CGpTxegaciT3MBUrFbHGbCRmFtCCKzvirsea4` | 1,636,363 | 1,636,361 | 1,133,000 | 498,361 | 0.0289 | new |
| 12 | `DoDDz4ME71jSNscMoLf6Vgrh55itSDE6F1DUT4KrnmFW` | 1,636,363 | 1,636,361 | 1,133,000 | 498,361 | 0.0289 | new |
| 13 | `EBkBNzyz8a8K8QwDmdiXxAEBSSnzdwuWtkUCnP2ppiMf` | 1,636,363 | 1,636,361 | 1,133,000 | 498,361 | 0.0289 | new |
| 14 | `GADA2VoxF8KvK1c7UU6evjTzCtYTtEvvGrj7RsBH8o5K` | 1,636,363 | 1,636,361 | 1,133,000 | 498,361 | 0.0289 | new |
| 15 | `3un7VNjJ51k4DEFvsd2KZPEeZvrXFDwrQYvf28TXyQD3` | 1,636,360 | 1,636,358 | 1,133,000 | 498,358 | 0.0289 | new |
| 16 | `62VWu2vVPr3FjJNJzPjd8CmSju9EUN3EviBn7t46y6aH` | 1,600,000 | 1,599,998 | 1,133,000 | 461,998 | 0.0268 | new |
| 17 | `CNm3HEtTkpthLRC2zqEko1Qye9wGj7pnH58eF3hqJ4We` | 1,600,000 | 1,599,998 | 1,133,000 | 461,998 | 0.0268 | new |
| 18 | `9c81qCJ9fUGvMj62QT5VCofjoAgEKp1X7z5kGoR4jaxU` | 1,500,000 | 1,499,998 | 1,133,000 | 361,998 | 0.0210 | new |
| 19 | `2SevasSLM1xQWqhnXF4cqwFMv8BrhVpuA7ZbVvWWLzdS` | 1,439,997 | 1,439,995 | 1,133,000 | 301,995 | 0.0175 | new |
| 20 | `6Ptut3kjt8izRbwLLS7qeuw5TNm6q4KC83S6RyAky9rD` | 1,309,090 | 1,309,088 | 1,133,000 | 171,088 | 0.0099 | new |
| 21 | `BM1wmtBJ2rGfveS8WQDMkiUEbQCvBcpdjxHUFya5kuQz` | 1,309,090 | 1,309,088 | 1,133,000 | 171,088 | 0.0099 | new |
| 22 | `DZZHXrSiWEadNUrdUxaPsXKE2LkVBefWCD2H2e5hsfpX` | 1,309,090 | 1,309,088 | 1,133,000 | 171,088 | 0.0099 | new |
| 23 | `B4UfmPZ3iFXQUeZdtAB9qD75D2WUcmGoKZU9Dgkai4tU` | 1,208,955 | 1,208,953 | 1,133,000 | 70,953 | 0.0041 | new |
| 24 | `QLsJj31Yv9LtgJB2u6kbL6tNsqZkCawaSgYX9SB9gvV` | 785,453 | 785,451 | 618,000 | 162,451 | 0.0094 | existing empty |
| 25 | `8iei1s6xhodeavumFSrauHgBwjGAuVBti6LWtqAixnQN` | 654,845 | 654,843 | 618,000 | 31,843 | 0.0018 | existing empty |
| **Total** | 25 markets | **38,438,789** | **38,438,739** | **27,295,000** | **11,018,739** | **0.63997** | 23 new + 2 empty |

  *(Sum pending 38,438,789 minus 25×2 lamports = gross 38,438,739; rents 27,295,000; fees 125,000; net 11,018,739.)*
- **Sibling / component table:**

| Target/component | Chain | Address | TVL/liquidity | Est. extractable now | Status/evidence |
|---|---|---|---:|---:|---|
| Solana V1 program (all markets) | Solana | `JoeaRXgtME3jAoz5WuFXGEndfv4NPH9nBxsLq44hk9J` | 604 markets; 71.84M lamports ($4.17) fresh pending | **net $0.63997** (25 mkts; top $0.06696) | fresh live simulation; positive |
| Solana V1 non-fresh/non-positive markets | Solana | same program | 102 fresh net-negative + 477 non-fresh/pending0 | $0 / negative after rent | fresh inventory; negative |
| Solana V2 program | Solana | `JoeGXemoPqPeGPEXA3Z3UbjoPoGqqfbg8PD58M7Rqj2` | 716 markets, 545.116891875 SOL WSOL (dossier) | $0 for this path | dossier negative: V2 fee_reserve address-constrained, no pending-staking first-staker; exact live re-enumeration not repeated (UNVERIFIED freshness) |
| Avalanche V1 factory (1128 markets) | Avalanche | factory `0x501ee2D4AA611C906F785e10cC868e145183FCE4` | 4,550.54282959907 WAVAX total (dossier) | $0 | dossier fork/invariant: reserves == liabilities, 0 excess; 2/5 Safe admin; audits fixed; live re-enumeration not repeated (UNVERIFIED freshness) |
| Monad V2 factory (191 markets) | Monad | factory `0xe70d21aD211DB6DCD3f54B9804A1b64BB21b17B1` | 92,541.06864164764 WMON (dossier) | $0 | dossier fork/invariant: reserves exact; 2/5 Safe; live re-enumeration not repeated |
| Solana V1 other entry points | Solana | same V1 program | — | $0 | buy/sell roundtrip -1,091; wrong fee_reserve rejected (V2); duplicate claim no double pay; non-fresh acc no capture |
| Total across all components | | | | **$0.63997 net now; even gross 127 fresh = $4.172 < $5** | cap = pending fees + non-recoverable rent + race |

- **What caps total:** accrued pending fees (only $4.17 gross across all 127 capturable fresh markets), non-recoverable rents 1,133,000/618,000 per market, race/first-claim state mutability, and design ambiguity. No liquidity/exit cap (SOL is canonical); bridge costs tiny (~$0.05). No route to $5 at current state.
- **Duplicate/overlap check:** searched `extractables/` and `execution-campaign/reports/` for Token Mill/`JoeaR`/`pending_staking_fees`; only EX-46 mentions it. No other EX covers Token Mill (nearest launchpad findings are different protocols/mechanisms). No duplicate.
- **Arithmetic:** `gross = pending_before - 2 lamports` (buy fee rounding observed for all 25); `net = gross - (position_rent 618,000 + [if no staking: 515,000]) - base_fee 5,000`; `pending total 71,839,618`; `sum gross 38,438,739`; `sum net 11,018,739`; USD at $58.08/SOL: top `1,152,906/1e9*58.08 = $0.06696`, total `11,018,739/1e9*58.08 = $0.63997`, all pending `71,839,618/1e9*58.08 = $4.17245`.

## 7. Timing, locks and maturity

- **Gate:** must be the **first staker** on a fresh market (`MarketStaking` absent or all-zero empty accumulator). No role/oracle/epoch/keeper/victim; permissionless; can be triggered immediately by anyone. Cannot be manufactured permissionlessly to increase fees without paying more in trade fees than the 10%/per-market split returns. Next event: any competitor transaction (claims/initializes) or new trades changing pending; top market at snapshot has no staking account and pending unchanged across ~134k slots (~? 1 day+), but state mutable every slot.
- **Locks >24h:** **none.** Capture is one atomic transaction; `MarketStaking`/`StakePosition` rents are permanently locked (not time-locked); WSOL/ATA rent recoverable immediately. Maturity **0 days**.
- **Dated calendar (UTC):** T0 2026-12-22 ~00:45Z inventory/preflight → fund via ETH→SOL bridge (quote 1 s; wallet confirmation minutes) → wrap/buy/deposit/claim/withdraw/sell one tx per market (top 25; seconds to minutes) → bridge return Solana→ETH (quote 9 s) → done. Race window per market is one transaction/slot; no epoch/delay to shorten; no >24h lock exists.
- **Can wait be shortened/bypassed?** N/A (no lock). Waiting is strictly worse: others can claim; fees only grow with third-party trade volume.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: non-fresh accumulator, claim 0, program upgrade | L–M (program upgrade authority exists; hash unchanged) | M (rents+fee lost ~$0.066/market) | preflight ProgramData ELF SHA-256, market owner, quote mint, staking fresh check; simulate before send; max single market first | program could upgrade between preflight and send; accumulator state can change same slot |
| Design intent: first-staker bootstrap is documented behavior | M (EVM sibling comment; exact source UNVERIFIED) | M (reputational/legal no bug) | treat as documented ambiguity; not a reason for GO | parent may reclassify as intended design |
| Market: SOL price, tiny base token liquidity, sell slippage | L (quote exact sim; roundtrip -1,091 lamports) | L ($0.067/market) | 1-lamport buy, sell same tx; simulate; no external swap needed | base token price could move; trade fee costs |
| Execution: wrong cluster, RPC failure, expired blockhash, tx size/CU, key handling | M | M (fee/rents lost ~$0.066; key safety critical) | genesis hash check; ProgramData hash; 957B wire <1232; CU 400k; dry-run; env-only key; never log key | leader drop/congestion; user key compromise |
| MEV/front-running: copycat first staker takes pending fees; leader reorder/censor | **H** (public state, permissionless, 127 markets visible) | M ($0.067 top / $0.64 total limit; loser loses rents+fee) | single atomic tx; priority fee; Jito/private bundle optional; monitor leader; do not split | no private mempool; any searcher can race; set can shrink instantly |
| Bridge: Solana↔ETH third-party relay/GasZip/Wormhole counterparty, delay, wrapped asset | M | M (bridged $2.97 capital at risk; profit dust) | small amount; split; canonical/CEX fallback; check quote | relayer insolvency, route unavailable (0.00071 SOL 404), price slippage |
| Regulatory/legal: SOL/WSOL, sanctions, CEX KYC fallback, DEX/local law | L | L (dust; on-chain protocol) | no CEX fallback if KYC-averse; sanctions screening; tiny amounts | jurisdiction/OFAC; design intent dispute |
| Counterparty: program upgrade authority `3pWyg...`, team could upgrade/pause/change config | L–M | M (can block path; no funds locked in program beyond rents) | verify ELF hash; execute quickly; monitor upgrade slot | authority can upgrade anytime |
| Race on rents: other staker creates MarketStaking before our deposit? | H on popular markets | M (our tx reverts if non-fresh check in script; on-chain deposit could allocate 0; claimant first) | preflight at latest slot; one atomic tx; small size; top10 market selection | state can change between simulation and inclusion; no lock to guarantee |

- **Worst-case loss:** top-market attempt if tx lands with gross 0 or loses race = non-recoverable `MarketStaking` 515,000 + `StakePosition` 618,000 + tx fee 5,000 = **1,138,000 lamports = 0.001138 SOL = $0.06608** (plus optional priority fee ≤~4,000 lamports; ATA rents 1,508,950 recoverable by closing ATAs; if ATAs left open value retained, not lost). All 25 markets if every race lost = **27,420,000 lamports = 0.02742 SOL = $1.59255** + bridge round-trip fees ~$0.05–$0.08; working WSOL 1,000,000 and ATA rents recoverable; worst-case all-in loss from $2.97 ETH funding ≈ **$1.65**, not only upside. Transaction that fails simulation/signed send before landing loses only fee (~5,000 lamports + priority, <$0.001).

## 9. Execution package

- **Files:** `broadcast/README.md`, `broadcast/run.sh`, `broadcast/token_mill_lib.py`, `broadcast/token_mill_execute.py` (no vendored libs needed; no `__pycache__`).
- **Exact commands:**
  - `cd broadcast; export SOLANA_RPC_URL=https://api.mainnet-beta.solana.com; export SOLANA_USER_PUBKEY=<your-or-demo-pubkey>; ./run.sh` → dry-run default (read-only `simulateTransaction`, no tx sent, no key needed).
  - Or `python3 token_mill_execute.py --dry-run --market 9MGmhgXyza4K12y9v2Mxowd8paVGY9RJkSXqgRckWdFM`.
  - Broadcast only if intended: `export SOLANA_KEYPAIR_PATH=...; export PRIORITY_FEE_MICROLAMPORTS=10000; CONFIRM_BROADCAST=YES ./run.sh` (or `MARKET=<pubkey>` per market; loop top 25 from table). Script reads keys from env only; never hardcoded/logged.
- **Preflight checks:** Solana mainnet-beta genesis hash `5eykt4UsFv8P8NJdTREpY1vzqKqZKvdpKuc147dw2N9d`; ProgramData ELF SHA-256 `c83bab...`; market owner V1 program; quote mint WSOL; base mint owner Token/Token-2022; `pending_staking_fees > 0`; `MarketStaking` absent or all-zero fresh accumulator; user SOL balance ≥ temporary capital incl locked rent+fee+priority+missing ATA rents; simulation success; net ≥ `MIN_NET_LAMPORTS` (default 1,000); message size ≤1232.
- **Expected output (dry-run verified):** preflight slot 484,406,802 epoch 1121; hash ok; pending 2,290,908; quote balance 2,290,910; staking absent; `required_temporary_lamports=3,646,950`; simulation `base_out_raw=26,967,994`, `user_wsol_after_lamports=3,290,906`, pending after 0, gross 2,290,906, locked rent 1,133,000, base fee 5,000, net **1,152,906**, `unitsConsumed` 251,168, message bytes 892, wire estimate 957. Priority fee 10,000 micro-lamports ⇒ 4,000 lamports, net 1,148,906.
- **Abort conditions:** wrong genesis/cluster; ELF hash mismatch; wrong owner/quote mint; pending 0; non-fresh staking state; insufficient SOL; simulation error; net below floor; signed simulation error; expired blockhash/send error; wrong tx size. Never proceed if dry-run values differ materially (race/state changed).
- **Simulation/fork evidence:** `evidence/dry_run_top_market.json/.log`, `evidence/run_sh_dry_run.log`, `evidence/solana_v1_capture_fresh.json/.log`, `evidence/negative_controls.json`, `evidence/verify_controls.log`; deployed-program `simulateTransaction` on mainnet state (no local Solana fork available; exact program ELF executed by mainnet simulator).
- **Private mempool submission:** no general private mempool on Solana; package builds one atomic tx; submit via RPC; optional Jito bundle/priority fee as README §private-mempool (exact Jito endpoint/tip accounts not hardcoded; verify).
- **Rollback/exit:** capture tx atomic; if it fails/lands with claim 0, no principal lost beyond locked rents+fee; working WSOL wrapped in tx is unwrapped/sold back; ATA rents recoverable by closing base/WSOL ATAs (`closeAccount`; not in package, optional); if partial split variant left base in user ATA, sell/close manually; do not recreate `MarketStaking` on already-claimed market.

## 10. Verdict and reasoning

**NO-GO — category `no_go`.**

- **Decisive numbers:** top market net **1,152,906 lamports = $0.06696**; all 25 net-positive markets **11,018,739 lamports = $0.63997**; even gross fees across all 127 fresh capturable markets **71,839,618 lamports = $4.1724 < $5**. Min capital $0.21 (top) / $1.74 (all 25) fits $500, and bridge/repatriation costs are small (~$0.05), but absolute profit cannot reach $5.
- **Single blocking fact:** **total gross extractable pending fees across the entire live capturable opportunity are $4.17, and net after unavoidable rent is $0.64 — below the brief's $5 NO-GO threshold**; plus first-staker race (H), mutable state, and design-ambiguity evidence. No loop can scale it (one-shot per market, 25 markets, duplicate claim 0, self-trade loses).
- **What would change the verdict:** (a) new trading accrues pending fees so net-positive sum > ~$5 (need ~8× current net / ~0.086 SOL net; possible over time if markets trade); (b) SOL price rises to >~$454 (for 0.011 SOL net = $5) or significantly more fee volume; (c) if campaign treats explicit first-depositor bootstrap as intended design, it becomes NOT_EXTRACTABLE/design, not GO; (d) if a larger fresh pending market appears with fees > rent + $5, re-run inventory and report; currently none. Not GO now.
- **Residual caveats for parent:** design intent from EVM `TMStaking.sol` lines 211/285 is dossier-cited and not present in workspace (UNVERIFIED); Solana V2/Avalanche V1/Monad V2 negative sibling coverage is from dossier artifacts not re-enumerated live in this pass (UNVERIFIED freshness; V2 program account exists); Solana reads span slots 484,400,329..528 (inventory), 484,406,177..251 (controls), 484,406,802 (dry-run preflight) rather than one archive slot; LiFi/GasZip quotes off-chain not executed; Jito endpoint/tip not verified/hardcoded; dossier base ATA rent 767,350 vs live 754,475 (recoverable, does not change net).

## 11. Evidence index

| File | Contents / pinned slots |
|---|---|
| `evidence/solana_v1_capture_fresh.json` / `.log` | Fresh inventory + 25 positive full simulations at slots 484,400,329..484,400,528 (604 markets, 127 capturable, 71,839,618 pending, 11,018,739 net) |
| `evidence/slot_epoch.json` | Live slot 484,400,104 / epoch 1121 / block height 462,401,504 |
| `evidence/live_state_and_rents.json` | Slot 484,405,124: rent exempt values (515,000/618,000/754,475), top market raw account + decoded fields + quote balance 2,290,910, top staking absent, top25 freshness check |
| `evidence/v1_programdata.json` | ProgramData account metadata, upgrade slot 324,773,385, authority, ELF 895,200 B SHA-256 `c83bab...` |
| `evidence/dry_run_top_market.json/.log` | Guarded package dry-run preflight slot 484,406,018 / sim 484,406,020: pending 2,290,908, gross 2,290,906, net 1,152,906, CU 251,168, msg 892 B, unsigned message base64 |
| `evidence/run_sh_dry_run.log` | `run.sh` dry-run at slot 484,406,802 through `run.sh` genesis gate |
| `evidence/negative_controls.json` / `verify_controls.log` | Slot 484,406,177..251: existing non-empty acc gross -1/net -623,001; empty acc positive net 162,451; zero-pending fresh net -1,138,001; duplicate claim gross identical; buy/sell roundtrip -1,091 lamports |
| `evidence/verify_controls.py` | Reproducible negative control script (imports `broadcast/token_mill_lib.py`) |
| `evidence/calculations.json` | Prices, inventory, top/all25/min capital, all127 gross, bridge quotes, arithmetic |
| `evidence/lifi_quotes_realistic.json`, `lifi_quotes_solana.json`, `lifi_quotes_min_capital.json`, `lifi_quotes_return_sizes.json` | Raw LiFi/Relay/GasZip quotes for ETH↔Solana at multiple sizes/fees/durations |
| `broadcast/...` | README.md, run.sh, token_mill_lib.py, token_mill_execute.py |

**UNVERIFIED / blockers:**
- Exact EVM `TMStaking.sol` source lines 211/285 cited in dossier not in workspace/re-fetched; design-intent ambiguity unresolved.
- Solana V2 716 markets / Avalanche V1 1128 / Monad V2 191 negative checks are dossier artifact claims; not re-enumerated live here (V2 program account existence checked only). No live freshness proof of their full TVL in this pass; however primary path is V1 and its full live inventory is verified.
- Solana public RPC state is not a single archive slot; slot ranges recorded above. All top-market numbers were re-confirmed across inventory, controls and dry-run.
- LiFi/GasZip quotes are off-chain aggregator quotes, not executed; 0.00071 SOL return returned 404 (no route); exact bridge contracts/relay addresses in quote flow were not all decoded on Solana (primary Ethereum diamond `0x1231...` verified code; GasZip internal program/program accounts not independently verified).
- Jito bundle endpoint/tip accounts not verified/hardcoded in package; optional mitigation only.
- Zeta/ZRC etc. irrelevant to EX-46.
