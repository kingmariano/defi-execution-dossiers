# Pear DAO — permissionless `Vault.rebase()` liquidity-add sandwich extracts PEX from the protocol vault/Mine (extractable; no EX number assigned)

## Protocol / scope
- **Campaign target:** `pear-dao` (Pear DAO / PEX; Services category; track `services-tools`; queue rank 686, wave 14 agent 18).
- **Chain:** BNB Smart Chain (chain id 56), pinned block **140,709,602** (0x8630ee2, timestamp 1797887029 = 2026-12-21 21:03:49 UTC).
- **Affected live contract:** `Vault` proxy **`0x263e0910C8c1B77B80CB9947B0FAC3735a6FEf4C`** (implementation `0xdb7e22a47e90b41c1742b096c640419cc6b78472`; EIP-1967 admin `0x33B229e7AAb22D9A75C0594c10Ca95E0a6ba1965`).
- **Value donors used by the bug:** `Mine` **`0xe85231a4Eaa69169c1DDE01dDDD933087aa0C272`** (holds 137,132,863.358723232551427650 PEX at pin; allowance to Vault = **3,985,604.750259591297040394 PEX**) and the Vault itself (82.496981332158535595 WBNB + 1,588.35 PEX + 29,890.002590393404498544 PEX-WBNB LP at pin).
- **Target DEX pair:** PancakeSwap V2 PEX/WBNB pair **`0x5ca96E8bDe0Bc587DaC9e02422Fd205b1102DAa4`** (reserves at pin: 71.358187686110894143 WBNB / 16,305,096.972152709681349553 PEX; factory `0xcA143Ce32Fe78f1f7019d7d551a6402fC5350c73`).
- **Router:** PancakeSwap V2 router `0x10ED43C718714eb63d5aA57B78B54704E256024E`.
- **Deployer lineage:** primary protocol contracts were deployed by EOAs `0x6a47a38730cd31286a349d6c647750b5d622ab56` (180 contract creations, nonces 0..671), `0xf06239aaf7fb14272b882d6f91bfd1c310e76ff0` (DOTC impl `0x72e15b…`) and `0x148d96c4c2820120e197868a2783bfffc5c5cf77` (PEX token proxy/impl). Full creation map and code-hash clusters: `waves/wave_14/work/pear-dao/evidence/pear_all_creations.json`, `pear_creations_state.json`, `pear_deployers.json`.
- **PoC:** `research/campaigns/remaining-defi-categories/waves/wave_14/work/pear-dao/fuzz/test/Pear.t.sol` (`PearForkTest`), run output `work/pear-dao/evidence/fuzz_1000.log`.

## Bug: public, stale, zero-slippage `Vault.rebase()` adds protocol liquidity at a manipulable spot ratio
`Vault` (source verified at `0xdb7e22a4…`, `contracts/vault.sol`) has:

- `rebase()` is **public** and checks only `now >= config["rebaseTime"]`.
- At the pinned block `rebaseTime = 1,680,393,600` (April 2023) while chain time is 1,797,887,029 — the timestamp is more than 3 years stale, so any caller can trigger `rebase()` and hence `_adjustLiquidity()`.
- `_adjustLiquidity()` reads the PEX/WBNB pair's **spot balances** (`curBal = WBNB.balanceOf(pair)`, `tknBal = PEX.balanceOf(pair)`), computes:
  - `curTgt = (WBNB.balanceOf(Vault) + curBal) * 50%`;
  - `needTkn = tknBal * curTgt / curBal - tknBal`;
  - and calls `_addLiquidity(curTgt - curBal, needTkn)`, which pulls up to `needTkn` PEX from `Mine`, approves the router, and calls `router.addLiquidity(WBNB, PEX, value, amount, 0, 0, Vault, now)` with **both minimum amounts set to zero**.
- There is no TWAP, no caller restriction, no minimum-out, and no check that the Vault's WBNB/PEX are added at the fair/previous ratio. Adding liquidity at the **manipulated** spot ratio makes the pool deeper while the Vault (not the caller) owns the newly minted LP; the trader who pushed the pair to that ratio can then reverse the trade against the now-deeper pool and receive more PEX than they sold. The value comes from the PEX pulled from `Mine` and WBNB moved from the Vault/LPs into the manipulated liquidity position.

Class fit: `services-tools` SVC-06 (treasury/vault accounting) / U-06 spot-price manipulation and U-02 value custody; also state inconsistency between stale `rebaseTime`/config and live reserves.

## Exact exploit path (PoC)
Pinned fork test `test_rebaseSandwichExtractsValue` (BSC block 140,709,602, attacker `0x000…BEEF`):

