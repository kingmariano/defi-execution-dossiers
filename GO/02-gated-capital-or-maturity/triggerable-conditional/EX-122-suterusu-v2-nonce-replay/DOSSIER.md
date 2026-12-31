# Suterusu — V2 `transfer` nonce-set wipe on epoch rollover => same ZK transfer proof executes twice and drains the pool

**Protocol:** Suterusu (Suter Shield V2) — Services / privacy pools
**Chains / live victims:** BSC (chainId 56) and Ethereum (chainId 1), V2 TransparentUpgradeableProxy pools
**Primary PoC:** BSC `BNB_V2` pool `0x5bb6eE37a6503fe381207c3BAC0Aa6d7B33590Fa` at block **141051692**
**Impact:** any unprivileged actor can steal all V2-pool deposits (`totalBalance`) by depositing the same unit amount, executing a valid transfer proof twice, then burning the doubled balance with `burnTo`; demonstrated net **+0.028183293 BNB** after deposit, 1% burn fee and gas on the BNB_V2 pool (pool left at 0 BNB / totalBalance 0). Total at-risk across funded V2 pools ≈ **$31** (BNB $17.95 + BUSD $2.00 + CAKE $5.75 + SUTER $4.36 + DAI $1.00 + xSUTER dust).
**Bug class:** state inconsistency / nullifier (nonce) invalidation ordering; universal U-09/U-10; SVC accounting/settlement.

## Affected deployed contracts

