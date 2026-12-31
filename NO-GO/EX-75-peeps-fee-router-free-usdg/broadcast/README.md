# EX-75 — Peeps `PeepsProtocolFeeRouter` free A913 attribution (Robinhood Chain, chainId 4663)

**Verdict: NO-GO (`no_go`)** — the permissionless attribution bug is **real and still live**
(`balanceOf(A913)=3e18`, `reserved(A913)=0` at pinned block **143752595**, 2026-12-22T01:29:58Z),
but the dossier's $0.50 revenue is an order-of-magnitude token mispricing: the free asset
`0xA913C4C2F28AA7b0B15A7C6008a6e19Ff8Bf85c0` is an **18-decimal "Global Dollar"/"USDG" symbol clone**
with no usable liquidity (top V4 pool reserve ~$2.10, live price ~$0.000123; the only V3 USDG/WETH
pool `0x6596...` has `liquidity()=0`, 0.0000766 WETH and 561.8M A913). Canonical USDG on Robinhood
Chain is the **6-decimal** token `0x5fc5360D0400a0Fd4f2af552ADD042D716F1d168` (price ~$1.00026,
$8.05M USDG/WETH V3 pool `0x52e6...`), which the fee router does **not** hold. Claiming 0.5 A913 is
worth at most ~$0.00084 (using the stale empty-pool quote) vs $0.3699 creation fee + ~$0.099 gas =
**about -$0.468 on-chain for the core 3 calls (and about -$0.485 all-in including helper deploy + L1 funding gas)**. The package is complete and guarded for reproducibility; default is dry-run.
**Do not broadcast for profit.** Confirmation string: `YES_I_UNDERSTAND_EX75`.

## What the bug does (deployed bytecode unchanged at pin)

`PeepsProtocolFeeRouter` at `0xd72999F9feC33cDC16BcA790ED5C66026Dc81B1D` (8,563 B; runtime keccak
`0x905ae1d80da4028302064378e2e3a2455f9dcb1b1c01b5f12527098810dfe7d1`, identical at blocks 143000000,
143614000 and 143752595) exposes permissionless `notifyFees(launchToken, token0, token1, amount0, amount1)`.
`_distributeAsset` attributes any unreserved free ERC-20 balance to `plans[launchToken]`:

- `bal = IERC20(asset).balanceOf(address(this)); free = bal - reserved[asset];`
- `amount = amountCap == max ? free : amountCap; if (amount > free) revert InsufficientFreeBalance();`
- Plan.Normal: `refAmt = amount * 5 / 30` → attacker referrer gets 1/6; platform gets 5/6.
- `reserved[asset] += refAmt + platAmt` so second call has free=0 and is a no-op.

