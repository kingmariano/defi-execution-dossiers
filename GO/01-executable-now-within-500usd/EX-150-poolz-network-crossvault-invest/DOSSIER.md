# Poolz Network — Cross-vault invest() reentrancy credits unbacked Dispenser pool and drains RTF vault

- **Target:** `poolz-network` (Poolz Network / Poolz Finance; queue rank 1107; category Farm / primary track `farm-leverage`)
- **Chain:** BNB Smart Chain (chain ID 56); target row claims Binance
- **Verdict:** **EXTRACTABLE** (confidence **HIGH**; no EX number assigned — parent assigns from EX-01)
- **Finding date / environment:** 2026-12-23, Foundry 1.10.1 fork PoC, fork block **141080888** (BSC). Deployed bytecode executed directly; no model or hand-written replacement was used for the target contracts.
- **PoC:** `research/campaigns/remaining-defi-categories/waves/wave_23/work/poolz-network/fuzz/test/PoolzExploit.t.sol` (`test_exploit_crossVaultInvestReentrancy`), evidence `.../work/poolz-network/evidence/poc.log`

## 1. Affected deployed contracts (BSC)

| Contract | Address | Role / code hash |
|---|---|---|
| LockDealNFT | `0x3d2C83bbBbfB54087d46B80585253077509c21AE` | trustee of VaultManager, NFT registry (71,623 pools) — `0xf53ec581...` |
| VaultManager | `0xd82c03bd0543b567c9cec7b822373be2b167f00f` | vault factory (52 vaults) — `0x7568acb5...` |
| InvestProvider | `0x80e7dca0b053d044b0ff477c48e891b0af01d545` | IDO investment pools / `split` — `0x2b00a7e1...` |
| DispenserProvider | `0x93441bf11a3cc2352253013990d68f5a2b1ec3ed` | claim dispenser; `registerPool` has no `validProviderId` / existence check — `0xe45bd8e0...` |
| LockDealProvider (old) | `0xEB21d2745E52f39C57c129b44d62cFca37aA0A0a` | provider chain base (`DealProvider` `0x094C456c...`) |
| VaultManager Vault 21 | `0x21b091792BA7c1c5dF63A49EC90b16aCE277b3Ed` | RTF token vault (`0xa89e2871A850E0e6fD8F0018eC1fc62FA75440d4`), held 114,319.0191142551679034 RTF before exploit |
| VaultManager Vault 29 | `0x775998A45DF645DcA1a302231798E887BB4D9429` | VON token vault (`0xa4c3497b57C8b6D510F3707A1e9694fD791f45FB`), deposit-active |
| OpenZeppelin ERC-721 path | `LockDealNFT._safeMint` → `onERC721Received` | reentrancy callback entry point |

All target calls used the on-chain runtime bytecode at the fork block (hashes recorded in `addresses/poolz-network.json`). `InvestProvider` and `DispenserProvider` are approved contracts on `LockDealNFT.approvedContracts` at the pin.

## 2. Root cause

Three properties compose into a cross-vault accounting break:

1. **`InvestProvider.split` mints a Dispenser pool to `ownerOf(oldPoolId + 1)` and trusts its vault** (`InvestProvider` `InvestInternal.sol`):
   - `LockDealNFT._split(oldPoolId, newPoolId, ratio)` mints `newPoolId = P` to the split new owner, sets `poolIdToVaultId[P] = poolIdToVaultId[S]`, then calls `InvestProvider.split(S, P, ratio)`.
   - `InvestProvider.split` updates max/left amounts for `P` and calls `_createDispenser(oldPoolId + 1)`.
   - `_createDispenser` reads `dispenserSigner = lockDealNFT.ownerOf(S + 1)`, mints `P + 1` via `lockDealNFT.mintForProvider(dispenserSigner, dispenserProvider)`, and **after** the mint returns calls `lockDealNFT.cloneVaultId(P + 1, S + 1)`. Thus the vault of `P + 1` is the vault of attacker-controlled pool `S + 1` (here Vault 21 / RTF), while the token used by newly minted Invest pool `P` is the vault token of `S` (here VON).
   - `LockDealNFT.mintForProvider` uses `_safeMint`, which calls `onERC721Received` on the recipient `dispenserSigner` before `_mint` stores `poolIdToProvider[P + 1]` and before `cloneVaultId(P + 1, S + 1)`.
2. **`InvestProvider.invest(P, amount, ...)` is callable during that ERC-721 callback.** `InvestProvider.split` is not `nonReentrant`; `invest` has its own `nonReentrant` guard, which is not entered yet. The invest signature is bound to the current owner of `P` (attacker EOA), `msg.sender` (attacker contract), nonce and amount; attacker controls both and signs it.
   - `invest` transfers `L` of the **vault token of `P`** (VON) to the current VON vault and calls `_registerDispenser(P + 1, L)`: `dispenserProvider.getParams(P + 1)` (returns `[0]`) and `dispenserProvider.registerPool(P + 1, [L])`, which blindly writes `DispenserProvider.poolIdToAmount[P + 1] = L`. `P + 1` does not yet have a provider, but `DispenserProvider.registerPool` only checks `approvedContracts[msg.sender]` (InvestProvider is approved) and params length; it has **no `validProviderId` or `poolId < totalSupply` check**.
