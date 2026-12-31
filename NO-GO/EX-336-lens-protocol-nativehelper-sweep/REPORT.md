# EX-336 — Lens Protocol (LensNativePaymentHelper) — Lens Chain

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-30T03:04:05Z / Lens Chain block 6621689
**Dossier:** `extractables/executable_now/EX-336-lens-protocol-nativehelper-sweep.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

`LensNativePaymentHelper` `0x1cCf0A481e3824E271C4b89a79E00c838D4A465B` (impl `0xf14155b9…`) still exposes unrestricted `refundNative(address)` / `transferNative(address,uint256)` and at fresh Lens Chain block **6621689** holds **0.03 native GHO** (`30,000,000,000,000,000` wei). Any existing caller can sweep it to any existing/accepting recipient (`eth_call` + `debug_traceCall` confirmed; 2,000-run fuzz in dossier corroborates). Live gross is **$0.029964** at GHO $0.998814; conservative gas 194,202 × 2.7712 gwei = 0.000538 GHO (~$0.000538) leaves **$0.029427** on Lens Chain. That is ~170× below the $5 GO floor; the balance is a static one-shot residual (0.03 GHO constant since at least block 6586860; no accrual/loop), and ETH↔Lens bridging/finalization costs exceed the gross, so ETH-treasury net is **≤ $0**. The vulnerability is real, but not economically executable: **NO-GO**.

## 1. Dossier re-derivation against live state

- **Protocol/chain:** Lens Protocol v3 native payment conduit, Lens Chain mainnet, chain id 232, native gas token GHO (`0x000…800A`). Fresh pin **6621689** (`0x6509f9`, block hash `0x377ea411cea90bf9a2aacd847146eecb5f1a44db71a6d1568e32d77e7a5e0dfb`, timestamp 1798599845 = 2026-12-30T03:04:05Z), vs dossier pin 6619141.
- **Deployed code:** proxy runtime 9,888 bytes, keccak **`0xe2ac9a36a68378a8554c4f33cb15a04358a2a5c8fdfff0538059521137e6406d`**; EIP-1967 implementation slot `0x3608…bbc` = `0xf14155b9F77E2302A8a849038B94891F98909C7b`; implementation runtime 2,464 bytes, keccak `0x75916949218bfd0aa289a0f41076d95074dcce2dccf981d1fc302242a9666aae`; EIP-1967 admin slot = `0xaAFa8246dE0ae0e7b81125db325e9B39BED43B49` (EOA). Deployed verified source matches the vulnerable functions: `transferNative` checks only `amount <= address(this).balance`; `refundNative(address to)` takes an arbitrary `to`, reads `address(this).balance`, and low-level sends the whole balance with no caller binding, no access control, and no reentrancy guard.
- **Live state read at block 6621689** (`evidence/fresh_lens_state.json`):
  - `eth_getBalance(helper)` = **30000000000000000 wei** (0.03 GHO) — identical to dossier pin 6619141.
  - `eth_call` `refundNative(0x1111…1111)` from `0x…bEEF` returns `0x` (success); `debug_traceCall` callTracer shows internal call from helper to `0x1111…` with value `0x6a94d74f430000` = 30,000,000,000,000,000 wei.
  - `eth_call` `transferNative(0x1111…, 30000000000000000)` returns `0x`; over-balance `transferNative(0x1111…, 30000000000000001)` reverts `0xad3a8b9e` (`NotEnoughBalance()`).
  - Recipient existence rule verified at pin (`evidence/recipient_tests.json`): `0x1111…`, `0x1234…7890`, contract `0xf456…194b` succeed; fresh `0x…BEEF` reverts `0x5a4ddf18` (`FailedToTransferNative()`).
  - `eth_estimateGas` from existing funded EOA `0xf129…` = **194,202**; `zks_estimateFee` same `gas_limit 0x2f69a`; `eth_gasPrice` = **2,771,200,583 wei** (2.7712 gwei). Historical direct `refundNative` tx (block 4878840) used 81,329 gas at 2.7712 gwei (fee ~0.000225 GHO), so the 194,202 estimate is a conservative upper bound.
- **Path still reachable?** Yes — no pause/upgrade on implementation; same impl slot; any non-zero caller works (dossier fuzz 2,000 runs; our live `eth_call` from `0x…bEEF` succeeds). The helper is a shared payment conduit; residual across many historical calls (`explorer_internal_desc_p1/p2.json`, 400 recent internal transfers include transient 9 GHO at block 6596382 and 0.001 GHO payments) but archive `eth_getBalance` at block boundaries (`evidence/helper_history_balance_timeline.json`) shows balance returns to a constant **0.03 GHO** before/after transactions since at least block 6586860. The 0.03 GHO is not growing.
- **Difference table (dossier vs fresh live):**

| Claim | Dossier (block 6619141) | Fresh live (block 6621689) | Difference |
|---|---|---|---|
| Helper balance | 30,000,000,000,000,000 wei (0.03 GHO) | same | unchanged; constant since ≤6586860 |
| Impl / codehash | impl `0xf141…`, proxy source matches | same impl slot; proxy keccak `0xe2ac…406d` | unchanged |
| GHO price | $0.999149 (2026-12-28) | **$0.998814** (2026-12-30) | −$0.000335 (−0.03%) |
| Gas estimate / price | 194,202 / 2.7713 gwei | **194,202 / 2.7712 gwei** | unchanged (rounding) |
| Gross USD | ~$0.029974 | **$0.029964** | −$0.000010 |
| Net USD | ~$0.029437 | **$0.029427** (upper-bound gas); $0.029739 using historical 81,329 gas | −$0.000010 (conservative) |
| Accrual/history | dossier notes "standing sweep" but gives no history | 0.03 constant across sampled blocks; last internal tx block 6609872; last direct refund block 4878840 | no time-accruing stream; one-shot residual |
| Recipient existence | notes existing payout needed; `0x…beef` fails | confirmed: `0x1111/0x1234/0xf456` succeed, `0x…BEEF` reverts `0x5a4ddf18` | consistent |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Lens (gas/payout funding):** GHO is Lens's native gas token; canonical route is the ZKsync Shared Bridge. Live `zks_getBaseTokenL1Address` = `0x1ff1dc3cb9eedbc6eb2d99c03b30a05ca625fb5a` (**Lens Wrapped GHO / LGHO** on Ethereum, docs entry-point); `zks_getBridgeContracts` gives `l1SharedDefaultBridge = 0x8829AD80E425C646DAB305381ff105169FeECe56`, `l1Erc20DefaultBridge = 0x57891966931eb4bb6fb81430e6ce0a03aabde063`, `l2SharedDefaultBridge = 0x0000000000000000000000000000000000010003`, legacy L2 shared bridge `0x8116A750e2091B2ba0D94223e7b20a6A65A279f4`; L2 main contract `0xc29d04a93f893700015138e3e334eb828dac3cef`; L1NativeTokenVault `0xbeD1EB542f9a5A6419Ff3deb921A372681111f6`. Route: acquire GHO on Ethereum DEX (GHO/USDC pool) → wrap to LGHO at `0x1ff1…fB5a` → deposit through L1AssetRouter/NativeTokenVault → receive native GHO on Lens. Fallback: official Lens Bridge UI `https://lens.xyz/bridge`, or Across/Gas.zip routes advertised by Lens (Across live `/chains` API read on 2026-12-30 did **not** list chain 232 — fresh quote `UNVERIFIED`).
- **Lens → ETH (repatriation):** withdraw native GHO via L2 shared bridge `0x…10003` (legacy `0x8116…79f4`) → L1AssetRouter `0x8829AD80…` → LGHO `0x1ff1…fB5a` → unwrap/sell GHO→ETH. Requires L2 withdrawal tx, batch/proof finality (typically minutes–hours; up to ~24 h worst case) and a separate L1 finalize tx; fast bridges add fee. Multiple L1/L2 txs + GHO acquisition slippage on a $0.03 gross makes treasury repatriation **net ≤ $0**.
- **Gas-token acquisition / minimum:** on-chain minimum capital is gas only: 194,202 × 2,771,200,583 = 538,172,695,619,766 wei = **0.000538 GHO ≈ $0.000538** (worst-case estimate; historical observed 0.000225 GHO). From an ETH treasury, any bridge deposit + GHO acquisition + withdrawal costs more than the $0.0299 gross; practical all-in >$1–$2. This still fits the $500 budget in absolute terms but yields negative treasury net.
- **Net repatriated value:** **$0** (on-chain gross $0.029964, net on Lens $0.029427; bridge costs exceed gross).

