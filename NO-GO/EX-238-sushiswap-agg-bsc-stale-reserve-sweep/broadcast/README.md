# EX-238 broadcast package — SushiSwap RouteProcessor12 BSC stale WBNB reserve sweep

> **VERDICT: NO-GO (category `no_go`). Do not broadcast.**
> Fresh BSC pin **142278764** (2026-12-30T01:20:40Z, hash `0xe3843b8bc8c98da240fababc7e06133f4ceb6fcaabbb1eb95b3c8b1f7de0881d`):
> RP12 `0xB365…9091` holds 14,792,243,769,110,891 wei WBNB with reserve
> 14,304,503,128,500,581 wei → excess **487,740,640,610,310 wei = 0.00048774064061031 WBNB**,
> worth **$0.22229** at live Pancake V2 $455.7487/BNB. Fork-proven sweep succeeds and leaves
> the reserve untouched. Net on BSC after gas (~$0.01077) is **~$0.2082** (swap to USDT) or
> **$0.2115** (keep BNB), far below $5; one-shot (no loops); ETH↔BSC bridge fixed fees ($1–$4
> round-trip) exceed the entire gross, so ETH-treasury net is **negative/$0**. This package is
> provided so the path is auditable/reproducible; broadcast is double-gated and discouraged.

## Addresses / chain (BSC mainnet, chain id 56)

| Role | Address |
|---|---|
| RouteProcessor12 (target) | `0xB36599414542F6630d411485d968f25592cA9091` |
| WBNB | `0xbb4CdB9CBd36B01bD1cBaEBF2De08d9173bc095c` |
| WBNB reserve slot | `0x12e29a131c0bbcca3a0d6d133cfeb10f0eb15a8f78a0480fcf3c2fe363eeb04f` (`keccak256(abi.encode(WBNB, 0xe4d917799bfa17adc9f13c6ed3a66a72ab8172d9c09a1a59d42fce76948395c7))`) |
| Pancake V2 WBNB/USDT pair | `0x16b9a82891338f9bA80E2D6970FddA79D1eb0daE` |
| Sibling RP13 (1 wei WBNB gap only) | `0x82595Fc9B72C0A3e5E0D4d83759cB3E56191BeFb` |

Explorer: https://bscscan.com/address/0xB36599414542F6630d411485d968f25592cA9091 · https://bscscan.com/address/0xbb4CdB9CBd36B01bD1cBaEBF2De08d9173bc095c · https://bscscan.com/address/0x16b9a82891338f9bA80E2D6970FddA79D1eb0daE

## Files

- `foundry.toml` — standalone Foundry config (solc 0.8.24, via_ir, no vendored libs).
- `src/FakePool.sol` — fake Uniswap-V3-style pool; its `swap` calls `RP12.uniswapV3SwapCallback(gap,0,data)` and forwards received WBNB to the sink.
- `script/Exploit.s.sol` — no-dependency Foundry script. `DRY_RUN=1` (default) selects a local fork of `RPC_URL`, pranks a local actor, computes live `balance − reserve`, deploys FakePool, calls `processRoute` selector `0x01a8a270`, unwraps WBNB, and emits `SweepRun`. `DRY_RUN=0` uses `vm.startBroadcast(PRIVATE_KEY)` from env. Aborts unless live gap equals pinned `487740640610310` wei.
- `run.sh` — guarded runner; default `--dry-run` (no key required); `status` read-only; `--broadcast` requires double acknowledgement + `PRIVATE_KEY` + `PRIVATE_RPC_URL` (chain id 56).
- `submit.sh` — wrapper for `run.sh --broadcast` with identical gates.
- `unsigned_tx.json` — unsigned calldata/route template (no key, nonce, signature, or gas fields).

## Environment variables (names only)

| Variable | Required | Meaning |
|---|---|---|
| `RPC_URL` | status/dry-run | BSC mainnet RPC (chain id 56); read via env only, never store key-bearing URL in files |
| `PRIVATE_KEY` | `--broadcast` only | Signer key (0x hex), read from env only; must be unset for `--dry-run` |
| `PRIVATE_RPC_URL` | `--broadcast` only | Private/validator BSC RPC (bloXroute BSC Protect/BDN, 48Club, NodeReal, own node); chain id 56 checked |
| `CONFIRM_BROADCAST` | `--broadcast` only | Must equal `YES_I_UNDERSTAND` |
| `ACKNOWLEDGE_NO_GO` | `--broadcast` only | Must equal `YES_I_UNDERSTAND_NET_0_21_USD` |

No key, mnemonic, or key-bearing RPC URL is stored in this package.

## Exact commands

