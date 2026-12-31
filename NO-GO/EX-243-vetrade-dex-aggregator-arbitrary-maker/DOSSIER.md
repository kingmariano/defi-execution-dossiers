# VeTrade DEX Aggregator — unauthenticated maker allowance drain (`0x07c1f9ed`) + `actionType=2` native balance sweep

**Protocol:** VeTrade DEX Aggregator (VeChain)  
**Chain:** VeChainThor mainnet, chainId `100009`  
**Primary contract:** VeAggregate2 proxy `0xD747AA9bA03Dd778F1452E45d0FbE3A682b644Cd` (VeChainStats label: `VeTrade Swap Aggregator V2`)  
**Implementation:** `0x1dd94C27177EBc829607F737648C9708104519a0` via EIP-1967 slot `0x360894a13ba1a3210667c828492db98dca3e2076cc3735a920a3ca505d382bbc` (unverified; Heimdall decompile in `work/vetrade-dex-aggregator/evidence/heimdall_1dd94C_decompiled.sol`)  
**Other relevant addresses:** EIP-1967 proxy `0x036F14dA4Caab7De1b55548ABAcFa162a231dFb7` (legacy aggregator, fee recipient, holds native VET); `0x45429a2255e7248e57fce99e7239aed3f84b7a53` = VVET (Veiled VET, 18 decimals); `0x5ef79995fe8a89e0812330e4378eb2660cede699` = B3TR (18 decimals); `0xf9b02b47694fd635a413f16dc7b38af06cc16fe5` = BVET (Better VET, 18 decimals).

## Summary

Selector `0x07c1f9ed` — signature `execute((uint8,address,address[],uint256,uint256)[],address,address,uint256,address,address,uint256)` — is a public swap entrypoint on VeAggregate2. It takes a `maker` address from calldata, pulls `tokenFrom` from `maker` with `transferFrom(maker, address(this), amountFrom)`, executes caller-supplied instructions, and sends output to a caller-supplied `recipient` — **without binding `maker` to `msg.sender` or to any signed intent**. Any external caller can therefore name any holder that has approved `0xD747` as `maker` and name themselves as `recipient`, spending the victim's standing allowance and receiving the swap output.

A second unauthenticated path in the same entrypoint: instruction `actionType=2` with path `[address(0), outputToken]` wraps the entire native VET balance of the aggregator itself (`address(this).balance`) into the output token and pays it to the caller-supplied `recipient`. There is no caller check and no accounting that excludes pre-existing contract VET; a caller can drain any native VET held by `0xD747` with a single call.

Both bugs are in the deployed implementation behind the active VeTrade aggregator proxy `0xD747`. Neither requires a private key, a signature from the victim, a flash loan, or admin rights; only gas is needed.

## Finding 1 (primary): arbitrary `maker` + arbitrary `recipient` spends victim approvals

### Code path

Decompiled implementation `0x1dd94C...` (selector `0x07c1f9ed`, ABI argument layout aligned to the 7 tuple fields) shows:
- Dynamic `Instruction[]` decoded from calldata; no `maker == msg.sender` check on this selector (unlike sibling 8-arg selectors `0x08cace65` / `0x1841129c`, which do contain caller checks).
- `tokenFrom.transferFrom(maker, address(this), amountFrom)` is executed using the calldata `maker` address.
- Output is transferred to the calldata `recipient` address.
- The transaction example below confirms the deployed code behaves this way: its real `origin`/`msg.sender` (`0xf077...`) is not the `maker` (`0xfb2773...`/`0x85e2bb...`), yet the transaction succeeded.

This is the aggregator approval-scope failure class (`AGG-01` / `U-03` / `INV-AGG-01`): the router consumes an approval without authenticating the payer-controlled caller or verifying any signature binding `maker`, token, amount, recipient and instruction to the maker's intent.

### On-chain proof (historical state, read-only simulation)

Real transaction used as calldata template:
- `0xd82dba6765f44c52cb4fc334352921ffd2b02db1f939460d6a37dd81ae508374`, block `26783799`.
- `0x07c1f9ed` args: `maker = 0x85e2bb6cfde7524fb275ca2b10b0af8cc1cd2a3e`, `tokenFrom = VVET`, `amountFrom = 303929920582677166631`, `recipient = 0xf535ce5c25232703c878c58eff504a8183c3d17b`, `tokenTo = B3TR`, instruction `actionType=1`, router `0xf9a1bc92e0eeee598b9fdb45397107b1f05f6cc1`, path `[VVET, B3TR]`.

Read-only re-simulation at parent block `26783798` via `POST https://mainnet.vechain.org/accounts/*?revision=26783798`, with `caller = 0x2222222222222222222222222222222222222222` (attacker) and the same calldata except `recipient = 0x2222...`:
- **No revert** (`reverted=false`, 12 events).
- Pre-state from RPC: maker VVET balance `30,071.051009877520052034 VVET`; maker allowance to `0xD747` = `303.929920582677166631 VVET`.
- Event: VVET `Transfer(maker 0x85e2bb..., 0xD747, 303929920582677166631)` — victim's entire allowance consumed.
- Event: VVET moved from `0xD747` to pool `0xc6de...` and B3TR moved pool → `0xD747` = `580.904703587251937766 B3TR`.
- Events: B3TR `Transfer(0xD747, 0x036F feeRecipient, 2.323618814349007751)` and B3TR `Transfer(0xD747, attacker 0x2222..., 578.581084772902930015)`.
- Attacker receives **578.581084772902930015 B3TR** at zero capital cost and zero victim signature; victim loses **303.929920582677166631 VVET**. At reference prices (DefiLlama: B3TR $0.002268, VVET $0.004244 on 2026-12-28) attacker output ≈ **$1.3123** and victim loss ≈ **$1.2900**; the historical example is small but the path is parameterized by any amount and any approved token, so the extraction ceiling is every approved balance of every user of `0xD747`.

