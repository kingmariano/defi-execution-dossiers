# EX-84 — Riddle — XRPL EVM

**Verdict:** NO-GO · **Category:** no_go  
**Confidence:** HIGH · **State checked at:** 2026-12-24T19:51:18Z / pinned block **9207743** (hash `0x4380dc23a51d8509a0615efb7050916fe67006c3cd34c066de99969d04beef67`)  
**Dossier:** `extractables/executable_now/EX-84-riddle-approval.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- The bug is real and live: launchpad proxy `0x3A217FDE60234894b2A1Bfb689CCc0Db775C78BF` exposes unauthenticated `approval(address,address,uint256)` (selector `0x5c52a5f2`), and any caller can make the proxy approve the caller for any token and pull the launchpad's balance. At fresh pin **9207743** it still holds **68 tokens × 200,000,000e18 = 13,600,000,000e18 base units**; a fresh fork test drained all 68 in one helper tx (`4,889,118` execution gas; `6,325,118` incl. deployment).
- **Decisive blocker: zero exit liquidity.** All **69** Riddle curve pairs hold **0 token and 0 XRP** at pin (68 still return stale nonzero `getReserves()`). A scan of all 68 tokens returns **0 Dexscreener pairs**, and on-chain holder analysis finds **no AMM/pair contract holding any token** (only 5 contract holders total: launchpad proxy, a token contract with dust, two non-AMM contracts with dust, one bridge-token contract). The 13.6B tokens have **no buyer, no pool, no orderbook**; realizable USD = **$0**.
- **All-in minimum capital = $0.56** (modeled: Ethereum gas $0.0520 + Axelar/Squid fee modeled $0.50 + XRPL EVM gas at max fee $0.00576; live Squid quote is UNVERIFIED — API returned 401 Integrator ID required). **Expected net now if executed = −$0.56; max profit = $0.00.**
- **Flashloan:** not needed — zero ERC-20 principal is required; only **0.004966–0.007223 XRP ($0.0040–$0.0058)** gas. No flashloan market is available on XRPL EVM for XRP or these tokens, and a flashloan cannot provide upfront native gas or create an exit. `flashloan_feasible=false`, fee `$0`.
- **Verdict: NO-GO (`no_go`)**. This is not a false positive: the contract bug and the 13.6B token inventory are live and drainable, but the stolen assets cannot be converted to any money at current state. A verified external bid/DEX pool with real depth would be required to flip the verdict.

## 1. Dossier re-derivation against live state

- **Chain and pin.** XRPL EVM mainnet `chainId = 1440000`; fresh pin **9207743** at `timestamp 1798141878` = **2026-12-24T19:51:18Z**, block hash `0x4380dc23a51d8509a0615efb7050916fe67006c3cd34c066de99969d04beef67`; block gasLimit `21,000,000`; base fee `571,000,000 wei`; `eth_gasPrice` `785,125,000 wei` (0.785125 gwei); block time ~5.74s (100 blocks = 574s). Raw state: `evidence/live_state_pin.json`, `evidence/all_69_pairs_scan.json`, `evidence/live_code_hashes.txt`.
- **Deployed code unchanged.** Proxy `0x3A21…` code length 130 bytes, proxy keccak `0xf2d0216dd4b02f336e24d4ce6c30ef01c075704368a7c1ce52f38c9722b9f745`; EIP-1967 implementation slot `0x3608…` = `0xEE830BEfC8D607E73c58B0A56c7EF3b825C86B06`; proxy `owner()` = EOA `0x6f05Ff96FD6ec581229f8574de07b588b9829d69`; implementation `0xEE83…` 19,408 bytes, codehash `0xff624533d829c9f2ae8d1d29dcdadc7bc102842e482560c19e8008dca369c44e`, contains selector `0x5c52a5f2` (matches dossier). Earlier implementations v1 `0x8E99…` and v2 `0x079E…` also 19,408 bytes and contain the selector, but their proxies hold zero tokens.
- **Bug path in deployed code.** Proxy delegates to `approval(address _user, address _token, uint256 amount)` → `_approval` requires only non-zero addresses, then calls `ERC20(_token).approve(_user, amount)` and returns true. No role, signature, allowlist or `msg.sender` restriction. The `nonReentrant` guard does not constrain `_user` or `_token`. A caller passes `_user = attacker/helper`, `_token = any launchpad token`, `amount = type(uint256).max`; the allowance is recorded with the proxy as owner; the attacker then calls `token.transferFrom(launchpad, attacker, token.balanceOf(launchpad))`. This matches upstream `Immutal0/EVM-Pumpfun-Smart-Contract` `PumpFun.sol`/`Pair.sol` verbatim.
- **Live state & reachability.** 68 launched tokens have balance exactly `200,000,000,000,000,000,000,000,000` wei at the launchpad (total `13,600,000,000,000,000,000,000,000,000` base units = 13.6B tokens of 1B supply each = 20% each). Fork proof at fresh pin: `test_FreshOneToken` PASS gas 149,076 (rddl moved from launchpad to attacker); `test_All68TokensTransferable` PASS gas 9,097,862; helper `test_HelperDrainAll` PASS (4,889,118 gas for `drainAll`, all 68 moved, `total_received = 13,600,000,000e18`). No pause/upgrade since pin; owner EOA could upgrade proxy at any time but has not.
- **History.** Dossier's historical exploit tx `0x92a5de1e…` and launchpad `approval`/`transferFrom` txs are consistent with the deployed code; the curve pairs were drained previously. Those historical XRP amounts (`13.756783816277002 XRP` ≈ $10.98 at current $0.79803) are past value, not currently extractable.
- **Fresh exit check (decisive).** (a) All 69 factory pairs (all 69 `PairCreated` logs retrieved): token balance = 0 and native XRP balance = 0 for all 69; 68/69 have stale nonzero `getReserves()` (this is why DefiLlama shows ~$6,231–$6,348 TVL). (b) Dexscreener token endpoint (3 batches of 25) returns **0 pairs** for all 68 tokens. (c) Full holder scan of all 68 tokens: 165 unique holders, 160 EOAs, only 5 contracts — launchpad proxy (`0x3A21…`), `WXRP9` token contract (`0x7c21…`, holds 1000 wei of one token plus 6,939.89 XRP native unrelated to our tokens), `0xce16…` (250M SQUID, a CE bridge token contract), and two 9,100-byte non-AMM contracts holding only 3.65e-12 / 1.4e-14 token units. **No holder is an AMM/pair/router holding inventory.**
- **Sibling proxies.** v1 proxy `0x0104…` and v2 proxy `0xd0b1…` hold 0 of all 68 tokens; factory and router hold 0; all 69 curve pairs hold 0.

| Item | Dossier claim (pin 9,185,293) | Live observation (pin 9,207,743) | Difference / assessment |
|---|---:|---:|---|
| Block / timestamp | 9,185,293 | 9,207,743 / 2026-12-24T19:51:18Z | +22,450 blocks; state unchanged |
| Proxy / impl / codehash | 0x3A21… / 0xEE83… / `0xff624533…` | identical; full codehash `0xff624533d829c9f2ae8d1d29dcdadc7bc102842e482560c19e8008dca369c44e` | unchanged |
| Launchpad token inventory | 68 × 200,000,000e18 | 68 × 200,000,000e18 = 13,600,000,000e18 | unchanged, exact |
| 69 curve pair token/XRP balances | "already zero" | all 69: token=0, XRP=0; 68 stale nonzero `getReserves()` | confirmed; DefiLlama TVL stale paper only |
| External exit liquidity | "depends on external demand; DefiLlama $6,151.95 stale" | **0 pairs on Dexscreener; 0 AMM/pair contracts among all holders; no bid/orderbook** | realizable USD = **$0**, not merely "depends" |
| Gas cost | PoC 177,434 gas; 0.571–1.142 gwei; ~0.0001–0.0002 XRP | Forge helper: 6,325,118 gas incl. deployment at max fee 1.142 gwei = 0.007223 XRP ($0.00576); execute tx 4.89M gas | helper atomic all-68 cost slightly higher but still dust |
| Live DefiLlama TVL | $6,151.95 (queue $6,348.17) | ~$6,231 (DefiLlama, 2026-12-23) from stale `getReserves()` | not realizable; overstates exit by ≥$6,231 |
| Historical realized tx | 13.7568 XRP + tokens (~$10.47) | $10.98 at current $0.79803 XRP | historical, not live |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → XRPL EVM primary route:** Ethereum ETH → wrap to WETH → approve/send via **Axelar ITS / Squid Router** to XRPL EVM WETH `0x50498dC52bCd3dAeB54B7225A7d2FA8D536F313E` → swap a small amount of WETH to native XRP on an XRPL EVM DEX (Moai/Surge/XRiSE33) for gas. XRP is the native gas token. Time: minutes (XRPL EVM block ~5.7s; Axelar finality few minutes). Fee: Squid/Axelar quote **UNVERIFIED** — Squid API returned `401 {"message":"Integrator ID is invalid"}` without a registered integrator ID; modeled $0.50 relayer/bridge fee + Ethereum gas (~$0.052 for ~300k gas at 0.112 gwei, ETH $1,545.12) + XRPL EVM gas $0.0058 gives modeled **min capital $0.56**. No documented minimum on Axelar ITS; must bridge enough WETH to swap to ≥0.01 XRP.
- **Fallbacks:** (a) Binance: ETH deposit on Ethereum → sell ETH/USDT → buy XRP (XRPUSDT symbol confirmed live via Binance exchangeInfo) → withdraw XRP on XRP Ledger → Squid/Axelar XRPL→XRPL EVM (docs: <1 XRP fee, ~3 min); Binance XRP withdrawal fee/min not queried (requires account/API) — UNVERIFIED. (b) Wormhole Portal WTT/USDC.e NTT: WETH `0xccD433A96A4DE148596F4E31Ab8ad1348077590B` or USDC.e `0xf75339EfD56B1da680BD4dE0f4086f24499275E7` to XRPL EVM, then DEX swap to XRP. (c) Hold XRP on XRPL EVM if CEX/route unavailable.
- **XRPL EVM → ETH return:** none realizable — the stolen 68 tokens have no market, no DEX pool, no buyer, no CEX listing, and no orderbook; sale value = $0. Any residual XRP dust (0.0072 XRP ≈ $0.006) is below economic bridge/withdrawal thresholds; an attacker would abandon it. Net repatriated value = **$0** against $0.56 minimum capital → **−$0.56**.
- **Failure modes:** Axelar relayer/gateway delay or upgrade/pause; XRPL EVM DEX thin liquidity for the WETH→XRP gas top-up; chain halt; CEX KYC/region/suspension; no private mempool on XRPL EVM.

## 3. Private mempool / front-running

- **No private mempool/relay is verified for XRPL EVM (chain 1440000).** There is no Flashbots Protect, MEV Blocker, bloXroute, Merkle or Titan endpoint for this chain; transactions submitted through `RPC_URL` (e.g. `https://rpc.xrplevm.org`) enter the public validator mempool / ABCI gossip and are visible before inclusion.
- **Mitigation:** keep the drain **atomic in one helper transaction** (deploy `RiddleDrainer`, then `drainAll` in the next tx; or if already deployed, one `drainAll` tx), simulate via `FORK_BLOCK=9207743 ./run.sh`, submit directly to a low-latency/own node, and do not split across many public transactions. A copycat watching the mempool can copy the exploit pattern with its own helper and higher fee; front-run will take the launchpad balances first. Because the helper `drainAll` is atomic, no one can insert a call inside it, but a competing tx can land before it.
- **Copycat economics:** attacker loses only gas (~$0.003–0.006) plus any bridged funding (~$0.56); no principal is locked/slashed. If copycat wins, **max loss = $0.56** (worst case). Since realizable output is $0, there is no economic incentive to copy either.

