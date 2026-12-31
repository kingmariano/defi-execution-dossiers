# TRONSAVE — `MultiSender.bulksendToken` unprivileged contract-balance drain

- **Target:** TRONSAVE (DefiLlama id 5864, category Services, chain Tron; queue rank 3210; wave 65 agent 6)
- **Verdict:** **EXTRACTABLE / HIGH**
- **Contract:** `TVy3BzRk9o5J1oTNewbdz4ne9ZCeBsopJC` (`MultiSender`), Tron mainnet, runtime 3,481 B, sha256 `2c118dab906b4afc65f696c230a7dcfc5f8abd22bfdd7cdc952b568ecba6e7cd`
- **Asset at risk:** USDT `TR7NHqjeKQxGTCi8q8ZY4pL8otSzgjLj6t` — `3.000000 USDT` (`3,000,000` raw) held by MultiSender at pinned block `89303487` (plus 448 sun native dust)
- **Attacker requirements:** none — any Tron account; no owner role, whitelist, signature, API key, token balance or allowance. PoC uses unprivileged `T9yD14Nj9j7xAB4dbGeiX9h8upPPuQyPkv` (USDT balance 0).
- **PoC:** `waves/wave_65/work/tronsave/poc/tronsave_poc.py` → `waves/wave_65/work/tronsave/evidence/poc_simulation.json`; controls `control_simulation.json`, `parameter_sweep.json`.

## Bug

`MultiSender.bulksendToken(address _token, address[] _to, uint256[] _values, bytes32 _uniqueId)` validates equal array lengths (`_to.length == _values.length`, non-empty), records `txRecord[msg.sender][_uniqueId]`, then:

```solidity
IERC20(_token).transferFrom(msg.sender, address(this), _values[0]); // pull first amount from caller
for (uint i = 1; i < _to.length; i++) {
    IERC20(_token).transfer(_to[i], _values[i]); // pay every later value FROM CONTRACT BALANCE
}
emit LogTokenBulkSent(_token, _values[0]);
```

There is **no check** that `sum(_values[1:]) <= _values[0]` (or that the contract only forwards exactly what it just received). Calling with `_values[0] = 0` makes the `transferFrom` a zero-value no-op, while `_values[1] = 3,000,000` instructs the contract to pay 3 USDT of its own residual balance to the attacker. The decompiled `MS_bulksendToken.txt` confirms `transferFrom(caller, this, cd[_values+36])` followed by `transfer(to[i], cd[_values + 32*i + 36])` with no conservation check; `bulksendTokenSimple` instead calls `transferFrom(caller, to[i], values[i])` and is not affected.

## Path and before/after state

1. Attacker picks a fresh `bytes32 uniqueId` and calls `bulksendToken(USDT, [attacker, attacker], [0, 3_000_000], uniqueId)`.
2. `USDT.transferFrom(attacker, MultiSender, 0)` → `Transfer(attacker → MultiSender, 0)` (no capital/allowance needed).
3. `USDT.transfer(attacker, 3_000_000)` → `Transfer(MultiSender → attacker, 3,000,000)` paid from MultiSender balance.
4. A third event `LogTokenBulkSent` is emitted.

| State | Before | After |
|---|---:|---:|
| MultiSender USDT (`balanceOf`) | 3,000,000 raw (3.0 USDT) | 0 |
| Attacker USDT | 0 | 3,000,000 raw (3.0 USDT) |
| MultiSender native TRX | 448 sun | 448 sun (unchanged; attacker pays gas) |
| Energy used (simulation) | — | 177,885 energy |

TronGrid `triggerconstantcontract` at pinned block `89303487` (`1798585536000` ms) returns `result: true`, `energy_used: 177885`, logs `Transfer(0xbeef→0xdb5a...,0)` and `Transfer(0xdb5a...→0xbeef,3000000)`. `balanceOf(MultiSender) = 3,000,000` confirmed independently at the same pin; `attacker balanceOf = 0`. No transaction was broadcast; all work is read-only simulation against current Tron mainnet state.

## Economics

