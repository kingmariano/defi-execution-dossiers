# EX-186 — Colors — BlueInThbOracle TWAP reset + Treasury epoch backlog — Sonic (chain 146)

**Verdict: GO · Category: executable_within_budget · Expected net now: ~$15.62 · Min capital: ~$156.90 (under $500)**

This package is a guarded, dry-run-default execution kit for the live Colors exploit on Sonic.
It never stores keys or secret URLs. **Never run `--broadcast` without reading the abort conditions and
understanding the multi-block boundary/order risk.**

## 0. What the attack does

1. Before the next 8-hour oracle boundary `B` (multiples of `28,800` seconds, i.e. 00:00/08:00/16:00 UTC),
   attacker buys ~55 wS of RED and stakes it in Boardroom (~85.56% of staked RED).
2. In the last block before `B`, calls permissionless `BlueInThbOracle.update()` (oracle is stale since
   block `84535478`; `lastEpochTime=1793289600`, `nextEpochPoint=1793318400`, operator only gates pre-epoch).
3. At/after `B`, buys BLUE in the old 0.5% pool `0x1c474...` and the DeFive 0.3% oracle pool `0x9624...`
   to push the oracle pair spot from ~0.0245 to >=2.6 wS/BLUE (dynamic spend depending observed block gap).
4. In a later block calls `Treasury.allocateSeigniorage()`; oracle TWAP over the short window averages above
   `priceCeiling=1.0001e18` and above the `2.4%` max-expansion saturation. Treasury `nextEpochPoint=1793232000`
   is ~57 days stale, so **172 sequential calls** (one per block due `onlyOneBlock`) mint max expansion each epoch.
5. Claims Boardroom BLUE every <=7 epochs (prevents 8-epoch burn), dumps the ~1.00M BLUE across both pools
   (draining ~655.43 wS of the ~674 wS pool liquidity), sells GREEN salary, unwinds RED, and sells wS to USDC
   on the deep Shadow V3 wS/USDC pool.

Expected at pin `84578816`: **+655.431212737760 wS net** = 156.441058 USDC in → 171.925389 USDC out after
Shadow V3 roundtrip, plus 0.598145 USDC GREEN salary, minus ~$0.19 Sonic gas and ~$0.27 L1/bridge/swap costs
= **~$15.62 net**. Direct Sonic funding (no L1 swap) max ~$15.89.

## 1. Addresses (all verified live at block 84578816)

| Role | Address |
|---|---|
| Treasury proxy / impl | `0xd8C33f436f3f14E424b3c61043c73c3365De20c2` / `0xa588f7806a758d76d64b7f66a3963dea3bec2647` |
| Boardroom proxy / impl | `0x065442DD421D7bC6a1F6a193872882C61d159947` / `0x139eaeAAf2A8066F0e86A00C78f730B87C302682` |
| BlueInThbOracle | `0x06666C289c6166Dc2EedAA8dB42C4451aCe78238` |
| BLUE / GREEN / RED / wS / USDC | `0x11adA83cDD4771D280457bEeA4Fd130F67F6ECC7` / `0xd1F4414c66E5e046635A179143820f4CBf0D3D3b` / `0xc52A41B03d1E5C68E9873EfFd29fDf71799C5eA0` / `0x039e2fB66102314Ce7b64Ce5Ce3E5183bc94aD38` / `0x29219dd400f2Bf60E5a23d13Be72B486D4038894` |
| wS/BLUE oracle pair (DeFive 0.3%) | `0x962408C1758a9Ec73d421e13A5a2B88FE4dAB02e` |
| wS/BLUE old pair (0.5%) | `0x1c474DA2D8642FD606043e38C11Ed4D172333a52` |
| wS/RED pair | `0xB98eAa3f57C9C1671c4d7Fa9CBe846bd39dFF71A` |
| GREEN/USDC pair | `0x9F3e35fC18C93314A8D74bBC6c648d8EBDFFa8Cf` |
| Shadow V3 wS/USDC pool | `0x324963c267C354c7660Ce8CA3F5f167E05649970` |
| Aave V3 Sonic Pool (not used; wS frozen/liquidity exists) | `0x5362dBb1e601abF3a4c14c22ffEdA64042E5eAA3` |

## 2. Env vars (names only)

- `RPC_URL` — Sonic mainnet RPC (chain id 146). Required for dry-run and broadcast.
- `PRIVATE_KEY` — attacker EOA private key; read only from env, **required only for `--broadcast`**.
- `SWAPPER_ADDRESS` — deployed `EX186ShadowSwapper` helper address; required for `--broadcast`.
- `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX186` — required for `--broadcast`.
- `ACKNOWLEDGE_BOUNDARY_RISK=YES_EX186` — required for `--broadcast`.
- Optional: `BROADCAST_RPC_URL` (direct/private Sonic node), `ANCHOR_LEAD_SECONDS` (default 7),
  `MIN_RED_OUT`, `MIN_USDC_OUT`, `MIN_OUT`, `EXIT_TO_USDC` (default 1), `FUND_USDC`.

