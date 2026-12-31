# EX-153 P2PFlip — broadcast package (Matchain 698) — **NO-GO / no_go**

> Do not broadcast. Default mode is read-only preflight + fork verification. Broadcast requires
> `CONFIRM_BROADCAST=YES` **and** `CONFIRM_NO_GO_OVERRIDE=YES`, a live `FLIP_ID`, and interactive
> confirmation. Keys/RPC come from environment variables only; nothing secret is stored here.

## Facts

- Current proxy: `0xb71348d7035bC86bbb82471d2963789863E64b60` (ERC1967Proxy 170 B, codehash `0x864cc9ad…36a6`)
- Implementation v2: `0x035B9134c1e561c8436d6C940423D9618514c43D` (`CoinFlipGame` v2, 19,011 B, codehash `0xcdb4e00a…5cbf`)
- Owner/feeRecipient EOA: `0x8C5e70A65F6Ad1cAe7f9F242e43eE40116d5AF43` (code length 0, nonce 10)
- Approved tokens: USDT `0xB6dc6C8b71e88642cEAD3be1025565A9eE74d1C6` (6d, min 1 USDT), MAT `0x44a83a012B926853DFc1BBE2ec5BEf37126067e8` (18d, min 0.1 MAT)
- Fresh pin checked: Matchain block **190099567** hash `0x1a3080a96d7e84524c83d9538b0d0d00d485f1998dd44bbf1cf25f350ed0a3ad` (2026-12-24T19:56:28Z); dossier pin 189735117 reproduced (`live_state.json`).
- Explorer: https://matchscan.io/address/0xb71348d7035bC86bbb82471d2963789863E64b60
- MSwap USDT/WBNB pair (flash lender): `0xD79C8dCd2400c602CF1eC6a4371DEBEf1210C792` (USDT reserve 964.544353)

## Live state blocker (why NO-GO)

- `activeFlipCount() = 0`; `nextFlipId() = 460`; `getActiveFlipIds()` empty.
- `nextFlipId` unchanged from dossier pin 189735117 → zero flips created in 364,450 blocks (~25.3 h).
- Last flip #459 `createdAt = 1751984249` (2025-07-08T14:17:29Z), 534 days before fresh block; historical flips 450–459 all 0.1 MAT and resolved. **No victim flip exists; fail verdict is verified on-chain.** Cannot manufacture a third-party flip permissionlessly.
- Conditional core bug is confirmed on fork bytecode: on a losing block the helper reverts the whole `acceptFlip`; on a winning block it gets `2X - 1%·(2X)?` fee = 1% of X → payout `2X - 0.01X`, net own capital `+0.99X`. Minimum 1 USDT flip net `$0.99` (<$5); min 0.0001 BNB flip net `$0.045` (<$5). None live.

## Files

| File | Purpose |
|---|---|
| `src/SelectiveAcceptor.sol` | Helper contract: `attackNative`/`attackToken` call `acceptFlip`, read winner, revert `Lost()` on loss (rolls back everything), on win withdraw and forward all proceeds to owner; owner-only; sweep. |
| `src/P2PFlipAttack.s.sol` | Guarded Foundry script reading `PRIVATE_KEY`, `FLIP_ID`, optional `HELPER_ADDRESS`; codehash guards; verifies active flip; uses `vm.startBroadcast` and deploys helper if needed. |
| `test/P2PFlipForkVerification.t.sol` | Fork tests at block 190099567: live state/no victim, native & USDT selective-revert, min 1 USDT, MSwap flash-swap pair + end-to-end flash-loan selective-revert attack, honest/cancel accounting. |
| `run.sh` | Default `--dry-run` preflight + fork tests; `--broadcast` refuses when `activeFlipCount==0`, requires `FLIP_ID` + env confirmations. |
| `submit.sh` | Submission wrapper; requires active flip + confirmations. No private relay on Matchain; direct/sequencer RPC. |
| `unsigned_tx.json` | Unsigned example calldata (placeholder EOA `0x...a11c`, hypothetical flip 460), not signed, do not broadcast. |
| `lib/forge-std/` | Vendored test framework (not listed in `verdict.json.files`). |

## Commands

```bash
# 1) Read-only preflight + fork verification (no key needed)
cd execution-campaign/reports/EX-153-p2pflip-loss-revert/broadcast
RPC_URL=https://rpc.matchain.io ./run.sh --dry-run
# expected: 6/6 fork tests PASS; prints activeFlipCount=0 and DRY-RUN COMPLETE ... NO-GO

# 2) Broadcast only if a live third-party flip exists (not the case now)
export RPC_URL="<your Matchain RPC URL>"
export PRIVATE_KEY="0x..."          # env only; never commit or pass in argv
export FLIP_ID=460                  # must be a live active flip
export CONFIRM_BROADCAST=YES
export CONFIRM_NO_GO_OVERRIDE=YES
./run.sh --broadcast
# or: ./submit.sh
```

Environment names: `RPC_URL` (or `MATCHAIN_RPC_URL`), `PRIVATE_KEY`, `FLIP_ID`,
`HELPER_ADDRESS` (optional reuse), `CONFIRM_BROADCAST`, `CONFIRM_NO_GO_OVERRIDE`, `PIN_BLOCK`.

## Preflight checks and abort conditions

- chain id == 698; proxy codehash == `0x864cc9ad…36a6`; implementation codehash == `0xcdb4e00a…5cbf`.
- On `--broadcast`/`submit.sh`: `activeFlipCount() != 0`; script requires `!flip.resolved && !flip.cancelled && flip.acceptor == 0 && flip.amount > 0 && flip.creator != attacker`; token path requires attacker balance/allowance; native path requires `attacker.balance >= flip.amount`.
- Abort if no active flip, wrong chain/codehash, or state changed. Current live state aborts at `activeFlipCount=0`.

## Expected output

- `--dry-run`: 6/6 tests PASS; fork gas: native losing 178,426 / winning 201,567; USDT losing 246,571 / winning 286,725; flash swap 1 USDT repays 1,003,010; flash selective-revert on 10 USDT profit 9,869,909 units (9.869909 USDT).
- On live broadcast (only if victim flip exists): losing block reverts attack tx (`Lost()`), only gas ~$0.0001-0.0002 lost; winning block resolves flip, withdraws, forwards payout to attacker; a newly deployed helper stays deployed with zero balance (owner can sweep/reuse via `HELPER_ADDRESS`).

## Private mempool / ordering

Matchain is a centralized-sequencer L2; no verified Flashbots Protect / MEV Blocker / bloXroute / Merkle / Titan endpoint for chain 698. Submit through the official/trusted sequencer RPC (or your own node). Each attempt is a single atomic tx: accepting and resolving occur in the same transaction; loss reverts all state and returns stake. Copycats with different acceptor addresses get a different `keccak(prevrandao, blockhash(n-1), timestamp, acceptor)` outcome; they can only take the flip if their own acceptor wins. Worst case attacker loses only gas for failed attempts; retry across blocks.

## Rollback / exit plan

- Losing attempt: transaction reverts; attacker's stake (native value or ERC20 `transferFrom`) is rolled back automatically; no helper balance/pending withdrawal.
- Winning attempt: helper immediately calls `withdraw` and forwards all native/token balance to owner; helper ends with 0.
- Helper deployment tx alone (if attack reverts): helper has no funds and owner-only `sweep(token)` can recover accidental transfers. Reuse or ignore; no funds are locked in the game.
- A third-party creator can call `cancelFlip` before any winning accept; race is on-chain and only gas is lost on a failed/reverted attempt.