## 4. Flashloan feasibility

| Hypothesis | Provider / asset / exact numbers | Result |
|---|---|---|
| 1. Atomic flashloan of required asset | Required ERC-20 principal = **0**. Only XRP gas needed: 6,325,118 gas × max fee 1.142 gwei = **0.007223 XRP ($0.00576)**. No XRP native flashloan exists; no Aave/Balancer/UniV3/Morpho lender was found on XRPL EVM; historical DeFiLlama chain TVL ~$18k is tiny DEXs, no lending markets. A flashloan also cannot pay the sender's upfront native gas validation balance in the same tx. | **Impossible/unnecessary** — no asset to borrow, no lender, and gas dust. |
| 2. Acquisition-only flashloan | Nothing needs to be acquired: the exploit needs no token purchase and no victim action; 68 tokens are already in the launchpad. Borrowing tokens to sell is nonsensical because all 68 have **$0 exit liquidity** (no pair/buyer) and repayment would come from $0 proceeds. | **Not applicable / impossible** (no market to repay). |
| 3. LP / receipt / PT token flashloan | Riddle curve-pair LP tokens exist in concept, but all 69 pairs have zero token and zero XRP reserve; LP tokens have zero backing and no lending/flash venue. No receipt/PT token is issued for launchpad inventory. | **Not applicable** — zero-value LP/receipt, no lender. |
| 4. Flashloan + collateralized loop | No lending protocol/collateral market for XRP or these memecoins was found on XRPL EVM; even if one existed, bundling a zero-exit token as collateral adds no repayable value and the exit is $0. | **Impossible** — no lender/collateral venue, no exit. |
| 5. Cross-chain / non-atomic substitute | ETH → XRPL EVM via Axelar/Squid (ethereum WETH source) takes minutes and costs modeled $0.56; non-atomic is the only funding route, but capital is dust and still yields $0 exit. | **Non-atomic funding possible ($0.56 modeled), but unnecessary and unprofitable.** |

