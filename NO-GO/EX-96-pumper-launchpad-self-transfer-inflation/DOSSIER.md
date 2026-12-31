# Pumper Launchpad — legacy `PumperProtocolToken` self-transfer balance inflation and pool/reward drain

**Status:** EXTRACTABLE (agent verdict; parent assigns EX number)
**Confidence:** HIGH
**Chain:** Stable (chainId 988)
**Primary track:** prediction-launchpad
**Queue rank:** 847
**Pinned state block:** `51657011` (`0xac9671c127c2a2d3d7d219017a21632c96b623e3d066ddd5025262c9269c9f3e`)
**PoC fork block:** `51656433` (Stable public RPC archive window advanced; pinned balance evidence was captured at `51657011` before prune)
**Result JSON:** `research/campaigns/remaining-defi-categories/waves/wave_17/results/pumper-launchpad.json`
**Address set / lineage:** `research/campaigns/remaining-defi-categories/addresses/pumper-launchpad.json`
**Work folder:** `research/campaigns/remaining-defi-categories/waves/wave_17/work/pumper-launchpad/`

---

## 1. Protocol and deployment scope

Pumper Launchpad is a token launchpad on Stable. Every launch creates a fixed-supply token, seeds a one-sided Uniswap V3 launch range and continuation range against wrapped USDT (`WgUSDT`, 18 decimals, used as `WETH` in the launchpad), and locks the LP position (or hands it to a time-locker). The protocol is paid through the 1% Uniswap V3 pool fee harvested by `collectLpFees`; a share is routed to token-holder rewards (`depositRewards`/`claimRewards`) and the rest to protocol/creator recipients.

Full discovery (DefiLlama adapter, `PumperProtocolRegistry`, Etherscan V2 chain 988, Sourcify v2, Stable RPC) found:

- **353 unique protocol/token deployments**
  - **252 direct EOA creations** by deployer `0xa79f9370160864D00b6e050D621f9181797CE27B` (nonce observed `18624`), clustered into **231 runtime code hashes**
  - **101 registry tokens** across **16 token factories**
- **21 launchpad instances in six families**
  - `PumperProtocolLaunchpad`: **8 instances / 54 tokens** — legacy family, vulnerable token code
  - `PumperLaunchpad`: 5 / 28
  - `PumperLaunchpadV4`: 3 / 11
  - `PumperLaunchpadV4Multi`: 1 / 1
  - `PumperLaunchpadV4Multi4`: 1 / 3
  - `PumperLockLaunchpad`: 3 / 4
- Registry: `PumperProtocolRegistry` `0x7Cd190e5Ba34C1Ec8FE07F78EddB026719940492` (owner `0xa79f...`)
- `WETH` / reward asset: `0x817997Ca8394E26CCE3dE3A076a4889b27DbF9dE` (`WgUSDT`, 18 decimals)
- `USDT0`: `0x779Ded0c9e1022225f8E0630b35a9b54bE713736` (6 decimals)
- PoolManager: `0x3F95674d4C0c2FB1525DA536e0A57f4A86902665`
- Legacy launchpads (8): `0x601d2d5eeedd9d6fb8219186fd4a485d9b479fab`, `0x01e1d215693291a56c7cb1aa0588d839ca7b0880`, `0x972fdd30dc3ddbaac4e5af439b1ed5a984a34a4e`, `0xd2807482509b602f59d09882bc917402722dccec`, `0x3d9e406db11dd55d29121d4c7f1b759f970fb7ef`, `0x89163a08c1bcede80104637dcd369278f7e31808`, `0x76fa95c3b97fd3a25249ae5c341e03dbc333029b`, `0xf5d5142608925DDe5659eEaDDcEd63Ab7D1a62e0`
- All 54 legacy tokens are verified on Sourcify as `exact_match` or `match` to one of **six `PumperProtocolToken` source variants** (runtime code sizes `7787`, `7897`, `8065`, `8127`, `8130`, `8450` bytes). Every variant contains the same bug.

