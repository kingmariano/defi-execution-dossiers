# Poolz Vesting (BNB Smart Chain) — live cross-vault `InvestProvider` reentrancy drains active VaultManager vaults

- **Target:** `poolz-vesting` (queue rank 2453; Launchpad; primary track `prediction-launchpad`; target row chains: Binance/Base/Arbitrum/Ethereum/Manta/Telos/Polygon/COTI/Avalanche/Unichain/Moonbeam)
- **Chain:** BNB Smart Chain (chain ID 56); `InvestProvider` is deployed/approved only on BSC (`ReactHelperV2` chain map + `LockDealNFT.approvedContracts` checks on all 11 chains).
- **Verdict:** **EXTRACTABLE** (confidence **MEDIUM**; exploit mechanics proven HIGH, current-state net economics positive but thin at pinned 0.05 gwei gas)
- **Pinned block / environment:** BSC block **142062490**; Foundry 1.10.1 local fork PoC; deployed bytecode executed directly (no model/replacement). PoC gas: **3,602,708**.
- **PoC:** `research/campaigns/remaining-defi-categories/waves/wave_50/work/poolz-vesting/fuzz/test/PoolzVestingExploit.t.sol` (`test_exploit_crossVaultInvestReentrancy`)
- **PoC log:** `research/campaigns/remaining-defi-categories/waves/wave_50/work/poolz-vesting/fuzz/evidence/poc.log` (copy of run log)
- **Relation to prior finding:** same root cause as wave-23 `EX-150-poolz-network-crossvault-invest` (`poolz-network`, queue rank 1107). The BSC runtime code is unchanged; the prior target's RTF vault 21 was drained externally after the wave-23 PoC (now 1 wei). This dossier records that the live path remains exploitable on remaining active vaults and gives the current-state PoC/economics; parent should decide whether to assign a new EX or cross-reference EX-150.

## 1. Affected deployed contracts (BSC, block 142062490)

