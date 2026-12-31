# Silo Protocol — claim `Accounts[1]` mismatch and stateless LogicSig vault theft (Algorand)

**Status:** EXTRACTABLE (no EX number assigned; parent assigns from EX-01)
**Campaign:** remaining-defi-categories, wave 22, agent 7
**Target:** Silo Protocol (`silo-protocol`, rank 1063, category Options Vault, track basis-options, chain Algorand mainnet-v1.0)
**Confidence:** HIGH
**Pinned state:** Algorand round **68158049** (read-only indexer/algod snapshot; no transactions broadcast)
**PoC evidence:** `research/campaigns/remaining-defi-categories/waves/wave_22/work/silo-protocol/fuzz/silo_claim_exploit_test.go` and `.../fuzz/avm_run.log` (both tests PASS)

## 1. Protocol and deployment

Silo Protocol is an Algorand options-vault protocol. Vault state and depositor claims live in stateful Algorand apps; each vault is an escrow account `W` controlled by a **642-byte LogicSig program** (stateless program signature, no private key). The app stores vault parameters and each depositor's claim in the depositor's local state under key `W`.

Full lineage discovery (see `research/campaigns/remaining-defi-categories/addresses/silo-protocol.json`):

- Manager/creator: `46T4OXYYTK4L3P3AIZSFRKYKQIANDWALW32G3TVEE3OFY3YVW7AQH74ETA` (rekeyed to `GH6WGOYHWYXD7X56MPQJACOR47SF4OZJM4RAPVGIGYUVAC5NZJTXUN3E2E`).
- Created **19 apps** (8 distinct approval code hashes):
  - **Call-style vault apps (7):** `913906096`, `956194308`, `956247502`, `956247713`, `956266005`, `956274842`, `956281863`.
  - **Put-style vault apps (8):** `913908430`, `913936455`, `913938637`, `913943633`, `913946536`, `913948127`, `913951447`, `956282323`.
  - **Unrelated DAO-vote apps (4):** `1038097625`, `1038098184`, `1038099154`, `1038107555` (0 opted-in accounts).
- **25 value-bearing vault LogicSig accounts** with local state (`collateral` / `exercised` > 0).
- Claim family examples:
  - Call app `956281863` (app address `IN5J...`; approval sha256 `9eafb1e92a602859...`); vault LogicSig `W = K6VJV6SBIRXBIZRBZRLAYF5HGZK6BYZ55SPLMHW2CLRDPD4TT2IPNDGZJU`; victim `ZTEINFMY4ILINZAJH3OWMNFGXR6DX4LQSOGC34CAS7X2C2GYKZHCTOXNUM`.
  - Put app `956282323` (approval sha256 `691bf2ccd0220b56...`); vault LogicSig `W = U2CXZRSZOJKIEEO7NQPSPANLAWO2KEZWJDVS52P62PV7QFG4PBO3WD2YHM`; victim `FWOQPLQ3KF5R7MUUNWYJSAE7TZA3HHNXHKXDM2OAWR4RXQT2WXDTLL6RV4`.
  - Attacker controls `gtxn0.Sender` (arbitrary Algorand account).

Algorand stateful apps and LogicSig programs are immutable (no proxy/upgrade path). All 15 Silo apps and 25 vault accounts were enumerated via Indexer v2 `/applications?creator=...`, `/accounts?application-id=...` and algod `/v2/teal/disassemble`.

## 2. Bug

The `claim` action of the Silo vault app is intended to let a depositor redeem their holdings after expiry/claim conditions. Its TEAL group checks (from deployed approval program `app_956281863_9eafb1e9.teal`, lines 60–229; same pattern in put `app_956282323_691bf2cc.teal`):

1. `GroupSize == 4`.
2. `gtxn1` is the app call from vault LogicSig `W`, `ApplicationArgs[0] == "claim"`, `Accounts[1]` supplied as the depositor/victim account.
3. `gtxn2.Sender == txn.Sender (W)` and `gtxn3.Sender == W`.
4. `NumAccounts == 1` (only one account supplied to app call), so `Accounts[1]` is the supplied victim.
5. `gtxn0.Sender != W`, `gtxn0.Receiver == W`, `gtxn0.Amount == gtxn1.Fee + gtxn2.Fee + gtxn3.Fee` (attacker funds the three W transaction fees).
6. Payout transactions:
   - **Call-style:** `gtxn2` is ALGO payment from W to `gtxn0.Sender` for `(collateral - exercised) * holdings / collateral`; `gtxn3` is USDC ASA `31566704` transfer from W to `gtxn0.Sender` for `1003 * strike * 10^mag * exercised * holdings / (1000 * 10^dec * collateral)`.
   - **Put-style:** `gtxn2` is USDC transfer from W to `gtxn0.Sender` for `(collateral - exercised) * strike * 10^mag * holdings / (collateral * 10^dec)`; `gtxn3` is ALGO payment from W to `gtxn0.Sender` for `1003 * exercised * holdings / (1000 * collateral)`.