Reproduction evidence: `work/vetrade-dex-aggregator/evidence/vt_d82d_redirect_sim.json` (full calldata, pre-state, event list) and `d747_07c1f9ed_calls.json`.

### Why current-state allowances still matter

Two Approval-log scans against spender `0xD747` found 26 distinct live allowances across 25 + 1 pairs at scan time (25 in initial scan, 1 additional VVET allowance for `0xed896c...`); all checked holders had zero token balance at scan time, so no live victim balance is currently available for those specific pairs. Example direct check at block `26788592`: allowance `0xed896c...` → `0xD747` = `258367645391280377983 VVET`, holder balance = `0`. Any user with both balance and a standing allowance to `0xD747` is immediately drainable; historical block `26783798` proves a real holder had both.

## Finding 2 (secondary/current-state): `actionType=2` instruction spends the aggregator's own native VET balance

The same selector accepts an instruction with `actionType=2` and path `[address(0), BVET]`. In a real historical transaction:
- `0x14140cb9a5d13893eb92e5c5dee3a5228b272a00a96869b5f1fb1d1155757e0f`, block `26783926` (maker `0xfb2773...`, 1 BVET input): the aggregator emitted a BVET `Deposit` of `2.11 VET` (`0x1d4839d21c130000`) from its own balance and paid the recipient `3.095... BVET`, showing `actionType=2` wraps `address(this).balance` rather than an input amount.

Current-state read-only simulation at block `26788386` (`vt_wrap2_current_sim.json`):
- Calldata: `execute([(2, BVET, [0x0, BVET], 0, 0)], maker=0x0, tokenFrom=0x0, amountFrom=0, recipient=0x2222..., tokenTo=BVET, amountOutMin=0)` from caller `0x2222...`.
- Result: **no revert**, `0xD747` highly-liquid native balance `40,000,000,000,000,000 wei` = 0.04 VET wrapped into `40,000,000,000,000,000 BVET` at the aggregator; fee `160,000,000,000,000 BVET` to `0x036F`; `39,840,000,000,000,000 BVET` (≈ $0.000169 at reference price) transferred to attacker `0x2222...`.
- `0xD747` still held 0.04 VET at block `26788592` (native balance check in `core_balances_latest.json`). Any native VET residue is claimable by any caller. This is a current-state unprivileged extraction of the contract balance, separate in root cause from the approval drain (unvalidated contract-balance usage in `actionType=2`).

## Economics and preconditions

- **Finding 1:** capital = 0 (gas only); no flash loan; no victim signature; no admin. Precondition = victim has a nonzero ERC-20 balance and a nonzero allowance to `0xD747`. Once satisfied, attacker chooses `recipient = attacker`, any input/output token and route; attacker captures the entire net swap output while victim loses the approved input. Historical proof: +578.581084772902930015 B3TR (≈ $1.3123 at reference price; gas on VeChain is small VTHO). Current-state approval pairs scanned had zero holder balances, so the demonstrated current live extraction is Finding 2 (0.04 VET ≈ $0.00017 gross before gas); the historical block proves Finding 1 is real and fully parameterized.
- **Finding 2:** capital = 0; permissionless single call; drains the aggregator's native VET balance at time of call (currently 0.04 VET; 2.11 VET was spent from the same contract in real tx `0x14140cb9...`; legacy aggregator `0x036F` holds ~2,245 VET at block `26788434`, though old implementation `0x6aE6` did not show an equivalent `0x07c1f9ed` selector/actionType path in decompilation and was not included in this proof).

## Risks / limitations / non-findings

- `0x1dd94C...` is unverified on VechainStats; the decompile is consistent with all decoded calldata/events and with two independent read-only simulations. No source equivalence claim is made beyond the active EIP-1967 slot lookup.
- The verified wrapper `VeAggregatePublic` at `0x7c755ec0165fcd926cc6fab10e7bb16a72e9f34a` (`VeAggregatePublic.sol`) passes `maker = address(0)` and returns output to the `maker` argument; it does not mitigate direct calls to `0xD747` with selector `0x07c1f9ed`.
- The arbitrary-call/callback classes `AGG-02`/`AGG-03` were not proven exploitable; no claim here.
- `0x036F` (legacy aggregator) and `0x1575ec3c...` hold native VET (values in address file); their implementations were not shown to have the same arbitrary-maker/wrap path in this pass.
- All proofs are read-only simulations (no transaction broadcasts, no key handling, no fund movement).

## Reproduction

```bash
# Files in work/vetrade-dex-aggregator/evidence:
#   vt_d82d_redirect_sim.json      historical 0x07c1f9ed recipient-redirect simulation block 26783798
#   vt_wrap2_current_sim.json      current-state actionType=2 native-balance wrap simulation block 26788386
#   vt_14140cb9_receipt.json       real tx receipt showing 2.11 VET wrapped by aggregator
#   d747_07c1f9ed_calls.json       decoded 0x07c1f9ed calls (5 recent txs)
#   heimdall_1dd94C_decompiled.sol unverified implementation decompile
#   proxy_impls.json               EIP-1967 proxy->implementation map (25 proxies)
#   address_discovery_summary.json 909 deployer-created contracts, clusters, value holders
```

The simulations were executed with VeChainThor REST:
`POST https://mainnet.vechain.org/accounts/*?revision=<block>` with a JSON body of `clauses` (to, value, data), `gas`, `gasPrice:"0"`, and `caller`; responses contain `reverted`, `vmError`, `events`, and `transfers`. No broadcast endpoint was used.
