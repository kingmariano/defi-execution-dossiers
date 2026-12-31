# EX-54 broadcast package — Single Finance legacy SmartChef p40 (Cronos, chain id 25)

**Verdict: NO-GO — category `no_go`.** The underfunded SmartChef bug is live and fork-proven,
but it is not economically executable:
- Attacker must buy SINGLE (`0x0804…`) with USDC, stake it in pool `0xc3c0…` before
  `bonusEndBlock = 118,192,000`, and wait **~24.5 days** (to 2027-01-15..19) — funds locked.
- Fork path at block 113361692 with 490 USDC returns **+$7.835 USDC gross** (497.835211 final
  native USDC) only if the VVS SINGLE/USDC pair reserves stay completely frozen. The buy pumps
  the pool ~50%; an independent price-normalising arbitrageur (selling ~18.95M SINGLE the
  attacker just bought into the pool) turns the round trip into **−$151.32** on a 500 USDC spend
  (fork-proven). Mark-to-market at pre-trade spot after rewards is **−$83.75**; break-even needs
  **+48.4% SINGLE appreciation** / zero arbitrage over 24.5 days.
- Net after funding/exit swap + CCTP/gas + CRO acquisition ≈ **$7.22** before carry; after 5%/yr
  carry on $490 for 24.5d (−$1.64) ≈ **$5.58**, before price risk. First-claim race at
  `bonusEndBlock` and $4,367 pair TVL make risk-adjusted EV negative. This package is complete
  and guarded so the path can be simulated or knowingly run if the user accepts the risk.

State pinned at Cronos block **113361692** (timestamp 1797902375 = 2026-12-22T01:19:35Z;
latest observed block 113364050 has identical target state).

## Addresses (Cronos mainnet, chain id 25)

| Role | Address |
|---|---|
| Vulnerable SmartChef p40 (`SINGLE-SINGLE-Accelerator-0115-2027`) | `0xc3c0E4CD5aA51090bd73cC07E6ecC48Aca6d8c68` |
| SINGLE token (18 dp) | `0x0804702a4E749d39A35FDe73d1DF0B1f1D6b8347` |
| Bridged USDC used in VVS SINGLE pair (6 dp, `USDC`/`USD Coin`) | `0xc21223249CA28397B4B6541dfFaEcC539BfF0c59` |
| Native Circle USDC / CCTP (6 dp) | `0x3D7F2C478aAfdB65542BCB44bCeeC05849999d2D` |
| VVS V2 pair SINGLE/USDC.e (token0 SINGLE, token1 USDC.e) | `0x0fBAB8A90CAC61b481530AAd3a64fE17B322C25d` |
| VVS V2 Router | `0x145863Eb42Cf62847A6Ca784e6416C1682b1b2Ae` |
| VVS V3 SwapRouter (fee 100 = 0.01% native↔bridged USDC pool) | `0x88d6757C6303f94B11Bfd23087383e871B938780` |
| VVS V3 native/bridged USDC pool (`0xE384…`) | `0xE3842941fEA3Ea1490696ab74640E263101da629` |
| SmartChef factory | `0x79Fa79D8A0F00186aad7f6CBAAB51aFdCC174f5e` |
| Owner (privileged emergencyRewardWithdraw only) | `0x11c078e0d65c840a00bd4bfaa0e3cab5c402d85a` |

Explorer: https://explorer.cronos.com/address/0xc3c0E4CD5aA51090bd73cC07E6ecC48Aca6d8c68
· https://explorer.cronos.com/address/0x0804702a4E749d39A35FDe73d1DF0B1f1D6b8347

Pinned state (checked by run.sh; abort on change):
`stakedToken()==rewardToken()==SINGLE`, `SINGLE.balanceOf(pool)==totalStaked()==25,817,185.389679556822926061 SINGLE`,
`bonusEndBlock()=118,192,000`, `rewardPerBlock()=0.239463 SINGLE`, `startBlock()=111,928,000`,
`lastRewardBlock()=113,294,203`, `accTokenPerShare()=100,631,245,509`,
pair reserves `(101,610,290.508716345008850500 SINGLE, 2,183.464049 USDC.e)`,
block time recent ~0.50 s (pool-life avg 0.4377 s/block), remaining blocks 4,830,308.

## Files

- `script/EX54SingleFinance.s.sol` — Foundry script with `PHASE=ENTER|EXIT`; `DRY_RUN=1`
  simulates with in-memory tokens (EXIT dry-run does full enter→roll(warp)→exit); broadcast
  reads `PRIVATE_KEY` and requires `MIN_SINGLE_OUT` / `MIN_USDC_OUT` protection.
- `test/EX54Fork.t.sol` — 4 fork tests at block 113361692: live state, full path 490 native USDC
  (final 497,835,211, +7,835,211 units), early withdraw lock reverts (`withdraw`/`withdrawAll`/
  `emergencyWithdraw` all revert `"not yet"`), and the independent arbitrage negative control
  (restoring pre-trade price gives ~−$151 loss on 500 USDC).