7. **Critical missing check:** the app uses `txna Accounts 1` + `txn Sender` (`W`) to read and then delete the depositor's local state (`app_local_del`) and to compute `holdings`, but **never requires `Accounts[1] == gtxn0.Sender`**. The payout receivers are forced to equal `gtxn0.Sender`, not `Accounts[1]`.
8. `W` is a stateless LogicSig: anyone can construct a group satisfying the LogicSig TEAL, and `W`'s signature is automatically valid for gtxn1/2/3. The LogicSig does not bind the victim `Accounts[1]` to the recipient `gtxn0.Sender` either.

**Result:** an arbitrary attacker supplies any victim as `Accounts[1]` and receives that victim's vault claim at `gtxn0.Sender`, while deleting the victim's local claim.

## 3. Exploit path (executed in deployed AVM bytecode)

Test source: `waves/wave_22/work/silo-protocol/fuzz/silo_claim_exploit_test.go` (uses go-algorand `data/transactions/logic` AVM evaluator with exact deployed approval/clear binaries and 642-byte LogicSig files).

### Call vault test — app `956281863`, W `K6VJ...`, victim `ZTEIN...`

Before state at pinned snapshot (round 68158049):
- W ALGO balance: `200,860,000` microALGO (200.86 ALGO)
- Victim local state `W -> 200,000,000` microALGO
- Vault params: `collateral=222,000,000`, `exercised=0`, `strike_figure=32`, `strike_magnitude=4`, `decimals=6`, `asset_id=0`, `expiration=1671840000`

Group:
- `gtxn0`: attacker payment to W `3000` microALGO (funds W fees; attacker also pays own fee `1000`).
- `gtxn1`: app call `956281863`, sender W, args `["claim"]`, `Accounts[1]=victim`.
- `gtxn2`: ALGO payment W -> attacker `200,000,000` microALGO.
- `gtxn3`: USDC asset transfer W -> attacker amount `0`.

Result: **PASS** — victim local claim deleted; attacker receives **200,000,000 microALGO (200 ALGO)**. Attacker cost 4,000 microALGO (0.004 ALGO).

### Put vault test — app `956282323`, W `U2CXZ...`, victim `FWOQ...`

Before state:
- W ALGO balance: `547,061,199` microALGO; W USDC balance: `1,744,145` microUSDC
- Victim local state `W -> 550,000,000` microALGO
- Vault params: `collateral=555,000,000`, `exercised=549,500,000`, `strike_figure=32`, `strike_magnitude=4`, `decimals=6`, `asset_id=0`, `expiration=1671840000`

Group:
- `gtxn0`: attacker payment to W `3000` microALGO (funds W fees; own fee 1000).
- `gtxn1`: app call `956282323`, sender W, args `["claim"]`, `Accounts[1]=victim`.
- `gtxn2`: USDC asset transfer W -> attacker `1,744,144` microUSDC.
- `gtxn3`: ALGO payment W -> attacker `546,183,198` microALGO.

Result: **PASS** — victim local claim deleted; attacker receives **546,183,198 microALGO (546.183198 ALGO) + 1,744,144 microUSDC (1.744144 USDC)**. Cost 4,000 microALGO.

The LogicSig evaluation check for `gtxn1..3` with the 642-byte W program also PASSED in both tests.

## 4. Scope at pinned round 68158049

State scan using `evidence/vulnerable_claims.json` (built from Indexer v2 state at round 68158049):

| Metric | Value |
|---|---:|
| Victim-vault claim pairs | **42** |
| Distinct victim accounts | **27** |
| Distinct vulnerable vaults | **14** |
| App families represented | `913906096` (29 pairs), `913951447` (7), `956282323` (3), `956281863` (3) |
| Call / put pairs | 32 call / 10 put |
| Aggregate UNDERLYING payout | **1,223,624,606 micro units** = **1,222,624,606 microALGO** (40 ALGO pairs) + **1,000,000 micro-DEFLY** (ASA `470842789`, 2 pairs; one pair pays 0 DEFLY) |
| Aggregate USDC payout | **14,668,957 microUSDC** = 14.668957 USDC |
| Aggregate known USD (ALGO $0.10717, USDC $1) | **≈ $145.70** excluding 1 DEFLY ASA |
| Per-vault sum check | every vault's summed claim payout ≤ W's pinned balance (0 vaults over) |

Top vaults by claim payout:

| Vault W | App | Pairs | ALGO/DEFLY payout | USDC payout |
|---|---:|---:|---:|---:|
| `U2CXZ...` | 956282323 (put) | 1 | 546,183,198 microALGO | 1,744,144 |
| `QUSJR6...` | 913906096 (call) | 14 | 218,891,834 microALGO | 3,035,279 |
| `K6VJ...` | 956281863 (call) | 1 | 200,000,000 microALGO | 0 |
| `HUHMG5...` | 913906096 (call) | 5 | 90,126,119 microALGO | 1,079,082 |
| `LWIFN...` | 956281863 (call) | 2 | 51,000,000 microALGO | 0 |
| `UTDAJT...` | 913906096 (call) | 6 | 45,785,965 microALGO | 2,460,707 |
| `KEFXU...` | 913951447 (put) | 3 | 39,613,490 microALGO | 5,041,745 |
| `NANGC...` | 913906096 (call) | 3 | 23,000,000 microALGO | 0 |