- Gross extraction: 3.0 USDT × $0.999 = **$2.997**.
- Energy: 177,885.
- Burn (100 SUN/energy): 17.7885 TRX ≈ **$5.086** → negative.
- TronSave own energy estimate (65 SUN/energy for 900s): 11.5625 TRX ≈ **$3.31** → negative (so renting TronSave's own energy does not profit).
- Observed external market energy providers: ~15–18 SUN/energy. At conservative 18 SUN/energy: 3.2019 TRX ≈ **$0.916** → **net ≈ +$2.081** before bandwidth/tx fee. At 15 SUN: ~2.668 TRX ≈ $0.763 → net ≈ +$2.23. Staked/free energy makes it ~$2.99 gross.
- Break-even energy price ≈ **58.9 SUN/energy** at TRX $0.285908 (before bandwidth); market 15–18 SUN passes.
- **Gate:** profitable only if attacker sources energy below ~59 SUN/energy (or uses staked/free energy); absolute upside is small (3 USDT) and one-shot/raceable. Still a permissionless drain of contract-owned value.

## Controls and confidence

- `control_simulation.json`: `bulksendTokenSimple(USDT,[attacker],[3_000_000])` does not debit MultiSender (only `transferFrom` caller; no contract Transfer); `bulksendToken([3_000_000,3_000_000])`, `[1,1_000_000]`, `[1_000_000,0]` revert (caller has 0 USDT); `[0,3_000_001]` reverts (insufficient contract balance); `[0,0]` emits 0-value transfers only.
- `parameter_sweep.json`: 8 combinations; only `_values[0]=0` with positive `_values[1] ≤ contract balance` drains. All other 11 TRONSAVE contracts hold 0 TRX/indexed TRC20; MultiSender has no owner/withdraw admin function.
- Deployed bytecode hash `2c118dab...` (3,481 B) from TronGrid `eth_getCode` matches TronScan contract code and decompilation; triggerconstantcontract executes the deployed runtime, not a model.
- Risk/uncertainty: contract balance is tiny and can be front-run/swept by another caller at any moment (`balanceOf` may drop to 0); if the few USDT are withdrawn by the team before attack, gate closes. No broadcast was made (read-only constraint). TronSave frontend/API/EOA key custody was not fully audited; this finding is independent of those.

## Suggested fix

Require conservation before payout: `require(sum(_values[1:]) <= _values[0], "insufficient input");` (or forward only `address(this).balance` delta measured before/after `transferFrom`); also check ERC20 `transfer` return values.

## Reproduction

```bash
cd [local-workspace]
python3 research/campaigns/remaining-defi-categories/waves/wave_65/work/tronsave/poc/tronsave_poc.py
# prints JSON; exit 0 only if drain_transfer_detected and result.result true
```

Script uses `eth_abi` and TronGrid read-only `/wallet/triggerconstantcontract`; no private keys/broadcast.

## Full discovery / other contracts

- Deployer EOA `TQho1NdotF85oRUjTSyQrgZMGvzMQpMpT1` (4,704 outgoing tx scanned) created 13 contracts in 13 attempts: 12 SUCCESS (11 unique runtime hashes; two identical `Migrations`) + 1 `OUT_OF_ENERGY` failed creation `TKWbYjPiHAmp5jdANBzf86EJx13Q1jcTS2` (nonexistent). No proxy/upgrade/factory; other operator/frontend EOAs have 0 creations.
- Live contracts: `TFsHUj...` TronSave, `THKmzy...` RelayHubToken, `TYLUEy...` ResourceQuery, `TEbcq...` Migrations, `TNMdt...` RelayHubWTRX, `TXNWK...` ResourceQuery, `TYyaz...` Migrations, **`TVy3...` MultiSender (holds 3 USDT + 448 sun)**, `TTGS...` ExampleDapp, `TXEte...` ExampleDapp2, `TSbK9...` Forwarder (owner `TQho1`), `TGVxu...` BatchQuery. All other 11 hold 0 TRX and no indexed TRC20.
- Lineage/evidence: `addresses/tronsave.json`, `waves/wave_65/work/tronsave/evidence/deployer_lineage_scan.json`, `runtime_hashes.json`, `contract_balances.json`, `address_roles.json`, `docs_summary.json`, `llama_protocol.json`, `llama_fees_summary.json`.
