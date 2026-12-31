# EX-134 — TermiX — Base

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-24T19:52:53Z (Base block 74,757,991, hash `0x48dc20c08c3326e66aee3d036e1dba9671a2bbcbe759751781e3912d49b3e06a`, timestamp 1798141973; Robinhood block 145,899,736; BSC control block 141,275,895)
**Dossier:** `extractables/conditional/EX-134-termix-campaign-vault-expired-claim.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The Base CampaignVault implementation `0x8e245c4788545b8C94Cb44bcDbBAE6C56381E96f` (codehash `0x8bd0defc…`, 17,762 bytes) is unchanged and still lacks the campaign-expiry guard in `claimSlot`/`submitSlot` and the 48h review grace in `claimSubmittedSlotAfterTimeout` (BSC impl `0xc591…` has `CampaignExpired()` selector `0x8320b483`). At fresh pin **74,757,991** the vault holds exactly **0.31 USDC** (310,000 raw): three expired committed 0.1-USDC slots + 0.01-USDC dust campaign, unchanged since the dossier pin; **0 logs** on the vault between block 74,115,000 and 74,757,991. Fresh permissionless extraction on `0xd27c` pays **10 raw = $0.00001 per slot** vs measured gas **$0.003644** per slot (one-slot net **−$0.003634**); all 1000 slots pay **$0.01** vs measured gas **$2.6213** (net **−$2.6113**). The three bound-provider slots (0.098 USDC net each = **$0.294 gross**, ~$0.289 net after gas) can only be paid to the hardcoded bound-provider EOAs (`0x80d3…`, `0x482F…`, `0x610A…`) controlling those slots, which a fresh attacker does not control; moreover deployed source exposes permissionless `reclaimAbandonedSlot`, which anyone can call on the two still-`Claimed` slots to refund the brand and block the provider claims (dossier omitted this path). **NO-GO: fresh path dust/negative, max total fresh value $0.01 < $5, bound path requires existing provider keys and is griefable.**

## 1. Dossier re-derivation against live state

**Deployed code and config (fresh pin 74,757,991):**
- CampaignVault USDC proxy `0x97d14D248d956148a34E4fe636CDdBa8BB80E551`: 170 bytes,
  codehash `0x864cc9ad53b338b82da1f7cab85ab0b3d5c8861acb422b6fec63cf36234f36a6`;
  EIP-1967 impl slot = `0x8e245c4788545b8C94Cb44bcDbBAE6C56381E96f`; admin slot 0.
- Implementation `0x8e245…`: 17,762 bytes, codehash
  `0x8bd0defc67cd0af1b606d25415b9da03721794d6015c0d48ec598da288abcc0a` — matches dossier
  Sourcify/Etherscan pin. Verified source (Etherscan V2 Base) shows:
  `claimSlot` requires `c.state == Funded` + agent ownership + capacity, **no
  `block.timestamp > c.expiredAt` revert**; `submitSlot` requires Funded/Claimed/bound
  provider, **no expiry check**; `claimSubmittedSlotAfterTimeout` requires Funded||Closed,
  `block.timestamp > c.expiredAt` only, **no REVIEW_GRACE**, pays `reward - floor(reward*200/10000)`
  to `slotBoundProvider[slotId]`. Also includes `reclaimAbandonedSlot(campaignId, slotKey)`:
  after expiry, ANY caller can turn a `Claimed` slot to `Refunded` and send `rewardPerSlot`
  to `c.brand` (blocks provider submit/claim). `reclaimExpired` refunds
  `(totalSlots-committedSlots)*rewardPerSlot` to brand and sets campaign Closed.
- IdentityRegistry `0x8004A169FB4a3325136EB29fA0ceB6D2e539a432` (130 bytes proxy,
  codehash `0xd0e45b1d…`): `register()` permissionless; fork test at fresh pin registers a
  new agent and completes claim→submit→claim for 10 raw USDC.
- Vault config: `owner=0x7E06eD3550381d26b690aC31afC68e86B8c5d978`, `settlementToken=USDC
  0x8335…2913`, `protocolFeeBps=200`, `feeRecipient=0x1095Ded95CB6E81c01204f7A94950dD559195E42`,
  `staking=0x0` (so `providerBond=1,000,000` on `0xd27c` is **not locked**), `reputationContract=0x0`
  (minReputation gate disabled), `agentNFT=IdentityRegistry`, `disputeRegistry=Escrow USDC`,
  evaluator/arbitrator 300 bps, verdictTimeout 259,200s. Vault USDC balance **310,000 raw**;
  USDT vault `0x911d…` balance **0**.
- **Live campaign state (all expired before pin ts 1,798,141,973):**

| Campaign | reward/slot raw | total/committed | state | expiredAt (UTC) | slotState | boundProvider | slotKey (recovered from claimSlot tx) |
|---|---:|---:|---|---|---|---|---|
| `0x5661…8eae` | 100,000 | 1/1 | Funded(1) | 2026-08-13 00:00:00 (1786579200) | Claimed(4) | `0x80d3A05D7A82aF3dB1d2F4Eb53C367c0B26D2b7b` (agent 70375) | `0x2bb9df5f…4a13f5` |
| `0xcf68…e588` | 100,000 | 1/1 | Funded(1) | 2026-09-10 08:56:37 (1789030597) | Claimed(4) | `0x482F6d9E7933a9C45CB2DDEA789C48746Aa842fD` (agent 60781) | `0x2ae69c67…077cd` |
| `0x2fdf…56e1` | 100,000 | 1/1 | Funded(1) | 2026-09-10 08:56:58 (1789030618) | Submitted(5) | `0x610A2d8d9cf26B27d243e0c44202e6389565ac52` (agent 63914) | `0xdd977a15…c4b5` |
| `0xd27c…fdfd` | 10 | 1000/0 | Funded(1) | 2026-09-14 00:00:00 (1789344000) | None | open (staking=0, no bond locked) | fresh |
| `0xe407…81e3` | 1,000,000 | 1/1 | Funded(1) | 2026-08-07 00:00:00 (1786060800) | Released(1) | `0x8d58…` already paid 980,000 at block 49614838 | n/a |

  Vault balance reconciles exactly: 3×100,000 (committed expired slots) + 10,000 (dust
  budget) = 310,000 raw; `0xe407` reward already paid so no balance for it.
- **Fresh-vs-dossier diff table:**

| Claim | Dossier (pin 74,115,000) | Fresh live (74,757,991) | Difference |
|---|---|---|---|
| Vault USDC balance | 310,000 raw | 310,000 raw | unchanged |
| Campaigns/state | 5 campaigns, 3 committed expired, 1 dust, 1 paid | identical states/slots; **0 logs** in 642,991 blocks since pin | no new activity |
| Impl codehash | `0x8bd0defc…` 17,762 bytes | `0x8bd0defc…` 17,762 bytes | unchanged (no upgrade/fix) |
| Fresh attacker one-slot gas | 459,582 (test incl. assertions) | measured register 111,269 + claim/submit/claim 284,811 = **396,080** | 63,502 gas lower; still gas $0.003644 vs reward $0.00001 |
| Bound provider test gas | 306,322 (test gas) | measured submit+claim **164,903** at fresh pin | lower; net +$0.0965 per slot if provider |
| Bound path unconditional? | "0.294 USDC provider payouts bound providers can extract without brand action" | Deployed code has `reclaimAbandonedSlot`; `0x5661`/`0xcf68` still Claimed(4), so **any caller can refund brand 0.1 USDC and block provider submit** (fork-tested) | dossier overlooked competing griefing path |
| Robinhood vault impl/balance | impl `0x97d14…`, 0 balance | RH block 145,899,736: impl slot `0x97d14…`, USDG balance **0**, same config, 5 known campaigns empty | confirmed zero value |
| BSC sibling fixed | selector `0x8320b483` | BSC impl `0xc591…` 18,018 bytes codehash `0xad985d…`, has `0x8320b483`; vault holds 478.905 USDC + 282.675 USDT at BSC pin | confirmed fixed, excluded |

**Dossier claim wrong/overstated:** the bound-provider 0.294 USDC is not unconditionally
extractable: for both still-`Claimed` slots (`0x5661`, `0xcf68`) anyone can call
`reclaimAbandonedSlot` after expiry (which is now), refunding the brand and making
`submitSlot` revert; only `0x2fdf` is already `Submitted` and claimable by provider (or
anyone triggering payout to provider). The dossier's fresh gas number also includes test
overhead; measured path is 396,080 gas and still deeply negative.

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Base (gas token is ETH; no gas-token swap needed):**
  - Primary low-cost: **canonical OP Stack bridge** `L1StandardBridge` on Ethereum
    `0x3154Cf16ccdb4C6d922629664174b904d80F2C35` (code 2,513 bytes verified at Ethereum
    block 26,702,753) `depositETH(minGasLimit, extraData)`; L1 gas at 0.096762151 gwei
    ≈ 120k gas = 0.0000116 ETH ≈ **$0.0179** + L2 execution; ETH credited on Base in
    ~1–3 min; no claim step on L2 (OptimismPortal `0x4904…` is for withdrawal). Failure:
    L1 tx reorg/gas spike, bridge pause/admin upgrade (Base Governance multisig); fallback:
    deBridge DLN.
  - Alternative: **deBridge DLN** DlnSource `0xeF4fB24a…c630EB66` on Ethereum: live
    `globalFixedNativeFee()=0.001 ETH` (**$1.5369** at ETH/USD $1,536.8842),
    `globalTransferFeeBps()=4` (+~4 bps solver margin), ~minutes; same DlnSource address
    on Base (`0xeF4f…`, live code verified). Failure: solver unfilled/cancel refund.
  - For USDC only: **Circle CCTP V2** TokenMessengerV2 `0x28b5a0e9C621a5BadaA536219b3a228C8168cf5d`
    (code 2,175 bytes verified on Base; same address on Ethereum, domains Base=6,
    Ethereum=0), MessageTransmitterV2 `0x81D40F21F12A8F0E3252Bccb954D722d4c464B64`, USDC
    `0x8335…2913`/`0xA0b8…eB48`; standard fee 0, time ~13–19 min (fast ~20s with fee);
    CCTP V1 deprecated 2026-12-01. Fallback: deBridge or canonical bridge.
- **Base → Ethereum (repatriation):**
  - Fast: **CCTP V2** Base→Ethereum (burn USDC, mint on Ethereum, fee 0 standard/fast tiny
    fee, ~minutes; then swap USDC→ETH on Uniswap V3 USDC/WETH 0.05% pool
    `0x88e6A0c2dDD26FEEb64F039a2c41296FcB3f5640` on Ethereum, gas ~$0.02 at 0.0968 gwei,
    pool fee 0.05%). For 0.29 USDC bound-provider profit, total exit costs ~$0.037
    (Base tx ~$0.0015 + Ethereum receive/swap ~$0.037) → ~$0.25 repatriated; for fresh
    path max $0.01 gross, exit costs > gross → **realizable $0**.
  - Alternative: deBridge DLN Base→Ethereum flat 0.001 ETH ($1.537) + 4 bps + margin;
    canonical OP Stack withdrawal via Base L2StandardBridge `0x4200…0010` then prove+
    finalize on OptimismPortal `0x4904…` after **7-day challenge period** (not economic
    for 0.29 USDC); fallback CEX.
- **Net repatriated value:** fresh path is negative already on Base; bound path requires
  provider keys and even then only ~$0.25 after exit costs. For our actor, expected
  repatriated value = **$0**.

## 3. Private mempool / front-running

- Base is an OP Stack L2 with a **centralized sequencer and no public pending-tx mempool**.
  Flashbots Protect/MEV Blocker are Ethereum-mainnet services and do not serve Base.
  Submit directly to the Base sequencer RPC (`https://mainnet.base.org`) or a private
  provider/own node; no public mempool front-running, though the sequencer/RPC sees and
  orders tx.
