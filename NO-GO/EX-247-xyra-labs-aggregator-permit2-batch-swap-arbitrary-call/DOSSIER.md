# Xyra Labs Aggregator (KanaDiamond) — stale Permit2 swap facet lets anyone spend standing user approvals

- **Target:** `xyra-labs-aggregator` (Xyra Labs Aggregator; Kana Labs AMM DEX Aggregator; parent `xyra-labs` / `kana-labs`; queue rank 1637; wave 33 agent 20)
- **Track / category:** `aggregators` / `DEX Aggregator`
- **Chain:** Polygon (chain id 137), **live at latest verified block 99,807,853 (2026-12-28)**
- **Contract:** KanaDiamond `0xA1BB807fF6701f4e1b404Eb35Da55d8E9f3fb25c` (same deterministic address on Ethereum, Arbitrum, Polygon, Avalanche, Base, BSC; 4152-byte runtime, keccak `0xb0510167de9b607168264487e958c60421b51dda4187ddbebec1e235c5a9b040`)
- **Vulnerable entrypoint:** selector **`0xf5d29362`** → facet **`0x3bddfe817B98c35c26376DCB1c1E3517B9E955cf`** (7808-byte runtime, keccak `0xb0efb7108b87f6f3eafdff420c8290da599be1b2bb2de4c2a94385bea3a5ffbe`), added at Polygon block 73,767,999 (2025-07-09) and still mapped in `KanaDiamond.facets()` at the latest block.
- **Verdict:** **EXTRACTABLE / HIGH** — unprivileged arbitrary external call from the diamond context; 129 transfers from 114 victims already drained in one Polygon transaction on 2026-12-20.

## 1. Bug

KanaDiamond is an EIP-2535 diamond router for Kana/Xyra's aggregator and bridge facets. Commands are routed by selector to facet implementations via `delegatecall`, so facet code runs with the diamond's address, storage, balances and **all token allowances users granted to the diamond**.

The `0xf5d29362` facet (`0x3bddfe81…`) is the Permit2-enabled single-permit batch-swap variant of the Kana swap facet. Its bytecode:

1. Calls Permit2 (`0x000000000022D473030F116dDEE9F6B43aC78BA3`) `permit(...)` (`0x2b67b570`) for the caller-supplied PermitSingle/signature (this only authorises the **caller's own** 1-unit WMATIC/whatever to the diamond; irrelevant to victims).
2. Loops over a caller-supplied `LibSwap.SwapData[]` and calls `LibSwap.swap(transactionId, swapData[i])`.
3. Critically, unlike the fixed facets (`swapTokensGeneric` selector `0xf20a2c0f` on facets `0xb966…`/`0x2e…`, and the newer Permit2 batch facet selector `0xc54308f4` on facet `0x104a…`), the old `0x3bdd…` facet **never performs the `LibAllowList` check**. Its bytecode does **not** contain the storage namespace `bccbf0a9…` (`keccak256("com.kana.library.allow.list")` = `0xbcebf0a9ab66af8ebd1c7c5806111adc185225ddfcbffe27e46ed5ac66b89048`) nor the `ContractCallNotAllowed()` error selector `0x94539804`. Those markers are present in every fixed swap facet. `_executeSwaps` at bytecode `0x095f` simply loops and calls `LibSwap.swap` at `0x09e1`.

`LibSwap.swap` only checks:
- `callTo` has code (`InvalidContract`, `0x6eefed20`),
- `fromAmount != 0` (`NoSwapFromZeroBalance`, `0xe46e079c`),
- diamond's current balance of `sendingAssetId` >= `fromAmount` (`InsufficientBalance`, `0xcf479181`),
- then performs `callTo.call(callData)`.

With `callTo = tokenAddress`, `approveTo = any address` (the facet even calls `maxApproveERC20` for it), `fromAmount = 1` (diamond holds dust), `requiresDeposit = false`, and `callData = transferFrom(victim, attacker, amount)`, the call resolves to **`token.transferFrom(victim, attacker, amount)` executed by the diamond** — spending the victim's existing approval to the diamond. No victim signature is required. The original Permit2 permit in the calldata is signed by the attacker and only covers attacker funds.

The same old facet also implemented `0xc54308f4` (Permit2 batch variant) and `PERMIT2()`; the owner later replaced `0xc54308f4` with the fixed facet `0x104a1240…` (block 73,945,268) and moved Permit2 view selectors, but **left `0xf5d29362` mapped to the old unguarded `0x3bdd…` facet**.

### Existing unprivileged exploit (on-chain proof)

- **Tx:** `0x12c38f19bdb005a2cde736e64fb091806cd5940286692c4c1f8850344413dfdc`
- **Block:** Polygon `99,378,015` — `2026-12-20 13:15:47 UTC`
- **Attacker:** `0xC084E9dB6D3cdbB76ed13fae4b7588E09ec747a0` (EIP-7702-delegated EOA, delegation target `0x63c0c19a282a1b52b07dd5a65b58948a07dae32b`)
- **Calldata:** selector `0xf5d29362`, 54,052 bytes. Contains 128 attacker-crafted `SwapData` entries; each entry uses `callTo` = token (WPOL / USDC.e / USDT / other), `approveTo` = WETH, `sendingAssetId = receivingAssetId = token`, `fromAmount = 1`, `requiresDeposit = false`, and `callData = transferFrom(victim, attacker, amount)`.
- **Result:** status success, gasUsed 5,062,267, **129 ERC20 `Transfer` logs to the attacker from 114 unique victim addresses** (including the Kana deployer/owner wallet `0x01E6…` which lost 791,651 USDC.e units; its remaining allowance to the diamond after the tx was 208,349 units from a 1,000,000-unit approval). 16 tokens affected. 128 `AssetSwapped` events emitted from the diamond. No victim approval/signature transaction occurred in that block; the victims' only action was a prior standing approval to the diamond.
- **Estimated extracted value (DefiLlama historical prices at block timestamp 1,797,772,547):** ~**$180.99 USD** priced (≈$154.8 stablecoins: 86.715 USDC.e, 44.959 USDT0, 10.726 USDC-4318, 7.762 USDT, 0.692 USDC native, 0.453 DAI; plus 0.019099 WETH ≈ $29.89, 3.56 BUSD unpriced, 0.0849 UNI, 0.4135 STG, 0.00106 AAVE, minor dust). Gas paid: `5,062,267 × 280 gwei = 1.4174 POL ≈ $0.085`. **Net positive ~$188.8.**
- **Victim balance movement:** e.g. victim `0xbdcbae4c…` lost 11,152,910,857,257 wei WPOL; `0xc1e6615d…` lost 0.191245 WPOL; `0x1119a6bf…` lost 1.000000 USDC.e; many others lost full balances/full allowances. All transfers went directly from victims to the attacker address.
- **Root cause is systemic (old unguarded facet code):** The active facets on Base (`0x18227e6a…` Wormhole and `0x81d2c190…` Stargate) and Arbitrum/Polygon (`0x30e37594…` / `0x63166ab9…`, selectors `0x3409a624` / `0x4fe5b07e`) also lack the allowlist namespace/error marker and run the same `LibSwap` pattern; the periphery `Executor` `0x26b5810f…` also executes caller-supplied `SwapData[]` in `_executeSwaps` without a `LibAllowList` check (only blocking `callTo == erc20Proxy`) and is permissionless. Those additional surfaces are flagged for immediate remediation and were not needed for the proven exploit. `Executor` additionally shows no common-token balances at pin; Receiver contracts hold small stranded balances (StargateReceiver `0xd1eff191…` on Arbitrum holds 76.3871 USDC + 0.0445 ARB + 0.0093 ETH; owner-only `pullToken`, public `swapAndCompleteBridgeTokens` uses `allowance(msg.sender, receiver)`).

### Additional live facet context

- `0x3bddfe81…` is **Polygon only**; no analogous `f5d29362` selector exists on Ethereum, Arbitrum, Avalanche, Base, or BSC. The fixed `c54308f4` facet `0x104a…` exists on Ethereum/Arbitrum/Polygon/Base/BSC and carries the allowlist check.
- The diamond remains owned by `0x01E6c37a730be3557CFF6079f59c6Fcf9274b3ba` (a bare EOA on all six chains; no multisig/timelock). An owner action (remove `0xf5d29362` selector / call `diamondCut` remove) is required to close the live vulnerability.

## 2. Path

```
attacker EOA (or any contract)
  └─ call KanaDiamond 0xA1BB807fF6701f4e1b404Eb35Da55d8E9f3fb25c with selector 0xf5d29362
       └─ EIP-2535 fallback -> delegatecall facet 0x3bddfe817B98c35c26376DCB1c1E3517B9E955cf
            ├─ Permit2.permit(attacker, PermitSingle[WMATIC,1,max,max,Diamond,max], attacker_sig) [only attacker funds]
            └─ _depositAndSwap / LibSwap.swap for each SwapData (NO allowlist check)
                 ├─ callTo = token (e.g. 0x2791... USDC.e)          [code.length check passes]
                 ├─ fromAmount = 1; diamond token balance >= 1       [dust, or attacker sends 1 wei]
                 ├─ requiresDeposit = false                          [no pull from attacker]
                 ├─ callData = token.transferFrom(victim, attacker, amount)
                 └─ token.transferFrom(victim, attacker, amount)     [msg.sender = Diamond; spends victim allowance[victim][Diamond]]
```

## 3. State before / after (exploit tx at block 99,378,015)

| State | Before (block 99,378,014) | After (inside block 99,378,015) |
|---|---|---|
| Attacker token balances | ~0 for most touched tokens | +129 transfers from 114 victim EOAs across 16 tokens (~$181) |
| Victim standing allowances to Diamond | users' approvals from prior aggregator usage (e.g., owner 1,000,000 USDC.e approved) | spend down / unchanged residual (owner remaining 208,349 after 791,651 spent) |
| Diamond state / facets | `f5d29362` → `0x3bdd…` since block 73,767,999 | unchanged; selector still mapped at block 99,807,853 |
| Permit2 nonce | attacker nonce 0 unused | attacker nonce 0 consumed (permit for 1 WMATIC to diamond) |
| Diamond token balances | dust only (WPOL 1.46e-6 etc.) | unchanged/negligible (arbitrary call only transferFrom victim→attacker; `maxApproveERC20` increases diamond allowance to `approveTo` WETH) |

## 4. Economics

- Gross extracted: ~$180.99 priced at block prices (≈$154.8 stables + 0.019099 WETH ≈$29.89 + minor tokens; BUSD/IRON unpriced ~$3.6+).
- Gas paid by attacker: `5,062,267 × 280,000,000,000 wei = 1.41743476 POL` ≈ **$0.085**.
- Net: **≈ $188.8** (positive; no flash loan, capital lockup, slippage, or victim signature required; the attacker only needed to hold or receive 1 wei of tokens whose diamond balance is >=1, or use `requiresDeposit=true` and deposit 1 wei from own wallet).
- Scalability: the attack loops over arbitrary addresses/tokens in one tx; any user with a standing approval to the diamond (the normal UX for a DEX aggregator) can be drained. The example drained only the balances available in that tx; further sweeps of any remaining approvals are permissionless while selector `0xf5d29362` stays mapped.
- Attacker could also target native/other tokens via `transferFrom`; no pricing/oracle gate exists.

## 5. PoC / reproduction

- **Harness:** `waves/wave_33/work/xyra-labs-aggregator/poc/test/Exploit.t.sol` (`ExploitReplayTest.test_replay_historical_drain`)
- **Pinned block:** Polygon `99,378,014` (fork state immediately before exploit tx at `99,378,015`); archive RPC `https://polygon-mainnet.infura.io/v3/$INFURA_API_KEY`.
- **Reproduce:**
  ```bash
  cd research/campaigns/remaining-defi-categories/waves/wave_33/work/xyra-labs-aggregator/poc
  POLYGON_ARCHIVE_RPC="https://polygon-mainnet.infura.io/v3/$INFURA_API_KEY" \
    forge test --match-test test_replay_historical_drain -vv
  ```
  The test forks Polygon at block 99,378,014, loads the exact exploit calldata (`poc/evidence/exploit_calldata.hex`), pranks `0xC084E9dB…`, calls the diamond, and asserts attacker WMATIC/USDC.e/USDT balances increase and victim USDC.e decreases.
- **Result:** CI GitHub Actions run `52194655931` (`ci/ci_heavy.sh --wave 33 --slug xyra-labs-aggregator --job poc`), **1 passed, 0 failed**; forge 1.11.0, solc 0.8.20; log `waves/wave_33/work/xyra-labs-aggregator/ci-artifacts/run-52194655931/audit-ci-w33-xyra-labs-aggregator-poc/ci-output/poc_replay.log`; local run also passed (68.42s).
- **Raw evidence:** `waves/wave_33/work/xyra-labs-aggregator/evidence/{exploit_summary.json,exploit_transfers.json,facet_codes/…,lineage_clusters.json,facets_*.txt}`; exploit receipt `poc/evidence/exploit_receipt.json`.

## 6. Risks / required fix

1. **Immediate:** owner `0x01E6…` must `diamondCut` remove selector `0xf5d29362` from `KanaDiamond` (and review/remove the other active no-allowlist facets: Base Wormhole `0x18227e6a…`, Base Stargate `0x81d2c190…`, Arbitrum/Polygon `0x30e37594…`/`0x63166ab9…` selectors `0x3409a624`/`0x4fe5b07e`; and restrict/fix permissionless periphery `Executor` `0x26b5810f…` + Receiver paths). Users should revoke approvals to KanaDiamond `0xA1BB…` on all six chains.
2. **Root cause:** the allowlist was moved to SwapperV2/fixed facets but the old facet contract `0x3bdd…` was left mapped for one selector. Every public swap entrypoint must enforce the allowlist (contract + selector, or at least contract) in the same call path that calls `LibSwap.swap`; legacy facet selectors must be explicitly removed, not just superseded for other selectors. Prefer a per-selector allowlist and disallow arbitrary `callTo`/`callData`; consider checking `callTarget` against canonical DEX contracts and requiring `approveTo` to be an allowed spender.
3. **Admin:** diamond owner is a single EOA with no timelock/multisig; compromise can upgrade/add arbitrary facets. Move ownership to a timelocked multisig.

## 7. Discovery / lineage (summary)

- DefiLlama `xyra-labs-aggregator` row (chains Arbitrum/Polygon/Avalanche, `deadUrl: true`, parent `kana-labs`, module `dummy.js`, no address).
- Full discovery: docs.kanalabs.io (AMM DEX Aggregator, Web3 Aggregator SDK, token lists, SDK), `@kanalabs/aggregator` npm 0.7.15/0.7.14-beta.14 (`KANA_DIAMOND_ADDRESS` in public `kana-swap-api-examples` = `0xA1BB…`), GitHub `kanalabs` org, and on-chain CREATE2 + `getcontractcreation` on Ethereum/Arbitrum/Polygon/Avalanche/Base/BSC.
- **Lineage:** deployer `0x01E6c37a730be3557CFF6079f59c6Fcf9274b3ba`; factory `0x4e59b44847b379588920ca78fbf26c0b4956c` (Arachnid deterministic deployment); 194 creations enumerated across Ethereum/Arbitrum/Polygon (Ethereum 34, Arbitrum 68, Polygon 92), **143 unique runtime code-hash clusters**; KanaDiamond is the same 4152-byte `0xb051…` runtime at `0xA1BB…` on all 6 chains; other families include obsolete/fixed facets, `ERC20Proxy` (`0x277bb565…`), `Executor` (`0x26b5810f…`), `StargateReceiver`/`WormholeReceiver` (`0xd1eff191…`/`0x523c754b…`), and Xyra test/token contracts (`MOFT`, `OFT Test Token`). Full machine-readable lineage in `addresses/xyra-labs-aggregator.json` and `evidence/lineage_clusters.json`.

## 8. Skills applied

- `nemesis-auditor` (iterative Feynman↔State): Pass 1 questioned why `f5d29362` selector is still bound to the old facet; State pass mapped selector→facet→Diamond storage/allowances and found the missing coupled check (no allowlist); Pass 3 re-interrogation confirmed the old facet lacks the allowlist namespace while the superseding `104a`/`2EED` facets have it, and confirmed the exploit tx matches this exact path; converged.
- `state-inconsistency-auditor`: coupled pair is `Diamond selector table ↔ facet allowlist enforcement` plus `user ERC20 allowance[victim][Diamond] ↔ diamond balance/swap call`; migrating `0xc54308f4` to fixed `0x104a` while leaving `0xf5d29362` unguarded is the desync; verified via exploit tx/fork replay.
- `feynman-auditor`: final critical review challenged whether the transaction was an authorized rescue/sweep (attacker is a fresh EIP-7702 EOA; victims include the protocol owner; no user signatures/approvals in tx; all transfers go to attacker) and whether the selector remains live (latest `facetAddress(0xf5d29362)=0x3bdd…`), and kept the finding as true positive; also noted the static absence of allowlist markers in four additional active facets and `Executor` as unverified secondary surfaces.
