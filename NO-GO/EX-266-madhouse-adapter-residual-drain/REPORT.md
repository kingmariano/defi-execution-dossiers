# EX-266 — Madhouse — Monad

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-30T01:28:39Z · block 135173025
**Dossier:** `extractables/executable_now/EX-266-madhouse-adapter-residual-drain.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

Madhouse adapter `0x478152a1F8cD3FDd75309CC642376ef9655d50b1` still exposes a public `swap()` (selector `0x5566c1d9`) with no caller gate and spends its own token balance. At fresh Monad block 135173025 it holds exactly `21.547543000494351433 WMON` + `0.658284 USDC` (same raw balances as the dossier pin). A fresh exact-block fork reproduces the drain: after the iZiSwap attacker-pool round trip the attacker nets `21.43980528549187967 WMON` + `0.654989 USDC`, worth **$0.84622 gross** at live DefiLlama prices. After gas (`13.14M–14.86M` at 102 gwei) the net is **~$0.833–$0.834**, which is **< $5** by a factor of ~6. Minimum capital is only ~$2.06 (5 WMON + 2 USDC seed, all recovered in the same tx), far under the $500 budget. **Verdict: NO-GO — real but dust-level one-shot residual, not an economically viable extractable under the $5 floor.** The path is live and reproducible; it flips to GO only if the adapter's residual balance grows above ~$5.

## 1. Dossier re-derivation against live state

- **Chain / contracts:** Monad mainnet, chain id 143. Router proxy `0x6017684Bea9Cb6e9874fC6DBA4438271eBF9F5DA` (EIP-1967 implementation `0x014f86136155368Ed95a2Bae97468Fbf1DC2a1aB`), adapter proxy `0x478152a1F8cD3FDd75309CC642376ef9655d50b1` (implementation `0x54f44E229A8D6fD2375f8bC3F59ACC5A54a1D1D3`). Both proxies read `0x54f44…`/`0x014f86…` from storage slot `0x360894a13ba1a3210667c828492db98dca3e2076cc3735a920a3ca505d382bbc` at the pin.
- **Bytecode unchanged:** adapter proxy 245 bytes keccak `0x586ccae4…132bf0`, implementation 11,409 bytes keccak `0xbb20ebd86eb3685c5ac3f1fa70a48d7b5ba1aad3998e493198156b69ba9c3120`; router proxy 245 bytes / same proxy hash, router implementation 20,675 bytes keccak `0x8ebc0eb9…a21ca`. Raw code at fresh pin is byte-identical to the dossier pin (`evidence/codehashes.json`, `evidence/live_state_monad.json`). The adapter implementation runtime contains selector `0x5566c1d9` (`swap(address,uint256,address,uint256,bytes,address)`).
- **Bug path in deployed code:** the adapter is a thin proxy whose implementation implements `swap(…)` using its own token balance: it approves the target DEX and swaps `amountIn` from the adapter's balance, sending output to the caller-supplied `recipient`. There is no `msg.sender == router` check and no `transferFrom(msg.sender,…)`; the router normally pre-transfers tokens, but direct external calls are unrestricted. Source is unverified on the explorer, so this was re-proved on the exact deployed bytecode on a fork (not decompilation-only): a test contract called the adapter directly and moved its WMON/USDC.
- **Live state read (raw calls saved):** `eth_call` `balanceOf(adapter)` at block 135173025 returned `0x12b084031f6eba449` = `21,547,543,000,494,351,433` raw WMON (18 dp) and `0xa0b6c` = `658,284` raw USDC (6 dp). `owner()` on adapter and router = `0x64ce225a6214cb7071ec8fd23f35d843ed7807a7`; `activeAdapters(0x4781…)` = `true`. `IZILiquidityManager.factory()` = `0x8c7d3063579bdb0b90997e18a770eae32e1ebb08` (24,205 bytes code). Fresh block header: hash `0x8b8d38948aeaa257830952c67db9cb543c5eb61782b8d6dede115fe06277cce0`, timestamp `1798594119` (`2026-12-30T01:28:39Z`), baseFee 100 gwei, gas price `102 gwei`.
- **Path still reachable / guards:** no pause function is in the adapter path; iZiSwap LiquidityManager `createPool`/`mint`/`decLiquidity`/`collect` were executed successfully at the fresh pin, so no pause/removal was observed. Owner still has `rescueTokens`/`rescueNative` (owner-only) and has not used it. No upgrade occurred (implementation slot and code hash unchanged).
- **All-adapter check:** all 23 adapter proxies from `addresses/madhouse.json` were read at pin for native/WMON/USDC. Only `0x4781…` is non-zero (21.547543 WMON, 0.658284 USDC); all other 22 adapters have zero native, WMON and USDC (`evidence/live_state_monad.json` → `all_adapters`). Token history for the target shows one inbound WMON event (21.572115 on 2025-11-24, leaving 21.547543 after outflow) and one inbound USDC event (0.7812 on 2025-11-24, leaving 0.658284 after outflow); no further accrual through 2026-12-30 (`evidence/adapter_token_history.json`).

### Dossier vs live reconciliation

| Claim | Dossier (block 134550422) | Live (block 135173025) | Difference / note |
|---|---|---|---|
| Pin block / hash | 134550422 / `0xb3ca47…8b77` | 135173025 / `0x8b8d38…ce0` | +622,603 Monad blocks; fresh pin saved raw |
| Timestamp | 1798406313 | 1798594119 | ~2.18 days later |
| Gas price / base fee | 102 gwei / 100 gwei | 102 gwei / 100 gwei | unchanged |
| Adapter WMON | 21.547543000494351433 | 21.547543000494351433 | identical raw |
| Adapter USDC | 0.658284 | 0.658284 | identical raw |
| Adapter impl code | `0x54f44…` | `0x54f44…`, 11,409 B, hash `0xbb20eb…` | unchanged |
| Router impl code | `0x014f86…`, 20,675 B | same, hash `0x8ebc0e…` | unchanged |
| iZiSwap factory | `0x8c7d3063579bBdB0…E1eBb08` (malformed 41-hex string in dossier) | `0x8c7d3063579bdb0b90997e18a770eae32e1ebb08` (from `factory()`) | **dossier typo**; actual factory 24,205 B code and live; exploit path calls LiquidityManager directly so unaffected |
| Gross value / net | $0.84987 gross, ~$0.836 net after gas at $0.0090966 WMON | adapter value $0.85048; drain value $0.84622; net $0.8327 (PoC gas) / $0.8343 (package gas) at live WMON $0.0089268, USDC $0.999758, MON $0.0089265 | live price is ~1.9% lower; net is ~$0.002 lower; still < $5 |
| Other adapters | dust/spam only | all 22 other proxies: 0 native/WMON/USDC; 21 other tokens on target adapter have no DefiLlama price | consistent; no hidden >$5 sibling in WMON/USDC/native |
| One-shot vs stream | "repeatable per adapter balance" | static since 2025-11-24; no new inflows for 13 months | not a repeatable/accruing stream |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Monad:** Circle CCTP (burn USDC on Ethereum, mint native USDC on Monad; 0 bps protocol fee, ~13–19 min standard / fast attestation) is the canonical USDC route. For gas MON and WMON, MonadBridge (Wormhole NTT + Axelar 2/2) supports ETH/MON; Across (intent relayer) and Relay/LI.FI also route ETH→Monad. **Live LI.FI quote at ~01:30Z:** 0.01 ETH ($15.409) → 15.303677 USDC on Monad ($15.3001; total cost $0.1089 = 0.71%, tool `relaydepository`, execution ~1s). Fallback: CEX withdrawal to Monad, or CCTP + small DEX swap for MON.
- **Monad → ETH:** Relay/LI.FI quote for 0.7 USDC → 0.000437 ETH ($0.6734), fees $0.0264 (3.77%: fixed LI.FI $0.0017 + relayer gas $0.0041 + service $0.0205; source gas $0.0003). Circle CCTP back to Ethereum USDC is the zero-protocol-fee fallback but has Ethereum gas/time. WMON can be unwrapped to native MON (`withdraw`) and bridged via MonadBridge/Across/Relay, or swapped to USDC on Monad and bridged.
- **Cost vs profit:** gross drain is $0.846; bridge-back alone costs ~$0.026 (3.1% of gross) and funding roundtrip adds ~$0.05–$0.10 of fixed costs on ~$2 of capital. All-in net after bridges is roughly **$0.70–$0.80**, even further below $5. Bridge risk is low for Relay/CCTP but not zero (relayer/attestation delay, wrapped vs canonical).
- **Gas-token acquisition:** acquire MON via MonadBridge (ETH→MON), Across/Relay swap, or swap a small amount of bridged USDC on a Monad DEX; the script also wraps 5 MON to WMON inside the tx. Minimum funding ~5 MON (~$0.045) + 2 USDC (~$2.00) + small buffer.

## 3. Private mempool / front-running

Monad has **no global public mempool and no Flashbots/MEV-Blocker-style private relay** at this pin. Per Monad docs, RPC nodes forward transactions directly to the next three block leaders' local mempools and leaders order by priority fee at their discretion (MonadBFT; encrypted mempool BTX/Cadence are research/proposed upgrades, not relied on here). Mitigation: submit directly to a trusted/own Monad RPC, keep each drain call atomic (pool creation + mint + adapter `swap` + liquidity removal in one transaction, as in `MadhouseDrainer`), and use a priority fee if needed. Copycats: a searcher who sees a pending call would have to race with its own pool setup to spend the adapter's balance; the value at stake is only $0.85. Worst case if front-run: our call still returns the seed minus ~1% pool fee (~$0.002) plus gas (~$0.012), total loss < $0.02; deployment/approval transactions carry no value. No funds are left at risk between transactions.

## 4. Flashloan feasibility

- **1) Atomic flashloan of required asset:** **not needed.** The required LP seed is 5 WMON (`~$0.0446`) + 2 USDC (`~$2.00`) = **$2.045**, all recovered in the same transaction; with gas the all-in capital is **$2.056 << $500 budget**. The maximum gross extraction is fixed by the adapter balance at **$0.85048** ($0.84622 after the 1% iZiSwap pool fee). DefiLlama lists Monad lending protocols (Aave V3, Morpho Blue, Balancer V3, Euler V2) but no lender is called/needed, exact reserve liquidity is **UNVERIFIED (unused)**; any flashloan fee would only reduce the already <$1 net.
- **2) Acquisition-only flashloan:** **not needed.** The only acquisition is the same $2.045 seed, recovered atomically; self-funded fork test passed. Flashloan fee > 0 cannot improve the fixed gross.
- **3) LP / receipt / PT token flashloan:** **N/A.** No third-party LP/receipt/PT token is required; the attacker deploys its own mock ERC-20 and creates its own iZiSwap pool.
- **4) Flashloan + collateralized loop:** **N/A.** No collateral market/loop in this path; the target is a one-shot residual balance, and 5 WMON/2 USDC seed is under budget anyway.
- **5) Cross-chain / non-atomic variant:** **N/A.** Both token drains are single-chain, single-transaction atomic; cross-chain is only treasury funding/repatriation (section 2).
- **6) Final determination:** **unnecessary (capital is dust / under budget).** Exact numbers: 5 WMON + 2 USDC seed = $2.045, package test gas 13.14M at 102 gwei = $0.0120, total $2.056 < $500; fixed gross $0.84622, any flashloan fee strictly lowers net. (Note the tested USDC pool only needs `xLim=200000` raw = 0.2 USDC actually deployed into the LP; 1.8 USDC returns untouched, so the theoretical lower bound is ~$0.26 capital.)

## 5. Minimum capital and loopability

- **All-in minimum (tested package config):** 5 WMON ($0.0446) + 2 USDC ($1.9995) + gas ~$0.0120 = **$2.056**, recovered same transaction except gas and ~1% pool fee. Fits the **$500** budget with >$497 spare. No bridge is needed if capital is already on Monad; funding from ETH adds ~$0.05–$0.10 and still fits budget.
- **Loopability:** **not loopable.** The adapter holds a static residual with no permissionless inflow stream: token history shows the last WMON/USDC inflow on 2025-11-24 and no new accrual over 13 months (`evidence/adapter_token_history.json`). After one drain the adapter balance is 3 wei WMON / 0 USDC. Binding constraint = residual balance ($0.85); loops = 1; profit per loop = ~$0.834; cumulative = ~$0.834; decay = none (one-shot); stop condition = adapter empty or owner rescues.

## 6. Maximum profit and siblings

- **Maximum extractable at current state:** adapter holds `21.547543000494351433 WMON` + `0.658284 USDC`; at live prices (WMON $0.0089268, USDC $0.999758) total value is **$0.85048**. The PoC drains `21.43980528549187967 WMON` + `0.654989 USDC` = **$0.84622** after the 1% iZiSwap pool fee (the 3 wei WMON remainder is rounding dust). Gas 14,860,117 (dossier PoC) at 102 gwei = 1.515731934 MON = $0.01353 → net **$0.83269**; the authored package test used 13,137,546 gas = 1.34 MON = $0.01196 → net **$0.83426**. No optimization can exceed the adapter balance; **max ≈ $0.834**. 21 other ERC-20 tokens on the adapter have balances (5–1,000,000 units) but **no DefiLlama price** and are spam/dust; at $0 realizable they add nothing (assuming liquid value for them would be unverified).
- **Sibling table:**

| Target | Chain | Address | Value / liquidity at pin | Est. extractable | Status | Evidence |
|---|---|---|---|---:|---|---|
| Madhouse adapter `0x4781…` (target) | Monad | `0x478152a1…d50b1` | 21.5475 WMON + 0.658284 USDC (~$0.850) | ~$0.834 net | LIVE, unprivileged, fork PASS | `live_state_monad.json`, `fork_poc_fresh.log`, `broadcast_pkg_fork_test.log` |
| Other 22 adapters | Monad | list in `live_state_monad.json` | 0 native / 0 WMON / 0 USDC | $0 | no WMON/USDC/native value; spam dust only | all-adapter scan at pin |
| 23 token balances on target adapter | Monad | addresses in `adapter_all_token_balances.json` | 21 unpriced tokens | $0 (unpriced; no oracle feed) | not counted; spam/dust | DefiLlama price query |
| Madhouse router `0x6017…` | Monad | `0x6017684Bea9Cb6e9874fC6DBA4438271eBF9F5DA` | no unprivileged sweep found in dossier; router flow pulls msg.sender only | $0 | not a path | dossier + code hash check |
| Other aggregator dust sweeps | multi-chain | EX-233/235/264/268 etc. | distinct protocols/contracts | — | no duplicate target | `pocs/INDEX.csv` / reports grep |

- **Overlap check:** grep of all 416 `pocs/INDEX.csv` rows and existing reports found only EX-266 for Madhouse/Monad `0x4781…`; no duplicate report or sibling target for this contract. Similar-class findings (Scrooge EX-233, Soheil EX-235, LI.FI EX-264, NanoPort EX-268) are distinct deployed contracts. No overlap with the mentioned EX-400/401/EX-51 or EX-371/EX-150 families (different protocols/chains).
- **Caps:** adapter balance; owner rescue race; iZiSwap pool creation availability; $5 minimum makes this NO-GO regardless of liquidity.

## 7. Timing, locks and maturity

- No gate, oracle, epoch, keeper or victim action: any EOA/contract can call the adapter immediately; the iZiSwap pool can be created permissionlessly in the same transaction. No lock and no maturity; `maturity_days = 0`.
- Execution window: now, until owner calls rescue or another actor drains. Owner is deployer EOA `0x64ce…`; no rescue observed at pin.
- Dated calendar: **T0 = 2026-12-30** (fresh pin block 135173025) → deploy/drain same day (no wait) → exit: unwrap WMON to MON, bridge USDC/MON back to ETH same day (Relay ~seconds / CCTP ~15 min) → no maturity.
- Ways to shorten/bypass lock: N/A (no lock). If future residual accrues, repeat after new inflows; at observed ~$0.85 per 13 months, reaching >$5 from new accrual is speculative and not a current permissionless stream.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract / upgrade / pause | L | M | Code hash unchanged; adapter proxy impl slot pinned; no pause in path; fork test passed | Owner could upgrade/rescue; not observed |
| Hidden caller guard / revert | L | M | Direct fork call from unprivileged contract succeeded; code contains selector and PoC 2/2 PASS | None observed at pin |
| Market / price / exit liquidity | L | L | WMON unwraps 1:1 to native MON; USDC canonical + liquid bridge; only $0.85 exposure | Price move ~1.9% since dossier; immaterial |
| Execution / RPC / nonce | M | L | Direct RPC, chain-id preflight, atomic seed+drain calls, fork simulation before broadcast | Failed tx costs ~$0.012 gas |
| MEV / front-running / copycat | M | L | No Monad private relay; each call atomic; deploy harmless; value tiny | Worst case lose gas + ~1% seed fee (<$0.02) |
| Bridge / funding / repatriation | M | L | Use Relay/CCTP; test small; fallback swap to USDC/CEX | ~3.8% cost on $0.7; fixed costs can exceed profit; not a GO |
| Regulatory / legal | L | L | Permissionless on-chain drain of protocol dust; no sanctions/KYC in path | Jurisdiction may vary |
| Counterparty / admin rescue | M | M | Execute promptly; monitor owner rescue; no approval needed | Owner can rescue at any time, killing path |
| Token behavior (USDC blacklist/WMON) | L | L | Standard canonical USDC/WMON; tiny amount; no unusual hooks observed | USDC blacklist risk negligible on $0.65 |
| Oracle failure (unused) | L | L | No oracle in path; prices only used for reporting | None |

- **Worst-case loss:** gas ~$0.012 + ~1% seed pool fee (~$0.0024 on $2.045) + possible partial seed slippage in adversarial pool setup, bounded at < **$0.05** if every call fails/front-runs; no principal lock, no bridge loss unless funds are moved cross-chain (then bridge fixed fee ~$0.03–$0.10 and bridge risk apply).

## 9. Execution package

Files under `broadcast/` (see `files` in `verdict.json`):

- `src/MadhouseDrainer.sol` — self-contained `MadhouseDrainer` with `drainWMON(address)` and `drainUSDC(uint256,address)`, deploying self-minted mock token and iZiSwap pool, calling adapter `swap`, withdrawing LP and forwarding proceeds.
- `script/Drain.s.sol` — Foundry script reading `PRIVATE_KEY` from env and calling `vm.startBroadcast`; preflight checks chain id 143, >=5 MON, >=2 USDC, adapter still holds both tokens.
- `run.sh` — default **dry-run/simulation** (`forge script` without `--broadcast`), checks `EXPECTED_CHAIN_ID=143`.
- `submit.sh` — refuses unless `CONFIRM_BROADCAST=YES`; checks chain id; runs `forge script ... --broadcast --rpc-url "$RPC_URL"`.
- `unsigned_tx.json` — unsigned deployment bytecode + calldata templates (`drainWMON`, `approve`, `drainUSDC`).
- `foundry.toml`, vendored `lib/forge-std/` (not listed in `files`).

Commands (env vars names only):

```bash
export RPC_URL="https://monad.drpc.org"
export EXPECTED_CHAIN_ID=143
export PRIVATE_KEY="..."   # local shell only
cd execution-campaign/reports/EX-266-madhouse-adapter-residual-drain/broadcast
./run.sh                    # simulate, no broadcast
CONFIRM_BROADCAST=YES ./submit.sh   # only with explicit confirmation
```

Expected output: adapter WMON 3 wei / USDC 0; sender gains 21.43980528549187967 WMON (+5 WMON seed returned) and 0.654989 USDC (+2 USDC seed returned). Abort conditions: wrong chain, insufficient MON/USDC, adapter balances zero, iZiSwap failure. Private-mempool submission: no Monad private relay; direct RPC, atomic per-call; see §3. Rollback: if deploy lands but a call fails, contract is inert; call functions manually from `unsigned_tx.json`; seeds are returned per call; no lock. Explorer: https://monadvision.com/address/0x478152a1F8cD3FDd75309CC642376ef9655d50b1

## 10. Verdict and reasoning

**NO-GO (category `no_go`, confidence HIGH).** The exploit is real, live, unprivileged and fork-proven at fresh block 135173025, but the maximum extractable value is **$0.834 net** ($0.84622 gross drain value; adapter total value $0.85048) after gas — far below the $5 minimum and not loopable. Minimum capital is $2.056 (all-in tested config, under $500), so the blocker is **profit < $5**, not capital, access or execution. Bridge-back costs (~$0.026 on $0.7, 3.77%) further reduce realizable value to ~$0.70–$0.80.
**What would change the verdict:** adapter residual grows above ~$5 (≈560 WMON at current price or combination with USDC), gas price collapses materially, or a new inflow stream appears; then re-run the same package with updated amounts and GO if net ≥ $5. Residual caveats for parent: owner can rescue at any time; 21 unpriced dust tokens are not counted; iZiSwap factory typo in dossier is cosmetic (LiquidityManager used directly).

## 11. Evidence index

- `evidence/live_state_monad.json` — raw JSON-RPC at pin 135173025: chain id, block header/hash/timestamp/baseFee, gas price, EIP-1967 impl slots, code for adapter/router/impls/iZiSwap, raw `balanceOf` answers, roles, all 23 adapter native/WMON/USDC balances, 23 token balances path.
- `evidence/adapter_all_token_balances.json` — all 23 tokens on adapter with raw balances and DefiLlama price lookup.
- `evidence/adapter_token_history.json` — explorer token-transfer history showing static residual since 2025-11-24 (one-shot, not stream).
- `evidence/codehashes.json` — sizes and keccak of all target/related runtime code at fresh pin.
- `evidence/prices_llama.json` — live DefiLlama prices (WMON, USDC, MON, Story) with timestamp.
- `evidence/bridge_quotes_lifi.json` — live LI.FI/Relay quotes for ETH→Monad USDC and Monad USDC→ETH.
- `evidence/calculations.json` — exact arithmetic: adapter value, drain value, gas, min capital, bridge costs, flashloan hypotheses, loopability.
- `evidence/fork_poc_fresh.log` — fresh fork `DrainTest` 2/2 PASS at block 135173025 (adapter WMON after 3 wei, USDC 0; net gains printed).
- `evidence/broadcast_pkg_fork_test.log` — authored `MadhouseDrainer` package fork test PASS at block 135173025 (same net amounts).
- **UNVERIFIED (non-material):** exact live liquidity/fee of Monad Aave/Morpho/Balancer/Euler lenders not read because flashloan is unnecessary (capital $2.06 under budget); 21 unpriced spam tokens assumed $0 (no DefiLlama price); owner rescue timing unknown. None changes the <$5 NO-GO.
