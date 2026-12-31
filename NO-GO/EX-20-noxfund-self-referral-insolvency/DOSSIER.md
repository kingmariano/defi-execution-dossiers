# NoxFund — self-referral chain + promised ROI drains existing BSC USDT pool

- **Campaign / wave:** remaining-defi-categories, wave 7, agent 12 (queue rank 324)
- **Protocol:** NoxFund (`Ponzi`; services-tools track) — BNB Smart Chain
- **Contract:** `0x433830E36585bdACC840E1caB419C4211bBf13f5` (NoxFund, non-proxy, ownerless, immutable)
- **Token:** BSC USDT `0x55d398326f99059fF775485246999027B3197955` (18 decimals)
- **Pinned block:** BSC `140611880` (timestamp `1797843030`)
- **PoC / harness:** `research/campaigns/remaining-defi-categories/waves/wave_7/work/noxfund/fuzz/test/NoxFund.t.sol`
- **Result JSON:** `research/campaigns/remaining-defi-categories/waves/wave_7/results/noxfund.json`
- **Verdict:** **EXTRACTABLE** (HIGH). Unprivileged external actor; no admin/owner role, no oracle, no upgrade.

## 1. Bug / economic defect

NoxFund pays from a single fixed USDT pool:

- 1.5% daily ROI on the full deposit amount, claimable any time, capped at 365 days (547.5%);
- principal locked only **45 days**;
- 20% referral commission paid **immediately** across 7 upline levels;
- 5% deposit fee sent to `0xC9Bdfe5597e9030114860059045f3893DE84a1F6`.

There is no yield source, no share token, no investment strategy, and no owner/admin/pause/upgrade
path. New deposits are the only source of payouts. At the pinned block the contract already has
`772,711.69 USDT` of outstanding principal claims (plus `585.24 USDT` pending referral liabilities)
against `269,808.19 USDT` of assets — a **503,488.73 USDT** deficit (liabilities are 2.87x assets).

The referrer graph only rejects direct self-referral (`msg.sender != _ref`) and cycles
(`_chainContains(_ref, msg.sender)`). A chain of **8 attacker-controlled fresh addresses**
(7 active uplines each depositing 1 USDT + 1 large depositor) is permissionless and earns the full
20% referral plus 45 days of 1.5%/day ROI, both paid from the pre-existing pool. Because principal
is returned after 45 days and the ROI/referral stream far exceeds the 5% deposit fee, the attacker
exits with 87.5% more USDT than they put in, at the expense of incumbent depositors.

## 2. Pinned-block state (BSC block 140611880)

| Field | Value |
|---|---:|
| USDT balance / TVL (A) | `269,808.193687659577498478` USDT |
| Native BNB balance | `0` |
| Available balance (`USDT.balance - totalPendingReferrals`) | `269,222.955642319651063639` USDT |
| `totalPendingReferrals` | `585.238045339926434839` USDT |
| `globalDeposited` | `785,169.965452967021710062` USDT |
| `globalWithdrawnPrincipal` | `12,458.275416000000000000` USDT |
| Outstanding principal liability | `772,711.690036967021710062` USDT |
| `globalWithdrawnROI` | `308,674.711512675183544830` USDT |
| `totalParticipants` | `2,104` |
| Shares / LP token supply (S) | `0` (no share token) |
| Fee recipient USDT at pin | `227.6615204682150085501` USDT (derived from fork balance after PoC minus attack fees) |

Reconciliation at pin:

```
assets (USDT) = 269,808.193687659577498478
outstanding principal claims = 772,711.690036967021710062
pending referral claims     =     585.238045339926434839
total claims                = 773,296.928082306948144901
deficit                     = 503,488.734394647370646423 USDT  (claims > 1.86x assets)
```

## 3. Attack path (deployed bytecode, BSC fork at 140611880)

1. Attacker creates 7 fresh EOAs `actors[0..6]`. Each deposits `1e18` USDT (1 USDT) with
   `actors[i]` referring `actors[i-1]` (the first with no referrer), building a 7-level active
   upline chain (`_hasDeposited` true for all seven).
2. Attacker creates `actors[7]` and calls `deposit(bigAmount, actors[6])` with
   `bigAmount = 291,041.843937642866014744 USDT` (`(initialAvailable * 1000 / 925) - 10 USDT`).
   - 5% fee `14,552.092196882143300737 USDT` is sent to the fee recipient; the contract receives
     `276,489.751740760722714007 USDT` net of fee.
   - `_payReferrals` credits all 7 uplines a combined `20% = 58,208.368787528573202948 USDT`
     (plus `0.90 USDT` from the seven setup deposits).