Attacker flow (3 transactions after helper deploy):
1. Deploy `PeepsClaimer` (referrer helper; factory's `SelfReferral` check requires `referrer != creator`).
2. `PeepsBondingV3Router.createToken{value: 0.00025 ether}(..., referrer=claimer, creator=sender)`.
   `PeepsBondingV3Factory` (`0x84A9...`) is `planFactory[factory]=true` on `PeepsFeeRouterBinderHub`
   (`0x3530...`), whose `feeRouter()` is `0xd729...`; it calls `setTokenPlan(token, Normal, referrer, creator)`.
3. `PeepsClaimer.notifyAndClaim(token, A913, free, minClaim)` calls `notifyFees` then `claim(A913)`
   and forwards the 0.5 A913 to the sender.

Fork proof at pin: `test/ForkProof.t.sol` (`forge test --fork-url "$RPC_URL" --fork-block-number 143752595 -vv`):
- `test_exploit_live_pin` PASS — claimable(referrer)=`5e17`, claim transfers `0.5e18` A913.
- `test_helper_contract_exploit_live_pin` PASS — `PeepsClaimer` path works for a single EOA key.
- Negative controls: no-referrer create → Plan.None, attacker claimable 0, claim reverts
  (`test_negative_control_no_referrer_no_attacker_claim`); create without notify → claimable 0 and
  claim reverts (`test_negative_control_no_notify_no_attribution`); second notify on another token
  cannot double-dip because free=0 (`test_negative_control_second_notify_cannot_double_dip`);
  WETH/FS901 free=0 (fully reserved) and canonical USDG6 balance=0 (`test_reserved_assets_have_zero_free`).

## Addresses (Robinhood Chain, chainId 4663)

| Role | Address |
|---|---|
| Target `PeepsProtocolFeeRouter` | `0xd72999F9feC33cDC16BcA790ED5C66026Dc81B1D` |
| Fee-router binder hub | `0x3530B6258979E648bC54DE131cdf49D4487B9735` |
| Bonding V3 factory (creationFee 0.00025 ETH) | `0x84A9Ac2A545B72efed12CD8E8EaB647Af0e3f303` |
| Bonding V3 router | `0x7aFbda8014507beF89385a61B2a81B8874FCE579` |
| Free asset (18-dec "Global Dollar"/"USDG", NOT canonical) | `0xA913C4C2F28AA7b0B15A7C6008a6e19Ff8Bf85c0` |
| Canonical USDG (6-dec; router holds 0) | `0x5fc5360D0400a0Fd4f2af552ADD042D716F1d168` |
| Platform (receives 5/6) | `0x364716c52a6e1EBF60B4e3dc6610dB1A1c852E7b` |
| Fee-router owner | `0xD13e31e26Cfe3235cCDC988e824A573aa6cb0A0E` |
| A913 minimal proxy implementation | `0x3de12ec4085edb23c512f28409ff5ef7c9dd15c5` |
| A913/WETH V3 pool (liquidity=0, unusable) | `0x65963a64d17909ef6b09e49bccb7bbbad3c5f5b5` |

Explorer: https://robinhoodchain.blockscout.com/address/0xd72999F9feC33cDC16BcA790ED5C66026Dc81B1D

## Environment variables (names only)

| Name | Required | Meaning |
|---|---|---|
| `RPC_URL` | yes | Robinhood Chain RPC (chain id must be 4663) |
| `PRIVATE_KEY` | yes | Broadcaster key (env only; never commit/echo) |
| `MIN_CLAIM` | no (default `500000000000000000`) | Minimum A913 claimed by helper (0.5e18) |
| `FREE_AMOUNT` | no (default live free balance) | Amount cap passed to `notifyFees` (must be <= free) |
| `PRIVATE_RPC_URL` | broadcast only | Optional submission RPC; defaults to `RPC_URL` (Robinhood has no private relay) |
| `CONFIRM_BROADCAST` | broadcast only | Must be exactly `YES_I_UNDERSTAND_EX75` with `--broadcast` |

## Exact commands

```bash
cd execution-campaign/reports/EX-75-peeps-fee-router-free-usdg/broadcast
export RPC_URL="https://rpc.mainnet.chain.robinhood.com"   # or any chain-id-4663 RPC
export PRIVATE_KEY="<your key>"                             # env only; never put on CLI or in files
./run.sh                                                    # DRY-RUN simulation (default)
CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX75 ./run.sh --broadcast  # actual broadcast (expected loss ~$0.47)
```

`submit.sh` is a guarded wrapper that delegates to `run.sh` with identical chain-id/preflight gates.

Expected preflight output at pin 143752595:
```
PREFLIGHT chain=4663 ... A913=0xA913... decimals=18 bal=3000000000000000000 reserved=0 free=3000000000000000000 canonicalUSDG6_bal=0
PREFLIGHT factory3=0x84A9... creationFee=250000000000000 pauseCreates=false feeRouter=0x3530... hubFeeRouter=0xd729... planFactory=true routerFactory=0x84A9...
```
Expected dry-run: deploy `PeepsClaimer`, create token (factory sets Normal plan), `notifyFees` sets
`claimable[claimer]=500000000000000000`, helper claims and forwards `500000000000000000` A913 to sender.
Expected net now at pin (ETH $1,479.43, baseFee 20,014,000 wei, gas ≈3.34M + helper deploy):
- Creation fee: 0.00025 ETH = $0.369858; measured core gas 3,342,326 @ pin baseFee 20,014,000 wei
  = 0.0000668933 ETH = $0.098964; core total = **$0.468822**.
- Helper deploy estimate (~300k gas) adds $0.008883; canonical ETH L1 deposit gas (92,957 gas @
  59,245,550 wei) adds $0.008148; all-in cost ≈ **$0.485850**.
- Revenue: 0.5 A913 × ~$0.001685 (best stale V3 spot, zero-liquidity pool) = **$0.000843**;
  at current V4/top-pool quote ~$0.000123 = **$0.000062**. (Dossier's $0.50 used canonical USDG $1 parity.)
- Net: core-call on-chain **-$0.467979**; all-in with helper + L1 funding **-$0.485010** (best case,
  ignoring A913 swap slippage/fee which cannot execute on the zero-liquidity V3 pool). No size scales
  profit: only 0.5 A913 is claimable and free balance is one-shot.
- **What flips a NO-GO:** only if `0xA913` acquires real $1 redemption/DEX liquidity for ≥3-4 tokens
  or the fee router accumulates a free balance of canonical USDG6/WETH worth ≥ $0.47/6-equivalent
  (here free WETH=0 and free USDG6=0; WETH/FS901 fully reserved). Also if a future token creation
  fee drops below the value of 1/6 free balance.

## Abort conditions (enforced by `run.sh` and `Exploit.s.sol`)

- RPC chain id ≠ 4663.
- `A913.decimals() != 18`; free A913 (`balanceOf - reserved`) < 3e18; `FREE_AMOUNT==0` or > free.
- `F3.creationFee() != 0.00025 ether`; `F3.pauseCreates()==true`; V3 factory not `planFactory` on hub;
  `F3.feeRouter()!=hub`; `hub.feeRouter()!=feeRouter`; `router.factory()!=F3`.
- Sender ETH < 0.00035 ETH (0.00025 creation fee + gas margin).
- Plan not `Normal(1)` or referrer/creator mismatch; helper claim 0 or below `MIN_CLAIM`.
- Missing `--broadcast` (default dry-run) or `CONFIRM_BROADCAST != YES_I_UNDERSTAND_EX75`.

## Cross-chain funding and repatriation (ETH treasury)

- **ETH → Robinhood Chain:** canonical Arbitrum Nitro Delayed Inbox on Ethereum
  `0x1A07cc4BD17E0118BdB54D70990D2158AbAD7a2D` `depositEth()` selector `0x439370b1`, ~10 min,
  L1 gas only (~150k gas ≈ $0.013 at 59.5M wei ETH gas; live estimate 92,957 gas); bridge
  `0xDf8755334ce7A73cCF6b581C02eA649AE3E864b3`. Fast fallback: Across Ethereum ETH → Robinhood ETH
  (`0x000...000` route) live quote 0.001 ETH → 0.000995340061 ETH, fee ~0.00000466 ETH (~$0.007,
  0.466% on tiny amount), fill ~2s, minDeposit 0.000337867515 ETH, max 140.78 ETH. Gas token is ETH.
- **Robinhood → ETH:** profit asset A913 is unsupported by Across (`INVALID_PARAM/Unsupported token`);
  the only A913/WETH V3 pool has zero liquidity and 0.0000766 WETH; the only A913 pool with any
  reserve is a Uniswap V4 A913/canonical-USDG pool with ~$2.10 total reserve and $0.000123 price.
  Therefore **no economical path to repatriate 0.5 A913**; even optimistic spot value < $0.001 is
  far below minDeposit and gas. Canonical USDG6 route (not applicable to A913) would be Across
  USDG→Ethereum USDC (~0.0717% fee, ~8s, min 0.500139 USDG, max 555,159 USDG) then mainnet
  Uniswap V3 USDC/WETH 0.05% pool `0x88e6A0c2dDD26FEEb64F039a2c41296FcB3f5640`, fallback canonical
  7-day Outbox `0xf0ce991ea4A0d2400A4AB49b20ae333f6Dce3DE9`. This is a decisive NO-GO too:
  revenue cannot be repatriated economically.

## Private mempool / front-running

Robinhood Chain is an Arbitrum Nitro L2 with a centralized sequencer and **no public pending-tx
mempool and no known Flashbots/MEV-Blocker private relay**. Submit via the official sequencer RPC
`https://rpc.mainnet.chain.robinhood.com/` or a trusted private RPC (`PRIVATE_RPC_URL`); sequencing is
FIFO. Copycat analysis: `notifyFees` is permissionless and first-call-wins for the free balance. A
searcher would need to create their own token (paying 0.00025 ETH) and call `notifyFees` before us to
redirect 1/6 of A913; at live A913 value this costs >$0.37 to capture <$0.001, so no rational copycat.
Still, avoid broadcasting publicly if value state changes; submit privately and preflight fresh.

## Rollback / partial-failure plan

- Tx 1 deploy helper + Tx 2 createToken fail: no token/plan set, only gas spent (plus creation fee only
  if tx2 succeeded).
- If createToken lands but notify/claim fails: `plans[token]` already points to our helper; rerun
  `PeepsClaimer.notifyAndClaim(token, A913, free, MIN_CLAIM)` directly (helper is the only owner) or
  simulate first; free balance remains until someone else attributes it.
- If `notifyFees` lands but claim fails: `claimable[claimer][A913]=5e17` persists; call
  `claimer.sweep(A913)` after a direct `feeRouter.claim(A913)` via helper onlyOwner; do not create a
  second token expecting more free balance (reserved is now 3e18; free=0).
- Tokens created are valueless test launches; no funds beyond fee/gas are at risk. Worst-case loss:
  0.00025 ETH + gas = ~$0.47.

## Files

- `README.md` — this file.
- `run.sh` — guarded preflight + dry-run/broadcast runner; chain-id check; confirmation env gate.
- `submit.sh` — guarded wrapper delegating to `run.sh`.
- `foundry.toml` — solc 0.8.24 config.
- `src/PeepsClaimer.sol` — referrer helper (notifyFees + claim + forward; owner-only).
- `script/Exploit.s.sol` — Foundry script using `vm.startBroadcast(PRIVATE_KEY)`; preflight reads; deploy helper, create token, notify+claim.
- `test/ForkProof.t.sol` — fork proof + 4 negative controls + gas measurement.
- `unsigned_txs.json` — unsigned calldata templates (no keys).
