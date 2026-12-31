# EX-145 — Orange Finance residual-allowance drainer — Arbitrum One

**NO-GO package (audit/reproduction only).** Gross drainable at pin (block
536384850, 2026-12-24T20:12:24Z) = **0.000199337680428085 WETH +
0.261797 USDC = $0.566673** (ETH $1529.444). Net after Arbitrum gas/L1 data is
**$0.532** (conservative L1) to **$0.547** (measured L1) — far below the $5
floor. BOOP dust (7.478e-7 BOOP, ~$2.6e-12) is skipped. Broadcast is blocked
twice: `CONFIRM_BROADCAST=YES` and `ACK_BELOW_5USD=yes`.

## What the script does (exact addresses, chain id 42161)

The 9 attacker-upgraded Orange vault proxies all point at malicious
implementation `0x17c8ea17f174b5fa49d5090933ff28ce2df10a3c` (runtime 24,277 B,
keccak `0xb7b2ea597ef86994a2b625bd45dbc4cd97dd1a7c4ad01ada7e68503baaf21799`,
contains unauthenticated selector `0x2998f2d5`; owner-only `0xfcb2245c`
reverts). Selector `0x2998f2d5(address token,address[] froms,address to,address
spender)` has no caller check and loops `token.balanceOf(from)` /
`token.allowance(from, spender)` then `token.transferFrom(from, to,
min(balance,allowance))`.

Value-bearing vaults used by the broadcast script (3 calls via Multicall3):

| Vault (malicious impl) | Token | Owners / drainable | Explorer |
|---|---|---|---|
| `0xe1B68841E764Cc31be1Eb1e59d156a4ED1217c2C` | WETH `0x82aF49447D8a07e3bd95BD0d56f35241523fBab1` | 22 owners / 199,337,680,428,085 wei | https://arbiscan.io/address/0xe1B68841E764Cc31be1Eb1e59d156a4ED1217c2C |
| `0x708790D732c5886D56b0cBBEd7b60ABF47848FaA` | USDC `0xaf88d065e77c8cC2239327C5EDb3A432268e5831` | 1 owner / 260,211 units | https://arbiscan.io/address/0x708790D732c5886D56b0cBBEd7b60ABF47848FaA |
| `0xE32132282D181967960928b77236B3c472d5f396` | USDC `0xaf88d065e77c8cC2239327C5EDb3A432268e5831` | 1 owner / 1,586 units | https://arbiscan.io/address/0xE32132282D181967960928b77236B3c472d5f396 |

