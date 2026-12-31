# EX-226 — Perpie — Arbitrum One

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-30T01:20:21Z / Arbitrum One block **537906413**
**Dossier:** `extractables/executable_now/EX-226-perpie-wallet-reinit.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- The bug is real and still live: `PerpieWallet.initialize(address)` on proxy
  `0x4D2D89B3Cd32CA55E133e739b7435886afDc2e93` has no one-shot `initializer` guard, so any caller
  becomes `owner()` and can drain the wallet's residual ETH with `executeTransactions` (plus a
  `gasless` refund from the wallet itself). Codehash, EIP-1967 implementation slot, nonce (`1`),
  owner (`0xf8De7f08...`) and residual balance are unchanged from the dossier pin.
- **Live value is dust:** at fresh pin **537906413** the wallet holds
  **497,297,518,491,915 wei = 0.000497297518491915 ETH**. Chainlink ETH/USD at pin is
  **$1,537.4624672**, so gross wallet value is **$0.7646**; the fork drain with a safe 50e12 wei gas
  buffer extracts **448,319,878,491,915 wei = $0.6893**.
- **All-in net now: $0.66** after Across funding/repatriation fees ($0.0261). **Max absolute net:
  $0.74** (every wei in the wallet, zero gas/buffer). Both are far below the **$5** threshold.
- **Capital:** operating capital is 0 principal + ~$0.004 gas float (gasless refunded by the
  wallet); all-in from Ethereum treasury is ~**$0.50** (Across minimum ETH deposit
  `0.000324 ETH`). Flashloan is **unnecessary** (0 principal, exact numbers in §4).
- **Decisive NO-GO blocker:** maximum extractable value is **$0.7646 gross / $0.74 net ceiling**,
  and the factory has ever created only **one** wallet (factory nonce = 2), so there is no sibling
  pool of funded wallets and no repeatable/loopable stream. What would flip it: a funded wallet
  containing ≥ $5 (≈ 0.00325 ETH at $1,537, or ETH price > ~$10,053 for this wallet), or a
  newly-discovered funded PerpieWallet proxy/FeesManager path.

## 1. Dossier re-derivation against live state

- **Chain / pins:** Arbitrum One, chain id 42161. Dossier pin **537258500**
  (`0xb26775dc...67beb6`, timestamp 1798408466 = 2026-12-27T21:54:26Z). Fresh pin
  **537906413** (`0xa4932055778f16646f3957086503ea4694cebe13a9c42fff88fa8243b9033b77`,
  timestamp 1798593621 = **2026-12-30T01:20:21Z**). Raw reads: `evidence/arb_fresh_raw.json`,
  `evidence/arb_pin_comparison_raw.json`, `evidence/arb_etherscan_history.json`.
- **Deployed code / slots (unchanged both pins):**
  - Wallet proxy `0x4D2D...2e93`: 2,188 B, codehash
    `0x20ac2e7d15c7721a0e0c188f427a583da7c76bc7300630edbdb5cbf44a9506df`; EIP-1967 impl slot
    = `0xE162acce45F3f0aEd6Fee337dA6159900dfF5A07`; EIP-1967 admin slot = proxy itself.
  - Implementation `0xE162...5A07`: 2,972 B, codehash
    `0xe8c803f4142a267c1fbaa0f9810e650160d8939d23de29a53f0917b217f8f763` (verified source:
    `PerpieWallet` inherits `Ownable, Initializable, GasFluid, Nonces`; `initialize(address)` is
    `external gasless` and calls `_transferOwnership(owner)` with **no `initializer` modifier**).
  - Factory `0x656c...fE06`: 5,731 B, codehash `0x30a2c0fd...cb3378b`, owner `0x99834733...97A27`,
    `latestImplementation` = `0xE162...5A07`, version 2. `eth_getTransactionCount(factory)` = **2** at both pins (= one CREATE2 after initial contract nonce 1) — exactly one wallet ever
    deployed.** v1 factories `0xffc7...0175` and `0xa7bE...4448` have nonce **1** (zero creations).
  - `getWallet(0xf240c7b4...E23B6)` returns `(0x4D2D...2e93, true)`; random owner returns an
    undeployed address `(0xe63594...4f14, false)`.
- **Live state:** `owner() = 0xf8De7f08429D091F3FF2E05d7C20fAE2c588E41c`; `nonce() = 1`; ETH =
  `497,297,518,491,915 wei`; raw wallet storage slot0 = `0xf8de...e41c`, slot1 = `1`, slots 2–3 = 0
  (no initialization flag). `eth_call initialize(0xdead...)` at pin succeeds (`0x`), proving the
  path is still open. All checked ERC-20 balances of the wallet (WETH, native USDC, USDC.e, USDT,
  ARB, GMX, UNI, LINK, DAI, WBTC) are **0** at pin. FeesManager proxy `0xac7B...9Fad` holds
  854,564,767,514,348 wei + small GMX/UNI/LINK, but its `initialize` reverts ("Initializable:
  contract is already initialized"), owner is Gnosis Safe 2/2 `0xb9e199...1e81`, and withdraw is
  owner-only.
- **Prior on-chain exploitation re-verified:** takeover tx `0x3f7f...2a9d` block 536040057
  (gasUsed 44,972, effectiveGasPrice 27,000,001 wei, emits `OwnershipTransferred(0xf240..., 0xf8De...)`,
  internal refund 838,215,031,045 wei to `tx.origin`); drain tx `0xb8cb...6d4a` block 536040568
  (gasUsed 79,030, transfers 4,476,768,300,000,000 wei to `0xf8De...` plus 1,864,266,477,040 wei
  gasless refund). Both receipts are in `evidence/arb_fresh_raw.json` and Etherscan history in
  `evidence/arb_etherscan_history.json`. The bug class is empirically exploitable; only dust remains.
- **Fresh fork proof** (`evidence/fork_test_harness.sol`, `evidence/fork_fresh_test.log`): fork at
  block 537906413; 2/2 tests PASS. Negative controls: FeesManager `initialize` reverts; pre-takeover
  `executeTransactions` reverts; wallet ERC-20 balances all 0. Exploit: `initialize(attacker)`
  sets owner, then signed `executeTransactions` with `nonce=1` moves `value = balance - 50e12` to
  attacker; attacker gain **448,319,878,491,915 wei**, wallet drops to 48,977,640,000,000 wei,
  nonce becomes 2, and `initialize` is still callable afterwards.
- **Difference table (dossier vs live):**

| Item | Dossier | Fresh live pin 537906413 | Difference |
|---|---|---|---|
| Pinned block | 537258500 (2026-12-27) | 537906413 (2026-12-30) | 647,913 blocks later; code/state unchanged |
| Wallet ETH | 497,297,518,491,915 wei | same 497,297,518,491,915 wei | unchanged |
| Owner / nonce / impl | 0xf8De... / 1 / 0xE162... | same | unchanged |
| Chainlink ETH/USD | 158,287,000,000 / 1e8 = $1,582.87 | 153,746,246,720 / 1e8 = **$1,537.4625** | -2.87%; gross value $0.787 → **$0.7646** |
| Reported net | ~$0.70–0.79 | fork $0.6893 gross; **$0.6632 net after bridges** | lower live ETH price + bridge costs |
| FeesManager impl codehash | dossier state json `null` (test asserted size 2,318 B) | size 2,318 B, codehash `0x60fa5ce3...54a617` | hash now recorded; behavior unchanged |
| Drain tx gasUsed | internal trace gas field 416,218 | receipt gasUsed **79,030** | internal-call gas field was gas limit, not receipt gas used |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Arbitrum (funding gas float):**
  - **Across SpokePool** (Ethereum SpokePool `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5`
    → Arbitrum SpokePool `0xe35e9842fceaCA96570B734083f4a58e8F7C5f2A`): live API quote (saved in
    `evidence/bridge_quotes.json`, timestamp 1798595063 / 2026-12-30): send **0.0004 ETH** (above
    min deposit `0.000324317 ETH ≈ $0.4986`) → receive **0.000395522825190276 ETH**, fee
    **0.000004477174809724 ETH ($0.00688)**, estimated fill **2 s**, `isAmountTooLow=false`.
    For 0.01 ETH the fee is 0.000005428 ETH (flat-ish); 0.0004 quote is the exact minimum-scale one.
  - **Fallback:** canonical Arbitrum One bridge (L1 Gateway/Inbox, 7-day challenge on exit) or
    **Relay** (live quote for 0.01 ETH → 0.009981438333422406 ETH, gas fee ~$0.0054, `evidence/bridge_quotes.json`)
    or a CEX withdrawal to Arbitrum. Gas token on Arbitrum is native ETH, so no separate gas-token
    purchase is required.
- **Arbitrum → Ethereum (repatriation of profit):**
  - **Across**: live quote for **0.0009 ETH** → **0.000887504765166406 ETH**, total fee
    **0.000012495234833594 ETH ($0.01921)**, estimated fill **6 s**, min deposit `0.000324317 ETH`.
    The 0.000448 ETH fork gain (or 0.000766 ETH including the funding deposit) is above the minimum.
  - **Fallback:** canonical Arbitrum bridge withdrawal (7-day challenge, slow but trust-minimised),
    Relay, or CEX deposit; or simply retain native ETH on Arbitrum for gas (no conversion needed).
- **Net repatriated value:** fork extract $0.68927 − funding fee $0.00688 − repatriation fee
  $0.01921 = **$0.66318** (≈ $0.66). Maximum case (whole 0.0004973 ETH, no buffer) $0.76458 −
  $0.02610 = **$0.7385**. Bridge fixed costs are ~3.5% of the gross dust; both routes are alive and
  cheap in absolute terms but cannot make the trade ≥ $5.

## 3. Private mempool / front-running

- **Arbitrum One:** no public pending-transaction mempool; transactions go to the centralized
  sequencer queue (FCFS/PGA ordering). Flashbots Protect and MEV Blocker are documented as Ethereum
  mainnet-only (Dec 2026 docs), so there is no named builder/private relay for Arbitrum One.
- **Submission:** use a trusted/private RPC (`RPC_URL` env, own node or private provider endpoint) with
  `bash submit.sh`; the command is in `broadcast/README.md`. Never paste key-bearing URLs into files.
- **Front-run analysis / mitigation:** the dossier's two-tx path (initialize then execute) leaves a
  window where a searcher can re-call `initialize(self)` between txs and take ownership (though the
  bug remains re-callable). The broadcast package deploys a tiny `PerpieAtomic` helper and performs
  `initialize(attacker)` + signed `executeTransactions` in **one atomic transaction**, removing the
  race. The signature binds `to=attacker`, `value`, `nonce=1`; a copycat cannot redirect value.
  Worst case if another caller wins ownership/queues ahead: our tx still overwrites owner (no
  initializer guard) and drains in same tx, or if our tx reverts we lose gas only (~$0.004–0.01).

## 4. Flashloan feasibility

Hypotheses tested with live numbers:

1. **Atomic flashloan of the required asset (ETH):** required principal is **0 wei**; the wallet's
   `gasless` modifier refunds L2 gas + `getCurrentTxL1GasFees()` from the wallet to `tx.origin`. The
   only upfront capital is outer-tx gas: 47,494 (initialize estimate) + ~79,030 (historical drain
   gasUsed) = ~126,524 gas × 20,000,000 wei = **2.53048e12 wei = $0.00389**. On-chain lender checks
   at pin (`evidence/lender_reads.json`): Aave V3 Pool `0x794a6135...14aD` exists (2,400 B) holding
   **0.1 WETH**; Balancer V2 Vault `0xBA122222...F2C8` exists (24,512 B) holding **106.288 WETH**.
   Any flashloan of a positive amount adds fee (Aave V3 0.05% etc.) for zero benefit; an outer
   flashloan tx still requires EOA gas and cannot pay L1/L2 intrinsic gas from a contract loan
   without extra repayment. **Not needed; fee on 0 = 0.**
2. **Acquisition-only flashloan:** nothing to acquire — the wallet already holds native ETH and the
   attacker needs no token/position. **Not applicable.**
3. **LP/receipt/PT token flashloan:** no LP/receipt/PT token exists in this path; exploit moves
   native ETH and the signature path uses no token. **Not applicable.**
4. **Flashloan + collateralized loop:** no collateral or loop; one-shot wallet balance. Borrowing
   and repaying in the same tx cannot increase the wallet's balance (the only value source is the
   wallet's own 0.000497 ETH). **Not feasible/helpful.**
5. **Cross-chain / non-atomic variant:** only funding gas needs a bridge (§2); execution is atomic
   on Arbitrum. A two-tx non-atomic path is dominated by the atomic helper.
6. **Determination:** **unnecessary** — principal 0, gas float $0.0039 (all-in from Ethereum ~$0.50
   with Across min deposit), both << $500 wallet budget. `flashloan_feasible=false`,
   `flashloan_fee_usd=0`.

## 5. Minimum capital and loopability

- **All-in minimum capital:** operating principal **0 wei**; Arbitrum gas float **0.00000253 ETH
  ($0.0039)** (refunded by wallet after each call, but EOA must hold it upfront); helper deployment
  + calls ~350k gas = ~$0.011 worst-case gas if gasless refunds lag; all-in from Ethereum treasury:
  Across minimum deposit **0.000324317 ETH = $0.4986** + $0.0069 funding fee, so **≈ $0.51**.
  Fits the **$500** budget with ~$499 headroom; capital is not the blocker.
- **Loopability:** **not loopable** (`loopable=false`, `loops=0`, `maturity_days=0`). The wallet's
  497,297,518,491,915 wei is a one-time residual; the factory's nonce is 2 (exactly one proxy ever
  created), v1 factories have zero proxies, and creating new wallets yields empty wallets that
  only hold value if a victim later funds them (not a permissionless repeatable stream we control).
  Profit per loop is fixed ≤ $0.7646 gross; cumulative profit is $0.7646 maximum, never ≥ $5;
  no decay/time accrual; stop condition: single drain, wallet balance 0 (or dust buffer).

## 6. Maximum profit and siblings

- **Maximum extractable at current state:** capped by wallet balance. Gross absolute ceiling =
  **0.000497297518491915 ETH × $1,537.4625 = $0.76458**. Fork-realised extraction with a 50e12 wei
  gas-refund buffer = **0.000448319878491915 ETH = $0.68927** ($0.66318 net after Across fees).
  After subtracting funding+repatriation bridge fees, absolute max net ≈ **$0.7385** (ignoring
  unavoidable residual buffer). No size optimization can exceed the wallet's balance.
- **Siblings / other Perpie contracts (live at pin, `evidence/siblings_state.json` and
  `evidence/arb_fresh_raw.json`):**

| Target | Chain | Address | Value / liquidity | Extractable? | Evidence |
|---|---|---|---:|---|---|
| PerpieWallet proxy | Arbitrum 42161 | `0x4D2D89...2e93` | 0.0004973 ETH ($0.7646) | Yes, bug live; **≤$0.76 gross** | fresh reads + fork PASS |
| FeesManager proxy | Arbitrum 42161 | `0xac7B6c...9Fad` | 0.0008546 ETH + GMX/UNI/LINK; owner Safe 2/2 | No — `initialize` reverts, withdraw onlyOwner, Safe 2/2 | `arb_fresh_raw.json`, negative test |
| PerpieWallet impl | Arbitrum 42161 | `0xE162...5A07` | 0 ETH / 0 tokens | No balance; implementation bug matters only behind proxy | `arb_fresh_raw.json` |
| Factory v1a / v1b | Arbitrum 42161 | `0xffc7...0175` / `0xa7bE...4448` | 0 wallets (nonce 1) | No | `arb_pin_comparison_raw.json` |
| Factory live `0x656c...fE06` | Arbitrum 42161 | `0x656c1A...fE06` | 0 ETH; nonce 2 = 1 wallet only | Cannot manufacture funds | `arb_pin_comparison_raw.json` |
| Fee modules / callback proxy (20+ deployments) | Arbitrum 42161 | addresses in `research/.../addresses/perpie.json` | 0 ETH; dossier fuzz found no unprivileged value path | No | `siblings_state.json` (0 non-zero ETH except wallet/FeesManager) |

- **Other chains:** Perpie is Arbitrum-only per the dossier/address lineage (verified sources are
  Arbitrum broadcast artifacts); no cross-chain factory/proxy deployment found.
- **Duplicate / overlap check:** `pocs/INDEX.csv` row 227 is the sole EX-226 dossier; grep of all
  existing `execution-campaign/reports/*/REPORT.md` shows no prior Perpie report; no other EX targets
  this wallet/FeesManager. Same bug class (unguarded initialize) appears in unrelated protocols but
  no duplicate target/GO. No sibling changes the conclusion.

## 7. Timing, locks and maturity

- **Gate:** none — `initialize(address)` is callable permissionlessly now (verified by `eth_call`
  at fresh pin and fork). No epoch/oracle/victim/keeper gate; one block suffices.
- **Locks:** none; no token approval, vesting, lock or maturity. `maturity_days=0`,
  `maturity_date=""`. No time accrual/loop; cumulative profit equals single-shot extraction.
- **Dated calendar:** T0 (now) preflight → T0+1 block deploy helper → T0+2 blocks atomic
  initialize+drain (same tx inside helper) → T0+~seconds (Across ~2–6 s) fund/repatriate ETH →
  Ethereum treasury. If broadcast delayed, re-run dry-run/preflight; abort if owner/nonce/balance/
  impl changed (script enforces).

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: proxy upgraded/fixed or path reverts | L | M | Preflight checks codehash + EIP-1967 impl slot + `initialize` eth_call; fork PASS | Very low; owner can upgrade via self-admin, so state could change before broadcast |
| Market: ETH/USD moves lower before/after drain | M | L | Value already <$1; 2.8% move changes ~$0.02 | Dust-level |
| Market: wallet balance already drained by another caller | L | M | Preflight checks balance ≥ 400e12 wei; atomic helper; nothing at risk if already 0 (abort) | Dust |
| Execution: RPC failure/nonce/revert; gasless refund `InsufficientGasBalance` | M | L | Trusted RPC, dry-run first, 50e12 buffer vs ~2.7e12 historical refunds, `--skip-simulation` due 0x6C; abort conditions | ~$0.01 gas if revert |
| MEV/front-run: copycat re-initializes between txs | M (if two txs) / L (atomic) | L | Atomic `PerpieAtomic` helper; no public Arbitrum mempool; private RPC; re-initialize remains callable | Gas only |
| Bridge: Across quote changes/delays or canonical 7-day fallback | L | L | Quoted ~2–6 s, min deposit small; keep ETH on Arbitrum if bridge fails; fallback canonical bridge/CEX | ~$0.02 fixed fees |
| Regulatory/legal: none; native ETH, no KYC/allowlist | L | L | Self-custody EOA/helper; no sanctioned interaction | Negligible |
| Counterparty/admin: factory owner upgrades impl (owner EOA 0x9983...); FeesManager Safe 2/2 | L | M | Verify proxy impl slot at preflight; exploit live now; no dependency on FeesManager | If impl upgraded before tx, fund lost? only gas |
| Token behavior: wallet holds ERC-20s? | L | L | Fresh reads show 0 WETH/USDC/USDT/ARB/GMX/UNI/LINK/DAI/WBTC; if tokens appear they could also be moved via executeTransactions, but none now | None |

- **Worst-case loss:** if funding from Ethereum and tx reverts or wallet is drained first: funding
  deposit 0.000324 ETH minus negligible fees (~$0.50), of which the ETH remains in your Arbitrum
  wallet (recoverable via Across back for ~$0.02), so true loss ≈ **$0.02 bridge/gas**. Max
  unrecoverable loss if you abandon the Arbitrum ETH ≈ **$0.50**; still far below $500 budget.

## 9. Execution package

- **Files:** `broadcast/README.md`, `broadcast/foundry.toml`, `broadcast/run.sh`,
  `broadcast/submit.sh`, `broadcast/script/PerpieAtomicDrain.s.sol`, `broadcast/tx_unsigned.json`.
- **Exact commands (env names only):**
  ```bash
  cd execution-campaign/reports/EX-226-perpie-wallet-reinit/broadcast
  export RPC_URL="<Arbitrum One RPC URL>"
  bash run.sh                 # dry-run: preflight + local fork simulation, no broadcast
  # explicit broadcast only:
  export PRIVATE_KEY="<your key from secret env>"
  export CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX226_NO_GO
  bash submit.sh
  ```
- **Preflight checks:** chain id 42161; RPC_URL non-empty; wallet codehash exact; EIP-1967 impl
  slot exact; `nonce()==1`; `balance >= 400e12 wei`; attacker != owner; confirm env + key required
  for live; `--skip-simulation` used because local revm stubs precompile 0x6C (etch cheatcode only,
  never broadcast; real Arbitrum has real 0x6C).
- **Expected output (dry-run):** preflight lines (`chain=42161`, code size 2188, owner `0xf8De...`,
  nonce 1, balance `497297518491915`), then `DRY_RUN: preflights OK... VERDICT NO-GO.` and
  `DONE: owner taken and residual ETH sent to attacker`; log saved at
  `evidence/broadcast_dryrun.log` (no tx broadcast).
- **Abort conditions:** wrong chain; codehash/impl changed; nonce != 1; balance < 400e12; attacker
  already owner; missing/wrong `CONFIRM_BROADCAST`; missing `PRIVATE_KEY` on live path; RPC errors.
- **Private-mempool submission:** Arbitrum sequencer has no public mempool; use trusted/private
  RPC URL via `RPC_URL` and `bash submit.sh` (atomic helper avoids ownership race).
- **Rollback / exit plan:** helper deployment and attack are separate txs; helper holds no funds.
  If attack tx reverts, only gas spent; wallet remains unchanged. If it lands, recipient is fixed to
  attacker; bridge ETH back via Across or keep on Arbitrum; no approvals to revoke.

## 10. Verdict and reasoning

- **NO-GO (`no_go`).** Real, live, permissionless bug with fork-confirmed execution, but the
  absolute ceiling is **0.0004973 ETH = $0.7646 gross at pin**, **$0.6632 net after all-in bridge
  fees**, and **$0.7385 net absolute maximum** if gas/buffer were zero. Every safe execution path
  is < $1, far below the **$5** threshold.
- **Decisive blocking fact:** only 497,297,518,491,915 wei exists in the only funded PerpieWallet
  (factory nonce=2 = exactly 1 wallet; v1 factories nonce=1 = 0 wallets); no sibling/loop stream.
- **What would change the verdict:** wallet balance ≥ ~0.00325 ETH (≈$5 at $1,537; or ETH price
  > ~$10,053 for this wallet); discovery of another funded PerpieWallet/proxy or an unprivileged
  path into FeesManager's ~$1.31 ETH + tokens; or campaign threshold lowered below $0.75.
- **Residual caveats for parent:** fork stubs precompile 0x6C to 0 (local model limitation only;
  real historical refunds prove behavior); no live broadcast executed.

## 11. Evidence index

- `evidence/arb_fresh_raw.json` — raw Infura RPC reads at pin 537906413: block header (hash
  `0xa493...3b77`, timestamp 1798593621), code/codehashes, EIP-1967 slots, owner/nonce/balance,
  token balances, Chainlink ETH/USD `latestRoundData` (answer 153,746,246,720 → $1,537.4625),
  `initialize` eth_call, FeesManager revert, prior takeover/drain/deploy/funding tx receipts.
- `evidence/arb_pin_comparison_raw.json` — dossier pin 537258500 vs fresh pin 537906413 state
  (wallet/codehash/slots/balance/factory nonce 2, v1 nonces 1, `getWallet` outputs).
- `evidence/arb_etherscan_history.json` — Etherscan v2 factory/wallet history, wallet txlist
  (3 txs: funding, takeover, drain), internal gasless refunds (838,215,031,045 and 1,864,266,477,040 wei).
- `evidence/fork_test_harness.sol` + `fork_fresh_test.log` — fresh fork test (2/2 PASS): state
  assertions, negative controls, exploit drain `attacker_gain_wei=448319878491915`,
  `wallet_final_wei=48977640000000`, reinitialize callable.
- `evidence/calculations.json` — exact all-in arithmetic (Chainlink price, gross $0.76458, fork
  gain $0.68927, Across fees, net $0.66318, max net $0.7385, gas float, threshold).
- `evidence/bridge_quotes.json` — live Across/Relay quotes (ETH→Arbitrum 0.0004/0.01 ETH,
  Arbitrum→ETH 0.0005/0.00075/0.0009 ETH).
- `evidence/lender_reads.json` — Aave V3 Pool and Balancer Vault code/liquidity at Arbitrum pin.
- `evidence/siblings_state.json` — ETH/token balances of all Perpie-family deployments at pin.
- `evidence/broadcast_dryrun.log` — `bash run.sh` dry-run output (no broadcast).
- **UNVERIFIED:** none material. Local Foundry revm does not model Arbitrum precompile `0x6C`; fork
  tests stub it to 0, and real on-chain behavior is established from historical `getCurrentTxL1GasFees`
  refunds in two receipts. No transaction was signed or broadcast by this audit.
