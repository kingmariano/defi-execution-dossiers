# Piteas — unprivileged sweep of residual ERC-20 balances from active SwapManager via Router route mismatch

**Protocol:** Piteas (`piteas`, DEX Aggregator / `aggregators`; queue rank 1567)
**Verdict:** **EXTRACTABLE — HIGH**
**Wave / agent:** 32 / 10
**No EX number assigned** (parent assigns campaign EX IDs)

## Chain / addresses (pinned)

PulseChain (chain ID 369), pinned fork block **28417220** (latest state at audit time).

| Contract | Address | Runtime | Role |
|---|---|---:|---|
| PiteasRouter | `0x6BF228eb7F8ad948d37deD07E595EfddfaAF88A6` | 7,450 B | current router; verified `PiteasRouter` source; owner `0x36900BA7...`; slot1 = active SwapManager |
| SwapManager (active) | `0x58aB37D02696A481E2e5b5779967F3F4d237baA9` | 17,875 B | active execution/route manager (docs 2026); onlyRouter check reads slot2 (`router<<8|1`); slot3 revenue `0x31415995...`; closed-source, decompiled |
| PulseX V2 Router02 | `0x165C3410fC91EF562C50559f7d2289fEbed552d9` | — | SwapManager DEX-type 2 (V2-style router); route step target is resolved through SwapManager's dex-type mapping (unknown target reverts 0xac566cef) |
| PAXG token | `0x38a3D6C44CFc5FB66cCe59185ef3399f1D750A4c` | — | residual token held by SwapManager (`786,107,203,172,191` wei = 0.000786107203172191 PAXG) |
| WPLS | `0xA1077a294dDE1B09bB078844df40758a5D0f9a27` | — | swap output / attacker profit token |
| PiteasToken | `0x2A06a971fE6ffa002fd242d437E3db2b5cC5B433` | 11,518 B | PTS token (public verified; no direct role in exploit) |

Legacy router `0x6107f669963b6fe3feff640a324f6d8e5eaa7743` and legacy SwapManagers (`0x3c05730e...`, `0xFc2c4Ed...`, `0x258e0bC6...`, `0xeFc4a833...`) were checked; they hold no value except dust and are not used by the active router.

## Bug

`PiteasRouter.swap(detail, data)` transfers only `detail.srcAmount` of `detail.srcToken` from `msg.sender` to the active SwapManager, then calls `SwapManager.swap(data)` with the caller-supplied `data`. The active SwapManager executes the route (`Route{destToken,destAmount,deadline,Step[]}`) and pulls **route step input amounts from its own ERC-20 balance**; it does not verify that the route spends only tokens received from the current caller (no equality between route input amounts and Router deposit). Any ERC-20 balance left in the active SwapManager (airdrop/residuals/positive slippage dust) can therefore be spent by an unprivileged caller by placing that token/amount as the route input.

The router is non-custodial and the SwapManager normally holds only transient balances, but at the pinned block it holds residual ERC-20 balances (PAXG is the largest at `786,107,203,172,191` wei). The route executes through allowlisted PulseX V2 (`0x165C...`) and returns WPLS to the router; the router pays its measured `destToken` balance delta to the attacker.

## Path (PoC)

1. Attacker calls `PiteasRouter.swap` with:
   - `detail.srcToken = WPLS`, `detail.destToken = WPLS`, `detail.destAccount = attacker`, `detail.srcAmount = 1` (1 wei WPLS), `detail.destMinAmount = 1`
   - `data = abi.encode(routeDest=WPLS, quoteOut, deadline, steps)`, where the single step is `{target: PulseXRouter02, data: abi.encode(SwapManager_PAXG_balance, PAXG, WPLS)}`
