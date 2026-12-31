# Pennysia — `executeSwap` SYNC route trusts attacker-chosen `spendAs`/`venue`/`callData`, draining standing token approvals via fake-token `balanceOf` deception

- **Protocol:** Pennysia (`pennysia`, queue rank 1564, DEX Aggregator / `aggregators`)
- **Chain:** Ethereum mainnet (chain ID 1)
- **Primary contract:** `PennysiaSettlement` — `0x3Aad97E5a91b8e43b7Dc830aCEb004307678795E` (18,818 bytes, runtime keccak `0xfdfa6d9caa67893b522eb6ae94bb708ca63be742d565d11fd597e94eba9b130d`; verified source Solidity 0.8.36 viaIR optimizer 1000000 evmVersion prague; direct CREATE by EOA `0xda70ec0779ab1904b7eb6c32f308b1a1c163fcb8` at block 25766741)
- **Owner:** Safe v1.4.1 proxy `0xF2DBC9404e7e4dA11c3BaAAb876a77526e648E91`, threshold 3/3 (owners `0x55e5C86512046A7B10F1baFBB3C41343b3E0Ff9F`, `0xde27198Fb1b7E232ff062956d42Cd77a0Acd6038`, `0xd5453291671e4080b435bF71377Fa65865BA2288`); singleton `0x41675c099f32341bf84bfc5382af534df5c7461a`; created by Safe proxy factory `0x4e1dcf7ad4e460cfd30791ccc4f9c8a4f820ec67` at block 25649361.
- **Roles at pin block 26724718:** `feeRecipient=0x94675E72b654D6e4eE4Cc7313086a064F81bcE26`, `sodaxHubWallet=0x6104a46Aa05Ad8054441043Fc2e1123F91e59651`, `sodaxCancelOperator=0xD58EeE5F7554042Cd0AE184beDd714726a8E6F9C`; `swapEnabled=false`, `sodaxOpenEnabled=false`.
- **Verdict:** **EXTRACTABLE — HIGH** (deployed-code-confirmed unprivileged arbitrary-call/allowance-spend drain; historical exploit executed on mainnet at block 26399314; contract currently disabled by owner kill switch)
- **PoC / evidence:** `waves/wave_32/work/pennysia/evidence/exploit_tx.json`, `exploit_receipt.json`, `exploit_trace.json`, `exploit_settlement_calldata.txt`, `exploit_sync_calldata.txt`, plus verified sources under `evidence/src/`
- **No EX number assigned** (parent assigns campaign EX IDs from EX-01)

## 1. Deployment and discovery summary

DefiLlama lists Pennysia only on Ethereum with `module: dummy.js`, `tvl: 0`, audit link `Pennysia/settlement` (404 / GitHub repo not found). Full discovery found exactly one protocol contract, `PennysiaSettlement` `0x3Aad...`, deployed directly by EOA `0xda70ec...` (6 txs, 1 creation, `contractFactory` empty). No other chains, factories, clones or legacy routers exist. The owner Safe, feeRecipient, SODAX hub wallet and cancel operator are the only related addresses. Full lineage and evidence are in `addresses/pennysia.json` and `waves/wave_32/work/pennysia/evidence/`.

## 2. Root cause

`PennysiaSettlement.executeSwap` accepts a caller-supplied `Route[]` and, for `kind == 0` (SYNC), self-calls `executeSyncAttempt` (`Settlement.sol` lines 66-86; `SettlementSync.sol` lines 16-75). The SYNC attempt takes four attacker-controlled route fields with no canonical binding:

```solidity
struct Route {
    uint8 kind;              // 0 = SYNC
    address spendAs;         // caller-chosen token whose balanceOf is trusted
    uint256 quotedReturn;    // caller-chosen, used by surplus-fee math
    uint256 value;           // native value forwarded
    address venue;           // caller-chosen external call target
    address allowanceTarget; // caller-chosen spender approved for spendAs
    uint8 approvalMode;      // 0 = direct max approval
    bytes callData;          // caller-chosen calldata sent to venue
}
```

In `executeSyncAttempt`:

1. `spendBefore = TokenLib.balanceOfStrict(spendAs)` reads `balanceOf(Settlement)` from the caller-provided token (line 53).
2. `venue.call{value: venueValue}(step.callData)` (line 54) makes an arbitrary external call with arbitrary calldata. In the exploit `venue` is the real USDC/wstETH/YUNO token and `callData` is `transferFrom(victim, Settlement, amountIn)`.
3. `spendAfter = TokenLib.balanceOfStrict(spendAs)`, and `actualSpent = spendBefore - spendAfter`; only `actualSpent != 0 && actualSpent <= amountIn` is checked (lines 58-60). A malicious `spendAs` token can return arbitrary values for `balanceOf`, so this check is satisfied by `actualSpent = 1` while the real token actually moved `amountIn` from the victim.
4. Buy-side output is measured only as `buyToken.balanceOf(Settlement)` delta vs the pre-swap snapshot `ctx.buyBefore` (lines 63-66), so the real victim tokens that arrived via the arbitrary venue call are credited as `netBuy`.
5. Surplus fee uses caller-controlled `step.quotedReturn`: `FeeLib.getSurplusFee(netBuy, quotedReturn)` returns 0 when `netBuy <= quotedReturn` (line 70; `FeeLib.sol` lines 12-18). Setting `quotedReturn = amountIn` zeroes the fee.
6. `TokenLib.settleBalances` transfers `netBuy` of `buyToken` to `ctx.caller` (attacker) and sweeps remaining balances to the fixed `feeRecipient` (lines 73-74; `TokenLib.sol` lines 120-143).