The later `PumperToken` generations use the standard OpenZeppelin-style sequential ERC-20 update and are not affected; a fixed-token control (`0x0380e0f1425Ce3aEE2e16c59CCeD76d355787BD1`) was run on the same fork.

---

## 2. Root cause

`PumperProtocolToken._transfer` caches both old balances and computes both new balances before writing them back:

```solidity
uint256 fromBalOld = _balances[from];
require(fromBalOld >= value, "balance");
uint256 toBalOld = _balances[to];
...
uint256 fromBalNew;
uint256 toBalNew;
unchecked {
    fromBalNew = fromBalOld - value;
    toBalNew = toBalOld + value;
}
_balances[from] = fromBalNew;
_balances[to] = toBalNew;
```

There is no `from != to` guard and no early return for self-transfers. When `from == to`:

1. `fromBalNew = old - value`
2. `toBalNew = old + value` (because `toBalOld == fromBalOld`)
3. `_balances[from] = old - value`
4. `_balances[to] = old + value` — overwrites the same storage slot with **`old + value`**

Calling `transfer(self, balanceOf(self))` therefore **doubles the sender's balance on every call**, while:

- `totalSupply()` is unchanged;
- `eligibleSupply` is unchanged (for eligible EOAs, both sides are eligible so no adjustment; for ineligible contracts, no adjustment);
- `Transfer(from, from, value)` is emitted, so the balance appears in logs but no supply was minted.

The most recent variant adds `if (to != from)` around the second `_settlePending` call to avoid double reward settlement, but leaves the sequential balance writes unchanged. The oldest `7787`-byte variant also lacks `eligibleSupply` entirely; the other five variants expose it and use it as the reward denominator.

### Why a contract holder is needed for the pool drain

`PumperProtocolToken` tracks reward eligibility by `extcodesize` (EOAs and 23-byte `0xef0100` EIP-7702 delegations are eligible; ordinary contracts are not). On a sell into the ineligible Uniswap pool, an eligible EOA's `eligibleSupply` would be decreased by the sold amount; selling inflated tokens would underflow `eligibleSupply` and revert. A contract holder is ineligible on both sides (`Holder -> launchpad -> pool`), so `eligibleSupply` is never decremented and the inflated balance can be sold freely.

The same balance inflation works for an EOA for the reward path: eligible self-transfer leaves `eligibleSupply` unchanged, but the EOA's balance grows. `depositRewards(amount)` increases `accRewardPerShare` by `amount * 1e36 / eligibleSupply`; `claimRewards()` pays `inflatedBalance * accRewardPerShare / 1e36 - rewardDebt`. A tiny deposit therefore buys a claim on the whole existing reward pot.

---

## 3. Exploit path

### A. Pool drain (contract holder)

1. Deploy a minimal `Holder` contract (not reward-eligible; can receive ETH).
2. `Holder` calls `PumperProtocolLaunchpad.buy{value: dust}(token, 0)` — at PoC `1e13` wei bought `1,642,318,618,749,255,400` raw TATER.
3. `Holder` calls `token.transfer(address(this), balanceOf(address(this)))` 40 times.
   - After 40 doublings the balance is `1,805,748,417,827,825,758,041,957,990,400` raw TATER (~1.8057e12 tokens), while `totalSupply` remains `1,000,000,000e18` raw.
4. `Holder` approves the launchpad and calls `launchpad.sell(token, chunk, 0)` in increasing chunks (`1e18`, `1e20`, ..., `1e30` raw).
   - `sell` pulls the token from `Holder`, swaps token → `WETH` via `SwapRouterV3.exactInputSingle`, unwraps `WETH`, and sends native ETH to `Holder`.
   - Because `Holder` is ineligible, `eligibleSupply` is untouched.
5. Pool `WETH` (`WgUSDT`) balance falls from `1,023,331,365,563,160,609` wei to `100,000,000,004` wei.

### B. Reward pot drain (EOA)