3. **Post-callback binding completes with attacker's vault.** After the callback returns, `LockDealNFT._mint` sets `poolIdToProvider[P + 1] = DispenserProvider`, then `cloneVaultId(P + 1, S + 1)` binds `P + 1` to the RTF vault. `P + 1` now has an unbacked claim of `L` raw units of RTF while all `L` invested tokens (VON) sit in the VON vault. Withdrawing `P + 1` through `LockDealNFT` calls `DispenserProvider.withdraw(P + 1)` → `VaultManager.withdrawByVaultId(RTF vault, L)` and pays `L` RTF to the attacker. The VON vault receives a worthless/seized input; the RTF vault loses its user funds.

`InvestProvider._transferERC20Tokens` also uses `_getVault(token)` (current vault) rather than the pool's cloned vault, which is what allows the deposited token (VON) to diverge from the credited/withdrawable vault (RTF).

## 3. Exploit transaction path (PoC sequence)

Addresses: attacker EOA `alice = vm.addr(0x7f15...e7d41)`; attacker contract `Attacker`; helper Dispenser pool D_T token = VON (cheap, active Vault 29); target pool D_U token = RTF (Vault 21, 114,319.019 RTF). `L = RTF vault balance` = `114,319,019,114,255,167,903,400` raw (114,319.0191142551679034 RTF).

1. Alice swaps `0.0015 BNB` for `473,639.489494772827459217` raw VON on PancakeSwap V2 (`ROUTER 0x10ED...`, pair `0xa860...`), approves VaultManager.
2. `DispenserProvider.createNewPool([alice, VON], [L], sig0)` → mints Dispenser pool `D_T = 71623`, pulls `L` VON into Vault 29, sets `D_T.amount = L`.
3. `DispenserProvider.dispenseLock(D_T -> builder(InvestProvider, [L, L]), sig)` → mints InvestProvider pool `S = 71624` to alice with max/left `L`, clones Vault 29; decrements D_T to 0.
4. `DispenserProvider.createNewPool([Attacker, RTF], [1], sig1)` → mints Dispenser pool `D_U = 71625 = S + 1`, owned by `Attacker` contract, token RTF, Vault 21; pulls 1 wei RTF seed into Vault 21. No refund/dispense of this pool is needed; it only needs to be `S + 1` with owner = attacker contract and vault RTF.
5. Alice transfers `S` (`71624`) to LockDealNFT with split data `abi.encode(uint256(1e21), alice)`.
   - LockDealNFT mints new Invest pool `P = 71626` to alice, assigns Vault 29, calls `InvestProvider.split(S, 71626, 1e21)`.
   - `InvestProvider.split` sets `P` max/left = L, old `S` max/left = 0, and calls `_createDispenser(S + 1 = 71625)`.
   - `_createDispenser` reads owner of 71625 = `Attacker`, calls `LockDealNFT.mintForProvider(Attacker, DispenserProvider)` → mints `P + 1 = 71627` to `Attacker`; `_safeMint` calls `Attacker.onERC721Received`.
   - Callback calls `InvestProvider.invest(P = 71626, L, validUntil, sig)` (signature from `alice`, owner of `P`; message `user = Attacker`; nonce 0).
   - `invest`: add invest track; reduce `P.leftAmount` L→0; transfer L VON from `Attacker` (funded by alice) to current VON vault; call `DispenserProvider.registerPool(71627, [L])`, setting `DispenserProvider.poolIdToAmount[71627] = L` while pool 71627 is mid-mint.
   - Callback returns; LockDealNFT sets `poolIdToProvider[71627] = DispenserProvider` and `cloneVaultId(71627, 71625)` → pool 71627 now points at Vault 21 (RTF).
6. `Attacker.withdrawLoot(71627)` calls `LockDealNFT.safeTransferFrom(Attacker, LockDealNFT, 71627, "")` → `DispenserProvider.withdraw(71627)`:
   - `getWithdrawableAmount(71627) = DispenserProvider.poolIdToAmount[71627] = L`;
   - `_withdraw` zeroes amount and returns `L`;
   - `LockDealNFT._withdrawFromVault(71627, L, Attacker)` → `VaultManager.withdrawByVaultId(21, Attacker, L)` → `Vault 0x21b0...` transfers `L` RTF to `Attacker`.

## 4. Before / after state (fork block 141080888)