- Copycat analysis: fresh path reward is 10 raw (0.00001 USDC); a copycat would pay more
  gas than reward, so no rational stealing. Bound path payouts are hardcoded to
  `slotBoundProvider`; a copycat cannot redirect them — only grief by calling
  `reclaimAbandonedSlot` to refund the brand (brand benefits, attacker pays gas). Mitigate
  bound path with an atomic submit+claim executor tx (supplied script is two txs for
  Claimed slots).
- Route choice: direct sequencer submission + single/batched atomic tx; for fresh many
  slots, a helper contract could batch claim+submit+claim per slot in one tx (still net
  negative $2.61 across 1000 slots, gas limit 40M ~140 slots/tx would need ~8 txs).

## 4. Flashloan feasibility — hypotheses tested

1. **Atomic flashloan of required asset:** not needed for the fresh path (no principal:
   only gas ~0.00000238 ETH ≈ $0.00364). If one wanted to borrow USDC/USDT, there is no
   gain to lever: rewards are fixed 10 raw/slot; max 1000 slots = $0.01 gross; a flashloan
   fee >0 only worsens it. Bound path requires **identity ownership** (existing bound
   provider EOA key), not a borrowable asset; no flashloan can acquire the bound-provider
   authorization (`slotBoundProvider[slotId] == msg.sender` / `ownerOf(agentId) == msg.sender`).
   No flashloan can change reward or slot state.