1. EOA buys dust V8 via the same launchpad (`1e13` wei); after the buy `eligibleSupply` is `1.618e18` raw (it was 0 at the pinned block before the buy).
2. EOA self-transfers its full balance 50 times → balance grows to ~`1.8129e33` raw, `eligibleSupply` stays `1.618e18`.
3. EOA wraps `105` wei of native asset to `WgUSDT`, approves V8, and calls `depositRewards(105)`.
4. EOA calls `claimRewards()`, which pays `118,219,490,218,475,520` wei `WgUSDT` against the `105` wei deposit.
5. V8's reward pot falls from `119,000,000,000,000,002` wei to `780,509,781,524,587` wei.

---

## 4. Before / after state (exact wei)

### PoC at Stable block `51656433`

| Item | Before | After / delta |
|---|---:|---:|
| TATER pool `WgUSDT` | `1,023,331,365,563,160,609` wei | `100,000,000,004` wei |
| TATER extracted (gross) | — | `1,023,331,265,563,160,605` wei |
| TATER buy cost | — | `10,000,000,000,000` wei |
| TATER net | — | **`1,023,321,265,563,160,605` wei** |
| V8 reward pot `WgUSDT` | `119,000,000,000,000,002` wei | `780,509,781,524,587` wei |
| V8 reward deposit | — | `105` wei |
| V8 `claimRewards()` | — | `118,219,490,218,475,520` wei |
| V8 net (after 1e13 buy + 105 wei) | — | **`118,209,490,218,475,415` wei** |
| Combined PoC net | — | **`1,141,530,755,781,636,020` wei WgUSDT** |

### Aggregate legacy-family custody at pinned block `51657011`

| Item | Wei `WgUSDT` | Human units |
|---|---:|---:|
| 54 legacy pools | `4,090,726,753,466,746,389` | 4.090726753466746389 |
| 54 legacy token reward pots | `292,144,073,816,001,943` | 0.292144073816001943 |
| **Total legacy-family value at risk** | **`4,382,870,827,282,748,332`** | **4.382870827282748332** |

Breakdown by legacy source variant (all share the same bug):

| Runtime size | Tokens | Pool `WgUSDT` wei | Reward `WgUSDT` wei | `eligibleSupply()` |
|---:|---:|---:|---:|---|
| 7787 | 4 | `225,037,008,088,335,600` | `3,928,031,917,787` | absent |
| 7897 | 27 | `794,662,625,424,979,082` | `0` | present |
| 8065 | 1 | `92,886,341,534,775,066` | `0` | present |
| 8127 | 2 | `38,585,054,476,277,665` | `96,300,012,179,998,141` | present |
| 8130 | 5 | `679,749,679,437,066,962` | `76,840,133,604,086,008` | present |
| 8450 | 15 | `2,259,806,044,505,312,014` | `119,000,000,000,000,007` | present |
| **Total** | **54** | **`4,090,726,753,466,746,389`** | **`292,144,073,816,001,943`** | — |

At the pin, 47 of the 54 legacy pools had non-zero `WgUSDT` (>1000 wei) and 5 legacy token contracts held non-zero reward `WgUSDT` (>1000 wei).

---

## 5. Economics

- **Capital required:** dust buy `1e13` wei (~0.00001 WgUSDT) per token; reward path adds a `105` wei reward seed. No flash loan, bridging, capital lockup, or admin role.
- **Gas:** observed `test_poolDrain_contract` gas `2,687,581`; `test_rewardDrain` gas `2,909,967`; combined ~`5.6M` gas. At the observed Stable gas price `1.125 gwei`, gas cost ≈ `0.0063` native units. At `WgUSDT`/USDT par, the PoC gross is ~`1.1415` USD and the aggregate legacy-family exposure is ~`4.3829` USD; gas is <0.2% of the PoC gain.
- **Net positive:** yes. PoC net from two contracts alone is `1.141530755781636020` WgUSDT before gas; all 54 legacy tokens hold `4.382870827282748332` WgUSDT at the pinned block. The economics are small in absolute USD terms but strictly positive and repeatable per legacy token.
- **Risks / limits:** selling very large chunks can leave a few wei of pool dust due to Uniswap V3 tick/liquidity limits (the TATER PoC left `100,000,000,004` wei rather than zero); each legacy token may have thin pools; reward path requires a token with non-zero reward pot and an eligible EOA; all execution is permissionless and read-only-compatible (no broadcasts were made).