| Quantity | Before | After | Delta |
|---|---:|---:|---:|
| RTF Vault 21 token balance (`0xa89e...`, 18 dec) | 114,319,019,114,255,167,903,400 wei | 1 wei (seeded 1 wei during step 4) | **-114,319.019114255167903400 RTF** to attacker (pre-existing balance fully drained) |
| Attacker contract RTF balance | 0 | 114,319,019,114,255,167,903,400 wei | **+114,319.019114255167903400 RTF** |
| VON Vault 29 balance | 1 wei | 1 + 228,638,038,228,510,335,806,800 wei | +228,638.038228510335806800 VON (D_T deposit L + invest L) |
| Dispenser `poolIdToAmount[71627]` mid-mint | 0 | 114,319,019,114,255,167,903,400 raw | unbacked cross-vault credit; consumed by withdrawal |
| VON bought by attacker | — | 473,639,489,494,772,827,459,217 raw (0.0015 BNB) | 2L used; remainder kept/sellable |
| PoC test gas | — | 3,289,610 gas (full test) | gas at 0.05 gwei = 0.000164 BNB (~$0.07–$0.10) |

## 5. Economics (as of fork block / 2026-12-23)

- **Gain:** `L = 114,319.0191142551679034 RTF`. DefiLlama price at fork: `$0.0027865278680086897/RTF` → **~$318.57**. On-chain RTF/USDT Uniswap V3 pool `0x032c23Ee512F588b068aFD37eCB1C7D73a47bEb5` held 844.92 USDT / 5.823M RTF and active liquidity 4.235e23, so the 114,319 RTF is ~1.96% of the RTF reserve; selling through the pool is realizable with modest (<~2%) price impact (~$300+ before gas, even with conservative 10–20% haircut > $250).
- **Cost:** 2L VON = 228,638.038228510335806800 VON. VON/WBNB pair `0xa860...` at the pin had 1.266B VON / 3.999 WBNB; VON price ≈ $1.43e-6 → VON cost ≈ $0.33. The 0.0015 BNB swap ($0.68) also yields 245,001.45 VON leftover (~$0.35) that can be sold back; net acquisition cost ≈ $0.33. 1 wei RTF dust ≈ negligible; gas ≈ 0.00016 BNB ≈ $0.08. **Total cost < $0.50.**
- **Net:** ≈ **+$318 gross, ~+$300+ after realistic DEX slippage/gas**, before token price risk; no flash loan, no capital lockup beyond one block, no oracle/timing gate, no privileged role.
- **Gate:** none beyond active Vault 21 deposit/withdraw (both true at pin), RTF Vault balance available to withdraw, and ≥2L VON obtainable for ~$0.33. Any token with an active withdrawable vault can be drained the same way with a cheap/other token and an attacker-owned `S+1` pool.

## 6. PoC reproduction

```
cd research/campaigns/remaining-defi-categories/waves/wave_23/work/poolz-network/fuzz
forge test --match-test test_exploit_crossVaultInvestReentrancy -vv \
  --fork-url https://bsc-dataseed.binance.org --hardfork cancun
```

PoC log (`work/poolz-network/evidence/poc.log`) shows PASS at fork block 141080888:
`RTF vault balance before: 114319019114255167903400`, `Attacker RTF balance after: 114319019114255167903400`, `RTF vault balance after: 1`, `Dispenser poolIdToAmount[P+1]: 114319019114255167903400`, `SUCCESS: drained RTF vault using VON-deposit credit via reentrant split/invest`.

## 7. Suggested fix / mitigation

1. In `DispenserProvider.registerPool` (and inherited `BasicProvider.registerPool`), require `lockDealNFT.poolIdToProvider(poolId) == this` (or `poolId < lockDealNFT.totalSupply()`) so mid-mint/non-Dispenser pools cannot be credited.
2. In `InvestProvider.split` / `_createDispenser`, require `lockDealNFT.poolIdToProvider(oldPoolId + 1) == dispenserProvider` and enforce the cloned vault token equals the token of `lastTokenOf(P)`; assert `lockDealNFT.poolIdToVaultId(P+1)` only after provider setup and do not rely on `ownerOf(oldPoolId+1)` as attacker-controlled pairing.
3. In `InvestProvider.invest`, require the invest pool is fully initialized (`lockDealNFT.poolIdToProvider(poolId) == this` and `poolId + 1` exists/owned by expected provider) and/or add `nonReentrant` to `InvestProvider.split`; prefer `_mint` over `_safeMint` in LockDealNFT for provider-internal NFT creation of `P+1`, or move `cloneVaultId(P+1, S+1)` before any external call.
4. Make `InvestProvider._transferERC20Tokens` deposit into the pool's actual vault (`poolIdToVaultId[poolId]`), not `getCurrentVaultIdByToken(token)`.

## 8. Files

- PoC: `research/campaigns/remaining-defi-categories/waves/wave_23/work/poolz-network/fuzz/test/PoolzExploit.t.sol`
- Evidence: `.../work/poolz-network/evidence/poc.log`, `.../evidence/pinned_state.json`
- Address set + lineage: `research/campaigns/remaining-defi-categories/addresses/poolz-network.json`
- Result: `research/campaigns/remaining-defi-categories/waves/wave_23/results/poolz-network.json`
