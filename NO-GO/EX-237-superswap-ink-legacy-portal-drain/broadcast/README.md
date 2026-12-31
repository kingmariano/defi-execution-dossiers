# EX-237 — SuperSwap Ink legacy portals — Ink (NO-GO dust / primary already drained)

> **Verdict: NO-GO (`no_go`).** At fresh Ink pin **65094680** (2026-12-30T01:11:31Z) the
> dossier's primary live value at `0x8763Be3F...` (**999,681,582,479,183 wei WETH**) is
> already **0** — drained permissionlessly at block **64914940** by tx
> `0x474fb8692671f082c628449213ac45c36e544c33185e60fc406522b6daf8e249` (via Multicall3
> `0xca11bde05977b3631167028862be2a173976ca11`, caller `0xd96aa3fd76a0ead56303594de6cceac96c035b9f`).
> The only remaining live extractable value is `0x51d3...`'s native ETH
> **69,858,300,865,675 wei** (~$0.107), which is converted into an Across SpokePool deposit
> claim to the caller on Base — gross <$5 and not economically bridgeable. Total accessible
> value ≤ **$0.11**; primary `0x8763` $1.58 is gone. Do not broadcast for profit.

## Target at fresh pin

| Role | Value |
|---|---|
| Chain | Ink mainnet, chain id `57073` |
| Fresh pin | block `65094680`, hash `0xadeaa17dba64d23309c587ba433e3162d0c379257b2309462cdd638ca701f3da`, timestamp `1798593091` (2026-12-30T01:11:31Z), base fee `983,655` wei |
| Dossier pin | block `64914560` (ts `1798412971` = 2026-12-27T23:09:31Z) |
| Legacy portal 1 (drained) | `0x8763Be3Fb81DBA2e6773Ca7447d94AdB23161E6e`; runtime 10,632 B sha256 `0x9dfb2124...e902`, keccak `0xa5af922e...9149`; WETH balance **0** now (was `999681582479183` at dossier pin) |
| Legacy portal 2 (live dust) | `0x51d3f0ecd9fd194eB3cF3aB177241AfEcE4d5494`; runtime 11,576 B sha256 `0xcce43df9...4013`, keccak `0x07191294...ef7a`; native ETH balance **69,858,300,865,675 wei** |
| Legacy portal 3 (historical) | `0x8aF18b5B4d31D2479d5dB70CbEa34c788BdBC505`; WETH **0** now; drained externally at block 64914522 (tx `0x963e865b...6109`) |
| Negative control | `0x6B2D07A679eCCE149917Aa48a8B378c6FB2fA0ba` holds `1,999,474,424,265,647` wei WETH (~$3.06) but its handler only forwards ETH and has no WETH transfer/approval; fresh fork proves attacker gains 0 |
| Other holding | `0xC8e4f0F2bD61b195d48c64b69C0ab23dF271863f` holds `1,998,345,352,106` wei ETH (~$0.003); authenticated handler/owner-only withdraw |
| Across SpokePool (Ink) | `0xeF684C38F94F48775959ECf2012D7E864ffb9dd4` |
| WETH (Ink) | `0x4200000000000000000000000000000000000006` |
| Explorer | https://explorer.inkonchain.com/address/0x51d3f0ecd9fd194eB3cF3aB177241AfEcE4d5494 |
| **Reconciliation** | dossier said `0x8763` held `999,681,582,479,183` wei WETH at block 64914560; live at 65094680 is **0**; difference = third-party drain at block 64914940 (380 blocks after dossier pin). `0x51d3` ETH unchanged `69,858,300,865,675`; `0x8af18` already drained before dossier pin |

## Files

- `script/EX237Drain.s.sol` — Foundry script. Reads `PRIVATE_KEY` / `RPC_URL` from env.
  `DRY_RUN` default `true` (local prank simulation with dummy signer); broadcast requires
  `CONFIRM_BROADCAST=YES_DRAIN_EX237` + `ACKNOWLEDGE_NO_GO=YES_ACCEPT_SUB5_DUST` and wraps
  the call in `vm.startBroadcast(pk)` / `vm.stopBroadcast()`. `ATTACK_PATH=51d3` (default,
  live dust) or `8763` (historical template; reverts/zero now).
- `test/EX237FreshPin.t.sol` — five fresh-pin/historical fork tests: `0x8763` is 0 and
  replay reverts; `0x51d3` empty-originData deposit succeeds; `0x6b2d` negative control;
  dossier-pin historical `0x8763` drain; pre-drain `0x8af18` drain.
- `run.sh` — guarded launcher: chain-id, codehash, balance preflight; default dry-run;
  broadcast requires confirmations.
- `submit.sh` — raw-tx publisher; never signs; requires `SIGNED_TX`,
  `CONFIRM_SUBMIT=YES_SUBMIT_EX237`, `ACKNOWLEDGE_NO_GO=YES_ACCEPT_SUB5_DUST`.
- `unsigned_tx.json` — unsigned template for the `0x51d3` live dust path (placeholder
  attacker `0x...bEEF`, amount/timestamp must be refreshed) plus historical `0x8763` template.
- `foundry.toml` — local build config; `lib/forge-std/` is vendored and unlisted.

## Environment variables (names only)