---

## 6. PoC and reproduction

Harness: `waves/wave_17/work/pumper-launchpad/poc/test/Exploit.t.sol`

Tests:

- `test_poolDrain_contract` — contract `Holder` buys TATER, performs 40 self-transfers, sells chunks; asserts/logs pool `WgUSDT` drain.
- `test_rewardDrain` — EOA buys V8, 50 self-transfers, deposits 105 wei, claims `118,219,490,218,475,520` wei `WgUSDT`.
- `testFuzz_selfTransferInflatesDeployed(uint96)` — 200/200 runs passed at block `51656433`; asserts deployed legacy token balance increases by the self-transferred amount.
- `test_control_fixedTokenSelfTransferNoInflation` — new `PumperToken` control at `PoolManager`; asserts self-transfer leaves balance unchanged.

Reproduce (read-only fork; no broadcast):

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_17/work/pumper-launchpad/poc
forge test --match-path test/Exploit.t.sol \
  --fork-url https://rpc.stable.xyz \
  --fork-block-number 51656433 --fuzz-runs 200 -vv
```

A second harness, `poc/test/AllOldFuzz.t.sol`, embeds all 54 legacy token/pool pairs and asserts each inflates on self-transfer, `eligibleSupply` is unchanged, and sums the pinned pool/reward balances. It was authored for an archive RPC rerun; the pinned values were captured in `evidence/pinned_old_family_51657011.json`. The six source variants were independently fetched from Sourcify and checked in `evidence/old_token_variants.json`.

Pinned-state evidence files:

- `evidence/pinned_old_family_51657011.json` — 54 token rows with pool/reward balances, code sizes/hashes, `eligibleSupply`, and 8 legacy launchpads.
- `evidence/old_token_variants.json` — representative verified source per runtime size and the sequential same-slot write check.
- `evidence/registry_tokens.json`, `evidence/launchpad_clusters.json`, `evidence/eoa_all_creations.json`, `evidence/all_creations_clusters.json` — full discovery/lineage.
- `addresses/pumper-launchpad.json` — deployment/lineage address set.

---

## 7. Impact and recommended remediation

**Impact:** any unprivileged actor can inflate the balance of any of the 54 legacy `PumperProtocolToken` tokens without minting supply, drain the corresponding Uniswap V3 pool's `WgUSDT`/ETH reserves through `PumperProtocolLaunchpad.sell`, and drain token reward pots via the reward accumulator. At the pinned block the aggregate legacy-family custody is `4,382,870,827,282,748,332` wei `WgUSDT`; the demonstrated PoC net is `1,141,530,755,781,636,020` wei `WgUSDT` from two contracts alone.

**Remediation:**

1. Add an explicit `if (from == to)` early return (or perform a single sequential `_balances[from] -= value; _balances[to] += value;` update that cannot double-write a cached balance) in `PumperProtocolToken._transfer`.
2. Because the 54 legacy tokens are immutable, migrate liquidity/reward pots to replacement tokens or pause/retire the legacy launchpads; holders of legacy tokens are otherwise exposed to dilution and pool drains.
3. Review the reward-accounting path (`_settlePending` / `eligibleSupply`) for the same self-transfer edge; the older `7787`-byte variant lacks `eligibleSupply` and should be treated as fully deprecated.

**Scope notes:** the admin EOA `0xa79f...` ownership of the registry/launchpads is privileged and was not used. The newer launchpad families (`PumperLaunchpad`, `V4`, `V4Multi`, `V4Multi4`, `LockLaunchpad`) use standard `PumperToken` and are not vulnerable to this self-transfer write; they were mapped and included in lineage but are not part of this finding.
