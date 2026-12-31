# tBTC — callback redemption rebate spoof lets any tBTC redeemer consume an arbitrary staker's rebate cap and waive the 0.2% treasury fee

**Protocol:** tBTC v2 (Threshold Network) · **Chain:** Ethereum mainnet (chain id 1) · **Class:** BTC-Fi accounting / unauthenticated callback parameter (BTC-07/fee accounting; U-03/U-07)
**Target:** wave 1 agent 24, `tbtc` (queue rank 47) · **Addresses:** Bridge proxy `0x5e4861a80B55f035D899f66772117F00FA0E8e7B` (impl `0xff889b9c66c41ec7943acd362177c381995a95a7`, Redemption library `0x1b0534bc3f43b11ebde71f0fc68cf61df4d7e29d`), RebateStaking proxy `0x0184739C32edc3471D3e4860c8E39a5f3Ff85A45` (impl `0x25aAF04229f77A9AE80430b3C89E3455Ab2ec22F`), TBTCVault `0x9C070027cdC9dc8F82416B2e5314E11DFb4FE3CD`, TBTC `0x18084fbA666a33d37592fA2633fD49a74DD93a88`
**Net:** one-shot fee waiver = **0.0248 BTC (~$1,200)** per 12.4 BTC redemption against the PoC staker; live ceiling **2.42913351 BTC (~$117.6k)** across 56 staking addresses (largest single cap 1.59576947 BTC) at the pinned block; **Status:** LIVE (unpatched on-chain; fix exists in repo HEAD PR #965/commit `9c77e32d3c` but is not deployed to any live proxy)
**Confidence:** HIGH (fork-executed proof on deployed bytecode; deterministic accounting) · **Gate:** capital (must hold/redeem tBTC; no role, no victim action, no oracle dependency)
**Pinned state:** Ethereum block **26675098** (2026-12-21 00:11 UTC)

## 1. Summary

The live Bridge callback-redemption path authenticates only `msg.sender == Bank`, then decodes `redeemer` from caller-supplied `redemptionData` and passes that address to `RebateStaking.applyForRebate(redeemer, treasuryFee, Redemption)`. The live `TBTCVault.unmintAndRedeem` / `receiveApproval` forwards arbitrary `redemptionData` without binding the decoded `redeemer` to the actual burner. An unprivileged holder of tBTC can therefore name any staker (e.g. `0x161537090510614dB39D451c84916E7A111464bc`) as `redeemer`; the Bridge records the attacker's chosen Bitcoin output script but debits the victim staker's rebate entitlement, reducing the attacker's treasury fee from 0.2% to 0 for the requested amount. The attacker receives the same BTC redemption while paying a lower protocol fee; the staker loses the rebate capacity the T stake had earned and the treasury loses the fee.

## 2. Live state / contracts (block 26675098)

| Role | Address | Pinned value / proof |
|---|---|---|
| Bridge proxy | `0x5e4861a80B55f035D899f66772117F00FA0E8e7B` | EIP1967 impl `0xff889b9c66c41ec7943acd362177c381995a95a7` (block 26349848, 2026-11-05); admin slot BridgeGovernance `0xcBCFA3eb5E067173b262ACe62f9dD87f1D2Cc0Cf` |
| Redemption library linked by Bridge impl | `0x1b0534bc3f43b11ebde71f0fc68cf61df4d7e29d` | verified `Redemption`; at `requestRedemption` line 542 calls `applyForRebate(redeemer,...)` with no `balanceOwner`/auth binding; deployed 2026-04-03 |
| RebateStaking proxy / impl | `0x0184739C32edc3471D3e4860c8E39a5f3Ff85A45` / `0x25aAF04229f77A9AE80430b3C89E3455Ab2ec22F` | `rebatePerToken=1000000000000000000` (1e18); `rollingWindow=2592000`; total staked T `265195312161341105296544604` wei (265,195.312 T); no `setRebateAuthorization` / `isRebateAuthorized` selectors in runtime code |
| TBTCVault | `0x9C070027cdC9dc8F82416B2e5314E11DFb4FE3CD` | deployed 2023; `_unmintAndRedeem` has no `decodedRedeemer == redeemer` check (repo fix PR #965 absent); registry/impl carries the exploit path |
| Bank / TBTC | `0x65Fbae61ad2C8836fFbFB502A0dA41b0789D9Fc6` / `0x18084fbA666a33d37592fA2633fD49a74DD93a88` | Bank balance of vault `268972805492` sat; Bridge `70152898` sat; TBTC totalSupply `2690233862650000000000` wei (2,690.23386265 tBTC) |
| Victim staker (PoC) | `0x161537090510614dB39D451c84916E7A111464bc` | `getStake=4168174289940058999053443` wei (4,168,174.29 T), `getAvailableRebate=2481604` sat (0.02481604 BTC), `getRebateLength=38`, fee mode `Both` (0), not banned in watchtower |
| Live active wallet | `0x08e48c9d5929486d945594fe9a8fa465ab608f1d` | pubkey `0x0225aa716465767e49c917d954cdf47c06c692aee096cab8e7eb23ff3fdef8e7ac`; main UTXO `0xd5097105...:0` value `201360943866` sat (2,013.60943866 BTC), pending redemptions 0 (threshold.network API + Bridge `wallets` at pinned block) |
| Live stakers aggregate | 56 unique stakers | sum `getAvailableRebate` = `242913351` sat = **2.42913351 BTC** (largest `0xa79a356b...` = `159576947` sat = 1.59576947 BTC) |

Deployed-vs-repo diff (factual): repo HEAD (`4a06aa25df`, 2026-12-01) and PR #965 (`9c77e32d3c`, 2026-08-05 "fix(bridge,vault): close callback redemption rebate spoof primitive") add `RebateStaking.rebateAuthorizations`/`setRebateAuthorization`/`isRebateAuthorized`, gate `Redemption.requestRedemption` via `isRebateAuthorizedForRedemption`, and bind the decoded redeemer in `TBTCVault._unmintAndRedeem`. None of the three deployed contracts contains those changes: the live Bridge impl `0xff889b` links Redemption `0x1b0534`; live RebateStaking impl `0x25aaf` has `__gap=uint256[49]` and no auth mapping; live TBTCVault has no decoded-redeemer check. The later on-chain Deposit/DepositSweep fixes (0x8ebb/0xf009) were deployed on 2026-11-05 from a branch that did not include PR #965. PR body explicitly records "The vulnerable code is currently live on the Bridge proxy" (live regression of Immunefi #63817; PR tracked as #76873).

## 3. Mechanism / bug

- `TBTCVault.unmintAndRedeem(uint256 amount, bytes redemptionData)` calls `_unmintAndRedeem(msg.sender, amount, redemptionData)`, burns the caller's tBTC and calls `Bank.approveBalanceAndCall(address(bridge), amount/1e10, redemptionData)`. The vault never checks the first ABI field of `redemptionData`.
- `Bank.approveBalanceAndCall` invokes `Bridge.receiveBalanceApproval`, which calls `Redemption.requestRedemption(self, balanceOwner, amount, redemptionData)`.
- `Redemption.requestRedemption(bytes)` decodes `(address redeemer, bytes20 walletPubKeyHash, bytes32 txHash, uint32 index, uint64 value, bytes redeemerOutputScript)` and after validating wallet/UTXO/script/dust calls `RebateStaking.applyForRebate(redeemer, treasuryFee, TreasuryFeeType.Redemption)` whenever `treasuryFee > 0 && rebateStaking != 0` (deployed Redemption.sol lines 533-545). There is no check that `redeemer == balanceOwner` or that the decoded redeemer authorized the caller.
- `RebateStaking.applyForRebate` resolves the staker, checks `isRebateEnabled`, computes `rebateCap - inWindow`, pushes a `Rebate` entry to that staker's array and returns `treasuryFee - rebate`. The stored redemption's `redeemer` is the attacker-chosen address, while the Bitcoin output script is attacker-controlled; the attacker's burn was real, so the wallet will pay `amount - treasuryFee(0) - txFee` to the attacker's script.
- The attack requires no special role and no signature: an ordinary tBTC holder calls the public vault function while naming a staker with a nonzero `getAvailableRebate`.

## 4. Attack path (fork-executed at block 26675098)

1. Attacker acquires/holds `amount = 1,240,000,000` sat = 12.4 BTC of tBTC (18-dec `12,400,000,000,000,000,000`).
2. Attacker calls `TBTC.approve(TBTCVault, amount)` and `TBTCVault.unmintAndRedeem(amount, abi.encode(VICTIM, WALLET_PKH, MAIN_UTXO_TX, 0, 201360943866, outputScript))`, where `VICTIM = 0x161537090510614dB39D451c84916E7A111464bc` (a staker with 2,481,604 sat available rebate), `WALLET_PKH = 0x08e48c9d5929486d945594fe9a8fa465ab608f1d`, `MAIN_UTXO_TX = 0xac7e65325aaaf54d0b2456ce45c6a3443268bebce57ca302cca57980057109d5` (the active wallet's main UTXO in internal byte order; hash matches Bridge `wallets().mainUtxoHash 0xba28d2af...`), `outputScript = 0x160014...` (attacker's P2WPKH).
3. `Redemption.requestRedemption` computes `treasuryFee = amount/500 = 2,480,000` sat, then `applyForRebate(VICTIM, 2,480,000, Redemption)` consumes 2,480,000 sat of the victim's cap and returns `0`; the request is stored with `redeemer = VICTIM`, `treasuryFee = 0`, attacker output script; the full `amount` is moved from vault Bank balance to Bridge.
4. Baseline (canonical self-redemption, decoded `redeemer = attacker`, different output script `0x1600142222...`) on the same fork charges `treasuryFee = 2,480,000` sat.

## 5. PoC and reproduction

- Path: `research/campaigns/remaining-defi-categories/waves/wave_1/work/tbtc/fuzz/test/TBTCFork.t.sol` (forge-std vendored in `work/tbtc/fuzz/lib/`)
- Tests: `test_spoofRebateUsingVictimStake` (PASS, gas 1,423,748) and `testFuzz_spoofRebateAnyAmount(uint64)` (PASS, 1,000/1,000 fuzz runs).
- Run:
  `cd research/campaigns/remaining-defi-categories/waves/wave_1/work/tbtc/fuzz && forge test --match-contract TBTCForkTest -vv`
- Asserts: spoofed `pendingRedemptions(key).treasuryFee == 0`; `redeemer == VICTIM`; victim `getRebateLength` 38→39; victim `getAvailableRebate` decreases by exactly 2,480,000 sat; baseline `treasuryFee == 2,480,000` and `redeemer == attacker`. Fork uses `deal(TBTC, attacker, amount, true)` as the documented capital acquisition step (attacker buys/holds tBTC; no privileged state).
- Logs: `fuzz/test_run.log` (fuzz 1000 PASS; first spoof run failed only due missing 0x16 script-length prefix before fix) and `fuzz/test_spoof.log` (final spoof PASS).

## 6. Economics

| Quantity | Value | Source |
|---|---:|---|
| PoC redemption amount | 12.4 BTC (`1,240,000,000` sat) | test constant |
| Normal treasury fee (1/500) | 0.0248 BTC (`2,480,000` sat) | Bridge `redemptionParameters().redemptionTreasuryFeeDivisor=500` |
| Fee after spoof | 0 | pendingRedemptions read in PoC |
| Victim rebate debited | 0.0248 BTC | `getAvailableRebate` before/after |
| Gas cost (fork) | 1,423,748 gas; at 0.1–5 gwei ≈ 0.00014–0.007 ETH (~$0.5–$25) | fork gas + mainnet gas range |
| BTC tx fee | paid on both canonical and spoofed path (max `redemptionTxMaxFee=100,000` sat = 0.001 BTC) | Bridge parameters |
| **Net gain (single PoC)** | **≈ 0.0238–0.0248 BTC (~$1,150–$1,200)** vs canonical redemption, **positive** | 0.0248 BTC fee saved minus gas; BTC price ≈$48.4k from DefiLlama tBTC TVL $130,227,835 / 2,690.2339 supply |
| **Live ceiling (all 56 stakers, 30-day rolling window)** | **2.42913351 BTC (~$117.6k)** requiring 1,214.57 BTC redemption volume; largest single staker 1.59576947 BTC (~$77.2k) requiring 797.88 BTC redemption | `staker_rebates_pinned.json` at block 26675098 |
| Capital / lockup | attacker must hold tBTC equal to redemption amount until wallet completes redemption; capital is returned as BTC (minus BTC tx fee), no slippage/flash fee | redemption request→wallet proof flow |

The gate is capital only: any tBTC holder can avoid the 0.2% fee by naming an existing staker; each staker's rebate capacity is a 30-day rolling entitlement funded by their T stake (`rebatePerToken=1e18`). The attacker does not steal the staker's T principal, but extracts the fee waiver/rebate value (protocol treasury fee revenue and the staker's earned rebate entitlement) without authorization, which is the exact bug PR #965 calls a live regression of a previously paid finding.

## 7. Risks and caveats

- **Capital gate:** 12.4 BTC for the PoC; 797.88 BTC for the largest staker cap; must hold tBTC through redemption finalization (wallet processing). No flash-loan single-tx path because redemption is asynchronous.
- **Cap availability:** 56 stakers currently have 2.429 BTC available at block 26675098; caps age out over the 30-day rolling window (`rollingWindow=2,592,000`). An attacker or honest staker can consume the cap first.
- **Watchtower:** victim must not be banned and output script must not have prior objections; victim `0x161537...` is not banned (`isBanned=false`) and chosen script is fresh. Two objections can delay; three can veto (then refund goes to victim, attacker loses their Bank balance — use a fresh script and honest wallet).
- **Redeem timing:** `redemptionTimeout=2,246,400s` (26 days); active wallet has 2,013.6 BTC main UTXO, far above the 12.4 BTC PoC amount.
- **Value attribution:** attacker's gain is fee revenue/rebate value, not direct principal theft; no `net_usd` drain of vault principal. This caveat is stated explicitly so the parent can classify as executable/conditional; the unpatched live path is certain.
- **Mitigation already in repo:** deploying PR #965 (RebateStaking auth mapping, Redemption gate, TBTCVault caller binding) closes this path; until those three upgrades execute on live proxies, code remains vulnerable.

## 8. Provenance

- Campaign: `remaining-defi-categories`, wave 1, agent 24, target `tbtc` (queue rank 47), track `btc-fi`, category Decentralized BTC.
- Result: `research/campaigns/remaining-defi-categories/waves/wave_1/results/tbtc.json`
- Work/evidence: `waves/wave_1/work/tbtc/` (`evidence/deployer_716089_creations.json`, `evidence/deployer_123694_clusters.json`, `evidence/etherscan_mainnet.json`, `evidence/staker_rebates_pinned.json`, `fuzz/test/TBTCFork.t.sol`, `fuzz/test_run.log`, `fuzz/test_spoof.log`); deployed source was read from Etherscan V2/Blockscout during the audit (Bridge impl `0xff889b`, linked libraries, RebateStaking `0x25aaf`, Redemption `0x1b0534`, TBTCVault `0x9C07`) and diffed against `threshold-network/tbtc-v2` HEAD `4a06aa25df` (PR #965 fix present in repo, absent on-chain).
- Date: 2026-12-21. Read-only fork; no mainnet broadcasts/private keys.
