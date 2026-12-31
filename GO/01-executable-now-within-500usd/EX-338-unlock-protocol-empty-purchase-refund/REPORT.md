# EX-338 — Unlock Protocol (PublicLock V14) — Gnosis

**Verdict:** GO · **Category:** executable_within_budget
**Confidence:** HIGH · **State checked at:** 2026-12-30T03:08:05Z / Gnosis block 50,048,239 (`0xd22b1029f7125a17c7bb2f158f7cdd53ec61f07b7d25ece03f294d4593b9ec46`)
**Dossier:** `extractables/executable_now/EX-338-unlock-protocol-empty-purchase-refund.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

`PublicLock` V14 `purchase(uint256[],address[],address[],address[],bytes[])` does not require a non-empty recipient array. Calling it with five empty arrays loops zero keys, performs `transferFrom(msg.sender, lock, 0)` (which succeeds with zero BREAD balance and zero allowance), skips protocol payment, and unconditionally executes `_refundGas()`, transferring `gasRefundValue = 1 BREAD` from the lock to `msg.sender`. The live Gnosis lock `0x3448aA0B400d7BBbbc42B8be7063c46592C4aa19` still holds **98 BREAD** at fresh pin block 50,048,239. A single deployment transaction of helper `UnlockDrainer` calls empty `purchase` 98 times (fork simulation: actual 3,777,118 gas, limit 4,878,143 < 16,999,984 block limit) and transfers all **98 BREAD** to the deployer EOA atomically. Selling 98 BREAD via the live Curve BREAD/WXDAI pool yields 97.916119 WXDAI; after Relay ETH->xDAI funding and xDAI->ETH repatriation the **expected net now is ~$97.40**, requiring only **~$0.78** minimum capital (gas funding) — comfortably within the $500 budget. **GO / executable_within_budget.**

## 1. Dossier re-derivation against live state

- **Chain / block:** Gnosis chain id 100; fresh pin **50,048,239**, timestamp `1798600085` (2026-12-30T03:08:05Z), gasLimit **16,999,984**, baseFee **17 wei**, block hash `0xd22b1029f7125a17c7bb2f158f7cdd53ec61f07b7d25ece03f294d4593b9ec46`. Dossier pin was block 50,000,000 (hash `0xabbdc4f9...`, timestamp 1798353300). State was re-read at the fresh pin via raw `eth_call`/`eth_getCode`/`eth_getStorageAt` (evidence `gnosis_live_state_pin_50048239.json`, `codehash.json`, `gnosis_block_50048239.json`).
- **Addresses / code unchanged:** lock proxy `0x3448aA0B400d7BBbbc42B8be7063c46592C4aa19` runtime **2,188 bytes**, keccak `0x8b3d2eb09dbcf4d80c6afc06ba1a187bbe688683bfb60ab2f5d9f1f75e508e2f` (matches dossier). EIP-1967 implementation slot `0x360894...bbc` reads `0x000...0EAD6D1877452383AB5F74C689B6C3d0538FD3008`; implementation runtime **24,331 bytes**, keccak `0xcb81169c850c520b2dd83ec9785d090c416ff8002aac5448e0f8b93b1fdb5d0f` (matches dossier). Unlock Gnosis `0x1bc53f4303c711cc693F6Ec3477B83703DcB317f`: `unlockVersion=14`, `publicLockLatestVersion=15`, owner `0xf5c28ce24acf47849988f147d5c75787c0103534`.
- **Live vulnerable-path state at pin:**
  - `gasRefundValue() = 1000000000000000000` (1 BREAD)
  - `tokenAddress() = 0xa555d5344f6FB6c65da19e403Cb4c1eC4a1a5Ee3` (BREAD, 18 decimals, totalSupply 349,105,637.914171848756591)
  - `keyPrice() = 100e18`, `totalSupply() = 4`, `maxNumberOfKeys() = type(uint256).max`, `publicLockVersion() = 14`, `schemaVersion() = 14`, `expirationDuration() = 31,536,000`, `owner() = 0xc2fB4B3EA53E10c88D193E709A81C4dc7aEC902e`
  - `BREAD.balanceOf(lock) = 98,000,000,000,000,000,000` raw = **98 BREAD**
  - Latest follow-up read at block 50,048,518 still showed 98 BREAD (`latest_lock_balance_check.txt`).
- **Bug path in deployed code:** `PublicLock` V14 `purchase(uint256[] _values, address[] _recipients, address[] _referrers, address[] _keyManagers, bytes[] _data)` validates array lengths against `_recipients.length` but has no `_recipients.length > 0` check. With empty arrays, `totalPriceToPay = 0`; the key-creation loop executes 0 times; `_transferValue(msg.sender, 0)` calls BREAD `transferFrom(msg.sender, lock, 0)` which succeeds with zero balance/allowance; `_payProtocol(0)` moves nothing; `_refundGas()` sees `_gasRefundValue != 0` and transfers `_gasRefundValue` BREAD from the lock to `msg.sender` and emits `GasRefunded`. No key, BREAD, approval, role, allowlist, or payment is required.
- **Re-execution:** (1) dossier harness `UnlockPoC.t.sol` re-run on a fresh fork at block 50,048,239: **PASS**, gas 12,297,244 (`evidence/unlock_poc_fork_test_fresh.log`). (2) Optimized broadcast helper `UnlockDrainer` fork-simulated at the same pin via `forge script` without `--broadcast`: constructor executed 98 empty purchases, received and forwarded 98e18 BREAD to the deployer, actual constructor gas **3,777,118**, script gas limit **4,878,143** (`evidence/drain_simulation_pin_50048239.log`). `eth_estimateGas` on live Gnosis latest returned 3,795,912 (`broadcast/unsigned_tx.json`).

### Dossier vs live differences

| Item | Dossier said (block 50,000,000) | Live at block 50,048,239 | Difference / correction |
|---|---|---|---|
| Lock BREAD balance | 98 BREAD | 98 BREAD | unchanged |
| `gasRefundValue` / version | 1 BREAD / 14 | 1 BREAD / 14 | unchanged |
| Block gas limit | 17,000,000 | 16,999,984 | trivial; helper limit 4,878,143 fits |
| Dossier PoC gas | 12,297,244 (test harness including assertions and 99th-call revert) | same test PASS; helper constructor **3,777,118** actual / 4,878,143 limit | dossier gas is test-case overhead, not deployment gas; still fits |
| Gross value | ~$97.99 at DefiLlama $0.999999 BREAD, "exit liquidity is main realization risk" | live Curve BREAD/WXDAI pool gives `get_dy(0,1,98e18)=97.916119747987087962 WXDAI`; after funding/repatriation **net $97.40** | dossier understated exit certainty and omitted bridge fees; corrected economics below |
| Siblings | listed Arbitrum/BSC/Base candidates | re-read live: balances/gasRefund unchanged; Arbitrum call counts uneconomic; BSC APRIL has no verified exit; Base excluded as compromised | confirmed, no additional Gnosis lock with non-zero gas refund |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH -> Gnosis (funding + gas token):** Relay (`api.relay.link`, live quote saved `evidence/relay_quote_fund_0005eth.json`): Ethereum mainnet EOA deposit to Relay contract `0x4cd00e387622c35bddb9b4c962c136462338bc31`, asset native ETH -> Gnosis native **xDAI** (which is the Gnosis gas token). Quote for **0.0005 ETH** (input $0.771981 at ETH $1,545.8916): output **0.745883058 xDAI** ($0.745951), relayer fee ~$0.026, user mainnet gas 32,433 gas at maxFee 104,144,674 wei = 0.0000033777 ETH ($0.005215), **time ~3 s**, default slippage 2% (set tighter for execution), no minimum above 0.0001 ETH observed (0.0001 ETH quote still returned 0.133 xDAI). Total funding cost ≈ **$0.0312**. Failure modes: relayer downtime, quote expiry, destination slippage. Fallback: canonical Gnosis xDai/OmniBridge (fixed bridge fee UNVERIFIED live), or CEX withdrawal of xDAI/GNO.
- **Gas-token acquisition:** xDAI is native on Gnosis; the Relay output above is the gas token. The exploit needs only ~0.0000000007 xDAI at 135 wei gas price (conservative 1 gwei: 0.00488 xDAI), so the 0.746 xDAI from 0.0005 ETH is ample.
- **Gnosis -> ETH (repatriation):** sell 98 BREAD -> WXDAI via Curve `0xf3d8F3DE71657d342Db60DD714c8A2ae37EaC6b4` (`get_dy(0,1,98e18)` = 97.916119747987087962 WXDAI; pool holds 3,670.42 BREAD + 2,500.71 WXDAI at pin), unwrap WXDAI -> xDAI, then Relay Gnosis -> Ethereum (`evidence/relay_quote_exit_989xdai.json`): deposit contract `0x0729e2a4716d9f7dd17858d5d504426d228697f7`, input 98.9 xDAI ($98.8813) -> **0.063741312406324214 ETH** ($98.4142), relayer fee ~$0.325 + swap impact ~$0.142 = **$0.4671** (0.47%), **time ~4 s**, destination slippage 2% default. Scaled to actual post-drain balance 98.6620 xDAI: exit proceeds **$98.1774**, cost **$0.4936**. Failure modes: relayer downtime, slippage, ETH price drift during 4 s. Fallback: swap xDAI -> USDC (Curve/Balancer), bridge via Relay/deBridge/CCTP-style USDC route or CEX; or use canonical Gnosis xDai bridge to DAI on Ethereum and swap DAI->ETH (slower, fee UNVERIFIED).
- **Net repatriated value after all costs:** $98.1774 final ETH value − $0.7772 initial cash out (0.0005 ETH + mainnet gas) = **$97.4002 net**.

## 3. Private mempool / front-running

- **EVM route:** Gnosis Chain has no public Flashbots/MEV Blocker/bloXroute private relay for chain 100. Verified live: `rpc.mevblocker.io` returns `eth_chainId = 0x1` (Ethereum mainnet only; `evidence/private_mempool_check.json`). Historical Flashbots Protect is mainnet. Therefore there is **no private relay**; mitigation is to submit the single atomic deployment tx directly to a low-latency/trusted Gnosis RPC or validator endpoint, avoid re-broadcasting, and keep gas competitive. Exact command once RPC_URL is set: `CONFIRM_BROADCAST=YES ./broadcast/submit.sh` (uses RPC_URL env; no public mempool submission from this workspace, and no transaction is broadcast by this analysis).
- **Copycat analysis:** The exploit calldata is public and permissionless. Any watcher seeing the pending deployment can copy the bytecode with a higher fee; the first mined tx drains all 98 BREAD and the loser's constructor reverts (`nothing to drain`) or receives 0. Because the drain loop runs inside the constructor, the transaction is all-or-nothing and cannot be partially sandwiched. The copycat's value is the full 98 BREAD (~$97), so public mempool submission carries front-run risk. Worst-case loss if front-run = gas on the reverted tx (~$0.0000007 at 135 wei, ~$0.0049 at 1 gwei) plus funding cost; no BREAD principal is at risk because the helper holds none before the drain.

## 4. Flashloan feasibility

The required attacker principal is **zero BREAD**; the only pre-execution cost is xDAI gas. Each hypothesis tested with live numbers:

1. **Atomic flashloan of required asset (BREAD/xDAI):** Not required and strictly worse. Caller needs 0 BREAD (`transferFrom(...,0)` success proven in simulation with helper BREAD balance 0 and no approval); borrowing any BREAD would add a lender fee and approval/repay calls, reducing net. No flashloan can pay transaction gas (gas must be native xDAI). Exact gas cost: 3,777,118 gas × 135 wei = 5.10×10^8 wei = 0.00000000051 xDAI ($0.00000000066); at 1 gwei = 0.00378 xDAI ($0.00378). Funding 0.746 xDAI via Relay costs $0.0312 total, far below any meaningful flashloan fee. Conclusion: **unnecessary** (capital is dust).
2. **Acquisition-only flashloan:** Not applicable — no BREAD or key must be acquired. The drain is paid by the lock. Buy/borrow cost $0; flashloan would add repayment risk with zero benefit.
3. **LP/receipt/PT token flashloan:** Not applicable — no LP, receipt, or PT token is involved; the position is a direct token balance in the PublicLock contract, not a transferable receipt.
4. **Flashloan + collateralized loop:** Not applicable — no collateral or loop is needed; the lock's own BREAD balance is the source. A collateralized borrow of xDAI gas would itself require >$0 collateral and add interest; the 0.0005 ETH bridge funding is cheaper ($0.0312) and non-atomic.
5. **Cross-chain / non-atomic variant:** The exploit itself is atomic on Gnosis (single tx). Only funding is non-atomic: ETH -> xDAI via Relay (~3 s) before the drain. That wait is required for gas token acquisition and costs $0.0312; no exploit action is locked or epoch-gated.
6. **Final determination:** **unnecessary** — required principal 0 BREAD, total capital $0.78 (0.0005 ETH for gas + mainnet gas), fits $500 budget with zero flashloan. `flashloan_feasible=false`, `flashloan_provider=""`, `flashloan_fee_usd=0`.

## 5. Minimum capital and loopability

- **All-in minimum capital:** 0.0005 ETH ($0.7720) bridged to 0.745883 xDAI + Ethereum mainnet gas $0.0052 (Relay deposit 32,433 gas) = **$0.7772** (≈$0.78). Gnosis drain gas at 135 wei is <$0.000001; Exit Bridge and Curve gas are likewise dust; exit swap/repatriation fees are deducted from proceeds rather than pre-funded. **Fits $500 budget** with ~$499.22 headroom. Even if using a 0.001 ETH funding slice ($1.55), capital is <$2.
- **Loopability:** **not loopable.** The lock holds exactly 98 BREAD and `gasRefundValue = 1 BREAD`; after 98 calls its balance is 0 and the 99th call reverts (fork test proves this). One-shot, `loops=0` after the single atomic drain; no repeatable stream. Binding constraint = lock balance / gasRefundValue = 98. No decay, no lock, no maturity.

## 6. Maximum profit and siblings

- **Optimized size / max:** Maximum drainable is exactly the lock's BREAD balance = 98 BREAD (the helper reads `balanceOf(lock)/gasRefundValue`; cannot exceed balance). Gross at live Curve quote = 97.916119747987087962 WXDAI ($97.9250 at xDAI $1.0000908). Net after all costs (Curve exit, funding, mainnet gas, Gnosis gas, Relay repatriation) = **$97.4002**. Cap = 98 BREAD balance; no larger size exists at this target.
- **Sibling table:**

| Target | Chain | Address | Balance / TVL | Est. extractable | Status / evidence |
|---|---|---|---:|---:|---|
| TBS DAO Pass (PublicLock V14) | Gnosis | `0x3448aA0B400d7BBbbc42B8be7063c46592C4aa19` | 98 BREAD; Curve pool $6,152 TVL | **$97.40 net** | **LIVE, fork/sim PASS at 50,048,239** |
| Yearly Meal Deal Membership (v14) | Arbitrum | `0x26d164b718fc2ed91d5aebbc63f5cc2de9cf738b` | 978.1189 USDC; gasRefund 0.0011 USDC | gross $978.12 but uneconomic | LIVE state; 889,199 calls needed; at ~50–178k gas/call ≈44B–158B gas → hundreds/thousands USD gas at Arbitrum prices, far exceeds $978; impractical |
| Monthly Meal Deal Membership (v14) | Arbitrum | `0x1342b165e778a8d826e67bf42939e4ae9de40a2a` | 367.2896 USDC; gasRefund 0.0001 USDC | gross $367.29 but uneconomic | LIVE state; 3,672,896 calls; gas >> profit |
| Rea (v13) | BSC | `0x64221c6509c48595b2e04c9606fdc389f7c09a31` | 139.5 APRIL; refund 10 APRIL | 13 calls = 130 APRIL; realizable **$0** | LIVE state; APRIL has no verified DEX/liquidity (Dexscreener API 403; Gecko no pool) → unpriced, not acquirable/sellable = $0 |
| Tall (v13) | BSC | `0x9e57b4d6d02f234404a6b3e006b47241baf40ff8` | 73 APRIL; refund 1 APRIL | 73 APRIL; realizable **$0** | LIVE state; same unpriced APRIL |
| my onchain subscription base (v14) | Base | `0x030e678b63a61bddd79da698ab7f3083e2aba0d5` | 3.94 USDC; refund 0.01 USDC | excluded | Base Unlock governance/proxy compromised 2026-12-01; not safe to rely on |
| Other 37,952 Unlock locks | 11 chains | subgraph/indexer scan from dossier | n/a | $0 | Dossier gasRefund scan found no other non-zero gasRefundValue lock on Gnosis; no sibling on other active chains yields >$5 net |

- **Duplicate/overlap check:** `pocs/INDEX.csv` has only EX-338 for Unlock/PublicLock; no prior `EX-01..EX-337` report targets Unlock Protocol or BREAD (`evidence/overlap_check.txt`). No duplicate GO.

## 7. Timing, locks and maturity

- **Gate:** none. `purchase` is permissionless and callable at any block; the lock is not paused (no pause on the public entry point; `purchase` only checks lock state and supply) and has 4 keys vs unlimited max. No oracle, epoch, keeper, reward, or victim action is needed.
- **Locks / maturity:** none; `maturity_days=0`, `maturity_date=""`. Funds are liquid immediately after the drain tx (BREAD in deployer EOA), then Curve sale + Relay exit take seconds.
- **Execution calendar:** T0 fund 0.0005 ETH via Relay (~3 s, $0.031) -> xDAI available; T0+~3s submit atomic `UnlockDrainer` deployment (or dry-run first) (~5–10 s Gnosis block time; gas 3.78M); T0+~15s approve BREAD to Curve and `exchange(0,1,98e18,min_dy)` -> ~97.916 WXDAI (1–2 blocks); unwrap WXDAI -> xDAI; T0+~30–60s Relay xDAI -> ETH (~4 s); total < 5 minutes. No dated wait.
- **Time sensitivity:** owner `0xc2fB...` can withdraw BREAD or change `gasRefundValue` at any time, or another actor can drain first. State was still live at block 50,048,518; execute promptly after final preflight.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: lock owner withdraws BREAD or changes `gasRefundValue` / upgrades implementation before tx | M | H | Preflight `balanceOf`, `gasRefundValue`, `tokenAddress`, version and EIP-1967 impl hash immediately before broadcast; atomic single tx; abort on change | Residual state-change race; loss only gas (~$0.005) if abort |
| Smart contract: PublicLock upgrade/pause or hidden guard blocks `purchase` | L | H | Fork simulation at fresh pin PASS; verify code hashes (proxy/impl) unchanged; version 14 impl is fixed source; re-simulate | Low residual; revert loses gas only |
| Smart contract: `transferFrom(...,0)` reverts on a token change | L | H | Live/fork simulation proves BREAD `transferFrom(0)` succeeds; tokenAddress check in helper | Very low |
| Market: BREAD/WXDAI Curve pool slippage or pool drained before exit | M | L | Live `get_dy` 98 BREAD = 97.916 WXDAI (0.084% cost); split or alternate BREAD/HNY pool; min_dy guard | Loss < $0.10 at current depth |
| Market: xDAI/BREAD depeg or ETH price move during 4–30 s exit | L | L | Pegged stablecoins; exit in seconds; can hold BREAD/xDAI if adverse | Small |
| Execution: gnosis gas spike, RPC failure, nonce/ordering | L | L | Gas 3.78M × 135 wei; 1 gwei still drug; dry-run `run.sh`; `submit.sh` chain-id/preflight gates; env-only key | Gas loss if failed tx |
| MEV/front-running: copycat copies deployment tx from public mempool | M | H | No Gnosis private relay exists; submit direct to trusted RPC/validator; single atomic tx; worst-case loss gas (~$0.005) | Front-run can take $97; use best submission route and prompt execution |
| Bridge: Relay relayer downtime/fill failure or quote expiry | L | M | Live quote succeeds (~3–4 s); fallback canonical Gnosis bridge (xDai/OmniBridge) or CEX/OTC; keep funds in BREAD/xDAI if exit delayed | Bridge fee/slippage; no loss of principal |
| Bridge/repatriation: ETH->Gnosis funding stuck | L | L | Small funding amount ($0.78); fallback CEX withdrawal of xDAI or alternate bridge aggregator | ≤$0.78 at risk |
| Regulatory/legal: token sale, sanctions/KYC, Gnosis/BREAD regulatory treatment | L | L | Permissionless on-chain protocol; no KYC on-chain; sell via DEX; comply with local law; no CEX dependency | Low |
| Counterparty/admin: Gnosis validators/RPC censorship, BREAD issuer freeze/blacklist | L | L | Use multiple RPCs; BREAD contract standard ERC20 (no observed blacklist in simulation); exit quickly | Low |
| Token behavior: BREAD balance rebasing/fee-on-transfer changes proceeds | L | L | Live fork transfer succeeds and Curve quote exact; helper checks actual balance | Very low |

**Worst-case loss:** funding + gas **$0.78** (plus at most $0.005 gas on a front-run/failed tx). No principal is borrowed or locked. If exit is blocked after drain, attacker still holds 98 BREAD worth ~$98 face / ~$97.9 Curve quote and can retry/route via alternate pool or hold.

## 9. Execution package

- **Files:** `broadcast/src/UnlockDrainer.sol` (constructor loops 98 empty purchases and transfers all BREAD to `msg.sender`), `broadcast/src/DrainScript.s.sol` (Foundry script using `vm.envUint("PRIVATE_KEY")` and `vm.startBroadcast(pk)`), `broadcast/run.sh` (dry-run simulation at pin 50,048,239; no broadcast), `broadcast/submit.sh` (requires `CONFIRM_BROADCAST=YES`, env `PRIVATE_KEY`/`RPC_URL`, chain-id 100 check, lock balance preflight), `broadcast/unsigned_tx.json` (unsigned deployment template, bytecode, gasLimit 0x4a6f3f, gasPrice 200 wei, chainId 100), `broadcast/foundry.toml`, `broadcast/README.md`.
- **Exact commands:** `cd broadcast && ./run.sh` (dry-run, no key needed); after funding and export: `export RPC_URL=<gnosis rpc>; export PRIVATE_KEY=<your key>; CONFIRM_BROADCAST=YES ./submit.sh`. Env var names only; no keys or key-bearing URLs in files.
- **Expected output:** 98 BREAD transferred from lock to deployer; lock BREAD balance 0; helper `PURCHASES = 98`; simulation prints `SIMULATION COMPLETE` and estimated gas 4,878,143. Explorer: `https://gnosisscan.io/address/0x3448aA0B400d7BBbbc42B8be7063c46592C4aa19`.
- **Preflight/abort conditions:** lock balance < gasRefundValue, gasRefundValue 0, tokenAddress != BREAD, implementation changed/upgraded, wrong chain id, missing env/confirmation, or `purchase` simulation failure.
- **Simulation evidence:** `evidence/drain_simulation_pin_50048239.log`, `evidence/unlock_poc_fork_test_fresh.log`, `evidence/gnosis_live_state_pin_50048239.json`.
- **Private-mempool submission command:** none exists on Gnosis; use direct RPC (`CONFIRM_BROADCAST=YES ./submit.sh` with `RPC_URL` set to a low-latency endpoint). Do not submit via a public broadcaster that mirrors to a public mempool.
- **Rollback/exit plan:** drain tx is atomic — revert leaves BREAD in lock and loses only gas. If drain succeeds but Curve swap fails, BREAD sits in deployer EOA; retry Curve with lower `min_dy`/split size or alt pool, then unwind WXDAI->xDAI and Relay out. If Relay exit fails, keep xDAI or use alternate bridge/CEX.