```sh
cd execution-campaign/reports/EX-238-sushiswap-agg-bsc-stale-reserve-sweep/broadcast
export RPC_URL="<bsc-mainnet-rpc>"          # env name only; chain id 56
./run.sh status                             # read-only preflight, no key
./run.sh --dry-run                          # local fork simulation, no key, no broadcast

# NOT RECOMMENDED (NO-GO; double-gated):
export PRIVATE_KEY="<signer-key-in-env>"
export PRIVATE_RPC_URL="<private-bsc-rpc-env>"
export CONFIRM_BROADCAST="YES_I_UNDERSTAND"
export ACKNOWLEDGE_NO_GO="YES_I_UNDERSTAND_NET_0_21_USD"
./run.sh --broadcast
```

No command contains a key; values come from environment variables only.

## Expected output (live validation at block 142288227)

```
EX-238 preflight (NO-GO): chain=56 block=142288227 RP12=0xB36599414542F6630d411485d968f25592cA9091 codehash=0xfd8f99600f5116c93bb79d5f766d30168f25aa396798519f596a23119558e977
  WBNB_balance=14792243769110891 WBNB_reserve=14304503128500581 gap=487740640610310 wei
DRY-RUN local fork simulation only (no broadcast).
...
emit SweepRun(actor: 0x...bEEF, dryRun: true, rpBalanceBefore: 14792243769110891, reserve: 14304503128500581, requested: 487740640610310, wbnbReceived: 487740640610310, rpBalanceAfter: 14304503128500581, bnbAfter: 1000487740640610310)
Script ran successfully.
```

## Preflight checks and abort conditions

1. `RPC_URL` unset or chain id ≠ 56.
2. RP12 codehash ≠ `0xfd8f99600f5116c93bb79d5f766d30168f25aa396798519f596a23119558e977` (upgraded/fixed).
3. No WBNB gap (`balance <= reserve`), or gap ≠ `487740640610310` wei (state changed; re-derive economics).
4. `PRIVATE_KEY` set during `--dry-run`.
5. `--broadcast` without `CONFIRM_BROADCAST=YES_I_UNDERSTAND`, `ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_NET_0_21_USD`, `PRIVATE_KEY`, or `PRIVATE_RPC_URL`; or private RPC chain id ≠ 56.
6. Forge simulation revert (e.g., FakePool callback rejected, reserve guard out of balance).

## Economics / cross-chain

- Gross = 0.00048774061061031 WBNB = $0.22229 at $455.7487/BNB (Pancake V2 pair at pin).
- Gas: ~472,548 gas × 0.05 gwei = 0.0000236274 BNB = $0.01077; unwrap + Pancake swap adds ~120k gas (~$0.00273) + 0.25% fee (~$0.00056) → net on BSC ~$0.2082 (or $0.2115 keeping BNB).
- **ETH → BSC:** Relay (`relay.link`, deposit contract `0x4cd00e387622c35bddb9b4c962c136462338bc31` on Ethereum; prior live sample 0.15 ETH → 0.4991 BNB, ~1 s) or deBridge DLN DlnSource `0xeF4fB24aD0916217251F553c0596F8Edc630EB66` (flat **0.001 ETH** + ~4 bps, ~minutes); fallback Stargate/CEX. **BSC → ETH:** swap BNB→USDT on Pancake V2 `0x16b9…0daE`, Relay/deBridge back (prior flat **0.005 BNB** + ~4 bps); fallback Stargate BSC USDT pool `0x138EB30f73BC423c6455C53df6D89CB01d9eBc63`/CEX. Fixed round-trip fees > $1 exceed gross $0.22; ETH treasury net is negative/$0. Fresh quotes UNVERIFIED (Relay API HTTP 429 on 2026-12-30; prior live sample cited).
- Flashloan: unnecessary — zero principal; Aave V3 BSC Pool `0x6807dc923806fE8Fd134338EABCA509979A7e0cB` WBNB aToken `0x9B00…4Df9` has 124,924.075 WBNB and 5 bps fee, but borrowing adds fee with no added sweep; gap-sized fee would be 0.000000243870320305 WBNB.

## Private mempool / ordering

BSC has no canonical Flashbots Protect default. Use **bloXroute BSC Protect/BDN**, **48Club validator route**, **NodeReal private mempool**, or your own node as `PRIVATE_RPC_URL`. Command: `CONFIRM_BROADCAST=YES_I_UNDERSTAND ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_NET_0_21_USD PRIVATE_RPC_URL=<private-bsc-rpc> ./run.sh --broadcast`. Without one, a single atomic tx via trusted RPC is the minimum; a public searcher can copy the public sweep calldata and race you (worst case gas ~$0.011 lost).

## Rollback / exit plan

If FakePool deployment lands but `processRoute` fails: gas (~300k gas) is lost; FakePool holds 0 tokens; abandon/retry. If `processRoute` succeeds: WBNB is delivered directly to signer; script calls `WBNB.withdraw(gap)` to unwrap to BNB and emits `SweepRun`; if unwrap fails, WBNB remains in signer wallet and can be swapped via Pancake V2. No approvals, no locks, no other user funds.
