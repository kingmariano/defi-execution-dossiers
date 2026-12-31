# EX-93 — moto.fun graduation MOTO buyback sandwich — guarded broadcast package

**Verdict: NO-GO (`no_go`) at current state — do not broadcast blindly.**

The 400 bps `_motoFloor` tolerance is real and the MOTO/WETH pool is only 1.864879247473568532
WETH deep, but at fresh pinned block **26702554** there are **0 Frozen tokens** (70 Trading,
6 Graduated, 76 total), and no new launches/trades since the dossier block. The attack requires
a third party to first buy a curve token to its floor and set `status == Frozen (2)`. Forcing
that floor yourself costs ~4.0486 ETH (~$6,194, >$500 budget) and loses at least 0.6436 ETH
(~$985) in the tested/optimized sweep. Therefore the live trigger is gated on another actor.

**If a floor-hitting buy does occur**, the post-freeze action is permissionless and atomic in
one transaction: front-run `WETH -> MOTO` with **0.0522 WETH** through the FeeRouter, call
`LaunchpadCurve.graduate(token)` (taking the 0.015 ETH keeper bounty), then sell all MOTO back
to WETH. Fork-proven at block 26702554 on token `0x95F9203951D06abaB5EeEc516A8F526295Bc86Fe`:
gross PnL **+0.168139967806585468 ETH** (including 0.015 bounty), gas 2,213,738; net at live
basefee + 1 gwei tip ≈ **+$253.0** (≈ +0.16538 ETH / +$253.03; basefee-only net $256.42).
At x=0.0525 ETH `graduate` reverts by the floor check; the dossier's claim that x=0.05 reverts
is wrong (x=0.05 succeeds for +0.147124 ETH ex-bounty / +0.162124 incl. bounty).

## Pinned state / addresses (Ethereum mainnet, chain id 1)

- Fresh pin: **26702554** (`0x1b1dc01c98b4408d9c286bbe9ca49f0c9ccfabe2fef39dae3489f9a5539e9561`,
  timestamp 1798143359 / 2026-12-24T20:15:59Z); supplemental re-reads at 26702579/26702585
  identical (pair reserves unchanged since dossier block 26692000).
- `LaunchpadCurve` proxy `0xb65b67e986d7B097652920d72202F2c78319BC2C` (141 B, keccak
  `0x71131682db44515d01a428f2cab13c0e7a03b9ed31a77eebb3e134e28c6376f3`) → impl
  `0xbd0b76c22cb7e918a826d59a80faf366552b0a2c` (24,144 B, keccak
  `0x390f270a27bca54bd8c81633a36a7dcba960a8849ab035423f85a81e965249f8`).
- `MOTO` `0xBd965230588EAA536dE6aA45E8ebbc01638535e0`;
  `WETH` `0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2`;
  pair `0x302C53B6176F750e5547D775645dc8778524fCc1` reserves:
  MOTO `125,575,251.700622499582398916`, WETH `1.864879247473568532`, timestamp 1798010999.
- `FeeRouter` `0x9f846ef584FD44D075B5E8dF00dDB4416da61a80` (`protocolFeeBps=70`);
  factory `0x81C9CBC47d700dA1777aBd831D8dA3f526DfAe24` (`swapFeeBps=30`);
  `maxTwapDeviationBps=400`, `graduationBounty=0.015 ETH`, launches/buys not paused.
- Curve checkpoints stale: `motoPriceTimestampLast=1795494347`,
  `Prev=1795494083`; `twapRef()` returns `(false,0,0)` at pin. `pokePriceCheckpoint()` is
  permissionless: poke, wait 181 s, poke again gives a valid 3-minute TWAP window.

Explorer: https://etherscan.io/address/0xb65b67e986d7B097652920d72202F2c78319BC2C

## Env vars (names only; never commit values or paste keys into commands)

| Env | Purpose |
|---|---|
| `PRIVATE_KEY` | 0x-prefixed 32-byte Ethereum key (read by Forge `vm.envUint`) |
| `RPC_URL` | Ethereum mainnet RPC for reads/simulation (chain id must be 1) |
| `TARGET_TOKEN` | Curve token; default `0x95F9203951D06abaB5EeEc516A8F526295Bc86Fe` (must be status=2 Frozen) |
| `FRONT_WETH` | WETH/ETH front-run size; default `0.0522ether` (accepted max boundary ~0.0522-0.0525) |
| `PRIVATE_RPC_URL` | Private RPC for broadcast only: Flashbots Protect `REDACTED`, MEV Blocker `https://rpc.mevblocker.io`, or bloXroute/builder RPC |
| `CONFIRM_BROADCAST` | Must be exactly `YES` for `./submit.sh --broadcast` |
| `DRY_RUN` | Set `1` by `submit.sh` for simulation (script then deals test ETH and pranks sender) |