2. **Acquisition-only flashloan:** acquiring an AgentNFT? `register()` mints free
   permissionlessly; no purchase needed. Acquiring USDC to fund gas? Base gas is ETH, not
   USDC; bridge/own ETH needed; flashloan of ETH could pay gas but must repay in same tx
   and can't repay from $0.00001 reward (and no atomic source of ETH profit).
3. **LP/receipt/PT token:** none in this protocol; AgentNFT is non-fungible identity; not
   relevant.
4. **Flashloan + collateralized loop:** no lending/loop venue; reward per slot constant
   and capped by campaign budget; loop of 1000 slots capped at $0.01 gross and costs
   $2.62 gas.
5. **Cross-chain/non-atomic:** Base single-chain, permissionless; no lock/time gate
   (all campaigns already expired). Cross-chain only adds fixed cost; no benefit.
6. **Final determination:** **flashloan unnecessary/impossible to improve**; required
   capital is gas dust ($0.00364 one slot) and authorization is identity-bound (provider
   keys); fresh path is negative without any flashloan. `verdict.json`:
   `flashloan_feasible=false`, `flashloan_provider="not applicable: no principal; required
   asset is ~$0.0036 Base gas and bound-provider identity cannot be flashloaned/funded"`,
   `flashloan_fee_usd=0`.