## 10. Verdict and reasoning

**GO — `executable_within_budget`.** Decisive live numbers at Gnosis block 50,048,239: lock balance 98 BREAD, `gasRefundValue` 1 BREAD, version 14, token BREAD, helper drain fork-proven with actual gas 3,777,118; live Curve `get_dy` for 98 BREAD = 97.916119747987087962 WXDAI; live funding/repatriation quotes give total cost ~$0.53; **expected net now $97.40**, `max_profit_usd=97.40`, `min_capital_usd=0.78`, no lock, no loop (`loops=0`), one-shot. Confidence HIGH: live state, bytecode hashes, fork/simulation proof, exit quote, and both bridge quotes are captured and consistent. Residual caveats for parent: Gnosis has no private mempool (front-run risk; use direct RPC, loss bounded to gas); Curve depth is ~$6.15k so 98 BREAD is ~1.6% of pool and quote is live but can move slightly; owner can drain at any time, so preflight immediately before broadcast.

## 11. Evidence index

- `evidence/gnosis_block_50048239.json` — raw pinned block header (number, hash, timestamp, gasLimit, baseFee).
- `evidence/gnosis_live_state_pin_50048239.json` — all raw `eth_call` responses at pin (lock fields, BREAD balances, Curve coins/balances/get_dy).
- `evidence/codehash.json` — proxy/implementation bytecode sizes and keccak hashes, EIP-1967 slot, Unlock versions.
- `evidence/unlock_poc_fork_test_fresh.log` — dossier harness `forge test` PASS at fork block 50,048,239 (gas 12,297,244).
- `evidence/drain_simulation_pin_50048239.log` — `run.sh` dry-run trace: 98 purchases, 98 BREAD forwarded, gas estimate.
- `evidence/UnlockPoC_dossier_harness.t.sol` — dossier harness copied for audit.
- `evidence/bread_geckoterminal_pools.json`, `evidence/network_prices.json` — live BREAD pool list and price feeds.
- `evidence/relay_quote_fund_0005eth.json`, `evidence/relay_quote_exit_989xdai.json` — live Relay funding/repatriation quotes.
- `evidence/calculations.json` — full arithmetic and assumptions.
- `evidence/siblings.json` — live sibling lock reads (Arbitrum/BSC/Base) and economics.
- `evidence/overlap_check.txt` — duplicate/overlap search against `pocs/INDEX.csv` and prior reports.
- `evidence/private_mempool_check.json` — MEV Blocker/Gnosis relay availability check.
- `evidence/latest_lock_balance_check.txt` — follow-up balance read 98 BREAD at block 50,048,518.
- **UNVERIFIED:** exact canonical Gnosis native bridge fee/time for the fallback route (not used in primary economics; Relay quotes are live). BSC APRIL token market depth could not be queried (Dexscreener HTTP 403; GeckoTerminal no pool indexed) — labeled unpriced/$0; does not affect the Gnosis GO.