**Final determination:** flashloan **unnecessary** (capital is dust: $0.0058 gas) and **infeasible for exit**; `flashloan_feasible=false`, `flashloan_provider` none/not needed, `flashloan_fee_usd=0`.

## 5. Minimum capital and loopability

- **All-in minimum capital (modeled):** Ethereum gas ~300,000 gas × 112,176,553 wei × $1,545.12/ETH = **$0.0520**; Axelar/Squid bridge/relayer fee modeled **$0.50** (UNVERIFIED live quote; Squid 401); XRPL EVM gas 6,325,118 × 1.142 gwei = 0.007223 XRP = **$0.00576**. Total = **$0.5578 → $0.56**. Fits the $500 budget with $499.44 headroom, but the spend returns $0, so budget fit does not make it a GO.
- **Token acquisition:** none; lock: none; flashloan fee: $0.
- **Loopability:** **none** (`loopable=false`, `loops=0`). One-shot: after draining the launchpad, its balance for all 68 tokens is 0. `totalDrained` is one-time; no refill, no recurring reward, no new inventory. Stop condition: after one transaction; second attempt reverts/does nothing. Even partial drains only make sense if a real buyer appears for a specific token.

## 6. Maximum profit and siblings

- **Live-liquidity-capped maximum profit:** **$0.00** (13.6B tokens × $0 realizable price; no pair/bid/orderbook). Dossier's DefiLlama TVL ~$6,231 is an oracle of stale `getReserves()` and must not be counted as cash.
- **Historical/paper marks (not extractable now):** the historical 2025 exploit captured 13.7568 XRP (~$10.98 at current price) plus tokens; current inventory is different tokens/balances and has no buyer. No USD price exists on-chain or on Dexscreener for any of the 68 tokens.
- **Sibling / duplicate table:**