## 5. Minimum capital and loopability

- **All-in minimum capital:** fresh one-slot execution requires Base ETH for gas:
  396,080 gas × 6,000,000 wei = 0.00000237648 ETH × $1,533.35 = **$0.003644**; to fund
  that from Ethereum via canonical L1StandardBridge adds ~$0.019 L1 gas (120k gas at
  0.0968 gwei) + Base gas ~$0.0036 ≈ **$0.023–0.03** plus L2 data fee. No principal is
  locked (no bond; staking=0). This is within $500, but net is **−$0.003634** per slot
  and **−$2.6113** for all 1000 slots; capital is not the blocker, reward is dust.
- **Loopability:** not economically loopable (`loopable=false`, `loops=0`). Campaign
  `0xd27c` has 1000 slots, each reward 10 raw; after each claim+submit+claim slot becomes
  Released and committedSlots++, max 1000 iterations; profit per loop 0.00001 USDC, gas
  $0.0026203, cumulative reward max $0.01, cumulative gas $2.6213, decay none (linear);
  stop condition: first loop already net negative. Bound path max 3 slots (0.098 each) but
  requires provider keys; 2 of 3 raceable/griefable.

## 6. Maximum profit and siblings

- **Fresh attacker (unprivileged) maximum:** one slot gross 0.00001 USDC net −$0.003634;
  all 1000 slots gross **$0.01**, gas **$2.6213**, net **−$2.6113**. Even ignoring gas,
  total fresh ceiling $0.01 < $5; exit to ETH costs >$0.01, so realizable $0.