V2 proxies (verified source of proxy; implementation source recovered from the project's public repository commit `e31141d` `suterusu-team/suterusu-protocol-public`, which matches the V2 selector set and the trace ordering on the deployed implementation):

- BSC `BNB_V2` `0x5bb6eE37a6503fe381207c3BAC0Aa6d7B33590Fa` → impl `0x934cc5704165711296207b5afc87933ae0685a4c` (SuterETH), native balance **0.04 BNB**, `totalBalance = 4`, unit `1e16`, currentEpoch 5,877,153, lastGlobalUpdate 4,421,524.
- BSC `BUSD_V2` `0x382926Ba4D92E5d7652A85Aa7085Ffb15b6b6C89` → impl `0x483665227aefcc74d02576e91909607c4fdf153a` (SuterERC20), balance **2 BUSD**, `totalBalance = 2`.
- BSC `CAKE_V2` `0xa19e53Af2381F34AEcA80cDcEBF6c4a3F37037a2` → same SuterERC20 impl, balance **4 CAKE**, `totalBalance = 4`.
- BSC `SUTER_V2` `0x1E02013eF23C1784b3c2E2c08b1e4c253ABa2b85` → same impl, balance **206,100 SUTER**, `totalBalance = 206100`.
- BSC `xSUTER_V2` `0x41690D4E1E20B0cBB1fb6004CA80e67bdFa6BA02` → same impl, balance **1.15 xSUTER**, `totalBalance = 1150` units (unit 1e15).
- BSC `BAKE_V2` `0x6F3Ad49e287c2dC12aA5f0bD9e8173C57d1AdECa` → same impl, balance 0 / totalBalance 0.
- Ethereum `DAI_V2` `0xbdf418486D438e44F5aAC6aF86330dA638ea70AD` → impl `0x696b03e8b1ae5c4cedb951d7ee7f477506f4cefe` (SuterERC20; bytecode hash identical to BSC `0x483665...`), balance **1 DAI**, `totalBalance = 1`.
- Ethereum `USDT_V2` `0xB8fcF79EAd34E98e45fc21E5dB1C5C561d906371` and `ETH_V2` `0x934cc5704165711296207b5AFc87933AE0685a4C` have `totalBalance = 0` / zero balances (same code, no current funds).

V1 pools (SuterERC20 verified v0.6.12, e.g. BSC `0x2A00...`, ETH `0x02b4...`) are **not** affected: their V1 `SuterBase.transfer` calls `rollOver` for all accounts before `validateNonce`/nonce push, so the current nonce survives the epoch reset. Source: `suterusu-protocol-public` history / verified BSC V1 source.

## Root cause (exact code, V2 `SuterBase.sol` commit `e31141d`)

```solidity
function transfer(bytes32[2][] memory C_tuples, bytes32[2] memory D_tuple,
                  bytes32[2][] memory y_tuples, bytes32[2] memory u_tuple,
                  bytes calldata proof) external payable {
    uint256 startGas = gasleft();
    validateNonce(u_tuple);                 // 1. pushes keccak(u_tuple) into bank.nonceSet
    ...
    for (uint256 i = 0; i < size; i++) {
        bytes32 yHash = keccak256(abi.encode(y_tuples[i]));
        require(registered(yHash), ...);
        rollOver(yHash);                    // 2. if lastGlobalUpdate < currentEpoch: lastGlobalUpdate = e; delete bank.nonceSet
        ...
    }
    statement.epoch = bank.lastGlobalUpdate; // 3. = new epoch e
    ...
    require(bank.transferverifier.verify(statement, proof));
}
```

`rollOver(yHash)` (lines 275-293):
```solidity
if (bank.lastGlobalUpdate < e || bank.newEpoch >= 0) {
    bank.lastGlobalUpdate = e;
    delete bank.nonceSet;        // wipes the nonce just pushed by validateNonce in this same tx
}
```
Because `validateNonce` runs before `rollOver`, the first `transfer` in a new epoch:
1. validates the nonce against the old set (or empty) and pushes it,
2. `rollOver` advances `lastGlobalUpdate` and deletes the entire `nonceSet`, erasing the just-pushed nonce,
3. verifies the proof for the new epoch and updates `pending[y] += C/D`.

After the transaction `nonceSet` is empty. A **second, identical** `transfer` transaction in the same epoch:
- `validateNonce` sees an empty set, pushes the same nonce again;
- `rollOver` sees `lastGlobalUpdate == currentEpoch` and `lastRollOver[y] == e`, so it does not clear the set and leaves `acc[y]` unchanged (pending is not folded);
- `statement.CLn/CRn` are identical (`acc[y] + C`, `acc[y] + D`), `statement.epoch` is still `e`, and the same proof verifies;
- `pending[y][0] += C[i]`, `pending[y][1] += D` is applied **a second time**.

At the next epoch rollover the receiver's doubled pending balance is folded into `acc`; the sender's balance goes negative (the contract never checks account plaintext balances). The attacker then generates a `burnTo` proof for the receiver's inflated balance, burning `2*X` units and receiving `2*X*unit` tokens/ETH minus 1% burn fee, which drains the pool's entire `totalBalance`. `totalBalance` is a plaintext per-pool counter reduced by the burn; the contract pays out real custody tokens/ETH.

The ordering is visible in the deployed implementation: a `debug_traceCall` of `transfer` against the BSC proxy `0x3829...` at the pinned fork state shows `SSTORE` to the `nonceSet` length slot 0x6d (length 1→2) and element write **before** the account-registration check and `rollOver` path; the source at `e31141d` shows `rollOver` then deletes that array on the epoch change. The proxy/implementation set was deployed 2021-08/09 by `0x7b08EdB7Ca737b8e0aA7FA35c6A8C9222a9CdAB0` (nonce 27 ETH / 58 BSC); the V2 implementation bytecode is identical across ETH `0x696b...` and BSC `0x483665...` (SuterERC20) and across ETH `0xe515...`/BSC `0x934cc...` (SuterETH), so the same inherited `SuterBase.transfer` is shared by native and ERC20 pools.

## PoC and reproduction

- Harness: `research/campaigns/remaining-defi-categories/waves/wave_20/work/suterusu/exploit_v2_replay.js` (Node.js, uses the original V2-era client/prover code from `suterusu-protocol-public` commit `e31141d` plus `web3@1.5.3`).
- Fork: `anvil --fork-url https://bsc-mainnet.public.blastapi.io --fork-block-number 141051692 --port 8546 --accounts 1` (BSC archive at block 141051692).
- Model change (documented, not an EX): a fresh random codeless EOA is funded with 10000 BNB via `anvil_setBalance` and impersonated (`anvil_impersonateAccount`) because anvil's default accounts have code on BSC; no protocol storage is edited.
- Attack sequence executed in `exploit_v2_replay.log`:
  1. `register` Suter accounts A and B (Schnorr keys generated by the V2 client), gas 150,391 each.
  2. `fund(A, 4 units, encGuess)` on BNB_V2, `msg.value = 0.04 BNB` (4 × unit 1e16). Pool balance 0.04 → 0.08 BNB, `totalBalance` 4 → 8.
  3. Mine to next epoch (`currentEpoch` 5,877,154; `lastGlobalUpdate` still 5,877,153). Generate a valid transfer proof for epoch 5,877,154 from A to B for 4 units, with anonymous set `[A,B]`.
  4. Send `transfer` tx #1: succeeds (gas 3,712,013). `validateNonce` pushes u, `rollOver` clears `nonceSet`, proof verifies. A pending −4, B pending +4.
  5. Send the **identical** `transfer` calldata tx #2 in the same epoch: succeeds (gas 3,597,950). `nonceSet` was empty; proof verifies again; A pending −8, B pending +8.
  6. Mine to next epoch (5,877,155). Generate a burn proof for B's balance 8 and call `burnTo(attackerEOA, B, 8, u, proof, encGuess)`: succeeds (gas 1,756,558); pays 0.08 BNB minus 1% fee = 0.0792 BNB to the attacker.
- Final state: pool `0x5bb6...` balance **0 wei** (was 0.04 BNB before our deposit; we deposited 0.04 and withdrew 0.08), `totalBalance = 0`. Attacker EOA start 10,000 BNB → end **10,000.028183293 BNB** (net **+0.028183293 BNB** after deposit, 1% burn fee, transfer fees and all gas at 1 gwei). The entire original 0.04 BNB of other depositors was extracted (gross stolen = 0.04 BNB; fees/gas = 0.011816707 BNB).

To reproduce: copy `exploit_v2_replay.js` next to the `lib/` and `node_modules/` of `/tmp/suter_v2` (checkout commit `e31141d` of `suterusu-team/suterusu-protocol-public`, `npm install bn.js elliptic web3-eth-abi web3-utils bignumber.js web3@1.5.3`), start the anvil fork above, run `node exploit_v2_replay.js`; the script prints tx statuses, gas, pool balance and final `delta = 68705070000000000` from startHome/endHome plus the earlier deposit/gas giving net +0.028183293 BNB from the initial 10,000 BNB.

## Economics

- Per pool: let `T = totalBalance` in units and `u = unit` wei/token base. Attacker deposits `X = T` units (`X*u`), transfers `X` to B and replays it (`B = 2X`), burns `2X` (allowed while `totalBalance = 2X`), receiving `2X*u*(1 - 1% burn fee) = 1.98 X u`. Net before gas/transfer fees = `0.98 T u` (for BNB_V2: 0.0392 BNB gross; observed net +0.028183293 BNB after fees/gas at 1 gwei; on BSC real gas ~0.1 gwei the net is larger).
- Total extractable across all currently funded V2 pools: BNB_V2 0.0392 BNB ($17.59 after 1% fee) + BUSD_V2 1.98 BUSD + CAKE_V2 3.96 CAKE + SUTER_V2 ~204,000 SUTER + DAI_V2 0.99 DAI + xSUTER_V2 ~1.14 xSUTER; at pinned prices ≈ **$30–31 gross**, positive after gas. Any pool where `totalBalance > 0` is eligible; the exploit needs only ~24 blocks of waiting for one epoch rollover and two proofs generated off-chain.

## Fix direction

Either (a) check/push the nonce **after** all `rollOver` state resets, or (b) do not delete `bank.nonceSet` inside `rollOver` while preserving only the epoch-bound proof? The current design deletes nullifiers each epoch and relies on `epoch` being part of the proof; the ordering bug is that the just-pushed current-epoch nonce is deleted by the same transaction. Minimal safe fix: in `transfer`, run the `rollOver(yHash)` loop first, then `validateNonce(u_tuple)` (or at minimum ensure the nonce is pushed after `rollOver` and that `delete bank.nonceSet` cannot remove a nonce belonging to the current epoch). Also `validateNonce` should be after any state that can clear the set and the proof/storage epoch must be bound to the nonce's epoch; add a fork test replaying one proof twice in the same epoch as regression.