| Target | Chain | Address | TVL / liquidity | Estimated extractable now | Status / evidence |
|---|---|---|---:|---:|---|
| Riddle launchpad proxy v3 (primary) | XRPL EVM | `0x3A217FDE60234894b2A1Bfb689CCc0Db775C78BF` | 68 tokens × 200M = 13.6B tokens; $0 exit | $0 | live, exploit works (fork all 68 PASS); no exit (`evidence/all_69_pairs_scan.json`, `dexscreener_all68.json`, holder scan) |
| 69 Riddle curve pairs | XRPL EVM | list `evidence/all_69_pairs_scan.json` | 0 token, 0 XRP each; 68 stale reserves | $0 | same approval selector in 2,370-byte pair code; all balances 0 |
| v1 proxy `0x0104…` → impl `0x8E99…` | XRPL EVM | `0x0104f009bd70850cb1c7c6187f24cbd7bf70a111` | 0 token balances | $0 | old impl 19,408B with selector, but proxy holds 0 (`pair_and_proxy_scan.json`) |
| v2 proxy `0xd0b1…` → impl `0x079E…` | XRPL EVM | `0xd0b1dfff15a72c85ea205160bd78624e2c6a8028` | 0 token balances | $0 | old impl 19,408B with selector, but proxy holds 0 |
| Factory `0x4e12…` / router `0xf081…` | XRPL EVM | `0x4e1278…` / `0xf081ce…` | 0 token balances | $0 | no token holdings; router code has no selector |
| Historical exploiter EOA `0x6C7C…` | XRPL EVM | `0x6C7CC7e43195b41a4fECAB0689F50aB1303DF4F9` | ~79.2% of each token | $0 (not accessible) | holds tokens but no allowance/private key and no DEX buyer |
| Other token holders (160 EOAs / contracts) | XRPL EVM | `evidence/holder_contract_scan.json` | dust/small balances, no AMM | $0 | no AMM/pair contract holder; no external pool |
| Upstream PumpFun fork template | GitHub/deployed forks | Immutal0/EVM-Pumpfun-Smart-Contract | none found on XRPL EVM | $0 | source match confirmed; no other live XRPL EVM deployment with value identified |