- **Protocol-wide bound-provider maximum:** 3 slots × 98,000 raw = **$0.294 gross**;
  bound gas ≤ 3×164,903 = 494,709 gas = $0.004551; net ≤ **$0.28945** (for provider keys).
  Two slots (`0x5661`, `0xcf68`) remain Claimed and can be griefed via
  `reclaimAbandonedSlot`; only `0x2fdf` Submitted is guaranteed claimable (by anyone, paying
  provider). We don't hold provider keys; not extractable by us.
- `verdict.json`: `expected_profit_now_usd=0`, `max_profit_usd=0.29` (protocol-wide bound
  path gross/net; unreachable by fresh attacker; fresh ceiling $0.01 gross / net −$2.61).
- **Sibling table:**

| Target | Chain | Address | TVL / liquidity | Est. extractable | Status | Evidence |
|---|---|---|---:|---:|---|---|
| TermiX CampaignVault USDC (Base) | Base | `0x97d14D…E551` | 0.31 USDC | fresh $0.01 gross (−$2.61 net all 1000); bound $0.294 gross inaccessible | vulnerable, dust/keys-gated | `ex134_rpc_reads.json`, fork log |
| TermiX CampaignVault USDT (Base) | Base | `0x911d5c…3D7f` | 0 USDT | $0 | same impl, zero balance | `ex134_rpc_reads.json` |
| TermiX CampaignVault (Robinhood) | Robinhood 4663 | `0x437F61…2A29` | 0 USDG | $0 | impl slot `0x97d14…`, zero balance | `ex134_rpc_reads.json` |
| TermiX CampaignVault USDC (BSC) | BSC 56 | `0x5BaE78…D294` | 478.905 USDC (18 dec) | $0 by expiry bug (fixed) | impl `0xc591…` has CampaignExpired selector `0x8320b483` | `ex134_slots_siblings.json` |
| TermiX CampaignVault USDT (BSC) | BSC 56 | `0x16261F…9809` | 282.675 USDT | $0 by expiry bug (fixed) | same fixed impl | `ex134_slots_siblings.json` |
| TermiX Escrow/Staking Base | Base | `0xc3d9…`, `0x8320…` | ~$20–30 assets | n/a | different contracts; no expiry defect proven | addresses lineage |

- **Total cap:** fresh $0.01 gross; bound $0.294 gross gated by 3 EOA keys and griefable;
  BSC TVL ~$761 fixed; RH zero. All exit to ETH adds >$0.01 fixed cost.
- **Duplicate/overlap check:** `pocs/INDEX.csv` only EX-134 for TermiX; no EX-01…EX-83
  report mentions TermiX; no overlap.

## 7. Timing, locks and maturity

- **No lock/maturity** (`maturity_days=0`, `maturity_date=""`). All five campaigns expired
  Aug–Sep 2026 (expiredAt ≤ 1,789,344,000; fresh Base ts 1,798,141,973 > expiry by ~24–45
  days). Campaign `0xd27c` has 1000 uncommitted slots; fresh attacker can execute
  immediately. No epoch/keeper/victim needed; gate is only expiry which is already past.
