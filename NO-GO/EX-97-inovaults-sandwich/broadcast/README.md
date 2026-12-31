# EX-97 InoVaults sandwich — guarded broadcast package (NO-GO at pinned state)

**Status:** NO-GO / `no_go` because there is **no pending authenticated ticket prefix** at the pinned Cronos
block 113836948 (all 17 escrow rounds have `validated == lastSeq`), and the prefix cannot be manufactured
permissionlessly: ticket purchase needs an `NftPlayAuthorization` EOA signature and checkpoint needs the
`LOCK_SIGNER` EOA signature. This package is complete and guarded for audit/reproduction; default mode is
read-only preflight. **Do not broadcast unless a fresh preflight shows a pending prefix exists and you have
re-evaluated the live economics.**

## Addresses (Cronos mainnet, chain id 25)

| Role | Address |
|---|---|
| USDC (native, 6 decimals) | `0x3D7F2C478aAfdB65542BCB44bCeeC05849999d2D` |
| CANDY (18 decimals) | `0x06C04B0AD236e7Ca3B3189b1d049FE80109C7977` |
| XTC (18 decimals) | `0xe45Fe733bC8617FA6Dac8437Fc44B5ffFA949991` |
| NftMarket proxy | `0x681CbdC19d25705A03E71D431CC47693c69f0299` |
| NftMarket impl (code hash `0x4bd9...3bac`) | `0x36EFd0ade5d76D86639D25667749623AF0C2866D` |
| InoSwapPoolAdapter | `0x5FE01caeE2389c9D71ee0F7b26a938167cf21bd4` |
| NftGame proxy / impl | `0x750DFB2EE21e9cEb361fdb7bAe2C74AD8D427a51` / `0x1c6d6f18eb34ae3868b5730ed31475513ed8e953` |
| NftTicketEscrow proxy / impl | `0x4253fbD3c0DbdaD1919F1aAA8e69F63E8A9DeaFa` / `0x77b1c3A0a4736e0bE626531eeB6e7cD87cECce30` |
| NftRoundVault proxy / impl | `0x0F7AA5b029d86596f44875F98EfD9713F9C377B4` / `0x8D64831e93915eD53D87ef859892284AFBf942F9` |
| VVS V2 USDC/WCRO pair (flash lender) | `0xB2C5CA2ca47cc26575aC89EDc15CA4Af5744cfDB` (reserve 472.616999 USDC at pin; 0.3% fee; `vvsCall` callback) |
| VVS V2 CANDY/WCRO pair | `0x56E0eBFAcAa3A4b627cA1a5EaC888a4d8B03181b` |
| VVS V3 USDC/WCRO 0.05% pool | `0xdfb44dbf836967994b2de2bd7865bc32360c5631` |

## Files

- `src/InoAttack.sol` — atomic own-capital sandwich executor (`attack(round, through, frontIn, tokenOut)`); enforces `marketFloorBps==0`, adapter unchanged, game not deactivated, open pending prefix `validated < through <= lastSeq`, chunk ≤100, profitable exit; reverts atomically otherwise.
- `script/Preflight.s.sol` — read-only fork preflight on `RPC_URL`; aborts if the bug is fixed or no pending prefix exists.
- `script/Deploy.s.sol` — deploys `InoAttack` (simulation by default; broadcast only with `--broadcast` passed by `run.sh deploy` after `CONFIRM_BROADCAST=YES`).
- `script/Execute.s.sol` — calls `attack` on `ATTACK_CONTRACT` (simulation by default; broadcast only with `CONFIRM_BROADCAST=YES` and `PRIVATE_KEY` in env).
- `unsigned_tx.json` — unsigned tx template (`chainId 25`, calldata example `attack(15,26,20000000,CANDY)`); fill `to/from/nonce` after deploy; never put a key in it.
- `run.sh` — default `preflight` (dry-run, no signing); `deploy` / `execute` are explicit broadcast actions requiring `CONFIRM_BROADCAST=YES`.
- `submit.sh` — guarded wrapper requiring `CONFIRM_BROADCAST=YES` then `run.sh execute`.

## Environment variables (names only; never commit values)

`RPC_URL` (Cronos RPC; no key-bearing URL in files), `ATTACKER_ADDRESS` (dry-run sender / recipient of USDC),
`ROUND`, `THROUGH`, `FRONT_IN` (raw 6-dec USDC units, e.g. `20000000` = 20 USDC), `TOKEN_OUT`
(`CANDY` for round 15), `ATTACK_CONTRACT`, `PRIVATE_KEY` (only for real broadcast, read inside Foundry via
`vm.envUint("PRIVATE_KEY")`; never printed), `CONFIRM_BROADCAST=YES`.

## Exact commands