- **Duplicate/overlap check:** `pocs/INDEX.csv` has only EX-84 for Riddle; grep of all 223 dossiers and prior `EX-01…EX-83` reports finds no duplicate Riddle/XRLP launchpad finding (EX-95 mentions Riddle only in a DefiLlama JSON context). No overlap.
- **What caps total:** zero exit liquidity; stale TVL cannot be extracted; token supply is worthless without a buyer.

## 7. Timing, locks and maturity

- **Gate:** none — `approval()` is permissionless and immediate; no epoch, oracle, keeper, victim, governance vote or lock. **Next trigger:** none; can execute at any block. **Best window:** immediately at current state, atomically, before proxy owner `0x6f05…` upgrades/pauses or a copycat drains. **Maturity:** 0 days, no lock; funds are not locked; maturity_date empty.
- **Context:** XRPL EVM block time ~5.74s; block gasLimit 21M enough for helper deploy (~0.48M) + drain (~5.84M) in two consecutive blocks (~6s). Owner EOA can upgrade proxy `0x3A21…` (EIP-1967 slot) at any time — race risk; no vault lock, but no economic value either.
- **Dated calendar:** T0 now 2026-12-24T19:51Z: fund/bridge ETH→XRPL EVM (~5–20 min) → deploy helper (~3s) → `drainAll` (~3s) → attempt exit: no market, $0 forever unless a buyer/DEX appears.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: proxy upgraded/paused/fixed before execution | M | H | Preflight checks impl slot + codehash + probe balance; execute atomically and promptly; abort on mismatch | Owner EOA `0x6f05…` can upgrade anytime; copycat/race can consume inventory |
| Market/liquidity: zero exit for all 68 tokens; stale `getReserves`/DefiLlama TVL | H | H | Verified 0 pairs, 0 AMM holder contracts, 0 bids; value realizable $0; do not count paper TVL | **Decisive NO-GO**; inventory is illiquid memecoin dust |
| Execution: gas/RPC/nonce failure; chain halt; EIP-1559 max fee spike | L | L | RPC preflight, fork dry-run, gas guard; atomic helper; small funds | Lose gas/funding up to ~$0.56 |
| MEV/front-running: public mempool copycat steals launchpad balances first | H | M | Single atomic helper tx; low-latency/own node; no private relay exists on XRPL EVM | Copycat can front-run; worst-case loss ~$0.56 |
| Bridge/funding: Axelar/Squid delay, relayer/gateway issue, WETH→XRP thin DEX | M | M | Fallback Binance XRP + Squid/Axelar; Wormhole Portal; small transfer | Funds stuck/delayed; fee UNVERIFIED; loss small $0.56 |
| Regulatory/legal: token launchpad/exploit; securities/sanctions/venue terms | L | M | Lawful jurisdiction, self-custody, no CEX reliance required; not legal advice | Could block off-ramp/regulatory exposure; no profit anyway |
| Counterparty/admin: proxy owner upgrade; launchpad token contracts could pause/freeze/mint | M | M | Preflight codehash; act atomically; do not rely on owner cooperation | Owner can brick/upgrade; token issuers can pause/freeze; no value |
| Token behavior: arbitrary ERC-20 semantics (fee-on-transfer, blacklist, return false) | L | M | Fork test all 68 `approval`+`transferFrom` succeeded at pin; helper checks return/transfer | Could change if token proxy upgraded by issuer; only gas at risk |
| Valuation/oracle: stale TVL/reserve marks overstate value ~$6,231 vs $0 cash | H | H | Use live pair balances & Dexscreener/holder scan, not DefiLlama | Book value vs realizable gap; do not count as profit |
| Worst-case loss: attempt with modeled $0.56 funding/gas and zero exit | M | M | Do not broadcast; if testing, use minimal funds; no leverage/flashloan | Max loss ~$0.56 (funding/gas); no principal beyond that |