- **Dated calendar:** T0 = fresh block 74,757,991 (2026-12-24T19:52:53Z) → acquire Base
  ETH gas (~$0.02–0.03 via canonical bridge) → register agent + claim/submit/claim fresh
  slot(s) on `0xd27c` (one tx each; 396,080 gas first slot) → receive 10 raw USDC/slot;
  no maturity wait; exit dust via CCTP costs >reward → hold/ignore. Bound path: if you
  are one of the 3 provider EOAs, submit+claim immediately before anyone calls
  `reclaimAbandonedSlot`; payout instant; no lock.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: vault upgraded/fixed/paused; impl code changed | L | H | Preflight vault/impl/identity codehashes + EIP-1967 slot; abort on mismatch | Base owner EOA `0x7E06…` can UUPS upgrade at will; if upgraded, expiry guard may be added |
| Smart contract: `reclaimAbandonedSlot` griefing blocks provider claim on Claimed slots | H (for 0x5661/0xcf68) | M | Bound provider submits atomically (single tx executor) before grief; fresh path unaffected | Anyone/brand can refund brand 0.1 USDC; provider loses expected 0.098; brand benefits |
| Market/identity: bound provider key unavailable / not controlled | H | H | Do not assume provider keys; fresh path documented and negative | Bound 0.294 USDC not extractable by unprivileged attacker |
| Execution: gas spike/Base sequencer outage, RPC failure, nonce ordering, partial fresh flow | L | L | Preflight gas/code/state; script state checks; retry; one-slot gas $0.0036 | If claim lands but submit fails, slot Claimed dust; retry/grief only gas loss |
| MEV/front-running: Base sequencer ordering, copycat | L | L | Direct sequencer submission; single tx; rewards dust; copycat pays more gas than reward | Sequencer/RPC sees submissions; no public mempool |
| Bridge: canonical bridge upgrade/pause, CCTP message delay, deBridge solver failure | L | L | Canonical L1 bridge primary (~$0.02); deBridge/CCTP fallbacks; tiny amounts | Fixed bridge cost > fresh reward; funds can delay |
| Regulatory/legal: USDC/USDG token terms, sanctions/blacklist, KYC | L | L | Self-custody/DEX; no CEX needed; no securities | USDC blacklist could freeze dust; irrelevant size |
| Counterparty/admin: Base owner EOA upgrade, feeRecipient, IdentityRegistry owner | M | L | Codehash/config preflight; no approval beyond exact calls; fresh path only | Owner can upgrade/fix; no funds held beyond gas |
| Token behavior: USDC upgradeable proxy, decimals 6; USDT/USDG same | L | L | Use canonical addresses; delta accounting; fork tested | Token proxy pause/blacklist cannot be prevented |
| Notification/ordering: `reclaimAbandonedSlot` front-run by brand/anyone on bound path | M | M | Atomic submit+claim; only affects bound path | If griefed, bound payout lost to brand (not attacker) |
| Worst-case loss: fresh attempt at one slot costs gas ~$0.0036 + bridge ~$0.02 => total ~$0.023–0.03, reward $0.00001; no principal locked. Bound attempt requires provider key, gas ~$0.0015; if griefed loses gas only (principal never posted; providerBond not locked because staking=0) | M | L | Do not broadcast; cap gas; no bond risk | Loss bounded to gas/bridge fees (~$0.03) |

## 9. Execution package

- `broadcast/script/EX134TermixClaim.s.sol` — no-dependency Foundry script:
  - Fresh dust mode (`BOUND_MODE=0`, default): `DRY_RUN=1` pranks `0x...bEEF`, calls
    IdentityRegistry.register(), claimSlot on `0xd27c` with `keccak256("ex134-fresh-slot-1")`,
    submitSlot, claimSubmittedSlotAfterTimeout; emits `ClaimRun` delta 10 raw. Broadcast
    uses `vm.startBroadcast(PRIVATE_KEY)` (4 tx from signer EOA).
  - Bound mode (`BOUND_MODE=1`, `BOUND_CAMPAIGN=0|1|2`): uses recovered slotKeys for
    `0x5661`/`0xcf68`/`0x2fdf`; dry-run pranks hardcoded provider; broadcast requires
    signer == bound provider; submits if Claimed then claims (delta 98,000 raw).
  - `broadcast/run.sh` — preflight chain id 8453, codehashes vault `0x864cc9ad…`, impl
    `0x8bd0defc…`, identity `0xd0e45b1d…`, EIP-1967 slot `0x8e245…`, balances/config,
    dry-run default; broadcast gates `CONFIRM_BROADCAST=YES_I_UNDERSTAND` and
    `ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_DUST_ONLY_OR_BOUND_PROVIDER`; checks signer ==
    provider in bound mode. `submit.sh` wrapper. `tx.json` unsigned example calldata +
    bound campaign metadata. `foundry.toml` solc 0.8.24, via_ir, optimizer 200.
  - `README.md` full commands/addresses/expected output/abort/private-mempool/rollback.
