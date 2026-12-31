# StarCrazy — AlianaMinting `emergencyWithdraw` reentrancy corrupts global `labor`, enabling reward double-claims (EXTRACTABLE, confidence MEDIUM)

## Protocol / deployment

- **Protocol:** StarCrazy (DefiLlama `starcrazy`, Gaming / `nft-gaming`; wave 43, agent 15; queue rank 2127; DefiLlama adapter `gft/index.js`; TVL $0 but live game contracts hold NFTs/reward tokens).
- **Chain:** IoTeX EVM (chain id 4689). Pinned read-only block **55,935,893** (`0xb7cc8162d43b9a788678c18477a7ca9d80b6697570e20ba731f80cf8e59b74a2`, 2026-12-28 11:51:42 UTC).
- **Primary vulnerable contracts:**
  - **AlianaMinting v1** `0xdAE9c3b046171c0f5f8B295655b1bcB92C245938` (runtime 12,116 bytes; exact metadata-stripped match to `contract/AlianaMinting.sol` compiled with solc 0.5.5 `--optimize` in `starcrazy/star-contracts` commit `e9e11d2`). Holds **490,083.614347462589602094 GFT** and **23,393 GFA NFTs** at the pinned block.
  - **AlianaMinting v2** `0xe42Dd4118c658F0420bD2582229fD888bfD2543D` (runtime 12,777 bytes; same vulnerable `_emergencyWithdrawFrom`/`_withdrawFrom` ordering). Holds **14,585.267286602082438135 GFT** and **458 GFA NFTs** at the pinned block.
  - GFT `0x17Df9fBFC1CdAB0f90eDDC318C4f6FcADA730cf2` (12,129,412 GFT supply; exact source match), GFA `0xEc0cd5c1D61943A195bcA7b381dc60F9F545A540` (60,060 GFA supply; exact source match).
- **Discovery:** full deployer lineage found from IoTeXscan internal API and IoTeX RPC; 5 deployer EOAs produced all **57** contracts (26 by `0x2158...`, 16 by `0x6cca...`, 8 by `0x0e7e...`, 1 by `0x6aace...`, 6 recent 2026-12-27 contracts by CEO `0x4127...`). No proxy/factory; all 57 are CREATE receipts. Full rows and lineage clusters are in `addresses/starcrazy.json`; evidence in `waves/wave_43/work/starcrazy/evidence/`.
- **Prior audit:** SlowMist/ChainShield reports cover commit `e9e11d2`; they list only low/privileged items and do not fix this reentrancy in the deployed old contract.

## Bug

`AlianaMinting._withdrawFrom()` (lines 290-320) and `_emergencyWithdrawFrom()` (lines 349-372) perform the external ERC-721 safe transfer **before** finishing state updates:

- `_withdrawFrom`: pays pending, removes token, decrements `user.amount`, calls
  `aliana.safeTransferFrom(address(this), address(_from), _tokenId, "")` (which invokes `_from.onERC721Received`), and only **after the callback** sets `user.rewardDebt` and `labor = labor.sub(_amount)`.
- `_emergencyWithdrawFrom`: caches `uint256 amount = user.amount`, then loops over `user.amountToken` and calls `aliana.safeTransferFrom(address(this), address(_from), key, "")` for every token **before** clearing `user.amount`, `user.rewardDebt`, `delete user.amountToken`, `user.balance`, and before `labor = labor.sub(amount)`.

Two consequences:

1. **Reentrancy through `onERC721Received`**: the receiver contract re-enters `withdraw(tokenId2...)` during the first safe transfer. Inner withdraws subtract their token labor; the outer function then subtracts the cached full amount, double-subtracting every nested token's labor. The NFTs are all returned to the attacker; no principal is lost, only accounting is corrupted.
2. **Stale-key bypass of `maxMintingNumPerAddress`**: `delete user.amountToken` clears the dynamic `keys` array and `size` but Solidity `delete` does not clear mapping `data`. Re-depositing a previously withdrawn token finds `data[key].keyIndex > 0`, so `insert` increments `user.amount` without adding to `keys`/`size`. Seeding 9 stale tokens and depositing 9 fresh key tokens gives 18 tokens in `user.amount` while `size == 9 <= 9`.