## 9. Execution package

- **Files:** `broadcast/README.md`, `broadcast/run.sh` (dry-run default; guarded), `broadcast/submit.sh`, `broadcast/foundry.toml`, `broadcast/src/RiddleDrainer.sol` (owner-only atomic helper), `broadcast/script/Execute.s.sol` (68-token function), `broadcast/unsigned_txs.json` (template only). Evidence: `evidence/`.
- **Env vars (names only):** `RPC_URL` (chain 1440000), `PRIVATE_KEY` (broadcast only; never in files), `RECIPIENT` (optional), `SENDER` (keyless dry-run placeholder), `FORK_BLOCK` (use 9207743), `PRIVATE_RPC_URL` (optional submit RPC), `CONFIRM_BROADCAST=YES_BROADCAST_EX84` (required with `--broadcast`).
- **Exact commands:** `cd execution-campaign/reports/EX-84-riddle-approval/broadcast && RPC_URL=https://rpc.xrplevm.org FORK_BLOCK=9207743 ./run.sh` (dry-run; no broadcast). Guarded broadcast: `RPC_URL=... PRIVATE_KEY=<env> CONFIRM_BROADCAST=YES_BROADCAST_EX84 ./run.sh --broadcast`. Negative control `./run.sh --broadcast` without confirm aborts (`evidence/broadcast_abort_no_key.log`).
- **Preflight/abort:** chain id 1440000; EIP-1967 impl slot = `0xEE83…`; impl codehash `0xff624533…`; launchpad rddl balance > 0; script checks 68 drained. Dry-run passed at pin: `Preflight OK: ... launchpadRddl=200000000000000000000000000`; simulation `emit Result(tokensDrained: 68, helper: RiddleDrainer: [0xe8A9...], recipient: 0x...a11c)`; Forge estimate `6,325,118` gas (`evidence/broadcast_dryrun.log`).
- **Private-mempool submission:** none exists; broadcast uses `PRIVATE_RPC_URL` if provided or `RPC_URL`, public mempool risk; use own/direct node if available. Rollback: helper holds no tokens; if deploy succeeds but `drainAll` reverts, only deployment gas lost and tokens remain in launchpad; retry with new helper if still vulnerable.