- **Exact commands (from `broadcast/`):**
  ```bash
  export RPC_URL="<base-mainnet-rpc>"
  ./run.sh --dry-run
  BOUND_MODE=1 BOUND_CAMPAIGN=0 ./run.sh --dry-run
  # broadcast NOT RECOMMENDED: export PRIVATE_KEY, CONFIRM_BROADCAST=YES_I_UNDERSTAND,
  # ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_DUST_ONLY_OR_BOUND_PROVIDER; ./run.sh --broadcast
  ```
- **Preflight / expected output:** prints chain id 8453, block, codehash match, vault
  balance 310000, USDT vault 0, staking 0, fresh slotKey, then `Script ran successfully`
  and `DRY-RUN complete. No transaction broadcast.`
  (`evidence/ex134_broadcast_dryrun.log`; bound dry-run event evidence
  `evidence/ex134_bound_dryrun.log`).
- **Simulation evidence:** `evidence/ex134_fork_test_source.sol` + `evidence/ex134_fork_test.log`
  — 10/10 tests pass at fresh pin 74,757,991 including all 6 dossier tests, fresh register
  gas 111,269, claim+submit+claim 284,811, bound submit+claim 164,903, post-expiry claim
  98,000 raw, permissionless claim pays provider only, `reclaimAbandonedSlot` grief test
  (brand +100,000 raw, provider submit reverts), 1000-run/256-run fuzz of fresh path.
- **Private mempool submission (Base):** direct Base sequencer `https://mainnet.base.org`
  (no public mempool) or private provider/own node; single tx / atomic executor preferred.
- **Rollback/exit:** fresh path no principal; if register/claim lands but submit fails retry
  or accept dust slot (no loss beyond gas). Bound path: if submit lands claim is
  permissionless and pays provider; no bond locked (staking=0); no lock.

## 10. Verdict and reasoning

**NO-GO — category `no_go`.** Decisive verified facts: (1) Fresh unprivileged path max
reward is **$0.00001/slot**, total **$0.01 across all 1000 live slots**, below $5 even at
zero gas, and measured gas makes it **−$0.00363 one slot / −$2.6113 all slots**. (2) The
0.294 USDC bound-provider payout is only payable to **3 existing bound-provider EOAs**
(hardcoded `slotBoundProvider`), not attacker-controllable; no flashloan/borrow can
acquire that identity. (3) Two of the three slots (`0x5661`, `0xcf68`) remain `Claimed`
and are griefable by anyone via permissionless `reclaimAbandonedSlot`, so even the
dossier's bound-provider 0.294 USDC is not guaranteed (dossier omitted this path).
(4) BSC implementation is fixed (CampaignExpired selector present, vault holds 478.9
USDC + 282.675 USDT but unreachable by this bug); Robinhood vault has 0 balance and same
zero-value state. (5) Repatriation to ETH costs more than fresh gross; even bound profit
only ~$0.25 after CCTP/Uniswap costs and is not ours. `expected_profit_now_usd=0`,
`max_profit_usd=0.29` (protocol-wide bound gross/net, inaccessible), `min_capital_usd=0.03`,
`token_acquirable=true`, `loopable=false`, `loops=0`, `maturity_days=0`.