## Exact commands

```bash
cd execution-campaign/reports/EX-93-moto-fun-thin-moto-pool-sandwich/broadcast
set -a; . ../../../../.env; set +a
export RPC_URL="${ETH_RPC_URL:?set Ethereum mainnet RPC}"
export PRIVATE_KEY="${PRIVATE_KEY:?key in env only}"
export TARGET_TOKEN=0x95F9203951D06abaB5EeEc516A8F526295Bc86Fe
export FRONT_WETH=0.0522ether

# 1) DRY-RUN / preflight (default). At current state this ABORTS: token status is 1 Trading.
./submit.sh --dry-run

# 2) Only AFTER a third party has made TARGET_TOKEN Frozen (status=2) and you reviewed the dry run:
export PRIVATE_RPC_URL=REDACTED     # or https://rpc.mevblocker.io
export CONFIRM_BROADCAST=YES
./submit.sh --broadcast
```

Direct Forge equivalent (wrapper adds env/chain/status guards):

```bash
DRY_RUN=1 forge script BroadcastSandwich.s.sol --rpc-url "$RPC_URL" -vvvv
CONFIRM_BROADCAST=YES forge script BroadcastSandwich.s.sol --rpc-url "$PRIVATE_RPC_URL" --broadcast -vvvv
```

## Preflight checks and abort conditions

1. `cast chain-id --rpc-url "$RPC_URL"` must be `1`; wrong chain aborts.
2. EIP-1967 slot must point at impl `0xbd0b76c2...`; any upgrade aborts.
3. `curves(TARGET_TOKEN).status` must be `2` (Frozen); otherwise `submit.sh` and the script
   abort before any signature/broadcast. Current state: status=1 Trading; expected abort log
   in `../evidence/preflight_abort.log`.
4. `FeeRouter.protocolFeeBps()` must be `70` and factory `swapFeeBps()` must be `30`; else abort
   (floor math/fee assumptions changed).
5. `FRONT_WETH` must be in `(0, 0.2]` ETH; default 0.0522. If pool depth changed and the floor
   check is tighter, the atomic tx reverts `MotoOutBelowFloor` with no partial execution.
6. In live mode the sender must hold `FRONT_WETH` ETH for value plus gas; script checks balance.
7. After Frozen, also verify TWAP readiness: call `twapRef()`; if `ok==false`, poke
   `pokePriceCheckpoint()`, wait ≥181 s, poke again (permissionless; ~0.004 ETH gas) before
   sending the atomic sandwich. The dot-notation check is in README steps, not automatic.

## Private mempool / ordering / copycats

- **Post-freeze atomic path (this script):** submit `BroadcastSandwich.s.sol --broadcast`
  through Flashbots Protect (`REDACTED`) or MEV Blocker
  (`https://rpc.mevblocker.io`). Exact command:
  `CONFIRM_BROADCAST=YES ./submit.sh --broadcast` with `PRIVATE_RPC_URL` set (or
  `forge script BroadcastSandwich.s.sol --rpc-url "$PRIVATE_RPC_URL" --broadcast -vvvv`).
  The executor wraps/swaps/graduates/sells in one tx, so copycats racing for the same frozen
  token cannot interleave; the first included tx wins and all others revert or are unprofitable.
- **If you see the victim's floor-hitting buy in the public mempool (pre-freeze variant):**
  use a Flashbots bundle `[your WETH->MOTO buy, victim floor-buy tx, your graduate+backrun
  helper tx]` via `eth_sendBundle` (or bloXroute/Titan/Merkle bundle endpoint). If the victim
  submits through a private RPC you cannot see/order it; then the post-freeze atomic path above
  is the only route after inclusion (race against other searchers).
- Do **not** submit the front-run alone to the public mempool: a copycat can back-run it or
  graduate the token first, leaving you long MOTO in a 1.86 ETH pool. Worst-case loss on a
  standalone 0.0522 WETH front-run is up to ~0.0522 WETH + gas (~$80) if forced to unwind.

## Rollback / exit plan

- The executor is atomic: if `graduate` reverts (`MotoOutBelowFloor`), the entire tx reverts,
  no MOTO/WETH position is left, only gas is lost (~$0.8-4.2 at 0.25-1.25 gwei for 2.2M gas).
- The executor unwraps WETH and sends all ETH (sale proceeds + 0.015 bounty) back to the
  sender; no token approvals to external protocols persist beyond the tx and no funds remain
  in the executor (it is stateless besides the call).
- If a prior standalone front-run tx landed and the graduate failed, sell the MOTO balance
  back through FeeRouter path `[MOTO,WETH]` immediately; expected loss is the pair fee +
  slippage + gas on the round trip (bounded by the 0.0522 WETH front-run size).
- Profit is native ETH on Ethereum; no bridge/exit leg needed. Gas token is ETH itself.