There is no check that `sellToken == spendAs`, that `spendAs` is a real/canonical token, that `venue`/`allowanceTarget` is a whitelisted DEX adapter, or that `callData` is a DEX swap rather than an ERC-20 `transferFrom`. Because users had granted the Settlement contract ERC-20 allowances (needed for the intended aggregator flow), the arbitrary venue call can spend any victim's allowance to the Settlement and credit the proceeds to the attacker.

## 3. Exploit path (historical tx, unprivileged)

Exploit tx: `0x2716c50e450272240f68f2827bcb4a336c2ac520951e0e530154566c295b732d`, block `26399314` (2026-11-12), status `1`, gasUsed `2,182,174`, attacker EOA `0x813a5ab666adeba907548235fbac087642878300`, attacker contract `0x96bb89e3f86312968ce11a1bd8d9d28f4891a17a`.

The attacker contract calls `executeSwap` four times, each time with:

- `sellToken` = a freshly-created malicious ERC-20 (e.g. `0xFDB04079Bf765c0070BBBcD8050B6d12D8ee3Eb7`), `buyToken` = victim token, `amountIn` = victim amount, `minTotalReturn = 1`, `deadline` future.
- One route: `kind=0` (SYNC), `spendAs=maliciousToken`, `quotedReturn=amountIn`, `value=0`, `venue=victimToken`, `allowanceTarget=0x0000000000000000000000000000000000000001`, `approvalMode=0`, `callData=victimToken.transferFrom(victim, Settlement, amountIn)`.
- The malicious token's `balanceOf(Settlement)` delegates to `victimToken.balanceOf(Settlement)`, returning `1` when the victim token balance is 0 and `0` after the victim's tokens arrive. Thus:
  - before venue call: `spendBefore = 1`;
  - venue call executes `transferFrom(victim, Settlement, amountIn)`, moving real victim tokens to Settlement;
  - after venue call: `spendAfter = 0` → `actualSpent = 1`, which passes `actualSpent != 0 && actualSpent <= amountIn`;
  - `buyAfter = amountIn`, `buyBefore = 0` → `netBuy = amountIn`; `surplusFee = 0` because `quotedReturn == netBuy`; `minTotalReturn = 1` passes;
  - `settleBalances` sends `amountIn` of the real buy token to attacker contract `0x96bb...`.

The trace confirms the exact sequence inside `executeSyncAttempt`: fake-token `balanceOf` returns `1` before `USDC.transferFrom(victim, Settlement, amount)`, returns `0` after, and the Settlement then calls `USDC.transfer(attacker, amount)`. The attacker contract forwards all proceeds to EOA `0x813a...`.

Four victims drained in the same tx:

| Victim | Token | Amount raw | Display |
|---|---|---:|---:|
| `0xf2ff84d45783bd64913903516fa44b419f266998` | USDC | `5,000,000,000` | 5,000.000000 |
| `0x61081de92ad52c786719537d84a4534a398bf76a` | USDC | `6,133,489` | 6.133489 |
| `0x56ebc608fd6b8f8cef2775a3ee0dddaec01a7000` | wstETH | `50,000,000,000,000,000` | 0.05 |
| `0x40a86e910ab2e709cb552f6f8a979bc90d669497` | YUNO | `101,000,000,000,000,000,000,000` | 101,000 |

Total: **5,006.133489 USDC + 0.05 wstETH + 101,000 YUNO** (~$5,131).

## 4. Before / after state

| State | Before exploit (block 26399313) | After exploit / at current pin block 26724718 |
|---|---|---|
| Settlement USDC/wstETH/YUNO balances | 0 | 0 (tokens forwarded to attacker) |
| Victim USDC balances (3 victims) | +5,006.133489 USDC | reduced by exact amounts above |
| Victim wstETH balance | +0.05 wstETH | reduced by 0.05 |
| Victim YUNO balance | +101,000 YUNO | reduced by 101,000 |
| Attacker contract/EOA balances | 0 | +5,006.133489 USDC + 0.05 wstETH + 101,000 YUNO |
| Victim allowances to Settlement | USDC/wstETH/YUNO approvals active | USDC and wstETH allowances revoked (0); YUNO victim retains max allowance but has 0 YUNO balance |
| Owner kill switch | `swapEnabled=true`; `sodaxOpenEnabled=true` | `swapEnabled=false` (event block 26400237, Safe tx `0x1fb145dc...`); `sodaxOpenEnabled=false` (block 26400266, tx `0xe78748...`) |

