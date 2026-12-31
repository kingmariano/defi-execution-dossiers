# EX-246 WOWMAX Linea native-balance drain — broadcast package (NO-GO; demo only)

**Verdict: NO-GO (`no_go`).** The Linea WOWMAX router `0x2532527F0c091F4aEbbE55847D16e3F4C6797F6C`
is still vulnerable and permissionlessly drainable at fresh block **33,034,443**
(`2026-12-30T01:36:36Z`, hash `0x96c8116c...`): it holds exactly
`100,000,000,000,000 wei = 0.0001 ETH`. At pinned ETH `$1,541.79` that is **$0.15418 gross** and
**~$0.04 net** only at low gas (`171.9M wei`); at the latest queried gas price (`486.5M wei`)
gas alone is ~$0.318 and the call is net-negative. Even at the best gas, gross < `$5` and the
maximum across every sibling router is < `$0.16`; bridging/repatriation fixed cost dominates.
**Do not broadcast as a profit play.** This package exists for auditability/reproduction.

## Addresses (Linea, chain id 59144)
- Router: `0x2532527F0c091F4aEbbE55847D16e3F4C6797F6C` (23,105 bytes, keccak
  `0x5848f5d99c70fce3c2ce0b4bbc1d51f1113f1404f155598fb672073cc07516ab`; `WRAPPED_NATIVE`
  marker present)
- Router WETH: `0xe5D7C2a44FfDDf6b295A15c148167daaAf5Cf34f`
- Owner & treasury (same EOA): `0xBD4a0F12293C54e4E8ad221271CF0d395dd60a71`
- Native sentinel: `0xEeeeeEeeeEeEeeEeEeEeeEEEeeeeEeeeeeeeEEeE`
- Explorer: https://lineascan.build/address/0x2532527F0c091F4aEbbE55847D16e3F4C6797F6C

## Files
- `script/WowmaxDrainDemo.s.sol` — preflight + self-contained `WowmaxDrainer` helper constructor
  (deploys worthless ERC20, donates X to router, calls `swap` with `WRAPPED_NATIVE`, forwards
  router's X native ETH to the receiver). Dry-run by default; broadcast requires both
  `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX246_NO_GO` and `PRIVATE_KEY` in env. No key is logged.
- `foundry.toml` — solc 0.8.24, no dependencies.
- `run.sh` — chain/code-size/owner/treasury/WETH preflight; dry-run default; explicit broadcast path.
- `submit.sh` — refuses unless `CONFIRM_BROADCAST`, `PRIVATE_KEY`, and `RPC_URL` are set.
- `tx_unsigned.json` — unsigned illustrative contract-creation tx (placeholder receiver
  `0x1111...`; constructor arg must be replaced). Never signed/broadcast here.

## Exact commands
```bash
cd execution-campaign/reports/EX-246-wowmax-exchange-linea-router-native-drain/broadcast
export RPC_URL="https://rpc.linea.build"   # or your trusted RPC endpoint; env name only
bash run.sh                                # DRY-RUN preflight + forge script simulation; sends nothing
# Only to reproduce the tiny NO-GO demo (gross ~$0.15; gas can exceed it):
export PRIVATE_KEY="<from your own env>"   # never commit; never echo
CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX246_NO_GO bash submit.sh
```
Env names only: `RPC_URL`, `PRIVATE_KEY`, `CONFIRM_BROADCAST`. No key-bearing URL is stored.

## Expected dry-run output
`Preflight OK: chain=59144 router=... code=23105 balance=100000000000000 wei (...) gasPrice=...`
and console logs `DRY_RUN preflight OK: router native balance wei = 100000000000000` and
`DRY_RUN: no tx sent ... NO-GO ...`; no transaction broadcast. Fork proof log:
`../evidence/fork_wowmax_fresh_33034443.log` (3 tests PASS: native drain, ERC20 dust sweep,
negative control without donation).

## Abort conditions
- chain id != 59144; router code size != 23,105; owner != `0xBD4a...60a71`;
  treasury != owner; `WETH()` != `0xe5D7...f34f`; router balance == 0; `CONFIRM_BROADCAST`
  missing/wrong; `PRIVATE_KEY` missing for broadcast; any RPC/decode failure.

## Private mempool / ordering
Linea is a zk rollup with a centralized sequencer and **no documented Flashbots Protect /
MEV-Blocker builder relay or public bundle API**. Submit through a trusted direct RPC
(`RPC_URL`; own node or provider endpoint) after dry-run; ordering is sequencer-defined.
Mitigation: atomic single contract-creation transaction; recipient is the broadcaster only;
the exploit value is dust, so copycat/MEV theft is not economically meaningful (a copier could
replay the same public path first and take the ~$0.15, leaving the router at 0).

## Rollback / exit plan
Single atomic transaction. If `require` fails the tx reverts and no state changes. If it lands,
the helper has forwarded all drained ETH to the receiver EOA; there is no approval, lock, or
position to unwind. The worthless `FakeToken18` balance in the router is left behind (zero value).
Repatriation: the profit is native ETH on Linea; Across Linea WETH->Ethereum quote at 0.01 WETH
charges ~0.00001107 WETH (6s); 0.0001 WETH is below the Across minimum (`AMOUNT_TOO_LOW`), so
canonical bridge/aggregation/accumulation is required and fixed fees exceed the $0.15 gross.