**What would flip the verdict:** a new/live Base or RH TermiX campaign with large uncommitted
budget and/or ~1000× higher reward per slot (or many thousands of slots) where permissionless
fresh-claim path net after gas exceeds $5; or obtaining a bound provider key for a campaign
with >$5 payout (still need prefer submitting before `reclaimAbandonedSlot` grief); or the
vault gaining a large new expired campaign with big reward and no bound provider yet; or BSC
implementation being downgraded to vulnerable code (currently fixed). Residual caveats:
historical pre-pin campaign log enumeration UNVERIFIED due archive log API limits but
reconciled via balance accounting and 0 recent logs (see `evidence/UNVERIFIED.md`); CCTP
MessageTransmitterV2 code taken from docs; provider keys not held.

## 11. Evidence index

- `evidence/ex134_rpc_reads.json` — raw Base JSON-RPC reads at block **74,757,991**:
  block header/hash/timestamp, gas price, codes+codehashes vault/impl/USDT-vault/USDC/USDT/
  Identity/Escrow/ETH feed/GasPriceOracle, EIP-1967 impl/admin slots, vault config,
  USDC/USDT balances, all 5 campaign tuples, known slot state/provider/agentId/claimedAt,
  historical log windows (9 logs incl SlotClaimed/Submitted/Released), scan of all vault
  logs from pin 74,115,000→74,757,991 (65×10k chunks, **0 logs**), and Robinhood fresh
  block **145,899,736** hash `0xc167a82d…` (chain id 0x1237, impl `0x97d14…`, USDG balance 0,
  5 campaigns empty).
- `evidence/ex134_slots_siblings.json` — raw slot reads for `0x5661`/`0xcf68`/`0x2fdf`/
  `0xe407` (states 4/4/5/1, providers, agent IDs, provider code size 0), BSC fixed impl
  `0xc591…` codehash + `CampaignExpired` selector true, BSC vault settlement tokens and
  balances 478.905 USDC / 282.675 USDT at BSC block 141,275,895.
- `evidence/ex134_historical_txs.json` — raw `eth_getTransactionByHash` for the 3
  claimSlot txs (Base gateway) with input calldata decoding campaignId+slotKey+agentId;
  slotId keccak verification matches slot states.
- `evidence/ex134_fork_test_source.sol` + `evidence/ex134_fork_test.log` — Foundry fork at
  block 74,757,991, 10/10 PASS (fresh gas 111,269 register / 284,811 slot; bound submit+
  claim 164,903; grief test; permissionless claim pays provider only; fuzz).
- `evidence/ex134_calculations.json` — exact gas/USD/net arithmetic, pins, balances.
- `evidence/ex134_source_excerpts.txt` — verified CampaignVault source excerpts
  (`fundCampaign`, `claimSlot`, `submitSlot`, `claimSubmittedSlotAfterTimeout`,
  `reclaimAbandonedSlot`, `reclaimExpired`) with codehash metadata and BSC fix note.
- `evidence/crosschain_routes_and_fees.json` — Ethereum block **26,702,753** (ETH/USD
  $1,536.8842, gas 0.0968 gwei), Base block **74,757,991** (ETH/USD $1,533.35, gas 6e6 wei,
  l1BaseFee 107,941,894 wei), BSC block **141,275,895**: L1StandardBridge/OptimismPortal/
  CCTP TokenMessengerV2/DlnSource codes, deBridge fixed fees (0.001 ETH Ethereum/Base,
  0.005 BNB BSC) and 4 bps transfer fees, Base Uniswap V3 USDC/WETH pool `0xd0b53…`.
- `evidence/ex134_broadcast_dryrun.log` — run.sh fresh dry-run at live block ~74,782,804
  (preflight + compile + `DRY-RUN complete. No transaction broadcast.`).
- `evidence/ex134_bound_dryrun.log` — bound-mode dry-run event snippets delta 98,000 raw
  for `0x5661` and `0x2fdf`.
- `evidence/UNVERIFIED.md` — exact unverified blockers.