1. Provide attacker with `X = 3,400,000 PEX` test inventory (in the fork PoC this is a `vm.store` of the attacker PEX balance slot solely to supply test capital; protocol state/Mine balance is left exactly at the pinned block and the exploit measures net PEX profit over `X`; see capital gate below).
2. Attacker approves the Pancake V2 router and swaps `X PEX -> WBNB` (`swapExactTokensForTokens`). This pushes the pair's WBNB reserve down and PEX reserve/price down.
3. Attacker calls `Vault.rebase()` (permissionless). Because the pair's WBNB balance is now below `Vault`'s 82.497 WBNB, `curTgt > curBal`, so the Vault pulls `3,907,204.552071404818735211 PEX` from `Mine`, spends `11.712876680981102174 WBNB` from the Vault, and adds WBNB+PEX liquidity at the manipulated ratio, minting PEX-WBNB LP to the Vault.
4. Attacker swaps the WBNB received in step 2 back to PEX against the now-deeper pair.
5. Result: attacker ends with **3,485,029.864414096946121863 PEX** from 3,400,000 PEX start = **+85,029.864414096946121863 PEX profit** for the single atomic sequence (no lockup, one block).

Fuzz check `testFuzz_rebaseSandwichProfitable(uint256)` ran **1,000 fuzz runs** over `X ∈ [1,500,000, 3,400,000] PEX` against the deployed BSC state at block 140,709,602; every run ended with `attackerEnd > attackerStart` (1000/1000 pass). `test_rebaseDirectCallerGetsNothing` confirms a direct `rebase()` call alone transfers nothing to the caller, isolating the extraction to the sandwich.

## Economics (pinned snapshot)
- WBNB price at snapshot: **$439.58** (DefiLlama coins API).
- PEX/WBNB spot at pin: 16,305,096.97 PEX / 71.358187686 WBNB = 228,500 PEX per WBNB ⇒ 1 PEX ≈ **0.0000019236 WBNB ≈ $0.0019236** (implied by the pair; DefiLlama has no PEX quote).
- PoC profit: **85,029.864 PEX ≈ 0.3721 WBNB ≈ $163.6** at snapshot prices (before BSC gas; BSC gas for the two router swaps + one `rebase()` is well under $0.10, so net is strongly positive).
- Protocol side at pin: Vault contributed **11.712876680981102174 WBNB** and `Mine` contributed **3,907,204.552071404818735211 PEX** into the manipulated LP position during the PoC; the Vault receives LP tokens, but their value is diluted by the reversed trade, and the attacker captures the profit measured above. The remaining Mine→Vault PEX allowance (~78,400 PEX after the 3.907M pull) and the Vault's leftover WBNB are still exposed to a second caller if/when reserves are re-manipulated.
- **Capital/timing gate:** the attacker must control roughly **1.5M–3.48M PEX** at execution. Sourcing that inventory by buying from the same PEX/WBNB pair is counterproductive (it raises pair WBNB above the Vault's WBNB and disables the add), and no permissionless on-chain PEX flash lender exists at the pinned state. Any PEX holder/whale (or an off-pair lender/CEX withdrawal) can execute; the explicit trigger is `Vault.rebase()` being callable when `rebaseTime <= now` and `Vault` WBNB > pair WBNB. There is no admin gate; the current stale `rebaseTime` means a private/atomic transaction can execute before any third-party `rebase()` or `_payFee()` trade consumes the allowance.

## Reproduction
```sh
cd [local-workspace]/research/campaigns/remaining-defi-categories/waves/wave_14/work/pear-dao/fuzz
forge test --fork-url https://bsc-mainnet.public.blastapi.io --fork-block-number 140709602 \
  --match-contract PearForkTest --fuzz-runs 1000 -vv
```
Expected: 3 tests pass; `test_rebaseSandwichExtractsValue` logs `profit_pex: 85029864414096946121863` (85,029.864 PEX), `vault_wbnb_spent: 11712876680981102174` (11.7129 WBNB), `mine_pex_spent: 3907204552071404818735211` (3.9072M PEX). The recorded run in `work/pear-dao/evidence/fuzz_1000.log` used the same blastapi state via a local caching proxy.

## Risks / limitations
- The exploit is a single-block atomic sandwich on the existing PEX/WBNB Pancake pair; it requires PEX inventory as stated (not zero-capital flash extraction from the same pair). If a third party calls `rebase()` first, part of the stale allowance is consumed and the one-shot optimum shrinks; at the pinned block it has not been called (`rebaseTime` still April 2023).
- PoC uses `vm.store` on the PEX balanceOf slot to provision the attacker's PEX test inventory; that is a documented test-capital model change, not a claim that the attacker can mint PEX or access `Mine`. The extraction itself (Vault pull from Mine, Vault WBNB spend, router addLiquidity, attacker round-trip) uses only public functions and deployed bytecode; Mine's balance and allowance are untouched by the capital setup.
- Legacy Pear-family deployments from the same deployer include older DOTC/Vault/Bank/staking proxies (e.g. `0x5fafea86…`, `0xbb736d0d…`, `0xdd0b278b…`) with residual balances; they are recorded in the evidence lineage. The primary live Vault above is the material one.
