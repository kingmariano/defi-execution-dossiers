# EX-151 — Pencils Protocol — Scroll

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-24T22:48Z (Scroll block 37161384, hash `0x7d4940e17797b695fe5f947ebd20ae360b86eb35365ad4cc9a3c6a96ca5b4648`, timestamp 1798149078)
**Dossier:** `extractables/executable_now/EX-151-pencils-protocol-uninitialized-penpadstake.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- The legacy PenPadStake implementation `0x5FC429110A64bC51b57Ca86dCE1714FD0fBec303` on Scroll is deployed directly, is completely uninitialized (all storage slots 0..600 are zero), and still holds **662.55628 DAPP** at fresh Scroll block **37161384**. The earlier dossier state at **37112455** is unchanged (same codehashes, same DAPP balance).
- Anyone can call `initialize(...)` with their own roles/signer and then `claim(...)` a forged EIP-712 allocation to transfer all 662.55628 DAPP. We re-derived the exact digest formula via decompiler/trace, fork-tested the exploit at the fresh pin (sha256/keccak codehashes match; 662.55628 DAPP transferred; a second initialize reverts).
- **Economics are dust:** live DAPP/WETH iZiSwap pool holds 503,449.28 DAPP / 0.016429 WETH (TVL **$51.07**, DAPP price $0.0000507, 1% fee). Selling all 662.55628 DAPP yields an estimated **0.00002138 WETH ≈ $0.0332** (constant-product estimate; exact iZiSwap concentrated fill unverified, same order of magnitude).
- After 2-tx Scroll L2 gas + Scroll L1 data fees (~$0.00235) and the cheapest live Relay bridge out (0.0000213772 WETH → 0.000004121 ETH = $0.0064, fees ~$0.0251), the best-case pre-positioned net is ~**$0.0041**; from an Ethereum treasury with 0.0005 ETH Layerswap funding (loss $0.0319) the all-in net is **negative ≈ -$0.028**. Even ignoring repatriation, gross $0.033 is far below the $5 GO threshold.
- **NO-GO / no_go** decisively. No permissionless way to increase size: other DAPP holders (VestFactory etc.) require valid SIGNER_ROLE signatures; active proxy and second old impl hold 0 DAPP. Package retained for reproducibility; **do not broadcast for profit**.

## 1. Dossier re-derivation against live state

### Deployed code and live state

All fresh reads at Scroll pin **37161384** are in `evidence/live_state_scroll_fresh.json`; dossier-pin comparison at **37112455** is in `evidence/live_state_scroll_dossier_pin_37112455.json`; ETH/USD in `evidence/eth_usd_chainlink_fresh.json`; sample Scroll receipt in `evidence/scroll_receipt_l1fee_sample.json`.

| Contract | Address | Live size / keccak256 | Dossier codehash | Match |
|---|---|---:|---|---|
| Old PenPadStake impl (uninitialized, holds DAPP) | `0x5FC429110A64bC51b57Ca86dCE1714FD0fBec303` | 13,507 / `0x017d10ac569b2c0e6cd6d206a2639e585dac194b67c8dfe0b37053a320b5e1f8` | `0x017d10ac569b2c0e` | yes |
| Other old impl (0 DAPP) | `0x516629EC1632bd723dbB39B2C697222B612bF416` | 13,554 / `0x79a62f6114453de5083da8e57a9cb27af2284c4f0c6eb74964520fb1fdd33f6f` | `0x79a62f6114453de5` | yes |
| Active PenPadStake proxy (0 DAPP, 0 ETH) | `0x8F53fA7928305Fd4f78c12BA9d9DE6B2420A2188` | 680 / `0x932cddc50793da935ccf915651ad67f6b746e9936fcc5614f0ff492563782c75` | `0x932cddc5...` | yes |
| Active impl | `0xCf9BeDF1922011dAe7565388B37736bBD677BB22` | 12,878 / `0xde81f659a3ffef14eca015b2c98a9aabadd96b70df4fb1bdea8217cc009d0ca7` | matches | yes |
| DAPP token (ScrollStandardERC20 bridged) | `0xb0643F7b3e2E2F10FE4e38728a763eC05f4ADeC3` | 45 / `0xb68c8f98e842e81b5ac85d3114b642b19ceb798c7ff1213674a4ab8f2e336343` | matches | yes |
| WETH | `0x5300000000000000000000000000000000000004` | 5,871 / `0xe8c4073351c26b9831c1e5af153b9be4713a4af9edfdf32b58077b735e120f14` | matches | yes |
| iZiSwap DAPP/WETH pool | `0x9761FAB940dAc9cDc40ad83f1ad11A6377E0Bf09` | 17,578 / `0xdced180607dbd7b8143a1d0ab4d79e23a251847b8bf96aa2bfac9f442fb9430f` | matches | yes |

Live calls (raw in evidence):

- `DAPP.balanceOf(0x5FC4...)` = `0x23ead0c249503f8000` = **662,556,280,000,000,000,000 raw = 662.55628 DAPP**; `DAPP.decimals()` = 18; `DAPP.totalSupply()` = `0x0c2599921e68fce4b51cdf` = **14,684,670.276053418747698399** (unchanged vs dossier).
- `old_impl.paused()` = false, `penToken()` = 0, `totalValueLocked()` = 0, `stakedUserCount()` = 0, `stakeEndTimestamp()` = 0, `unlockStartTimestamp()` = 0, `minStakeAmount()` = 0, `percentageDenominator()` = 0 (all uninitialized; storage slots 0..600 all zero at fresh pin).
- ETH balances: old impl = 0; other old impl = 0; active proxy = 0. `DAPP.balanceOf` old_impl_2 = 0, active_proxy = 0.
- `old_impl` has no role/admin initialized; `initialize` succeeds permissionlessly in fork test; a second call reverts (`evidence/fork_test_positive_and_negative.log`).
- iZiSwap pool: `fee()` = `10000` (1% on 1e6 scale), `tokenX()` = WETH, `tokenY()` = DAPP, `WETH.balanceOf(pool)` = `16429108229722683` wei = 0.016429108229722683 WETH, `DAPP.balanceOf(pool)` = `503449283542947348436983` raw = 503,449.2835429474 DAPP, TVL ≈ **$51.07** at ETH $1,554.116.
- Scroll gas: `eth_gasPrice` = `0x1d52b` = **120,107 wei** (0.000120107 gwei). Sample live tx receipt `0x5b4dc3...` in block 37162959: `effectiveGasPrice` = 150,133 wei, `gasUsed` 122,641, and **`l1Fee` = 702,777,593,868 wei = 0.0000007028 ETH (~$0.00109)** per simple tx. Scroll does have per-tx L1 data fee (omitted by dossier).

### Exact bug path in deployed code

`0x5FC429...` is a UUPS implementation deployed directly (not behind an ERC-1967 proxy; deployer nonce 4). Its `initialize(address defaultAdmin, address pauser, address upgrader, address owner, address signer, uint256 minStakeAmount, uint256 percentageDenominator, uint256 stakeEndTimestamp, uint256 unlockStartTimestamp, address penTokenAddress)` lacks an initializer guard (implementation not initialized / no `_disableInitializers` in constructor path), so anyone can call it. It sets roles, sets `penToken = DAPP`, and (as verified in our fork test) sets storage slots 351/352 to EIP-712 `HASHED_NAME`/`HASHED_VERSION` (hashedVersion = keccak256("1")).

`claim(UserAllocationData data, bytes signature, address signer)` selector `0x7a8d2fe2` requires:
- `data.user == msg.sender`; `functionName == 0xb8b758361d5e84380ef1e632f89d8e76a8677dbc3f4b93a4f9d75d2a6048f312`; `activityName == 0xf0af2647fd5e2c40950f022ae3ee616bac796de5ea6f3316e4c13c4d65ff8c9f`;
- valid ECDSA signature over `digest = keccak256(abi.encodePacked(hex"1901", domain, structHash))`, where domain uses `keccak256("EIP712Domain(string name,string version,uint256 chainId,address verifyingContract)")`, `HASHED_NAME = 0x362eafaa...38c8b8`, `HASHED_VERSION = 0xc89efdaa...98b8bc6` (keccak("1")), chainid 534352, address old_impl; `TYPEHASH = 0xc7e5fb273a920cf503500e9cdcf43c86fe6957d85fa0c26b01b1d87b301f3218`; struct fields `(user, allocation, unlockAmount, expirationTime, functionName, activityName, userDecision, vaultAddress)`;
- recovered signer == `signer` argument and `hasRole(SIGNER_ROLE, signer)`; not paused; user not previously claimed; `block.timestamp < expirationTime`.

Decompiler/trace evidence is in `evidence/old_impl_digest_formula.txt`; the fork tests confirm: PoC fixed digest `0xb75b670f...` matched after initialize; our arbitrary-attacker digest `0x3138432a...` and atomic helper address digest executed successfully at fresh pin 37161384 (`evidence/fork_test_positive_and_negative.log`, `evidence/fork_test_atomic_helper.log`).

### Difference table: dossier claim vs live observation

| Item | Dossier said (block 37112455) | Live at fresh block 37161384 | Difference / correction |
|---|---|---|---|
| Code hashes | listed | all match exactly | No upgrade/fix |
| DAPP at old impl | 662,556,280,000,000,000,000 raw | same `0x23ead0c249503f8000` | Unchanged, still claimable |
| Total DAPP supply | 14,684,670.276053418747698399 | same | Unchanged (no mint) |
| Uninitialized state | all getters zero/false; initialize succeeds | same; storage 0..600 all zero; fork test initialize succeeds; reinit reverts | Confirmed |
| Digest | `0xb75b670f...` fixed; said “digest independent of msg.sender/signer” | Before initialize trace digest is `0xdf05416442abbff17ce96f4d544de0005d9a1fb26acf31abae3853a906726899`; initialize sets slots 351/352; after initialize digest for PoC data = `0xb75b670f...`; digest depends on the `user` field and initialized domain but not on the ECDSA signer key | Partially wrong/incomplete: attacker must recompute digest for their own `user` address (formula derived and fork-proven) |
| DAPP/WETH exit pool | pool `0x9761...` price $0.0000391444, reserve ~$144.72; gross 662.55628 DAPP ≈ $0.02594 | live pool 503,449.2835 DAPP / 0.0164291082 WETH; TVL $51.07 at ETH $1554.12; DAPP price $0.0000507; gross estimated $0.0332 | Dossier TVL/price wrong (pool ~2.8x smaller than claimed, but close ETH-relative value); still dust. Exact iZiSwap concentrated fill UNVERIFIED; pool TVL caps exit |
| Gas | claim test 125,104 gas; ~425k total; `425k × 120,107 wei = 0.000000051 ETH ≈ $0.00010`; ignored L1 fee | `eth_gasPrice` 120,107 wei, sample tx effective 150,133 wei and **`l1Fee` 702,777,593,868 wei per simple tx**; 2 tx L2 gas + L1 fee ≈ 0.00000146 ETH ≈ $0.00235 | Dossier omitted per-tx L1 data fee (~20× larger than L2 gas; still small vs $5 but material vs $0.033) |
| Cross-chain economics | “Capital required: 0 (no bridging; only two Scroll txs)” and “Net positive ≈ $0.0255” | ETH→Scroll 0.0005 ETH Layerswap loses $0.0319 incl L1 gas; Scroll→ETH Relay quote for 0.0000213772 WETH yields 0.000004121 ETH ($0.0064), fees $0.0251 (81% loss at dust); all-in net negative -$0.0279 | Dossier's “net positive” ignored bridge/repatriation and L1 fee; live all-in is negative; best-case pre-positioned net ~$0.0041 still dust |
| Other value holders | VestFactories hold ~440,054 DAPP requiring signer; active proxy stale TVL 0 ETH; pTokens initialized | Fresh read confirms active proxy 0 DAPP/0 ETH, other old impl 0, VestEarly 256,880.53 DAPP + VestOther 23,963.67 DAPP (signer-gated); pTokens unchanged | Confirmed; no permissionless siblings |

## 2. Cross-chain funding and repatriation (ETH treasury)

Live LiFi quotes raw in `evidence/bridge_quotes.json` (ETH price $1,554.11605937 from Chainlink, Ethereum block 26703313).

- **ETH → Scroll funding:** LiFi selected **Layerswap**: `eth_to_scroll_0.0005_ETH` — 0.0005 ETH ($0.7771) → **0.00049709 ETH** (~$0.7725), execution ~11 s; fees $0.004477 plus source L1 gas 0.000017620 ETH (~$0.0274); total cost $0.8044, output value $0.7725, loss **$0.0319**. Also quote 0.002 ETH → 0.00199331 ETH (fees $0.0104, L1 gas $0.0275? same source gas) for buffer. Fallbacks: native Scroll bridge deposit (ETH L1 → Scroll L2 bridge; slower, L1 gas comparable or higher), Relay/LiFi alternative route, CEX withdrawal (KYC/minimums far above dust). Gas token acquisition: bridge delivers native ETH; WETH can be wrapped/unwrapped as needed.
- **Scroll → ETH repatriation:** LiFi selected **Relay** (`relaydepository`): `scroll_weth_to_eth_0.0000213772_WETH` — 0.0000213772 WETH (all estimated DAPP sale proceeds, ~$0.03322) → **0.0000041212488278 ETH** (~$0.0064), execution ~4 s; fee components: LiFi Fixed $0.0001 + Relayer Gas $0.0051 + Relayer Service $0.0187 = **$0.0251** fixed; loss **$0.0268 (81%)**. For 0.00003 ETH input quote output 0.0000131788 ETH (~56% loss). Fallbacks: native Scroll bridge withdrawal (requires L2→L1 proof finalization, likely minutes-hours and L1 claim gas; retail quote worse), hold WETH on Scroll (not ETH treasury), or CEX (minimum deposit far above $0.03). **Net repatriated value after bridge = ~$0.0064** before Scroll gas, i.e. negative from an ETH treasury.
- **Gas-token acquisition:** same bridge; 0.0005 ETH yields ~0.000497 ETH on Scroll, far more than the ~0.00000016 ETH L2 gas needed.

## 3. Private mempool / front-running

- **Scroll has no public mempool/MEV relay equivalent to Flashbots/MEV Blocker:** it is a centralised-sequencer zk-rollup; transactions are submitted through RPC/sequencer endpoints and ordered by the sequencer. There is no public searcher mempool to sandwich the claim; still, if the `initialize` call were sent as a separate public transaction, a faster party could front-run with their own initialization parameters and seize the signer role.
- **Mitigation implemented:** atomic helper `PencilsHelper.execute` calls `initialize` and `claim` and transfers DAPP to the owner in a single transaction; the helper is deployed in a prior benign deployment tx. A front-runner cannot steal funds from the execute tx because DAPP is delivered to the helper/owner within the same call; the only race would be seizing `initialize` before execute, mitigated by sending through your own RPC node / sequencer directly and by the dust value (<$0.04 gross). There is no copycat profit worth a private bundle.
- **Copycat analysis:** even if copied, DAPP is sent to `msg.sender`? No — data.user must equal `msg.sender` (the helper), and DAPP is transferred to helper then owner; a copycat cannot redirect helper owner. The claim signature is bound to helper address and digest. Front-running initialization before our tx would only make claim fail (loss ~$0.001 gas), not steal funds.

## 4. Flashloan feasibility

Every hypothesis tested:

1. **Atomic flashloan of required asset:** There is **no required flashloan asset** — the exploit requires zero principal and only Scroll gas (~$0.0002). The output asset DAPP is received via `claim`, not purchased or borrowed. No Aave/Balancer flashloan exists on Scroll for this path in any case; even if a lender existed, flashloaning DAPP/ETH would add a fee (~5–9 bps) and cannot increase the 662.55628 DAPP balance.
2. **Acquisition-only flashloan:** Not applicable — there is no token to acquire before the exploit; seed capital is only gas (0.00000016 ETH). A flashloan of ETH would cost more in fee/gas than the ~$0.03 gross and cannot wrap the helper deployment + execute across two transactions.
3. **LP/receipt/PT token flashloan:** Not applicable — DAPP/WETH LP token is not used; the vulnerable contract holds raw DAPP, not an LP/receipt/PT token. Flashloaning LP tokens doesn't give claim rights.
4. **Flashloan + collateralized loop:** No loop exists; claim is one-time (`userClaimed[msg.sender]`, and after claim old impl DAPP = 0). A collateralized loop would require >$0.03 collateral to capture $0.033 gross and would lose money to gas/fees.
5. **Cross-chain / non-atomic variant:** best funding is non-atomic bridge 0.0005 ETH → Scroll ETH (or pre-position ~$0.001 ETH); no flashloan can span the two-tx helper deployment+execute or the L1↔L2 bridge.
6. **Final determination: unnecessary / not applicable (zero principal; gas dust).** `flashloan_feasible=false`, `flashloan_provider="not applicable (zero principal; only Scroll gas ~$0.0002)"`, `flashloan_fee_usd=0`. Even zero-cost flashloan would not fix the $0.033 gross exit / bridge-loss blocker.

## 5. Minimum capital and loopability

- **All-in minimum from Ethereum treasury:** 0.0005 ETH bridge funding ($0.7771) + L1 source gas 0.00001762 ETH ($0.0274) = **$0.8044** (≈$0.80). The bridge delivers 0.00049709 ETH on Scroll; enough for gas (~$0.00235 incl L1 fee) + exit bridge. If the wallet already has ETH on Scroll, minimum is just 2-tx gas ≈ **$0.00235** (plus tiny buffer); if it has ETH but must bridge out, still negative.
- Fits $500 budget: yes physically, but profit is dust/negative; the binding constraint is exit value ($0.033) and fixed bridge fee ($0.025), not capital.
- **Loopability:** **false, loops=0.** Binding constraint is the single 662.55628 DAPP balance and one-time claim; after claim old impl holds 0. Other DAPP holders (VestFactory ~440k DAPP) are SIGNER_ROLE-gated, not repeatable. No loop, no compounding, no yield.

## 6. Maximum profit and siblings

- **Optimized size:** full 662.55628 DAPP is the only claimable amount. Gross exit estimate: 662.55628 × 0.99 fee-adjusted into pool 503,449.2835 DAPP / 0.0164291082 WETH → **0.0000213772 WETH** = **$0.03322** at $1,554.12/ETH (constant-product estimate; exact concentrated iZiSwap fill not fork-simulated, UNVERIFIED exact amount but pool TVL $51.07 caps any exit to <$0.04 in practice). After 2-tx L2+L1 fee ($0.00235) and cheapest bridge out ($0.0251 fees / $0.0064 realized), **max net profit USD = $0.0041** (pre-positioned ETH on Scroll; from ETH treasury all-in -$0.0279). If one simply holds WETH on Scroll, value ~$0.033 but not repatriated; still < $5.
- **Sibling table:**

| Target | Chain | Address | Balance / TVL | Estimated extractable | Status / evidence |
|---|---|---|---:|---:|---|
| Old impl 0x5FC4 (target) | Scroll | `0x5FC429110A64bC51b57Ca86dCE1714FD0fBec303` | 662.55628 DAPP; exit pool TVL $51.07 | gross $0.033; max net $0.0041 | **Live, fork-proven claim; dust NO-GO** |
| Other old impl V2 0x5166 | Scroll | `0x516629EC1632bd723dbB39B2C697222B612bF416` | 13,554 bytes same family; 0 DAPP, 0 ETH | $0 | No value (`live_state_scroll_fresh.json`) |
| Active PenPadStake proxy | Scroll | `0x8F53fA7928305Fd4f78c12BA9d9DE6B2420A2188` | DAPP 0, ETH 0; stale TVL 327.9 (accounting only), 5979 stakers; stakeEnd passed | $0 | No value; active impl 0xCf9B different code |
| VestFactoryEarlyUser | Scroll | `0xa92E2857730093AD8127c14247a7126ac32d97e0` | 256,880.53 DAPP | $0 permissionless | claim requires valid SIGNER_ROLE ECDSA bound to beneficiary; not forgeable |
| VestFactoryOther | Scroll | `0xfB69bC1B3Eb7bAf00f8687E4e6138F348415221E` | 23,963.67 DAPP | $0 permissionless | same signer gate (dossier ~440,054 across all vesting factories) |
| 15 pToken vault proxies (pWETH/pSTONE/etc.) | Scroll | e.g. pWETH `0x88844c8f...` | ~$44 residual TVL per dossier; live zero/rounding | $0 | initialized, floor-rounded deposit/withdraw; fuzz no profit (dossier); no uninitialized path |
| Prior EX-01..EX-83 / all 223 | — | address/keyword search | — | — | No overlap (`evidence/duplicate_check.json`) |

- **Cap:** real exit pool DAPP reserve 503k DAPP / 0.01643 WETH caps proceeds; total DAPP claimable permissionlessly is exactly 662.55628; no larger target exists without SIGNER_ROLE.

## 7. Timing, locks and maturity

- **Gate:** none beyond uninitialized old impl continuing to hold DAPP; anyone can call initialize+claim immediately. No oracle/epoch/keeper/victim/admin action; no lock/maturity (`maturity_days=0`, `maturity_date=""`).
- **Best execution window:** any time before another actor claims; state unchanged from dossier pin 37112455 through fresh pin 37161384 (checks show same code/balance).
- **Dated calendar:** T0 dry-run; T0 + 11 s fund via Layerswap 0.0005 ETH (or already have ETH on Scroll); T0 + ~1 min deploy helper + atomic execute; T0 + seconds sell DAPP→WETH via iZiSwap; T0 + ~4 s Relay bridge WETH→ETH; total <2 min. No shortening/bypass needed; no bigger slice exists.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: initialize already claimed/front-run before execute | L | H (opportunity loss; dust) | Atomic helper deploy+execute; use own RPC; if initialize seized, abort | Gas ~$0.001; no principal lost |
| Smart contract: claim digest/signature mismatch or init guard activated unexpectedly | L | L | Digest formula verified via trace + fork at fresh pin; dry-run; revert leaves only gas spent | Gas ~$0.001 |
| Market/exit: DAPP/WETH pool price/impact differs from constant-product; iZiSwap concentrated fill not simulated | M | L | Live pool reserves read; pool TVL $51.07 caps proceeds near $0.033; even 2x estimate <<$5 | Exact proceeds UNVERIFIED; range ~$0.01–0.05 |
| Execution: Scroll L2 gas/L1 data fee higher for larger calldata | M | L | Sample live receipt l1Fee measured $0.00109/tx; 2-tx estimate $0.00235; helper calldata small | Could add ~$0.003 |
| Execution: bridge failure / funds stuck | L | L | Bridge 0.0005 ETH only; fallback native bridge; no private key in files | ~$0.03 stuck worst case |
| MEV/front-running: sequencer reordering or initialization seize | L | M | Atomic execute; no public mempool; own node; low value | If seized, lose gas only |
| Bridge: Layerswap/Relay counterparty or quote drift | L | L | Small amount; fees known; alternative native bridge/CEX fallback | Fixed fees make it uneconomic regardless |
| Regulatory/legal: DAPP token classification/sanctions | L | L | Research/repro only; no broadcast for profit; permissionless on-chain | N/A for NO-GO |
| Counterparty/admin: none needed (old impl uninitialized; no admin after our init; active proxy unrelated) | L | L | We assign roles to ourselves; no external admin in path | If protocol upgrades old impl? implementation direct, no proxy |
| Token behavior: DAPP standard bridged ScrollStandardERC20; no fee-on-transfer observed | L | L | Verified transfer/balance in fork test; 18 decimals | If token paused/blacklisted, claim would revert (gas only) |
| Economics: dust net, bridge fee > gross | H | H | **Decisive NO-GO**; do not execute for profit | Permanent; only changes if DAPP price rises >~100x or bridge fee vanishes |

- **Worst-case loss:** from ETH treasury if executed and bridge funded: funding 0.0005 ETH ($0.80) + L1 gas ($0.027) + Scroll gas/L1 fee ($0.0024) + exit bridge loss ($0.027) ≈ **-$0.05** net loss vs do-nothing; if only gas pre-positioned on Scroll, worst loss ~$0.0024 (plus DAPP worth little if price collapses). If bridge funds are stuck, at most $0.80. Never any collateral/liquidation exposure.

## 9. Execution package

Files in `broadcast/`:
- `script/PencilsExploit.s.sol` — `PencilsHelper` (atomic initialize+claim+transfer, owner gated) and guarded Forge script; chain-id 534352 assert; preflight unchecked state; computes digest from verified formula; signs with `PRIVATE_KEY` from `vm.envUint`; asserts full DAPP payout and old impl zero.
- `run.sh` — dry-run default (`forge script ...` without `--broadcast`); broadcast requires `CONFIRM_BROADCAST=YES` and `BCAST=YES`; no keys/URLs in file.
- `submit.sh` — explicit double-guarded broadcast wrapper.
- `tx_plan.json` — helper deploy + execute sequence, abort conditions, exit note.
- `foundry.toml` — build config; vendored `lib/forge-std` (not listed in verdict files).
- `README.md` — exact commands, env vars names, addresses, expected output, abort conditions, explorer links, ordering limitation, rollback/exit plan.

Exact commands (env names only):

```bash
cd execution-campaign/reports/EX-151-pencils-protocol-uninitialized-penpadstake/broadcast
export RPC_URL="https://scroll-rpc.publicnode.com"
# set PRIVATE_KEY in env (never write the value in files)
./run.sh --dry-run
# Broadcast is NOT recommended (NO-GO); only for reproduction with explicit confirmation:
export CONFIRM_BROADCAST=YES
export BCAST=YES
./submit.sh
```

- **Preflight / expected output:** dry-run simulates helper deployment then `execute`; expected DAPP transfer 662,556,280,000,000,000,000 raw from `0x5FC4...` to helper then EOA; asserts old impl DAPP 0. Abort if wrong chain id, old impl paused/already initialized, balance 0, or assert fails.
- **Evidence path:** `evidence/fork_test_positive_and_negative.log`, `evidence/fork_test_atomic_helper.log`, `evidence/fork_test_source.sol`, `evidence/helper_test_source.sol`, `evidence/calculations.json`.
- **Private-mempool:** Scroll has no public mempool/Flashbots; use own Scroll RPC/sequencer endpoint and the atomic helper tx in this package; no private relay exists.
- **Rollback/exit plan:** if helper deployment succeeds but execute reverts, helper is benign; no DAPP moved; abandon (gas only). If execute succeeds and DAPP is at EOA, sell via iZiSwap pool `0x9761...` for ~0.000021 WETH (~$0.033), then either hold WETH on Scroll or bridge via Relay (net ~0.00000412 ETH) at a loss vs funding; no way to recover bridge/funding cost. Do not send DAPP to a CEX (minimum deposit exceeds value).

## 10. Verdict and reasoning

**NO-GO — `no_go`.** Decisive verified blocker: the entire permissionless extraction is 662.55628 DAPP, whose live exit value is **~$0.033 gross** (iZiSwap pool TVL $51.07, 1% fee; dossier's $144.72 pool reserve/price mark is wrong) and whose best-case net after 2-tx Scroll L2 gas + L1 data fees and the cheapest live Relay bridge out is **~$0.0041** (pre-positioned ETH), while an all-in ETH-treasury execution is **negative (~-$0.028)** due to funding bridge loss ($0.0319) and exit bridge fixed fees ($0.0251). Even the gross exit ($0.033) is far below the $5 GO threshold; no amount of flashloan/loop can change the fixed 662.55628 DAPP balance or pool depth. What would flip the verdict: DAPP price rising ~100× (exit pool >$3+ for this amount), a much deeper DAPP market/wrapper, or another uninitialized value-holding contract with >150k USD-denominated releasable balance (none found; other holders are SIGNER_ROLE-gated and active proxy/second impl are empty). Residual caveats for parent: exact iZiSwap concentrated fill is an estimate (UNVERIFIED), but it cannot approach $5 even at 100× the pool; as-broadcast script is retained only for reproducibility and is guarded.

## 11. Evidence index

- `evidence/live_state_scroll_fresh.json` — 59 raw Scroll calls at block 37161384 (hash `0x7d4940...b4648`, ts 1798149078): code/keccak, DAPP balances/supply/decimals, old impl getters, active proxy/impl slot, ETH balances, VestFactory balances, iZi pool tokens/fee/state/reserves.
- `evidence/live_state_scroll_dossier_pin_37112455.json` — same read set at dossier pin 37112455 (hash `0xe10a5c...f851a7`); comparison shows identical code/balances.
- `evidence/eth_usd_chainlink_fresh.json` — Chainlink ETH/USD = $1,554.11605937 at Ethereum block 26703313.
- `evidence/scroll_receipt_l1fee_sample.json` — selected fields of live Scroll tx receipt `0x5b4dc3...` with `l1Fee` 702,777,593,868 wei and effectiveGasPrice 150,133 wei.
- `evidence/old_impl_digest_formula.txt` — decompiler/trace derivation of EIP-712 digest, constants, and fork verification results.
- `evidence/fork_test_positive_and_negative.log` — fresh fork at 37161384: exploit claim transfers 662.55628 DAPP; negative reinitialize fails.
- `evidence/fork_test_atomic_helper.log`, `evidence/helper_test_source.sol` — atomic helper deploy+execute at fresh pin transfers full DAPP to owner.
- `evidence/fork_test_source.sol` — fresh fork test source.
- `evidence/bridge_quotes.json` — raw LiFi quotes for ETH→Scroll (0.0005/0.002/0.01/0.03) and Scroll→ETH (0.0000213772 WETH exact, 0.00003/0.01 ETH), plus BSC routes for EX-150.
- `evidence/calculations.json` — exact pool/price/gas/bridge arithmetic: gross $0.0332, L2+L1 gas $0.00235, bridge loss $0.0268, best-case $0.0041, ETH-treasury all-in -$0.0279, expected_net_now 0.0, max 0.0041.
- `evidence/duplicate_check.json` — no sibling/duplicate overlap in 223 dossiers/prior reports.
- `UNVERIFIED`: exact iZiSwap concentrated-liquidity swap output (not fork-simulated; reserve math gives ~$0.033, pool TVL bounds), exact L1 fee for helper deploy/execute calldata (sample receipt used; ≤~$0.003 difference), live bridge quote at user execution time. No dossier contradiction affects the NO-GO.