```
RPC_URL                 # Ink mainnet RPC (dry-run defaults to https://rpc-qnd.inkonchain.com)
PRIVATE_KEY             # required for broadcast only; never stored/logged/committed
CONFIRM_BROADCAST       # must equal YES_DRAIN_EX237 for --broadcast
ACKNOWLEDGE_NO_GO       # must equal YES_ACCEPT_SUB5_DUST for --broadcast/submit
BROADCAST_RPC_URL       # optional; defaults to RPC_URL
ATTACK_PATH             # 51d3 (default live) or 8763 (historical drained path)
PIN_BLOCK               # optional dry-run fork block; default 65094680
```

## Exact commands (run from this `broadcast/` directory)

```bash
# 1. Fresh-pin fork proof (public RPC, no key, no broadcast)
forge test --match-path test/EX237FreshPin.t.sol -vv

# 2. Default dry-run simulation (live dust path 0x51d3; no broadcast)
RPC_URL="https://rpc-qnd.inkonchain.com" ./run.sh --dry-run

# 3. Broadcast (NOT RECOMMENDED: NO-GO dust <$5; requires explicit acknowledgements)
export PRIVATE_KEY="<your-key>"
export RPC_URL="https://rpc-qnd.inkonchain.com"
export CONFIRM_BROADCAST="YES_DRAIN_EX237"
export ACKNOWLEDGE_NO_GO="YES_ACCEPT_SUB5_DUST"
./run.sh --broadcast

# Alternative: sign the 0x51d3 tx from unsigned_tx.json yourself, then submit:
CONFIRM_SUBMIT=YES_SUBMIT_EX237 ACKNOWLEDGE_NO_GO=YES_ACCEPT_SUB5_DUST \
  RPC_URL="$RPC_URL" SIGNED_TX="<raw-signed-hex>" ./submit.sh --confirm
```

Expected dry-run output: `PORTAL_8763_WETH_wei=0`,
`PORTAL_51D3_ETH_wei=69858300865675`, `PORTAL_51D3 native ETH balance before 69858300865675`,
`PORTAL_51D3 native ETH balance after 0`, `SPOKE WETH balance after` increases by exactly
`69858300865675` wei; `NO-GO dust package`.

## Preflight / abort conditions

1. Chain id != `57073` -> abort.
2. `0x8763` or `0x51d3` codehash mismatch -> abort.
3. `ATTACK_PATH=51d3` and portal ETH balance 0 -> abort (already drained).
4. `ATTACK_PATH=8763` and WETH balance 0 -> abort (already drained; this is the current state).
5. Broadcast: missing/wrong `CONFIRM_BROADCAST` or `ACKNOWLEDGE_NO_GO`, missing
   `PRIVATE_KEY`, or wrong broadcast RPC chain -> abort.
6. Transaction is atomic; any revert costs only Ink gas (~90-150k gas at ~0.002 gwei ≈ $0.0003).

## Private mempool / ordering

Ink is an OP Stack L2 with a centralized sequencer and no public pending-tx mempool; there is
no documented Flashbots Protect / MEV Blocker endpoint for Ink. Use direct Ink RPC
(`https://rpc-qnd.inkonchain.com` / `https://rpc-gel.inkonchain.com`) or your own node;
no private relay is required because the transaction is atomic and the value is dust
(<$0.11). Copycats can call the same public function first; worst-case loss is gas only.

## Cross-chain funding / repatriation (Ethereum treasury)

- **ETH → Ink:** Across V3 SpokePool (Ethereum SpokePool
  `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` → Ink SpokePool `0xeF684C38...9dd4`). Live
  quote (2026-12-30 ~03:05Z) for 0.001 ETH: total relay fee `456,490,226,727` wei
  (~$0.0007), output ~`0.0009995 ETH`, ~2 s; min deposit `324,572,051,749,767` wei (~$0.497).
  Live ETH is native gas on Ink. Fallback: official Ink OP Stack bridge/Portal (7-day
  challenge; address lookup UNVERIFIED) or CEX ETH withdrawal (KYC/fee).
- **Ink → Ethereum:** Across V3 SpokePool Ink → Ethereum. Live quote for `0.0005 ETH`
  succeeds with fee `14,242,042,337,331` wei (~$0.0218), output ~`0.000485758 ETH`;
  **quote for the full live extractable amount `69,858,300,865,675` wei is rejected**:
  `{"type":"AcrossApiError","code":"AMOUNT_TOO_LOW","message":"Sent amount is too low relative to fees"}`.
  Same rejection for destination Base. Fallback official OP Stack withdrawal (L1 prove/finalize
  gas ~$0.01-0.02 plus 7-day delay) or hold on Ink/Base; CEX fixed withdrawal fee > value.
- **Destination of `0x51d3` path:** SpokePool deposit creates an Across claim on Base
  (destinationChainId 8453) for the attacker, outputToken WETH, amount = inputAmount with
  zero fee; live Across API quote for this amount also returns `AMOUNT_TOO_LOW`, so no
  relayer is quoted; realization would rely on self-fill/refund and is uneconomic. Gross
  value even at 100% face is only 0.0000698583 ETH ≈ **$0.107**, far below $5.
- **Gas token:** native ETH on Ink; inbound Across delivers it.

## Rollback / exit plan

- `0x51d3` call either succeeds (spends portal's tiny ETH into a claim on Base) or reverts
  (loses only Ink gas ~$0.0003). No user approvals, no principal, no lock.
- `0x8763` call with current 0 balance reverts/transfers 0; do not broadcast expecting value.
- If a copycat drains `0x51d3` first, preflight/revert stops the tx; only gas lost.
- Do not bother repatriating the $0.11 claim; fixed bridge/CEX costs approach or exceed it.