Proven drift on the exact deployed bytecode (local read-only fork at the pinned block, Foundry tests under `waves/wave_43/work/starcrazy/fuzz/test/`):

| Test | Contract | Result |
|---|---|---|
| `ReentrancyPoC.t.sol::test_reentrancy_labor_underflow` | v1 `0xdAE9...` | 2 tokens (5024110 lp 30452, 4054238 lp 27649): `labor 151590284 -> 151562635` (**delta 27649 = inner token lp**); callbacks=2; both NFTs returned; gas 920,533 |
| `ReentrancyNew.t.sol::test_reentrancy_new_mint` | v2 `0xe42D...` | 2 tokens (6512803 lp 14030, 6737546 lp 8905): `labor 1597783 -> 1588878` (**delta 8905 = inner token lp**); callbacks=2; gas 888,405 |
| `Reentrancy18.t.sol::test_reentrancy18` | v1 `0xdAE9...` | stale-key 18-token cycle (9 stale + 9 fresh keys): `labor 151590284 -> 150902548` (**delta 687,736**); callbacks=27; all 18 NFTs returned; gas 6,006,700; `seedStale` leaves labor unchanged |

The expected invariant under normal completes is `labor_after = labor_before` (all deposited labor removed) and each token's labor counted once. The tests observe `labor_after = labor_before - lp_inner` (2-token) and `labor_before - 687,736` (18-token), proving state corruption.

## Path to value extraction

The direct impact of corrupting `labor` is on the MasterChef-style reward accumulator:

```
updateBlockReward(): reward = min((block.number-lastRewardBlock)*rewardPerBlock,
                                  gft.balanceOf(this)-rewardToDistribute)
                      accGFTPerShare += reward*1e12/labor
pending(user) = user.amount*accGFTPerShare/1e12 - user.rewardDebt
```

`user.rewardDebt` is only refreshed at the end of deposit/withdraw. Combined with the callback ordering, a contract can:

1. **Accumulator contract A** holds N low-labor GFA tokens. Real GFA tokens have positive LP labor as low as **49**: `tokenByIndex` + `getAliana` sampling of 2,001 real tokens found hundreds of tokens with LP labor 49 (e.g., token IDs 651732, 4303422, 5506416, 3222648, 4904235, 5524744; `evidence/low_lp_tokens.json`). With N=18 low-labor tokens (achieved with one stale-key seed cycle), `labor_A = 882` and `user.amount = 882`.
2. **Manipulator contracts B** reduce the global `labor` from `151,590,284` toward `882`. Each fresh attack contract can run the stale-key 18-token cycle once (all NFTs return to B), subtracting 687,736 from `labor`; repeat with fresh attack contracts (or use 2-token cycles whose net delta equals the inner token's LP, e.g. 49, for fine-tuning). At the end of each cycle all NFTs are back in the attacker's control; only gas is spent.
3. **Accrue** with A as ~100% of `labor` after the last `lastRewardBlock` reset. Wait `T` blocks. Old v1 has `rewardPerBlock = 0.028935185185185185 GFT/block`, `gftBalance = 490,083.614347 GFT`, `rewardToDistribute = 483,232.051847 GFT`, so unallocated rewards available = **6,851.5625 GFT**. A's initial deposit triggers one update first, awarding the 8,949 already-elapsed blocks = **258.94097 GFT** to existing stakers and resetting `lastRewardBlock`, leaving **6,592.62153 GFT** unallocated. At 0.028935 GFT/block, full accrual takes **227,841 blocks (~13.19 days at 5s blocks)**; A can stop earlier, but nested multi-claim profitability begins once `accGFTPerShare` grows roughly 2x from A's deposit baseline.
4. **Nested multi-claim on withdraw**: A calls `emergencyWithdraw()`. Its `onERC721Received` recursively calls `withdraw()` on the other 17 tokens. `_withdrawFrom` calls `updateBlockReward()` and computes `pending` using the current reduced `user.amount` but **old `rewardDebt`** before the callback returns and before `rewardDebt` is refreshed. Each nested level therefore pays `amount_remaining*acc/1e12 - old_rewardDebt`; multiple levels pay overlapping pending against `rewardToDistribute` (which contains the newly accrued rewards plus existing 483,232 GFT of stakers' pending rewards). Formula for N=18, lp=49, deposit baseline `acc0 = 3.871320904717981e30`:

```
Racc = 1 + (R_wei*1e12)/(labor_A*acc0)
     = 2.9307693 for R = 6,592.62153 GFT
payout = 49*acc0/1e12 * (Racc*N(N+1)/2 - N^2) wei
       = 33,606.61 GFT  (~$74.88 at GFT = $0.002228)
```

`rewardToDistribute` after accrual is ~489,824 GFT and contract GFT balance 490,083.61 GFT, so the ~33.6k payout is covered by balance; the accounting shortfall is shifted to other stakers (their pending claims exceed remaining `rewardToDistribute`/balance). A conservative single-claim route without nested multi-claim skims only the newly accrued ≤6,592.6 GFT (~$14.70).

**Status of this step:** the local fork PoCs prove the reentrancy, stale-key bypass, and `labor` corruption on the exact deployed bytecode (v1 and v2). The full A/B labor reduction + nested multi-claim payout above is an analytical construction with exact formulas; it has not yet been executed end-to-end in a fork test (requires sourcing 18 low-LP GFA tokens, ~220–1500 fresh-contract cycles, a ~13-day block wait, and an attacker contract implementing recursive withdraw callbacks). Confidence is therefore MEDIUM for value realization, while confidence in the underlying bug and its direction is HIGH.

## Economics / gate

- **Gross value:** nested path ~33,607 GFT = **~$74.88** at 2026-12-28 GFT price `$0.002228` (DefiLlama mcap $26,810 / 12,129,412 supply); single-claim path ≤6,592.6 GFT ≈ **$14.70**.
- **Gas:** IoTeX `gasPrice` in observed actions = 1e12 wei/gas (IOTX ≈ $0.00249). 220 x 6M-gas 18-token cycles ≈ 1.32B gas = 1,320 IOTX ≈ **$3.29**; 2-token cycles ~0.9M gas each; ~1500 cycles ≈ 1.35B gas ≈ **$3.37**. Total gas ~**$0.55–$3.4**.
- **Capital/lockup:** attacker must control 18 low-LP GFA tokens for the ~13.2-day accrual (~cheap low-rarity tokens if purchasable; principal is returned on withdraw) and 18 high-LP GFA tokens temporarily for manipulation cycles (returned every cycle, but NFT purchase/slippage/illiquidity risk). Net positive **if** NFT acquisition/borrow and 13-day opportunity cost are below ~$70; if high-LP GFA tokens cost more than the reward, the exploit is not economically rational despite being technically valid. The pre-existing staker reward liability (483,232 GFT) is at risk of insolvency/DoS after the nested payout.
- **Gate/timing:** source/stale-key setup, 227,841-block wait (or accept lower payout earlier), recursive callback contract; no privileged key, no oracle, no flash loan required (flash loans do not help with NFT principal except via NFT lending, which is not present in scope).

## PoC / reproduction

Harness: `research/campaigns/remaining-defi-categories/waves/wave_43/work/starcrazy/fuzz`
Files: `test/ReentrancyPoC.t.sol`, `test/ReentrancyNew.t.sol`, `test/Reentrancy18.t.sol`, `src/Vm.sol`, `foundry.toml`.
Local fork RPC workaround (IoTeX `eth_getBlockByNumber` returns `gasLimit=0` and rejects EIP-1898 dicts): `evidence/iotex_proxy.py` + local anvil at pinned block. CI command (GitHub Actions) runs the same fork tests via local proxy/anvil; see `work/starcrazy/ci-artifacts/` and result JSON `poc`/`fuzzing` fields. Commands used locally:

```bash
# local proxy -> IoTeX public RPC
python3 /tmp/audit_starcrazy/iotex_proxy.py 18673 &
anvil --fork-url http://127.0.0.1:18673 --port 18674 --hardfork london \
  --gas-limit 1000000000 --base-fee 0 &
cd research/campaigns/remaining-defi-categories/waves/wave_43/work/starcrazy/fuzz
forge test --fork-url http://127.0.0.1:18674 --disable-block-gas-limit \
  --match-test 'test_reentrancy' -vv
```

Verified outputs (local fork, exact deployed runtime):
- v1 2-token: `labor0=151590284`, `lp1=30452`, `lp2=27649`, `labor1=151562635`, callbacks=2, both NFTs owned by attacker; gas 920,533.
- v2 2-token: `labor0=1597783`, `lp1=14030`, `lp2=8905`, `labor1=1588878`, callbacks=2; gas 888,405.
- v1 18-token: `labor0=151590284`, `after_seed_labor=151590284`, `labor1=150902548`, callbacks=27, all 18 NFTs returned; gas 6,006,700.

**CI rerun (GitHub Actions job `poc1`, run id `52310072131`, artifact `work/starcrazy/ci-artifacts/run-52310072131/audit-ci-w43-starcrazy-poc1/ci-output/starcrazy_poc.log`):** 3/3 tests PASS (`ReentrancyNew` 888,405 gas; `ReentrancyPoC` 901,706 gas; `Reentrancy18` 5,987,873 gas, delta 687,736). The CI job starts `evidence/iotex_proxy.py` and local anvil on port 18674 at `--fork-block-number 55935893`; however the public IoTeX RPC prunes historical state beyond ~3,000 blocks, so the proxy resolves state reads against the then-current head (~8,248 blocks after the local pinned block; observed `rtd0=483470.703838 GFT`, `mint_gft1=490051.577681 GFT` vs pinned local `483232.051847` / `490083.614347`). The reentrancy deltas and exploitability are unchanged; pinned-block values are recorded from the cached local fork in `evidence/starcrazy_state_summary.json`.

## Risks / caveats

- **Mainnet read-only:** no broadcast was made; all evidence is from local fork simulation and on-chain reads at block 55,935,893.
- **Gas/fork RPC quirks:** IoTeX public RPC returns zero block gasLimit and EIP-1898 error with un-prefixed hashes; the proxy rewrites block params to latest/hex and anvil sets gas limit. Direct `forge --fork-url` against IoTeX fails unless using this proxy/anvil setup.
- **Nested double-claim not executed end-to-end:** the 2-token and 18-token tests prove state corruption and returned NFTs, not the final GFT transfer. A full fork test should add an accumulator contract, execute ~220+ cycles of fresh manipulator contracts, `vm.roll` 227,841 blocks, call recursive `emergencyWithdraw`/`withdraw`, and assert the 33.6k GFT payout and `rewardToDistribute` reduction. Until then, treat the final USD gain as conditional/analytical.
- **Existing staker positions:** 23,393 GFA NFTs and 490k GFT are held by v1; many other contracts hold GFT/GFS (WGFT 2.79M GFT backing; GFSBonus 7.7k GFT; LPMint 944k GFTLP; etc.). Only the two AlianaMinting contracts share this exact bug; no operator approvals to sale contracts were found in the GFA `ApprovalForAll` scan.
- **Fix:** move all state updates (`remove`, `user.amount`, `user.rewardDebt`, `labor`) before `safeTransferFrom`, add a reentrancy guard to deposit/withdraw/emergencyWithdraw, clear mapping entries (or rebuild keys safely) for stale-key cleanup, and use CEI for `withdraw` pending payouts. Deployed v1/v2 remain vulnerable at the pinned block.

## Evidence index

- `work/starcrazy/evidence/starcrazy_state_summary.json` (pinned state, balances, PoC measurements, math)
- `work/starcrazy/evidence/all_contracts_state.json`, `created_contracts.json`, `deployer_2158_creations.json`
- `work/starcrazy/evidence/low_lp_tokens.json`, `top_unstaked.json`, `gfa_live_approvals.json`
- `work/starcrazy/fuzz/test/*.sol`, `foundry.toml`
- `addresses/starcrazy.json` (57 deployments + 5-deployer lineage, 52 code-hash clusters)