- `run.sh` — preflight + chain-id/codehash/state checks + dry-run default; `--broadcast-enter`
  and `--broadcast-exit` require `PRIVATE_KEY`, `CONFIRM_BROADCAST=YES_I_UNDERSTAND`, and the
  matching min-out env; exit additionally requires `block.number >= 118,192,000`.
- `submit.sh` — passes args to run.sh (same gates).
- `unsigned_tx.json` — unsigned example enter/exit calldata (placeholder sender; regenerate).
- `calldata.txt` — selectors/examples.
- `foundry.toml`; `lib/forge-std/` vendored (not listed as authored).

## Environment variables (names only; never store values in files)

```
RPC_URL              # required Cronos mainnet read RPC (chain id 25)
PRIVATE_KEY          # broadcast only; never dry-run; never commit/paste
ATTACKER_ADDRESS     # signer; derived from PRIVATE_KEY in broadcast
BROADCAST_RPC_URL    # optional broadcast RPC (default RPC_URL); use own/private node
CONFIRM_BROADCAST    # must equal YES_I_UNDERSTAND for broadcast
PHASE                # ENTER or EXIT (set by run.sh)
SPEND_USDC=490000000 # default 490 USDC (native if USE_NATIVE_USDC=1 else bridged)
USE_NATIVE_USDC=1    # 1 = swap native CCTP USDC->bridged via VVS V3 before buy; 0 = already bridged
MIN_SINGLE_OUT       # required for broadcast-enter (e.g. expected SINGLE * 0.97)
MIN_USDC_OUT         # required for broadcast-exit (e.g. expected USDC * 0.95)
PIN_BLOCK=113361692  # dry-run fork pin
```

## Exact commands

```bash
cd execution-campaign/reports/EX-54-single-finance-underfunded-smartchef/broadcast
export RPC_URL="https://cronos.drpc.org"   # or your Cronos RPC; env only

# 1. Dry-run (default): preflight + 4 fork tests + script ENTER simulation + full lifecycle
./run.sh --dry-run

# 2. Broadcast ENTER (buy + stake before 118,192,000; requires confirmation & min out)
export PRIVATE_KEY="<your key, env only>"
export CONFIRM_BROADCAST="YES_I_UNDERSTAND"
export MIN_SINGLE_OUT="<expected_single_wei * 97 / 100>"
./run.sh --broadcast-enter

# 3. ~24.5 days later, at/after Cronos block 118,192,000: broadcast EXIT (withdraw + sell)
export MIN_USDC_OUT="<expected_usdc_units * 95 / 100>"
./run.sh --broadcast-exit
```

Expected dry-run output at pin 113361692:
- Fork tests 4/4 pass; `test_FullPath490` logs `final_native 497835211`, `profit 7835211`
  (490 USDC native input → 497.835211 USDC native after full CCTP-equivalent V3 swap + exploit).
- Script ENTER logs bought SINGLE / pooled amount; EXIT full simulation logs SINGLE_received,
  USDC_B_out and USDC_N_out.
- At 500 USDC spend the fork profit is +7,892,255 units; at 490 +7,835,211 units.

## Preflight checks & abort conditions (enforced in `run.sh` and script)

1. `RPC_URL` chain id must be 25; head age ≤ 600s.
2. Code hashes must match pins for POOL `0x185f1acc…`, SINGLE `0x6324e2fd…`, USDC.e `0x9fb5af1a…`,
   native USDC `0x7d3eac57…`, PAIR `0xa78ae8af…`, ROUTER `0xacd1b2b3…`, V3ROUTER `0x70032e2f…`.
3. `stakedToken()==rewardToken()==SINGLE`; `SINGLE.balanceOf(pool)==totalStaked()==25,817,185.389679556822926061`;
   `bonusEndBlock()==118,192,000`; `rewardPerBlock()==239,463,000,000,000,000`;
   pair reserves exactly `(101610290508716345008850500, 2183464049)` at pin. Any change → abort and re-derive.
4. ENTER: requires `block.number < 118,192,000`, input USDC balance ≥ `SPEND_USDC`, `MIN_SINGLE_OUT > 0`.
5. EXIT: requires `block.number >= 118,192,000`, signer `userInfo.amount > 0`, `MIN_USDC_OUT > 0`.
6. In `--broadcast-*`: `PRIVATE_KEY` missing, `CONFIRM_BROADCAST != YES_I_UNDERSTAND`,
   `ATTACKER_ADDRESS` mismatch, wrong chain id on `BROADCAST_RPC_URL` → abort.
7. Script reverts on bad PHASE/amount/transfer/swap; helper-free EOA flow is 2–3 sequential tx per phase.

## Funding route (ETH treasury → Cronos) and gas token