Other 6 malicious-impl vaults (no current drainable balance/allowance):
`0x01E371c500C49beA2fa985334f46A8Dc906253Ea`,
`0x5f6D5a7e8eccA2A53C6322a96e9a48907A8284e0`,
`0x22dd31a495CafB229131A16C54a8e5b2f43C1162`,
`0x49f60f02b45087ed99ecc4de63d0337db0d0c6bf`,
`0x5bb109e834a4e4c5422526f0f3d42783031ba80d`,
`0x3D2692Bb38686d0Fb9B1FAa2A3e2e5620EF112A9` (BOOP dust only).
Multicall3 `0xcA11bde05977b3631167028862bE2a173976CA11`
(https://arbiscan.io/address/0xcA11bde05977b3631167028862bE2a173976CA11).

The script builds one atomic `Multicall3.aggregate3` transaction with the three
calls (allowFailure=false, no value, no approvals, recipient = sender derived
from `PRIVATE_KEY` or `SENDER`).

## Env vars (never write keys/secrets to files)

- `RPC_URL` — Arbitrum One RPC (e.g. `https://arb1.arbitrum.io/rpc` or
  `https://arbitrum-one.publicnode.com`).
- `PRIVATE_KEY` — only for broadcast; read inside Solidity via `vm.envUint` from
  environment. Do not pass on CLI or write to disk.
- `SENDER` — optional dry-run sender when `PRIVATE_KEY` is absent.
- `PIN_BLOCK` — dry-run fork pin; default `latest` (set `536384850` to match
  the dossier-comparison pin if your RPC serves archive state).
- `CONFIRM_BROADCAST=YES` and `ACK_BELOW_5USD=yes` — both required for broadcast.

## Commands

Dry-run default (read-only fork simulation; no private key needed):

```bash
export RPC_URL="https://arb1.arbitrum.io/rpc"
./run.sh
```

Expected dry-run output (pinned block 536384850; latest fork at 536392569 gave
same values): `[PASS] test_allowanceDrainProfit`, `test_fullDrainKnown26`,
`test_controlBenignVaultHasNoDrainSelector`,
`test_controlOwnerOnlyDrainTokensReverts`; `full ok: 4`, `WETH gained all:
199337680428085`, `USDC gained all: 261797`, `BOOP gained all: 747803054648`,
`gas total calls: 800724` (three value calls + BOOP; the broadcast script skips
BOOP and estimates ~635,419 gas for the 3 value calls).

Dry-run script compile/simulation (no `--broadcast`):

```bash
ACTION=draft RPC_URL="https://arb1.arbitrum.io/rpc" ./run.sh
```

Actual broadcast (NO-GO warning; explicit acknowledgement required). Export
`PRIVATE_KEY` and `RPC_URL` in your shell environment first; never write them to
a file:

```bash
export RPC_URL="https://arb1.arbitrum.io/rpc"
export PRIVATE_KEY="<your-key-from-secret-store>"   # env only
CONFIRM_BROADCAST=YES ACK_BELOW_5USD=yes ./submit.sh
```

## Preflight / abort conditions

- `block.chainid == 42161`.
- For each of the three vaults, EIP-1967 implementation slot
  `0x360894a13ba1a3210667c828492db98dca3e2076cc3735a920a3ca505d382bbc` equals
  `0x17c8ea17f174b5fa49d5090933ff28ce2df10a3c`; abort if any changed.
- At least one drainable WETH pair and at least one drainable USDC pair
  (`balanceOf > 0 && allowance > 0`); script reverts if none.
- `aggregate3` `allowFailure=false`: any failed inner call reverts the entire
  atomic transaction.
- Broadcast wrapper refuses unless `CONFIRM_BROADCAST=YES`, `ACK_BELOW_5USD=yes`,
  `RPC_URL`, and `PRIVATE_KEY` are all set in env.
- Economic aborts: if max drainable value drops below $0.10 or gas estimate
  exceeds ~$0.10, do not send (already NO-GO below $5).

## Private mempool / ordering

Arbitrum One has **no public mempool**: transactions go directly to the
Offchain Labs sequencer via RPC (`https://arb1.arbitrum.io/rpc`) and are ordered
by sequencer arrival (with Timeboost express-lane auctions optionally providing
ordering priority). Flashbots Protect and MEV Blocker are Ethereum-mainnet
routes; there is no public Flashbots Protect endpoint for ordinary Arbitrum
transactions. Mitigation: one atomic Multicall3 transaction (all-or-nothing),
preflight reads, private/direct sequencer RPC, and timing; a copycat observing
the tx can only replace it if it reaches the sequencer first, and worst-case
loss is gas only (~$0.02). Optionally submit via an account-configured
bloXroute/Automata private Arbitrum RPC, but none is required.

## Rollback / exit plan

- Single atomic tx with `allowFailure=false`: if any of the three vault calls
  reverts (impl changed, token transfer blocked, allowance/balance changed), the
  whole tx reverts and only gas (~$0.02) is lost. There is no partial drain.
- No approvals, no principal, no lock. If some owners revoke or move funds before
  broadcast, proceeds are proportionally lower; re-run preflight reads first.
- Assets received are WETH/USDC on Arbitrum. **Repatriation is the weak point:**
  Across `suggested-fees` returns `AMOUNT_TOO_LOW` for 0.000199 WETH and for
  0.2618 USDC; the minimum quoted 0.001 WETH route charges 0.0000316542 WETH
  (3.17%) and the 1 USDC route charges 0.0441 USDC (4.41%). Canonical Outbox
  withdrawal (`0x0B9857ae2D4A3DBe74ffE1d7DFa0458F4FF6C8F9` on Ethereum) takes
  ~7 days (challenge period) plus L1 prove/finalize gas. Practical fallback:
  hold/accumulate on Arbitrum or use CEX if economical; otherwise net after a
  bridge is below $0.50 and still <$5.
- ETH->Arbitrum gas funding: Across SpokePool Ethereum
  `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` -> Arbitrum SpokePool
  `0xe35e9842fceaCA96570B734083f4a58e8F7C5f2A` (or canonical Delayed Inbox
  `0x4Dbd4fc535Ac27206064B68FfCf827b0A60BAB3f`). Live 0.001 ETH quote: relay
  fee 0.0000045901 ETH (~$0.007), estimated fill 2s, plus L1 gas.

## Files

- `foundry.toml` — no external libs; solc 0.8.20, cancun.
- `script/Drain.s.sol` — single-tx Multicall3 drain script; checks chain id,
  EIP-1967 impl, drainable balances; reads `PRIVATE_KEY` from env only.
- `test/OrangePoC.t.sol` — fork reproduction incl. controls and full 26-entry
  drain (self-contained Vm, no forge-std).
- `run.sh` — default dry-run simulation; delegates only on
  `CONFIRM_BROADCAST=YES`.
- `submit.sh` — guarded broadcast wrapper (requires both confirmation envs).
- `unsigned_tx.json` — unsigned Multicall3 transaction template with recipient
  placeholder `0x...bEEF`; use the Foundry script to encode your own sender.