Do not paste keys into commands or shell history; export them in your own environment.

## 3. Dry-run (no key, no transaction)

```bash
cd execution-campaign/reports/EX-186-colors-blue-oracle-twap/broadcast
export RPC_URL=https://sonic-rpc.publicnode.com
./run.sh --dry-run
```

This checks chain id 146, codehashes, prints Treasury/oracle state and runs:
- `forge test --match-path test/EX186Fork.t.sol -vv` — full canonical 172-epoch fork reproduction at block 84578816
- `forge test --match-path test/EX186Swaps.t.sol -vv` — exact Shadow V3 swap quotes at pin
- `python3 driver.py --dry-run` — read-only orchestration plan

Also compile the Foundry phase script in simulation:

```bash
DRY_RUN=1 PHASE=plan RPC_URL="$RPC_URL" forge script script/EX186Phases.s.sol:EX186Phases -vv
```

## 4. Funding and exit routes (ETH treasury mandatory)

**ETH treasury → Sonic:** swap ETH→USDC on Ethereum (0.05% fee) or use existing USDC; approve Circle
`TokenMessengerV2 0x28b5a0e9C621a5BadaA536219b3a228C8168cf5d`; call `depositForBurn` (domain 0 → 13,
Standard `minFinalityThreshold=2000`, fee 0 bps; Fast transfer from Ethereum available at 1 bps /
~$0.0016 if desired); receive native USDC `0x29219dd4...` on Sonic via `MessageTransmitterV2
0x81D40F21F12A8F0E3252Bccb954D722d4c464B64.receiveMessage` after Circle attestation (~15 min standard,
or fast). Buy S for gas (swap a few USDC to wS on Shadow and unwrap) and buy 6,246.93 wS with
156.441058 USDC on the Shadow V3 wS/USDC pool `0x324963...` (or Shadow UI/router).
Fallback: Sonic Gateway native UI (USDC via CCTP), third-party bridge, or CEX.

**Sonic → ETH:** sell final wS to USDC on Shadow V3 (`swapWSForUSDC` in the helper), then CCTP V2
Standard Transfer Sonic domain 13 → Ethereum domain 0: approve Burn USDC to TokenMessengerV2
`0x28b5a0e9...`, receive Circle attestation (~8s for Sonic instant finality per Circle docs), call
`MessageTransmitterV2 0x81D40F21...receiveMessage` on Ethereum (claim gas ~$0.03 at 0.132 gwei),
convert USDC→ETH on Ethereum Uniswap if desired. Fallbacks: Sonic Gateway UI, third-party bridge, CEX.

Live quotes/costs used in report: Shadow V3 156.441058 USDC → 6,246.928902807905 wS; final
6,902.36 wS → 171.925389 USDC; CCTP Standard fee 0 bps; Ethereum gas 0.132059 gwei, ETH $1542.20.

## 5. Broadcast steps

1. Deploy the stateless swap helper (constructor sets owner; no funds held between calls):

```bash
DRY_RUN=0 PHASE=deploySwapper RPC_URL="$RPC_URL" PRIVATE_KEY="$PRIVATE_KEY" \
  forge script script/EX186Phases.s.sol:EX186Phases --rpc-url "$RPC_URL" --broadcast -vv
```

Record the deployed address in `SWAPPER_ADDRESS`. Do **not** use the public mempool for the
boundary transactions; see §7.

2. Ensure the attacker EOA on Sonic has >= 6,247 wS (about $156.45), plus ~8 S (~$0.20) for gas.
   The driver buys ~55 wS RED, stakes it, waits for the next 8h boundary, anchors the oracle, manipulates,
   drives the 172 backlog calls with claims every 7 epochs, exits all tokens and (default) sells final wS
   to USDC. Run:

```bash
export RPC_URL=...                 # Sonic RPC
export PRIVATE_KEY=...             # key from env only
export SWAPPER_ADDRESS=0x...       # deployed helper
export CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX186
export ACKNOWLEDGE_BOUNDARY_RISK=YES_EX186
./run.sh --broadcast
# or ./submit.sh with the same env
```

The driver prints tx hashes/blocks/timestamps; save them for evidence. Expected final at pin:
~6,902.36 wS before final swap → ~171.93 USDC; net +~$15.6.

**Per-phase Foundry script (manual/audit):** `script/EX186Phases.s.sol` supports
`PHASE=plan|anchor|approveBoardroom|stake|manipulate|allocate|claim|claimVesting|requestWithdraw|finalizeWithdraw|deploySwapper`
with `DRY_RUN=0` and env `PRIVATE_KEY`, `RPC_URL`, `SWAPPER_ADDRESS`, `OLD_SPEND_WEI`, `NEW_SPEND_WEI`.
`unsigned_tx.json` lists the unsigned calldata templates.