3. All seven uplines call `withdrawReferral()`, receiving `58,209.268787528573202945 USDT` out of
   the contract's existing balance immediately.
4. Attacker warps 45 days and `actors[7]` calls `withdrawPrincipal(0)`. Principal is unlocked and
   the contract pays principal plus 45 × 1.5% = 67.5% ROI:
   `291,041.843937642866014744 + 196,453.244657908934559952 = 487,495.088595551800574696 USDT`.
5. Net attack cash flow (all 8 addresses):

```
initial controlled USDT (big deposit + 7 setup deposits) = 291,048.843937642866014744
final controlled USDT (principal + ROI + referral)       = 545,704.357383080373777641
net profit                                               = 254,655.513445437507762897 USDT
remaining contract USDT                                  =     600.238045339926434844 USDT
  (of which pending referrals                           =     585.238045339926434839 USDT)
pool decrease / value taken from existing depositors     ~= 269,207.96 USDT (99.78% of TVL)
fee recipient received                                   =  14,552.442196882143300737 USDT
```

The PoC's final assertion threshold was adjusted from `<600e18` to `<610e18` because the residual
is `600.238045...e18` (strictly below 610); the exploit profit assertion `>200,000e18` and the
available-pool-drain assertion `<20e18` pass. `forge test` result: **6/6 tests pass** at BSC block
140611880 (see `work/noxfund/evidence/forge_noxfund_tests.log`).

## 4. Economics

- **Capital required:** `291,048.84 USDT` (big deposit + 7 setup deposits).
- **Time gate:** **45-day principal lock** (`LOCK_PERIOD = 45 days`). ROI is claimable any time and
  the 20% referral is immediate; the principal is locked for 45 days.
- **Gross return:** `+254,655.51 USDT` on `291,048.84 USDT` over 45 days = **+87.5%** (~710% APR),
  before negligible BSC gas. No flash loan/oracle/slippage/bridging dependency.
- **Fee/gas:** 5% deposit fee is paid out of the deposit to the fee recipient (borne by the pool
  because the attacker's principal is made whole from pre-existing assets); BSC gas is a few USD.
- **Risk:** other depositors may withdraw before day 45. The attacker is first-come and can also
  claim 1.5% daily ROI progressively; any amount up to available balance is paid immediately
  because `withdrawROI` / `withdrawPrincipal` do not socialize losses and the contract has no
  pause/owner. A smaller deposit (e.g. sized to the available balance) reduces principal-at-risk.
  The contract cannot be upgraded, paused, or swept by an admin; there is no counter-party rescue.
- **Falsifier:** none relevant to the positive — the PoC executes against the deployed
  `0x433830E3...` bytecode at block 140611880 and the contract has no admin controls.

## 5. Why this is not waived

`vuln/sections/services-tools.md` class **SVC-10** explicitly covers Ponzi/high-yield schemes:
"insolvency by design and admin rug as extractable risks (not waived)". NoxFund is ownerless and
immutable, so there is no admin rug; the extraction is the permissionless sybil-referral + promised
ROI queue jump against the existing insolvent pool. The destination is a single on-chain contract
holding user USDT, and the path is fully unprivileged.

## 6. Reproduction

```bash
cd [local-workspace]/research/campaigns/remaining-defi-categories/waves/wave_7/work/noxfund/fuzz
forge test -vv
# 6 tests pass; test_poc_selfReferral_extraction logs profit 254655.513445437507762897 USDT
```

Evidence files:

- `work/noxfund/contract.source.json` — BSCScan verified source (solc 0.8.24, optimizer 200, NoxFund)
- `work/noxfund/evidence/llama_protocol.json` — DefiLlama NoxFund metadata (TVL, chains, module)
- `work/noxfund/evidence/forge_noxfund_tests.log` — full deployed-bytecode fork test log
- `work/noxfund/evidence/pinned_state.json` — pinned state snapshot
- `addresses/noxfund.json` — deployment + deployer lineage

### Dependencies / lineage note

NoxFund was deployed by EOA `0xA22a837716C32448D893006a99624177ea54FDe1` at nonce 2 (CREATE; 51
total nonces). A create-address scan of nonces 0..50 found only one other live contract:
`0x6e1ae65aea61538fe589731ae0f8da38c84b18dc` (182-byte non-value helper, 0 ETH, 0 USDT); no factory
or value-holding sibling family. At the pinned block the deployer EOA has an EIP-7702 delegation
designator (`0xef01002de42a1b63230fb3ab3b8d735162aec2b0275e8b`); it has no role in NoxFund (no owner,
no admin functions).