2. Router transfers 1 wei WPLS from attacker to SwapManager, sets `beginBalance = WPLS.balanceOf(Router)`, and calls `SwapManager.swap(data)`.
3. SwapManager reads initial `WPLS.balanceOf(SwapManager)`, pulls `786,107,203,172,191` wei PAXG **from its own residual balance** (allowance to PulseX already max), calls `PulseXRouter02.swapExactTokensForTokens(786107203172191, 1, [PAXG,WPLS], SwapManager, deadline)`, receives `537,910,283,843,953,552,877,115` wei WPLS, sends `quoteOut` WPLS to Router, and retains/forwards only the actual `quoteOut` amount to Router (surplus above quote goes to the protocol fee receiver; `quoteOut` was set to the exact expected output from `getAmountsOut`).
4. Router sees `returnAmount = 537,910,283,843,953,552,877,115` WPLS (= full balance delta) ≥ `destMinAmount` and transfers `returnAmount` WPLS to the attacker.
5. Attacker wraps 1 wei PLS to WPLS and approves Router for 1 wei; total attacker initial cost is 1 wei WPLS + gas.

Foundry trace at block `28417220` (`work/piteas/evidence/poc.log`):
- SwapManager PAXG before `786107203172191` → after `0`
- SwapManager WPLS delta `+537910283843953552877115` wei
- Attacker WPLS gain `537910283843953552877114` wei (net after 1 wei input)
- Router PAXG/WPLS pre-existing balances unchanged except pass-through.

## State delta / economics

| Item | Before | After | Value |
|---|---:|---:|---:|
| SwapManager PAXG `786107203172191` wei | `786107203172191` | `0` | +0.000786107203172191 PAXG to attacker via swap |
| Attacker WPLS | `1` wei | `537910283843953552877115` wei | **+537,910.283843953552877114 WPLS** |
| PulseX PAXG/WPLS pair reserves | — | — | output within pair depth (pair WPLS reserve ~41.05M WPLS, ~1.3% of reserve) |

- WPLS/PLS reference price at audit: ~`$5.1839e-6` per WPLS (DefiLlama PulseChain price; PLS ~`$4.11e-6`).
- Gross PAXG residual value: `537,910.2838 WPLS × $5.1839e-6` ≈ **$2.79**.
- Gas: ~197,491 gas for `Router.swap` (plus 1-wei WPLS wrap/approve, total <300k gas) at `767,467,571,614,452 wei/gas` (`cast gas-price`) = ~`1.5e17` wei PLS ≈ **$0.0006** at PLS $4.11e-6. Net positive ≈ **$2.79**.
- Additional test sweep of other residual tokens confirmed more dust (`VGS`, `FDC`, `INJECTOR`, `HWIF`, etc., total <$0.05); PAXG alone clears gas by >1000×. Other tokens failed due pair/fee behavior (`CASHX` etc.).
- Gate: none — no allowance from victim, no role, no flash loan, no timing; only public current state and an EOA call (1-wei WPLS input). Gas is paid in PLS; attacker can wrap 1 wei or use any ERC-20 they hold.

## Risks / limits

- This is a sweep of **pre-existing residual balances held by the active SwapManager**, not a user-allowance drain and not a drain of Router custody. Router's own large native/token balances (`6.74M PLS`, DAI, etc.) are protected by its balance-delta accounting (`beginBalance` excludes pre-existing Router tokens; verified by fork tests where pre-funded Router tokens were untouched).
- SwapManager owner can withdraw via `withdrawFunds(address,uint256)`; at the pinned block the residual was still present, and the unprivileged path is immediate and repeatable for future residuals.
- Legacy router/managers are not called by the current router (`swapManager` slot points to active `0x58aB...`) and held only dust; not counted.
- The active SwapManager's `swap(bytes)` requires `msg.sender == router`; the exploit reaches it only through the intended Router path, so the guard is intact.

## PoC / reproduction

- Harness: `research/campaigns/remaining-defi-categories/waves/wave_32/work/piteas/fuzz/test/ExploitResidual.t.sol`
- Command (local pinned fork):
  `cd research/campaigns/remaining-defi-categories/waves/wave_32/work/piteas/fuzz && forge test --match-test testExploitResidualSweep -vvvv`
- Result: `[PASS] testExploitResidualSweep()` — `expected_WPLS_out=537910283843953552877115`, `attacker_WPLS_gain=537910283843953552877114`, `SM_PAXG_residual_after=0`.
- Log: `research/campaigns/remaining-defi-categories/waves/wave_32/work/piteas/evidence/poc.log`.
- Supporting evidence: `addresses/piteas.json`, `work/piteas/evidence/lineage.json`, `work/piteas/fuzz/test/` and trace sources from PulseChain blocks.