```bash
export RPC_URL="<Cronos mainnet RPC URL>"

# 1) Dry-run preflight (default; no key needed, nothing signed/broadcast)
./run.sh preflight

# 2) Simulate deployment against live/fork state without broadcasting
ATTACKER_ADDRESS=0xYourAddress forge script script/Deploy.s.sol:Deploy --rpc-url "$RPC_URL"

# 3) Real deployment (requires explicit env confirmation; key stays in env)
export CONFIRM_BROADCAST=YES PRIVATE_KEY="<your key>"
./run.sh deploy
# copy the emitted InoAttack address into ATTACK_CONTRACT

# 4) Real atomic attack only if a fresh preflight passes / pending prefix exists
export ATTACK_CONTRACT=0x<deployed> ROUND=15 THROUGH=<pendingThrough> FRONT_IN=20000000 \
       TOKEN_OUT=0x06C04B0AD236e7Ca3B3189b1d049FE80109C7977
./run.sh execute
# or ./submit.sh (same guarded confirmation)
```

## Expected output at pinned state

`./run.sh preflight` prints chain id 25, reads `marketFloorBps()=0`, `ADAPTER()=0x5FE0...`, `deactivated()=false`,
`rounds(15)=(lastSeq=25, validated=25, cash=0, closed=false)` and exits with:

`ABORT: no pending authenticated prefix (validated==lastSeq or zero) - NO-GO at pin`

This is evidence of the absent trigger; no transaction is signed or sent. Historical fork reproduction
(`evidence/fork_tests.log`) at archived block 112984658 confirms the bug when a prefix existed:
20 USDC front-in -> 22.630307 USDC final (+2.630307 before gas; control 19.733399 = -0.266601);
VVS pair flashloan 20 USDC -> 2.570126 net after 0.060181 fee. Live fork with synthetic 75-ticket pending
prefix (cheatcode state, not live) gives gross +109.973215 at 480 USDC front / +119.711922 at 950 USDC and
flash-borrow 450 USDC gives +107.390950 after 1.354063 fee, proving conditional economics but not a live gate.

## Abort conditions (any one => do not broadcast)

- `marketFloorBps() != 0` (bug fixed), `ADAPTER() != 0x5FE01...`, `deactivated() == true`, any pause/series pause.
- Round `closed == true`, `validated == 0`, `validated == lastSeq` (no pending authenticated prefix), or requested `THROUGH` outside `(validated, lastSeq]` / chunk >100.
- `GAME.processValidated(round, through)` reverts (`through > answeredUpTo`, `BadState`, `BadInput`, `NotBridge` etc). The whole tx reverts atomically; only gas is spent.
- Exit quote / back-run returns `<= frontIn` (`NoProfit` revert).
- Any code hash/implementation slot, SAFE/pause status, or adapter route changed from pin.

## Private mempool / submission route

Cronos EVM (chain id 25) has **no verified public private mempool/relay** (Flashbots Protect, MEV Blocker, Merkle,
Titan are Ethereum-only; bloXroute/Relay do not expose a verified Cronos private tx endpoint). Submit directly
to a trusted Cronos RPC/validator via `./run.sh execute`; keep the sandwich in **one atomic transaction** so a
copycat cannot steal half the sequence. Residual risk: public pending tx can be copied/bundled by a validator or
searcher; because the exploit is atomic, a copied tx landing first causes yours to revert (loss = gas only).
If the operator has a private validator RPC, point `RPC_URL` at it; do not submit via a public explorer.

## Funding / repatriation (see `../REPORT.md` §2 for exact live quotes)

- ETH/Ethereum -> Cronos: Relay (chain id 25 listed, native USDC `0x3D7F...` supportsBridging=true, base
  deposit fee 0 bps, withdrawal fee 1 bps) or live-quoted Symbiosis USDC->USDC.e (`500 USDC -> 499.105312
  USDC.e`, fee 0.25 USDC + price impact; then VVS V3 fee-100 pool `0xe384...` to native USDC). Swap a few
  dollars to WCRO/CRO for gas.
- Cronos -> Ethereum: Relay native USDC withdrawal fee 1 bps (exact solver quote requires Relay API key;
  UNVERIFIED spread, budget $0.50), fallback Kraken CRO/USD or split Symbiosis/CEX.
- Rollback/exit: no funds custody in `InoAttack`; failed attack reverts atomically to caller's USDC; if
  deployed and no prefix, do not call `attack`; no withdrawal function needed because no residual funds are
  intentionally held (any accidental tokens sent can be ignored or swept only by contract code; do not send
  funds to it outside `attack`).

## Explorer

- Cronos: `https://explorer.cronos.org/address/<address>` and `https://explorer.cronos.org/tx/<hash>`
- Verification hashes and live reads: `../evidence/live_state_full_pin_113836948.json`, `../evidence/liquidity_and_pools_pin_113836948.json`, `../evidence/gates_and_auth_pin_113836948.json`, `../evidence/fork_tests.log`.