| Contract | Address | Role / code hash |
|---|---|---|
| LockDealNFT | `0x3d2C83bbBbfB54087d46B80585253077509c21AE` | ERC-721 pool registry/trustee; totalSupply 71,628 at pin; approved InvestProvider=true, DispenserProvider=true, DealProvider/LockDealProvider/TimedDealProvider/SimpleBuilder=true; code hash `0xf53ec581...` (state_bsc.json) |
| VaultManager | `0xd82C03Bd0543b567C9CeC7B822373be2B167f00F` | vault factory; 52 vaults; code hash `0x7568acb5...` |
| InvestProvider | `0x80E7DCA0B053D044B0ff477C48e891B0aF01d545` | IDO invest pools / `split`; approved; code hash `0x2b00a7e1...` |
| DispenserProvider | `0x93441BF11A3Cc2352253013990d68F5A2b1EC3ed` | claim dispenser; `registerPool` lacks `validProviderId`/`poolId < totalSupply` check; approved; code hash `0xe45bd8e0...` |
| Vault 29 (target) | `0x775998A45DF645DcA1a302231798E887BB4D9429` | VON token (`0xa4c3...`) active vault (deposit=true, withdraw=true), held 228,638.038228510335806801 VON at pin |
| Vault 49 (helper) | `0x8f33d1512fa3215680e63037355dc74cc3cb407c` | $QAN token (`0xF19f...ba4`) active vault (deposit=true, withdraw=true); helper token with deep PancakeSwap V2 WBNB pair `0x054f...cbf9` |
| Vault 8 (non-selected alternative) | `0xdf3a4d97f8f77a97006929e588957487046760dd` | $FORWARD vault, 255,136 FORWARD; only dust V2/V3 liquidity (~$0.35 WBNB max), not selected |
| Vault 21 (prior victim) | `0x21b091792BA7c1c5dF63A49EC90b16aCE277b3Ed` | RTF vault; **1 wei** remaining (drained externally after wave-23; VON vault 29's current balance equals 2x the prior RTF balance = stuck helper from that exploit) |

## 2. Root cause

Three deployed-code defects compose:

1. `InvestProvider.split(oldPoolId=P, newPoolId=P2, ratio)` calls `_createDispenser(oldPoolId + 1)` (`InvestManagement.sol`/`InvestInternal.sol`). `_createDispenser` reads `dispenserSigner = lockDealNFT.ownerOf(P + 1)` and calls `lockDealNFT.mintForProvider(dispenserSigner, dispenserProvider)`, which uses ERC-721 `_safeMint` and invokes `onERC721Received` on `dispenserSigner` **before** `LockDealNFT._mint` stores `poolIdToProvider[newId]=provider` and before `cloneVaultId(newId, P+1)`. `split` is not `nonReentrant`.
2. During that callback, the attacker contract calls `InvestProvider.invest(P, L, validUntil, sig)`. `invest` is `nonReentrant` but `split` did not enter that guard; signature signer is the owner of P (attacker EOA) and `user` is attacker contract. `invest` transfers `L` of the **helper token** (vault token of P, $QAN) from attacker into the current $QAN vault, then calls `_registerDispenser(P+2, L)` -> `dispenserProvider.getParams(P+2)` returns `[0]` (uninitialized mid-mint pool) and `dispenserProvider.registerPool(P+2, [L])` writes `poolIdToAmount[P+2]=L`. `BasicProvider.registerPool` only requires `approvedContracts[msg.sender]` (InvestProvider is approved), no validProviderId/existence check.
3. Callback returns; LockDealNFT completes `_mint` (`poolIdToProvider[P+2]=DispenserProvider`) and `cloneVaultId(P+2, P+1)` where `P+1` is the attacker-created DispenserProvider pool holding **1 wei of the target token** (VON), so `P+2` points to Vault 29. Attacker transfers NFT `P+2` to LockDealNFT and calls `DispenserProvider.withdraw(P+2)` -> `VaultManager.withdrawByVaultId(29, attacker, L)` transfers `L` VON to attacker. $QAN stays in Vault 49; target VON vault loses `L`.

The same flow previously drained RTF Vault 21 (EX-150); code at block 142062490 is unchanged and still approved.

## 3. Current-state exploit path (VON vault 29, helper $QAN)

- `L = VON.balanceOf(Vault29) = 228,638,038,228,510,335,806,801` raw (228,638.038228510335806801 VON, 18 decimals).
- Alice EOA (`vm.addr(0x7f15...e7d41)` in PoC):
  1. `PancakeRouter.getAmountsIn(2L, [WBNB,$QAN])` -> `399,165,968,843,159 wei` BNB (~0.000399 BNB). `swapExactETHForTokens` buys `457,276.076457020974498212 $QAN` (>=2L raw units; both tokens 18 decimals).
  2. `DispenserProvider.createNewPool([alice,$QAN],[L], vaultDepositSig)` -> helper Dispenser pool `D_T` (QAN deposited to Vault 49).
  3. `dispenseLock(D_T -> builder(InvestProvider,[L,L]), sig)` -> mints Invest pool `S` to alice, vault 49, left/max=L; D_T amount=0.
  4. `createNewPool([Attacker,VON],[1], sig)` -> pool `D_U=S+1` owned by attacker contract, token VON, vault 29 (1 wei seed).
  5. Alice `safeTransferFrom(alice, LockDealNFT, S, abi.encode(uint256(1e21), alice))`; mint `P`, provider split calls `_createDispenser(S+1)` -> mints `P+1` (wait indices: split mints P to alice with provider Invest; `_createDispenser` mints `P+1` to Attacker as DispenserProvider). Callback `Attacker.onERC721Received` reenters `invest(P, L, validUntil, sig)` -> credits `P+1` with L and deposits L QAN; callback returns, `P+1` bound to vault 29 and provider Dispenser.
  6. Attacker `withdrawLoot(P+1)` transfers NFT to LockDealNFT -> `DispenserProvider.withdraw(P+1)` -> Vault 29 transfers `L` VON to Attacker.
  7. Alice sells `L` VON on PancakeSwap V2 `VON/WBNB` pair `0xa860...1679` via `swapExactTokensForETH`.

## 4. Before / after state (fork block 142062490)

| Quantity | Before | After | Delta |
|---|---:|---:|---:|
| Vault 29 VON balance (`0x7759...`) | 228,638,038,228,510,335,806,801 raw | 1 raw (+1 wei seed) | **-228,638.038228510335806801 VON** to attacker |
| Attacker VON balance | 0 | 228,638,038,228,510,335,806,801 raw | **+L VON** |
| Vault 49 $QAN balance | pre-existing | +2L=$QAN (L from D_T, L from invest) stuck in Vault 49 | +457,276.076457 QAN deposited |
| DispenserProvider.poolIdToAmount[P+1] | 0 | L mid-mint, then consumed by withdraw | unbacked cross-vault credit |
| BNB spent buying 2L QAN | — | 399,165,968,843,159 wei | -0.000399165968843159 BNB |
| BNB received selling L VON | — | 720,924,646,492,720 wei | +0.000720924646492720 BNB |
| Gross BNB delta before gas | — | — | **+321,758,677,649,561 wei (0.000321758678 BNB)** |
| PoC gas | — | 3,602,708 gas | at 0.05 gwei = 180,135,400,000,000 wei ($0.0001801354 BNB) |
| Net BNB delta at pinned 0.05 gwei | — | — | **+141,623,277,649,561 wei ≈ 0.000141623 BNB (~$0.065 at BNB≈$461)** |

## 5. Economics (pinned 142062490)

- BNB/USD at pin from WBNB/USDT pair in `bsc_values.py`: BNB≈$461.005.
- Gross gain: `0.000321758678 BNB` × $461.005 ≈ **$0.1483**.
- Gas cost: `3,602,708 gas × 50,000,000 wei` (`eth_gasPrice` at pin = 0.05 gwei) = `0.0001801354 BNB` ≈ **$0.0830**.
- **Net before slippage/price risk: ≈ +$0.0653** (no flash loan, no upfront capital lockup beyond the swap; same-tx path; no privilege). Break-even gas price ≈ **0.0893 gwei** (`grossDelta/gasUsed`); at 0.1 gwei net is ~-$0.018.
- The prior RTF vault held ~$318 of realizable value; after it was drained externally, only small-liquidity/helper-stuck vaults remain. VON vault 29 is the only remaining target with enough DEX output to clear 2L helper cost at 0.05 gwei. **Confidence is therefore MEDIUM on net economics** even though the code exploit is deterministic/HIGH.
- Gate/trigger: BSC `InvestProvider`/`DispenserProvider` approvals remain true; Vault 29 has active deposit/withdraw; helper $QAN has a live Pancake V2 WBNB pair; base gas ≤ ~0.089 gwei. Any future large deposit into an active vault with a cheap liquid helper token makes this path high-value again immediately.

## 6. Reproduction

```
cd research/campaigns/remaining-defi-categories/waves/wave_50/work/poolz-vesting/fuzz
forge test --match-test test_exploit_crossVaultInvestReentrancy -vv \
  --fork-url https://bsc-rpc.publicnode.com --fork-block-number 142062490 --hardfork cancun
```

Log evidence (saved `work/poolz-vesting/fuzz/evidence/poc.log`):
```
[PASS] test_exploit_crossVaultInvestReentrancy() (gas: 3602708)
fork block: 142062490
VON vault balance before (L): 228638038228510335806801
BNB spent to buy 2L QAN: 399165968843159
QAN bought: 457276076457020974498212
VON loot: 228638038228510335806801
VON vault balance after: 1
BNB received selling VON loot: 720924646492720
Net BNB delta before gas: 321758677649561
```

## 7. Suggested fix (same as EX-150)

1. In `DispenserProvider.registerPool`/`BasicProvider.registerPool`, require `lockDealNFT.poolIdToProvider(poolId) == this` and `poolId < lockDealNFT.totalSupply()` (prevent crediting mid-mint/non-Dispenser pools).
2. In `InvestProvider.split`/`_createDispenser`, verify `lockDealNFT.poolIdToProvider(oldPoolId+1)==dispenserProvider` and validate cloned vault token equals expected token; add `nonReentrant` to `split`; use `_mint` (no callback) for provider-internal mints or move `cloneVaultId` before external callback.
3. In `InvestProvider.invest`, require `lockDealNFT.poolIdToProvider(poolId)==this` and fully initialized pool; `_transferERC20Tokens` should use `poolIdToVaultId[poolId]` instead of `getCurrentVaultIdByToken`.

## 8. Files

- PoC: `research/campaigns/remaining-defi-categories/waves/wave_50/work/poolz-vesting/fuzz/test/PoolzVestingExploit.t.sol`
- Log: `research/campaigns/remaining-defi-categories/waves/wave_50/work/poolz-vesting/fuzz/evidence/poc.log`
- Discovery/state: `.../work/poolz-vesting/discovery/{state_*.json,bsc_targets.json,lineage_*.json,all_chain_liquidity.txt}`
- Address set+lineage: `research/campaigns/remaining-defi-categories/addresses/poolz-vesting.json`
- Prior dossier: `extractables/executable_now/EX-150-poolz-network-crossvault-invest.md`