Current status at block `26724718`: both flags false; Settlement holds no USDC/wstETH/YUNO balances; all USDC/wstETH victim allowances are 0; the YUNO victim has `allowance = type(uint256).max` but `balanceOf = 0`. Any future re-enable or new deployment reopens the same path for any holder with an active allowance and balance.

## 5. Economics

The attacker spends only gas for one transaction (gasUsed 2,182,174 at 340,878,452 wei/gas ≈ 0.000744 ETH) and four ephemeral fake-token deployments (created inside the same tx; no value locked). No flash loan, collateral, signature, or victim interaction is required beyond an existing allowance. Net proceeds ≈ $5,131 at exploit time, so net positive after gas by orders of magnitude. Because the drain is direct `transferFrom` from any approved holder, it scales with total standing allowances to the Settlement contract.

## 6. Reproduction steps

1. Fetch and verify the deployed runtime and source: `eth_getCode` at `0x3Aad...` matches runtime keccak `0xfdfa6d9c...`; Etherscan source (`evidence/etherscan_source.json`) gives `PennysiaSettlement`, `SettlementSync`, `TokenLib`, `FeeLib`.
2. Fetch exploit tx `0x2716c50e...` at block 26399314; decode `executeSwap` calldata with signature `executeSwap((uint8,address,uint256,uint256,address,address,uint8,bytes)[],address,address,uint256,uint256,uint256)` — four routes, each kind 0, spendAs = malicious token, venue = victim token, `callData = transferFrom(victim, Settlement, amount)`.
3. Replay against an archive fork at block 26399313 with victim allowances restored (or use the historical tx trace `evidence/exploit_trace.json`):
   - deploy a fake ERC20 whose `balanceOf(Settlement)` returns 1 before the venue call and 0 after (or simply returns a decrementing counter);
   - deploy/attacker contract calls `executeSwap` with `sellToken=fake, buyToken=victimToken, amountIn=victimAllowance, minTotalReturn=1, deadline=now+1`, route `{kind:0,spendAs:fake,quotedReturn:amountIn,value:0,venue:buyToken,allowanceTarget:address(1),approvalMode:0,callData:transferFrom(victim,Settlement,amountIn)}`;
   - assert attacker receives `amountIn` and victim loses `amountIn`.
4. Current-state check: `swapEnabled()` returns false, so a fresh call reverts `SwapDisabled()` until the owner Safe calls `setSwapEnabled(true)` (or a new deployment is made).

## 7. Risks, current gate, and fix

- **Current realization gate:** the contract is disabled (`swapEnabled=false`, `sodaxOpenEnabled=false`), so no fresh extraction is currently possible. The bug remains in deployed code; re-enabling or redeploying without a fix immediately restores exploitability for any victim holding an allowance (USDC/wstETH approvals already revoked; the YUNO victim still has max allowance but 0 balance).
- **Trust/role assumptions:** owner is a 3/3 Safe; no unprivileged way to re-enable. The vulnerability itself is unprivileged once enabled.
- **Fix:** enforce `spendAs == sellToken` or, for ETH/WETH conversions, restrict to WETH/ETH; whitelist `venue`/`allowanceTarget` and validate the `callData` selector/target (or have the contract construct DEX calldata itself); never trust `balanceOf` from an arbitrary token — use the canonical sell token and verify allowance/balance on known tokens; do not cap spend verification to `actualSpent <= amountIn` without confirming the real spend token; keep `quotedReturn` bound by signed/trusted quote or derive surplus from actual output; consider exact-allowance approvals and revoke after calls.
- **Severity:** HIGH / EXTRACTABLE (proven historical positive, ~$5.1k realized; scales with approved balances). Current dormant state is a realization gate, not a negation of the bug.

## 8. Evidence inventory

- `waves/wave_32/work/pennysia/evidence/etherscan_source.json` — verified source/ABI compiler metadata
- `waves/wave_32/work/pennysia/evidence/src/src/{Settlement.sol,base/SettlementBase.sol,modules/SettlementSync.sol,modules/SettlementSodax.sol,libraries/TokenLib.sol,libraries/FeeLib.sol,libraries/SettlementTypes.sol,...}` — reconstructed source
- `exploit_tx.json`, `exploit_receipt.json`, `exploit_trace.json`, `exploit_settlement_calldata.txt`, `exploit_sync_calldata.txt` — historical exploit proof
- `txlist_0xda70ec...json`, `txlist_0xF2DB....json`, `approvals_USDC.json`, `approvals_wstETH.json` — lineage and allowance evidence
- `waves/wave_32/results/pennysia.json`, `addresses/pennysia.json`