## 10. Verdict and reasoning

- **NO-GO (`no_go`).** The vulnerability is a true positive — permissionless `approval()` at live proxy `0x3A21…` with 13.6B tokens in inventory, fork-confirmed all-68 drain in one helper tx. However **realizable exit value is $0**: all 69 protocol pairs are empty, Dexscreener returns zero pairs for all 68 tokens, and no AMM/pair contract holds any token. The dossier's own liquidity caveat is confirmed and decisive; DefiLlama TVL ~$6,231 is a stale-reserve artifact.
- **Numbers:** expected net now = **−$0.56** (realizable $0 − modeled $0.56 funding/gas); max profit now = **$0.00**; min capital = **$0.56**; flashloan feasible = false (unnecessary; zero principal); loopable = false, loops 0; maturity 0.
- **What would change the verdict:** a verified, liquid exit (real DEX pool/bid/orderbook) for any of the 68 tokens with depth enough to net >$5 after gas/bridge/repatriation, or verified OTC buyer paying ≥$5 net. Absent that, no broadcast should be made. Residual caveats: Squid/Axelar funding quote is modeled UNVERIFIED (401 integrator requirement); private mempool absence is a negative finding; owner can upgrade the proxy at any time.

## 11. Evidence index

- `evidence/live_state_pin.json` — raw RPC block/chain/code/slot/launchpad balances at pinned block 9207743.
- `evidence/all_69_pairs_scan.json` — all 69 PairCreated pairs, token=0/XRP=0, stale `getReserves` 68/69.
- `evidence/pair_and_proxy_scan.json` — 50-pair + v1/v2/factory/router token holdings (0 at all except v3).
- `evidence/all_tokens_holders_fresh.json`, `evidence/holder_contract_scan.json` — holders per token, contract scan (no AMM pair holders).
- `evidence/dexscreener_all68.json` — Dexscreener 0 pairs across 68 tokens.
- `evidence/token_metadata_fresh.json` — Blockscout token metadata (no prices/market cap).
- `evidence/live_code_hashes.txt` — code sizes/hashes, proxy owner, selectors.
- `evidence/fork_fresh_pin.log`, `evidence/RiddleFresh.t.sol` — fresh-pin fork tests (1 token + all 68) PASS, gas.
- `evidence/fork_helper_drainall.log`, `evidence/HelperTest.t.sol` — helper atomic drain all 68 PASS (4,889,118 gas).
- `evidence/broadcast_dryrun.log`, `evidence/broadcast_abort_no_key.log` — Forge script dry-run at pin (68 drained, 6,325,118 gas) and guard abort.
- `evidence/calculations.json` — all USD/gas arithmetic and min capital.
- `evidence/bridge_route_notes.json` — ETH↔XRPL EVM route details and UNVERIFIED Squid limitation.
- **UNVERIFIED blockers/notes:** Squid/Axelar live fee quote (API 401 integrator requirement); XRPL EVM private mempool absence is based on no documented relay/endpoint (negative finding); OTC demand for tokens is unobservable/unverified (not counted).