## 6. Abort conditions (built into run.sh/driver)

- Chain id != 146; codehash mismatch for Treasury, Treasury impl, Boardroom impl, BlueInThbOracle, DeFive BLUE pair.
- `Treasury.nextEpochPoint() > latest block timestamp` → backlog already consumed; abort.
- wS balance < ~6,247 wS or S gas insufficient.
- Anchor tx lands at timestamp >= B, or oracle `nextEpochPoint` is not the intended 8h boundary.
- Required manipulation spend exceeds available wS given observed block-gap window.
- Post-swap spot insufficient for observed anchor/swap timestamp gap (driver unwinds BLUE/RED and aborts).
- Trigger block timestamp <= swap block timestamp, or post-trigger oracle price <= 1.0001e18 / epoch did not advance.
- Any tx revert / receipt status 0. Stop and do not retry the same boundary blindly.

## 7. Ordering / private mempool route (Sonic)

Sonic has no Flashbots-style public relay. It has **protocol-level Bundled Transactions (v2.2 Brio)**:
RPC methods `sonic_prepareBundle`, `sonic_submitBundle`, `sonic_getBundleInfo`; the live public node
exposes the `sonic` module and answered `sonic_getBundleInfo` (null). Transactions in a bundle are
atomic/ordered within one block and marked by an access-list plan hash, preventing external interleaving
(see `https://docs.soniclabs.com/technology/release-2.2/bundled-transactions.md`). Our three critical
steps require different timestamps/blocks (anchor before B, swaps at/after B, trigger in a later block),
so they cannot be one bundle; use:
- `sonic_prepareBundle` / `sonic_submitBundle` to bundle the two pair swaps (old+new) in one block and to
  submit each phase directly to validators/private node;
- direct submission through your own Sonic node / trusted RPC (`BROADCAST_RPC_URL`) for the anchor,
  swap and trigger transactions; avoid the public mempool where transaction simulation is visible;
- submit anchor near B (~7s lead), verify inclusion before proceeding; if a copycat sees the anchor and calls
  `BlueInThbOracle.update()` or `allocateSeigniorage()` at the wrong moment, abort/unwind rather than
  continuing. A copycat can dilute Boardroom share or grief the boundary (see REPORT risk matrix).
For 172 backlog calls, onlyOneBlock is per (block, tx.origin/msg.sender); one tx/block from this EOA is
used (can also use distinct signers to batch multiple calls per block, not required).

## 8. Rollback / exit plan

- If timing fails **before** swaps: no position changed except RED stake (55 wS) — unwind via
  `requestWithdraw` (next block) + `finalizeWithdraw` + sell RED back; loss ~0.16 wS fees/slippage.
- If swaps executed but trigger aborted/failed: driver (or `_dump_blues_and_green` logic) sells all
  acquired BLUE back across both pools and unwinds RED; expected loss is swap fees/slippage (~0.6% of
  spend plus any adverse price move), typically a few wS (~$0.05-0.20).
- If trigger succeeded but a later allocation/claim tx fails: remaining claims can be submitted later;
  BLUE rewards are claimable while epoch window allows (claim every <=7 epochs to avoid 8-epoch burn).
  If >8 epochs pass without claim, pending BLUE can be burned by Boardroom — do not leave unchecked.
- Always sweep residual BLUE/GREEN/RED/wS via the helper back to the EOA or USDC; `sweep(token,to)` is
  owner-only for accidental dust held by the helper.

## 9. Explorer links

- Treasury: https://sonicscan.org/address/0xd8C33f436f3f14E424b3c61043c73c3365De20c2
- Boardroom: https://sonicscan.org/address/0x065442DD421D7bC6a1F6a193872882C61d159947
- BlueInThbOracle: https://sonicscan.org/address/0x06666C289c6166Dc2EedAA8dB42C4451aCe78238
- Shadow V3 wS/USDC pool: https://sonicscan.org/address/0x324963c267C354c7660Ce8CA3F5f167E05649970
- CCTP TokenMessengerV2 (same address on Ethereum/Sonic): https://etherscan.io/address/0x28b5a0e9C621a5BadaA536219b3a228C8168cf5d

## 10. Files

- `run.sh`, `submit.sh` — guarded launcher (default dry-run; double-gated broadcast)
- `driver.py` — multi-block orchestrator (web3.py; keys from env only)
- `script/EX186Phases.s.sol` — Foundry `vm.startBroadcast` per-phase script
- `src/EX186ShadowSwapper.sol` — stateless V3/V2 swap helper
- `test/EX186Fork.t.sol`, `test/EX186Swaps.t.sol` — live-state fork reproduction and swap quotes
- `unsigned_tx.json` — unsigned calldata templates
- `foundry.toml`, `lib/forge-std/` — build config and vendored test library
