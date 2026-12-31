# Fork / simulation commands and results (EX-32)

All runs are read-only fork tests or a local anvil fork; no mainnet transaction was signed or broadcast.
`AVA_RPC_URL` is the public Avalanche C-Chain RPC. Scratch project under `/tmp`, only artifacts copied here.

## 1. Baseline PoC reproduction at live pin (block 103755248)
```
AVA_RPC_URL=https://api.avax.network/ext/bc/C/rpc forge test -vv --match-test test_baseline_and_optimized
```
Result (`fork_baseline.log`): `victim_before=810000000000000000`, `baseline_profit=746128159200000000`,
`victim_after=8812464000000000`. Matches dossier PoC on deployed bytecode.

## 2. Optimized weight grid + exact minimum value (block 103755248)
```
AVA_RPC_URL=https://api.avax.network/ext/bc/C/rpc forge test -vv --match-path test/Grid2.t.sol
```
Result (`fork_grid_optimized.log`): W=1,624,337,000 succeeds (`profit+ref` path; victim after
173,149,993,200 wei); W=1,624,338,000 and above revert; `exact_165_ok=1` (0.165 AVAX exact buy payment).

## 3. Sibling 0xa481 owner-gated check
```
AVA_RPC_URL=https://api.avax.network/ext/bc/C/rpc forge test -vvvv --match-path test/A481.t.sol
```
Result (`fork_sibling_a481.log`): calls to `buySharesWithReferrer` and `buyShares` delegate to impl
`0x44c383...` and revert `Ownable: caller is not the owner`. Not exploitable by unprivileged caller.

## 4. Single-tx ArenaRunner deployment on local anvil fork (pinned 103755248)
- anvil fork started on 127.0.0.1:8546 with public Avalanche RPC at block 103755248.
- ephemeral funded account (key not stored); `cast send --create` with value 0.165 AVAX and gas-limit 2,000,000.
- receipt (`anvil_fork_receipt.json`): status 1, gasUsed 644,754, effectiveGasPrice 7,589,992,188 wei,
  contractAddress 0x42b17d1a6fed98445e64947ded37b8ca62c3e6ae.
- balance before/after (`anvil_fork_summary.txt`): victim 0.81 AVAX -> 173,149,993,200 wei;
  deployer +0.760706155952824776 AVAX net including 0.004893677823181752 AVAX gas.
- anvil process stopped after test; no mainnet tx.

## 5. Broadcast package dry-run
```
RPC_URL=http://127.0.0.1:8546 PRIVATE_KEY=$PK ./submit.sh --dry-run
```
Result (`broadcast_dryrun_anvil.log`): preflight chain=43114, victim balance 0.81 AVAX, impl 0xef2e...
then forge script simulation successful (estimated gas 838,180 max; no --broadcast, nothing sent).
