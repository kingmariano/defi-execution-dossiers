# EX-261 Kame Aggregator — guarded broadcast package (NO-GO)

**Do not broadcast for profit.** At fresh Sei pin block **251600573** all six residual
victims identified in the dossier have **zero token balance**: they were swept together
in transaction `0x6e847c89a096e10191c05b81f215dc91c9b7e1d46d34baa21ef05ac05f39a35b`
(block **251419354**, multicall `0xca11bde05977b3631167028862be2a173976ca11`), and an
Approval-log scan from the dossier pin 251195029 to 251600573 found **0 new approvals**
to router v1 or v2. The exploit primitive is still live (the fresh-pin fork test drains a
synthetic victim), but the live extractable value is **$0**.

## Files

- `foundry.toml` — solc 0.8.28, no vendored libs.
- `script/EX261Drain.s.sol` — guarded Foundry script. `DRY_RUN` defaults to true. Reads
  `ROUTER_VERSION` (`v1|v2|v2_alt`), `TOKEN`, `VICTIM`, optional `AMOUNT` and `RECIPIENT`.
  Preflights chain id, router codehash, locked owner (`0x4e59…956C`), victim balance and
  allowance; aborts if balance is zero. Broadcast requires `PRIVATE_KEY` from env plus
  explicit confirmation flags and forces recipient = `vm.addr(PRIVATE_KEY)`.
- `test/EX261FreshFork.t.sol` — fresh-pin fork proof (3 tests) showing known victims are
  drained, a synthetic victim is still drainable through deployed v1/v2, router v2's
  locked 12.395875736223585727 SEI is immovable, and a zero-allowance negative control
  reverts.
- `unsigned_tx.json` / `calldata.txt` — unsigned template for the WETH victim drain
  (kept for audit/reproduction only; live balance 0, script aborts before use).
- `run.sh` — preflight + dry-run default; `--broadcast` requires explicit confirmation.
- `submit.sh` — wrapper calling `run.sh --broadcast`.

## Exact commands

Dry-run (simulation only; no key; currently aborts by design because victim balance = 0):

```bash
cd execution-campaign/reports/EX-261-kame-aggregator-arbitrary-executor/broadcast
RPC_URL="${RPC_URL}" ./run.sh --dry-run
```

Run fresh-pin fork proof:

```bash
cd execution-campaign/reports/EX-261-kame-aggregator-arbitrary-executor/broadcast
SEI_RPC="${RPC_URL}" forge test -vv
```

Broadcast (only if a new victim with nonzero balance and allowance is independently
verified; requires env confirmation; never commit keys):

```bash
cd execution-campaign/reports/EX-261-kame-aggregator-arbitrary-executor/broadcast
RPC_URL="${RPC_URL}" \
TOKEN=0x... VICTIM=0x... ROUTER_VERSION=v1 \
CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX261 \
ACKNOWLEDGE_NO_GO=YES_I_ACCEPT_ZERO_RESIDUAL \
PRIVATE_KEY="${PRIVATE_KEY}" \
./submit.sh
```

## Addresses (Sei mainnet chain 1329)

- Router v1: `0x1415E8eeC45DAE07E7bBdf57A88ea0a309233617` (2,111 B, keccak `0x228d5175…93d514d`)
- Router v2: `0x14bb98581Ac1F1a43fD148db7d7D793308Dc4d80` (2,097 B, keccak `0x39f39338…90900a`)
- Router v2 alt: `0x9B3Efd04E573cC674AaDb32679d6cCeE24502917` (2,097 B, keccak `0xa55b11e2…3f0c2590`)
- Locked owner of all routers: Arachnid CREATE2 proxy `0x4e59b44847b379588920cA78FbF26c0B4956C`
- Drained victims used in template: WETH `0x160345fC359604fC6e70E3c5fAcbdE5F7A9342d8`,
  victim `0x8C18A9678db391A7b7471E4132aF515e0feDd2Be` (0 balance at pin 251600573).

## Expected output / abort conditions

- Dry-run/fork at pin 251600573 expects: `ABORT: NO LIVE VICTIM BALANCE — … NO-GO, expected net $0`
  (run.sh exit 1) and fork test `3 passed`.
- Broadcast aborts if: wrong chain id (must be 1329), router codehash/owner mismatch,
  victim balance 0, allowance 0 or below amount, missing `CONFIRM_BROADCAST`,
  missing `ACKNOWLEDGE_NO_GO`, missing `PRIVATE_KEY`, or `RECIPIENT != vm.addr(PRIVATE_KEY)`.
- Explorer: `https://seitrace.com/address/0x1415E8eeC45DAE07E7bBdf57A88ea0a309233617`
  and `https://seitrace.com/tx/0x6e847c89a096e10191c05b81f215dc91c9b7e1d46d34baa21ef05ac05f39a35b`.

## Private mempool / ordering

Sei has no documented Flashbots Protect / MEV Blocker endpoint. Use a direct/own archive
node or private RPC provider (not a shared public mempool endpoint), pre-simulate locally,
and submit one atomic tx. A copycat can see the victim allowance/balance and send an
identical `swap` first; worst-case loss is gas only (~$0.0002 at 55 gwei) because the tx
holds no principal. For current state the attack is pointless (all known victims at 0).

## Rollback / exit plan

No token principal is transferred to the attacker until the `transferFrom` succeeds; a
failed/reverted tx is atomic and loses only gas. After a successful drain, swap WETH/WSEI
on DragonSwap (WETH/USDC pool ~$39.7k, WSEI/USDC ~$4.05M) or bridge via Stargate/CCTP v2
or CEX fallback; see `REPORT.md` §2. Do not send funds to fund gas for this NO-GO path.