## 3. Private mempool / front-running

- Lens Chain is a ZK Stack L2; no public Flashbots Protect/MEV Blocker relay is known for Lens. Use your own full node/operator/private RPC (`PRIVATE_RPC_URL`) or direct sequencer submission. Exact command: `CONFIRM_BROADCAST=YES_I_UNDERSTAND ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_NET_0_03_USD PRIVATE_KEY=<env> PRIVATE_RPC_URL=<own-lens-rpc-env> ./run.sh --broadcast` (env names only; never write keys/URLs).
- Copycat analysis: the call is permissionless, the helper balance is public, and calldata reveals the recipient. A mempool watcher can copy `refundNative(payout)` and sweep the 0.03 GHO first. Single atomic tx; if front-run, loss is only gas (~$0.00054). No secret/secret-dependent front-run edge; no sandwiching value beyond dust.

## 4. Flashloan feasibility

1. **Atomic flashloan of required asset (native GHO):** **Unnecessary / cannot help.** Attack needs zero principal — only gas (~0.000538 GHO). A flashloan cannot increase the helper's balance: borrowing X GHO and repaying X + fee from the same tx leaves only the helper's 0.03 GHO as gross. Exact math: at a hypothetical 5 bps fee, borrowing 0.03 GHO requires repayment 0.030015 GHO against 0.03 swept → shortfall 0.000015 GHO, so the attacker must add own GHO and nets less; borrowing >0.03 GHO is unrepayable from helper funds. No Lens lender is relied on (availability not needed; result is independent of whether any GHO lender exists — none could change the helper's balance).
2. **Acquisition-only flashloan:** not applicable; the profitable asset is native GHO sitting in helper, not an ERC20 position to acquire; recipient needs no token purchase. Gas cannot be flash-loaned.
3. **LP/receipt/PT token flashloan:** not applicable; no LP/receipt/PT token is involved in `refundNative`. Attacker only calls the helper.
4. **Flashloan + collateralized loop:** not applicable; no collateral, no yield/reward loop; sweep is one-shot and consumes the balance.
5. **Cross-chain / non-atomic variant:** none improves value; bridging GHO in/out costs more than the 0.03 GHO gross; no future accrual stream to compound.
6. **Final determination:** **unnecessary (capital is dust: gas only 0.000538 GHO ≈ $0.000538; gross 0.03 GHO ≈ $0.029964; net $0.029427 < $5)**. `flashloan_feasible=false`, `flashloan_provider="none required"`, `flashloan_fee_usd=0`.

## 5. Minimum capital and loopability

- **All-in minimum (on-chain):** 0.000538 GHO gas (~$0.000538) + zero principal, zero approvals, zero lock. Fits $500 trivially. From ETH treasury, fixed bridge/GHO acquisition costs >$1–$2, exceeding gross.
- **Loopability:** **not loopable (`loops=0`)**. Binding constraint: the helper balance is consumed to 0 by the first successful `refundNative`; repeat call sees `amount=0` and sends nothing. No epoch/reward/stream/compound mechanism; the balance is constant 0.03 GHO across sampled blocks (last inflow/outflow tx block 6609872, last direct refund tx block 4878840); transient 9 GHO balances occur only inside third-party transactions and leave 0.03 afterward. Future refills depend on third-party overpayments/abandoned refunds and are not permissionless or deterministic. Stop condition: single tx; no repeat path.

## 6. Maximum profit and siblings

- **Optimized size:** fixed at live helper balance — cannot request more than balance (over-balance reverts `NotEnoughBalance`). Max gross = **0.03 GHO = $0.029964**; max on-chain net after conservative gas = **$0.029427**; ETH-treasury net **$0**.
- **Sibling table:**

| Target | Chain | Address / scope | Live value / exposure | Estimated extractable | Status | Evidence |
|---|---|---|---:|---:|---|---|
| LensNativePaymentHelper proxy | Lens Chain | `0x1cCf…465B` (impl `0xf141…9C7b`) | 0.03 GHO ($0.02996) | $0.02943 net | LIVE, permissionless, one-shot | `evidence/fresh_lens_state.json`, `evidence/recipient_tests.json` |
| Same helper transient balances during payments | Lens Chain | historical txs | transient up to 9 GHO inside a tx, returns to 0.03 | not standalone permissionless; requires victim tx/MEV | observed in explorer trace history | `evidence/helper_history_balance_timeline.json`, explorer JSONs |
| Lens v2 core (Polygon) | Polygon | `LensHub 0xdb46…5a1d` etc. | PermissionlessCreator 89,312 MATIC owner-only; Treasury Safe 3/6; v3 TokenDistributor 198 wei | $0 unprivileged | dossier recon; not re-audited fresh (labeled UNVERIFIED) | dossier §context |
| Proxy admin / treasury EOA | Lens Chain | `0xaAFa8246dE0ae0e7b81125db325e9B39BED43B49` | controlled funds (privileged) | $0 (no role) | owner/admin-gated | dossier/state storage |
| Other chains | — | no LensNativePaymentHelper deployment identified | — | $0 | not applicable | dossier recon |

- **Caps:** live helper balance and one-shot consumption cap max value; no sibling with ≥$5 found.
- **Duplicate/overlap check:** `pocs/INDEX.csv` has only EX-336 for this Lens helper; no EX-01..EX-223 report overlaps this target; no duplicate GO. (Grep of `pocs/INDEX.csv` and `execution-campaign/reports/` found no other LensNativePaymentHelper report.)

## 7. Timing, locks and maturity

- **Best window:** immediate; permissionless single tx; no gate/oracle/epoch/victim needed. Can be included in any Lens block while balance/codehash/impl slot match preflight.
- **Locks > 24 h:** none (`maturity_days=0`, `maturity_date=""`). No way to speed/compound; no maturity calendar needed.
- **Dated calendar:** T0 (now) → preflight (chain id 232, proxy codehash, impl slot, balance == 0.03 GHO) → single `refundNative(existingPayout)` tx (~$0.00054 gas) → 0.03 GHO sent to payout, helper 0 → hold/spend on Lens (no economic bridge to ETH). No future maturity.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: proxy upgrade/admin adds access control or fix | L | H | Preflight impl slot/codehash/balance; abort on change; monitor admin `0xaAFa…` | Admin EOA can upgrade anytime |
| Smart contract: refund path/recipient behavior (`FailedToTransferNative` on non-existent account, reentrancy) | M | L | Use existing EOA/contract payout (tested `0x1111/0x1234/0xf456`); state non-reentrant; abort if `eth_call` fails | Revert loses gas only |
| Market: GHO depeg/price move | L | L | GHO stablecoin ~$0.9988; sized at $0.03; value changes by cents | Minor USD variance |
| Execution: RPC/sequencer failure, wrong chain, gas spike, nonce/key handling | M | L | Chain id 232 check, eth_estimateGas/gasPrice preflight, env-only keys, private/own RPC; worst loss ~$0.00054 gas | Gas loss only |
| MEV/front-run: public balance/call copied by searcher | H | L | Own/private RPC; single atomic tx; no secret to protect; accept dust race | Lose 0.03 GHO dust, lose gas |
| Bridge/cross-chain: ETH↔Lens L1/L2/finality/fee, GHO acquisition slippage | H | H | Do not bridge for $0.03 gross; if testing use official bridge/lens.xyz with fallback Across/Gas.zip | Net treasury ≤$0; bridge quote UNVERIFIED |
| Regulatory/legal: sanctions/KYC/tax on sweep | L | L | Self-custody, lawful venue; no KYC/allowlist on contract path; record proceeds | Minimal |
| Counterparty/admin: proxy admin EOA centralization; helper shared with other users | M | L | No admin role needed for exploit; monitor impl slot; one-shot residual | Admin can upgrade/fix or withdraw |
| Token behavior: native GHO transfer/account-existence semantics on ZKsync | M | L | Payout = existing/accepting account; preflight `eth_call`; tested successful recipients | Fresh accounts revert |
| Worst-case loss: gas only on-chain; bridge fixed/min fee if attempting funding | M | L | On-chain worst case ~$0.00054 gas per attempt; do not bridge from ETH ($1–$2 loss > gross) | On-chain loss ≤ ~$0.001 with retries; bridge loss if attempted >$1 |

## 9. Execution package

- Files: `broadcast/README.md` (commands, addresses, env names, abort gates, public route, rollback); `broadcast/run.sh` (default `--dry-run` RPC-native eth_call simulation; `status`; double-gated `--broadcast`), `broadcast/submit.sh` (wrapper), `broadcast/script/Sweep.s.sol` (Foundry script with `vm.startBroadcast(PRIVATE_KEY)`, env key/RPC, impl/balance preflight, `refundNative(signer)`), `broadcast/foundry.toml`, `broadcast/unsigned_tx.json` (unsigned template, no key/signature/nonce).
- Exact commands:
  ```sh
  cd execution-campaign/reports/EX-336-lens-protocol-nativehelper-sweep/broadcast
  export RPC_URL="<lens-rpc>"        # chain id 232
  ./run.sh status
  ./run.sh --dry-run                 # RPC eth_call; no key, no broadcast
  # NOT RECOMMENDED (NO-GO, double-gated):
  export PRIVATE_KEY="<signer-key>" PRIVATE_RPC_URL="<own-lens-rpc>"
  export CONFIRM_BROADCAST="YES_I_UNDERSTAND" ACKNOWLEDGE_NO_GO="YES_I_UNDERSTAND_NET_0_03_USD"
  ./run.sh --broadcast
  ```
- Preflight checks/abort: chain id ≠ 232; proxy codehash ≠ `0xe2ac…406d`; impl slot changed; balance ≠ 30,000,000,000,000,000 wei; `PRIVATE_KEY` set in dry-run; missing double gates; recipient not existing/accepting; simulation revert.
- Simulation evidence: `evidence/dry_run.log` (status at block 6621795 + RPC eth_call/estimate/gas-price), `evidence/fresh_lens_state.json` (eth_call + debug_traceCall value transfer), `evidence/recipient_tests.json`, `evidence/helper_history_balance_timeline.json`.
- Private-mempool command: `CONFIRM_BROADCAST=YES_I_UNDERSTAND ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_NET_0_03_USD PRIVATE_KEY=<env> PRIVATE_RPC_URL=<own-lens-rpc-env> ./run.sh --broadcast`.
- Rollback/exit: single tx; if revert, only gas lost; if lands, 0.03 GHO to signer; no approvals/locks; no profitable ETH exit (hold/spend GHO on Lens).

## 10. Verdict and reasoning

- **NO-GO / `no_go`.** Decisive verified blocker: max current value is **0.03 GHO = $0.029964 gross / $0.029427 net** after conservative gas, far below the $5 floor; balance is a static one-shot residual (constant 0.03 GHO; no accrual/loop) and ETH↔Lens bridging/repatriation costs exceed the gross (net treasury $0).
- The authorization flaw and permissionless path are confirmed live at block 6621689 (proxy codehash/impl unchanged; `eth_call` + callTracer transfer; recipient existence behavior verified); dossier's vulnerability analysis is correct, but its EXTRACTABLE label is economically false at this dust balance. No false positive dismissed without proof: we proved gas arithmetic, balance history, loop impossibility, recipient constraint, and bridge cost dominance.
- What would flip the verdict: helper balance rising to **≥ ~5.0 GHO** (≥-$5 net) and remaining sweepable, or a verified deterministic way to capture larger pooled/transient balances ≥$5 net after gas/bridge; or a materially cheaper/free exit to ETH treasury (impossible for $0.03). Re-derive at fresh pin if balance or admin implementation changes.
- Residual caveats: Lens Chain is zkEVM; plain forge/revm fork cannot execute its bytecode, so dry-run uses node-side `eth_call`; bridge quotes are UNVERIFIED freshness (Across live chain list did not include 232; official ZKsync bridge addresses confirmed on-chain). Proxy admin can upgrade and remove the path at any time.

## 11. Evidence index

- `evidence/fresh_lens_state.json` — fresh block 6621689 header/hash/timestamp, helper balance 30,000,000,000,000,000 wei, proxy/impl code sizes+keccak, EIP-1967 impl/admin slots, `eth_call` results (refund/transfer full/over-balance revert), raw `debug_traceCall` callTracer showing 0.03 GHO internal transfer to `0x1111…`, gas estimate 194,202, gas price 2,771,200,583 wei, GHO price $0.998814.
- `evidence/recipient_tests.json` — refund recipient existence tests at pin (`0x1111/0x1234/0xf456` succeed; `0x…BEEF` reverts `0x5a4ddf18`).
- `evidence/helper_history_balance_timeline.json` — archive `eth_getBalance` samples showing constant 0.03 GHO around transient activity; last transactions; sources.
- `evidence/explorer_balance.json`, `explorer_txlist.json`, `explorer_txlist_internal.json`, `explorer_internal_desc_p1.json`, `explorer_internal_desc_p2.json` — raw Lens Blockscout API responses for helper activity (4 direct refund calls; recent internal payments; transient 9 GHO in/out same tx).
- `evidence/lens_bridge_chain_config.json` — `zks_getBridgeContracts`, `zks_getBaseTokenL1Address`, `zks_getMainContract`, `zks_getFeeParams`, L1TokenVault/LGHO code checks.
- `evidence/price_reads.json` — DefiLlama GHO price raw response.
- `evidence/calculations.json` — exact arithmetic (gross/net/gas/min capital/historical gas sensitivity/bridge note).
- `evidence/dry_run.log` — `run.sh status` and `run.sh --dry-run` log at block 6621795 (RPC-native simulation).
- `broadcast/README.md`, `broadcast/run.sh`, `broadcast/submit.sh`, `broadcast/script/Sweep.s.sol`, `broadcast/foundry.toml`, `broadcast/unsigned_tx.json` — guarded package.
- **UNVERIFIED items:** fresh bridge fee/time quote for ETH↔Lens (Across `/chains` live API omitted 232; official ZKsync bridge addresses verified on-chain but no live deposit quote fetched); Polygon Lens v2 sibling state not re-audited fresh (dossier recon only). Neither affects the NO-GO: value < $5 before any bridge, and no unprivileged sibling value identified.