Legacy and current app families are both vulnerable; the DefiLlama adapter only references older apps and reports ~$92 TVL, which understates the vulnerable claim state and misses the newer 2023 apps.

## 5. Economics

- **Gross single claim examples:** 200 ALGO (call K6VJ) ≈ **$21.43** at $0.10717/ALGO; 546.183198 ALGO + 1.744144 USDC (put U2CXZ) ≈ **$60.28**.
- **Aggregate known gross:** 1,222.624606 ALGO × $0.10717 + 14.668957 USDC = **$145.70** excluding 1 DEFLY ASA.
- **Attacker cost per group:** 4,000 microALGO = **0.004 ALGO ≈ $0.00043** (1000 microALGO gtxn0 own fee + 3000 microALGO payment to W funding its 3 transaction fees). For all 42 pairs, fee cost ≈ 0.168 ALGO ≈ **$0.018**.
- **Capital/opt-in:** no flash loan or principal needed. To receive USDC/DEFLY the attacker must opt in to ASA `31566704` / `470842789` (Algorand min-balance lock of 0.1 ALGO each, recoverable on close-out); the 40 pure-ALGO pairs require no ASA opt-in. Return is many orders of magnitude above dust cost.
- **Net:** positive at pinned state and immediately permissionless; no admin/role gate.

## 6. PoC and reproduction

Evidence directory (`waves/wave_22/work/silo-protocol/evidence/`):
- `app_956281863_approval.bin`, `app_956281863_clear.bin`, `app_956282323_approval.bin`, `app_956282323_clear.bin` — exact deployed program bytes;
- `app_956281863_9eafb1e9.teal`, `app_956282323_691bf2cc.teal` — disassembled TEAL inspected for the missing `Accounts[1]` check;
- `silo_k6_lsig.bin`, `silo_u2_lsig.bin` — 642-byte W escrow LogicSig programs;
- `vulnerable_claims.json` — 42 pairs at pinned round 68158049.

Harness:
```bash
# copy harness into a go-algorand checkout (logic package has its C/libsodium deps set up)
cp research/campaigns/remaining-defi-categories/waves/wave_22/work/silo-protocol/fuzz/silo_claim_exploit_test.go \
   /path/to/go-algorand/data/transactions/logic/silo_claim_exploit_test.go
cd /path/to/go-algorand
SILO_EVIDENCE_DIR=/abs/path/to/waves/wave_22/work/silo-protocol/evidence \
  go test ./data/transactions/logic -run TestSilo -v
```
Expected log (`avm_run.log`):
```
TestSiloCallVaultClaimAccountsMismatchExploit PASS — CALL app 956281863 claim PASSED; victim claim deleted; attacker payout 200000000 microALGO
TestSiloPutVaultClaimAccountsMismatchExploit PASS — PUT app 956282323 claim PASSED; victim claim deleted; attacker payout 546183198 microALGO + 1744144 microUSDC
PASS
```
No transaction was broadcast; everything is local AVM evaluation against deployed bytecode and pinned state.

## 7. Risks, liveness and limitations

- **State movement:** any party could claim or deposit/change state before the attacker executes; the 42 pairs are pinned at round 68158049 and payouts are bounded by current W balances. Use fresh state before execution; the bug persists in immutable deployed code.
- **Transaction fees / opt-in:** Algorand requires sender/receiver opt-in for ASA transfers; attacker must opt in to USDC (and DEFLY for the one 1.0 DEFLY pair). 40 pure-ALGO pairs have no ASA dependency.
- **Group atomicity:** all four transactions must be in the same group; attacker constructs them; W LogicSig validates group shape. If any check fails, the whole group reverts.
- **Defensive fix (for disclosure):** add the identity constraint in `claim` — require `txna Accounts 1 == gtxn 0 Sender` (or require claimant `gtxn0.Sender` to be the account whose local holdings are read/deleted), and mirror this in the LogicSig/vault constraint; additionally validate the victim's claim against any expiry/time condition required by the product.
- **Model-custody check:** no signed off-chain quote, order or bridge exists; the vault LogicSig and app are the complete authority surface.

## 8. Falsifier

The finding is falsified if at/after Algorand round 68158049 (a) the W LogicSig rejects a 4-txn group in which W sends `claim` and payouts to `gtxn0.Sender`, or (b) the app `claim` branch enforces `Accounts[1] == gtxn0.Sender` / otherwise rejects paying the victim's holdings to a different sender, or (c) the 42 victim-vault pairs have zero holdings or W balances insufficient for the computed payouts. A code/state observation adding an `Accounts[1]` identity check to the claim action (or changing W LogicSig to bind claimant identity) would defeat the exploit.