- **ETH → native USDC on Cronos (principal):** Circle CCTP V2 Standard from Ethereum
  `TokenMessengerV2 0x28b5a0e9C621a5BadaA536219b3a228C8168cf5d` (domain 0) → Cronos domain 32 →
  mint native USDC `0x3D7F…99d2D`. Standard transfers are free (only gas; ~0.06 gwei L1,
  ~13–19 min attestation; 100k gas on Cronos negligible). Fast transfer is not offered from
  Cronos as source (`Source Fast N/A` in Circle docs), so return is Standard too. Fallback:
  Relay ETH→Cronos USDC.e quote available (fee ~0.1–0.2%, 1 s) or Crypto.com App Bridge/CEX
  (KYC; supports Ethereum ⇔ Cronos ETH, USDC, CRO).
- **Native USDC → bridged USDC.e:** VVS V3 pool `0xE384…` fee 100 (0.01%). Fork at pin:
  500 native → 500.290536 bridged; bridged → native round trip 500 → 499.900003 (−$0.10 on 500,
  i.e. ~0.02% round-trip). Fallback: two-hop via WCRO VVS V2 (~0.6%) or Relay direct USDC.e.
- **Gas CRO:** Relay native ETH→CRO: 0.001 ETH → 43.965544 CRO (out $1.429584 vs $1.47963 in;
  fee $0.050 total incl. $0.0229 relayer service, 1 s); or 0.005 ETH → 222.09 CRO (fee ~$0.041,
  worse %). Spend ~0.5–0.6 CRO for the whole enter+exit (~$0.015–0.02); swap leftover CRO→USDC
  on Cronos VVS (~0.3%) or leave as gas. Fallback: Crypto.com App withdraw CRO to Cronos (KYC).
- **Exit Cronos → Ethereum → ETH:** bridged USDC.e → native USDC via VVS V3 (`500 → 499.90`
  round trip measured), then CCTP V2 Standard Cronos→Ethereum (free, ~13–19 min; claim on
  Ethereum ~$0.01 gas), then Uniswap V3 USDC/WETH 0.05% `0x88e6A0c2dDD26FEEb64F039a2c41296FcB3f5640`
  → WETH → unwrap ETH. At pin: 490 native principal required `0.3315983356064661 ETH` in on
  Uniswap (≈$490.64); 497.835211 USDC out quotes to `0.3365449680264966 ETH` (≈$497.96);
  after CRO/CCTP/L1 costs net **≈$7.22** before carry, **≈$5.58** after 5%/yr 24.5-day carry.
- **All-in minimum capital:** 490 USDC principal (~$490.64 ETH in) + gas CRO top-up 0.001 ETH
  ($1.48) + CCTP/L1 gas ~$0.05 = **≈$492.2** (fits $500). Not the blocker.

## Private mempool / MEV route (Cronos)

- No Flashbots Protect/MEV Blocker on Cronos. Cronos EVM is a CometBFT chain with a **FIFO
  mempool** (no priority-fee jump queue; v1.8 adds optional app-side mempool). RPCs can offer
  private/MEV-protected broadcast (BlockPi MEV protection listed in Cronos docs; 1inch Tx
  Gateway supports Cronos private broadcast; own validator/RPC is preferred). Set
  `BROADCAST_RPC_URL` to your own/private endpoint; never pre-publish signed txs.
- **Copycat/front-run:** ENTER buys and stakes; a copycat seeing the buy tx could copy the trade
  or deposit before us (diluting our share), and EXIT competes with existing 25.8M SINGLE stakers
  at `bonusEndBlock = 118,192,000` to withdraw from an insolvent pool (pool short by all remaining
  emissions ~1.15M SINGLE once paid). We do not know existing stakers' automation; if they
  withdraw first, our `withdraw` can revert/under-recover (worst-case partial principal loss).
  Submit EXIT at/after block 118,192,000 via low-latency FIFO RPC; do not split.
- **Why NO-GO despite FIFO mitigation:** the economic blocker is market risk (24.5-day long,
  +50% pool pump, -$151 arb loss), not ordering.

## Rollback / failure plan

- ENTER: approvals/swap/deposit are separate txs. If swap succeeds but deposit fails, you hold
  SINGLE in wallet (can retry deposit while stake still possible, or sell back at a loss). If
  swap reverts, tokens remain USDC. If deposit lands, position is locked until block 118,192,000
  (`withdraw`, `withdrawAll`, `emergencyWithdraw` all revert `"not yet"`).
- EXIT: if withdraw reverts `"not yet"` you are early; if pool already drained by existing
  stakers, withdraw may revert on insufficient balance (loss up to principal). If withdraw
  succeeds but sell fails, you hold SINGLE (price risk; retry VVS router or other tiny pools).
- Worst-case loss: full 490 USDC principal + ~$0.7 fees if SINGLE price collapses/pool drained;
  fork-proven arbitrage-normalisation loss -$151 on 500 spend; normal exit under frozen reserves
  gains ~$7.2 (before carry).
