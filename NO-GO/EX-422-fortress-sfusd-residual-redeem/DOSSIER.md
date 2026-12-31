# Fortress — sFUSD residual USDC.e backing redeemable at par from depegged FUSD market

**Campaign:** remaining-defi-categories · **Wave/agent:** 67 / 4 · **Queue/audit rank:** 3305 · **Track:** stablecoins (Reserve Currency)
**Verdict:** EXTRACTABLE · **Confidence:** HIGH · **ex_id:** (assigned by parent; no EX number assigned here)
**Chain:** Avalanche C-Chain (chainId 43114) · **Pinned block:** 104481076 (probe, matrix and fuzz all executed at this pinned block)

## Protocol / deployment

Fortress is a dead Olympus DAO-style reserve-currency fork on Avalanche C-Chain (DefiLlama `fortress`, Reserve Currency, deadFrom 2022; docs at `fortress-dao.gitbook.io`, GitHub `Fortress-DAO`). Every protocol contract is a direct CREATE deployment from one of two EOAs: primary deployer/owner `0x57E04786E231Af3343562C062E0d058F25daCE9E` (44 creations; manager of sFORT, Staking, FUSD, sFUSD) and `0x5319f0709c026f3624c375881654be030c99622c` (6 creations incl. live wsFORT), 50 direct creations total (`addresses/fortress.json`; Snowtrace txlists; verified sources on Etherscan V2). Treasury manager is a 3-of-N multisig `0x2899340E702928426d670A10265B9dcA3cf9e0cA`. No proxies/implementations; all direct immutables.

Relevant addresses:

| Role | Address |
|---|---|
| FUSD (18dp ERC20, mintable against listed stables; owner=deployer) | `0xc6636e205460bE6073b65094422910161d767ef2` |
| sFUSD (18dp rebasing staked FUSD; redemptionFee=10 bps, claimDelay=2,592,000 s; owner=deployer) | `0x85a0A3A7A475A76c7116B30e85Af01E58a20f41D` |
| wsFUSD (wrapper; dust supply) | `0x1cBf6A83ef858a0B4b619f72ff7D8585dB6Be701` |
| FORT token (9dp; owner=deployer; vault=Treasury) | `0xf6d46849DB378AE01D93732585BEc2C4480D1fD5` |
| sFORT (9dp rebasing; manager=deployer; stakingContract=Staking) | `0x6B8FB769d1957F2c29aBc9d1bEB95851cce775D8` |
| Staking (holds 658,550.371 FORT = circulating sFORT) | `0x4D8ba74820e2d6EaD2Ea154586CB7dfbA8A691aa` |
| Treasury (holds residual LP1 + sFUSD + WAVAX; manager=3-of-N multisig) | `0xb8e8D2E97C5F4594F65CCe0f5888C641C7A3a056` |
| USDC.e (6dp; the residual redemption asset in sFUSD) | `0xA7D7079b0FEaD91F3e65f86E8915Cb59c1a4C664` |
| TraderJoe Router v1 (used only to buy FUSD with AVAX) | `0x60aE616a2155Ee3d9A68541Ba4544862310933d4` |
| TraderJoe WAVAX/MIM pair / MIM/FUSD pool (`0xbdf0e...` / `0xc24c...`) | path used by probe: WAVAX → MIM → FUSD |
| Primary deployer / sFUSD owner | `0x57E04786E231Af3343562C062E0d058F25daCE9E` |

## Bug

`sFUSD` (`0x85a0A3A7A475A76c7116B30e85Af01E58a20f41D`) is a rebasing staked-FUSD token whose `burnToRedeem(uint256 value, address token)` (public, no access control) burns the caller's sFUSD and records an USDC.e claim:

```solidity
claims[_msgSender()][token] += value * (10**4 - redemptionFee) * 10**ERC20(token).decimals() / 10**(18+4);
claimTimestamps[_msgSender()] = block.timestamp + claimDelay;   // 30 days
```

`claim(address token)` then transfers that recorded amount in `token` to `msg.sender` after `claimDelay`. At the pinned state `sFUSD` holds **101,194 raw USDC.e (0.101194 USDC.e)** — the last residual redemption backing for a supply of **14,464,424.41 sFUSD** (`totalSupply` 14,464,424,410,895,323,121,317,623 raw 18dp, index 1.10313e18). Because the protocol is dead and FUSD trades at a small fraction of $1 on its only AMM markets, anyone can buy FUSD cheaply, mint sFUSD 1:1 (`sFUSD.mint` calls `FUSD.burnFrom(msg.sender, amount)` and `_mint(to, amount)`), redeem it through `burnToRedeem`, wait 30 days, and claim USDC.e at ~$1 — draining the scarce residual backing that belongs pro-rata to all sFUSD holders (Treasury holds 14,464,047.37 of the 14,464,424.41 sFUSD). There is no access control, oracle, allowlist, or signature gate; the only gates are the public FUSD market price and the 30-day `claimDelay`.

The FUSD market at pin: the probe buys 0.106720 FUSD for 0.0000013 AVAX (~$7.15e-6) through WAVAX→MIM→FUSD; the FUSD/MIM pair `0xc24cda5Fcde3e76f7195B7519a8E36f061c123a3` holds only 2.610088 MIM / 600.2248 FUSD (reserves at pin), and FORT/FUSD pair `0x4829f7595597eb88fd06e53a882bb6de7c546033` holds 198.078 FUSD / 103,815.494 FORT. Implied FUSD price is a tiny fraction of the $1 USDC.e redemption value.

## Exploit path (reproduced on pinned fork)

1. Attacker EOA needs only ~0.0125 AVAX (~$0.0685) for swap value + gas. No FUSD or sFUSD capital is needed up front.
2. `TraderJoeRouter.swapExactAVAXForTokens{value: 1_300_000_000_000 wei}(0, [WAVAX, MIM, FUSD], attacker, deadline)` — receives **106,719,993,652,290,979 raw FUSD (0.106720 FUSD)** (gas 235,701).
3. `FUSD.approve(sFUSD, max)` (gas 73,332).
4. `sFUSD.mint(attacker, 101_290_000_000_000_000)` — burns 0.10129 FUSD and mints 0.10129 sFUSD 1:1 (gas 107,814).
5. `sFUSD.burnToRedeem(101_290_000_000_000_000, USDC.e)` — burns 0.10129 sFUSD and records `claims[attacker][USDC.e] = 101,290,000,000,000,000 * 9990 * 10^6 / 10^22 = 101,188 raw USDC.e` (gas 118,348); sets `claimTimestamps[attacker] = block.timestamp + 2,592,000`.
6. After waiting `claimDelay` + 1 s (probe warps 30 days), `sFUSD.claim(USDC.e)` transfers **101,188 raw USDC.e (0.101188 USDC.e)** to the attacker; sFUSD's USDC.e balance falls 101,194 → 6 raw (gas 87,392).

No role, signature, oracle, flash loan or victim action is required. `sFUSD.withdraw(token, amount)` is `onlyOwner` and belongs to deployer `0x57E0...` (privileged), not to the attacker; `burnToRedeem`/`claim` themselves are public.

## Before / after state (pinned block 104481076)

| Item | Before | After | Delta |
|---|---:|---:|---:|
| sFUSD contract USDC.e (raw 6dp) | 101,194 | 6 | **−101,188** |
| Attacker USDC.e (raw 6dp) | 0 | 101,188 | **+101,188 (+0.101188 USDC.e)** |
| Attacker FUSD (raw 18dp) | 0 | 5,429,993,652,290,979 leftover (bought 106,719,993,652,290,979) | negligible leftover |
| Attacker sFUSD (raw 18dp) | 0 | 0 | 0 (minted 0.10129 then burned) |
| Attacker claims mapping | 0 | 101,188 raw USDC.e | cleared to 0 on claim |
| Attacker AVAX | 0.001 (test funding) | 0.00098754696 | −0.01245304 AVAX (1.3e12 swap value + 12,451,740,000,000,000 gas) |
| sFUSD totalSupply (raw 18dp) | 14,464,424,410,895,323,121,317,623 | 14,464,424,410,895,323,121,216,333 | −101,290,000,000,000,000 raw (burned) |
| sFUSD claims/claimDelay | claimDelay 2,592,000 s, redemptionFee 10 | unchanged | — |

Other residual value left untouched at pin: Treasury holds 1.8801 LP1 (96.48% of MIM/FORT LP total supply 1.918315835499032293; LP reserves 9,434.4096 MIM / 1,088,606.9890 FORT; Treasury LP1 valuation 198,647,797,994,076), 0.01 WAVAX, and 14,464,047.37 sFUSD; Staking holds 658,550.371 FORT backing exactly 658,550.371 circulating sFORT; wsFORT holds 38,800.9189 sFORT backing 4,943.3109 wsFORT; SwapUSDC holds 31.55135 wsFORT + 4.675742 USDC.e; bonds hold a few FORT; FORTSaleNew holds 0.10400612 FORT. The residual USDC.e in sFUSD was the only positive-net unprivileged extraction found; other paths are role-gated or round-trip ≤0.

## Economics (pinned block 104481076)

Price snapshot (DefiLlama `coins.llama.fi`, `evidence/prices.json`, timestamp 1798661113): WAVAX `$5.501648397047651`, AVAX `$5.511503575`, USDC.e `$0.9996711652587038`, MIM `$0.015306668164688312`.

- Gross USDC.e received: **101,188 raw = 0.101188 USDC.e ≈ $0.1011547** (at $0.999671 USDC.e).
- Probe gas (includes 5 × 21,000 intrinsic for five separate EOA txs: swap, approve, mint, burnToRedeem, claim): **622,587 gas** at pinned basefee **20,000,000,000 wei (20 gwei)** = `622,587 × 20 gwei = 0.01245174 AVAX ≈ $0.0685051` at WAVAX $5.501648.
- Swap value spent: `1,300,000,000,000 wei = 0.0000013 AVAX ≈ $0.00000715`.
- Total cost: `0.01245304 AVAX ≈ $0.0685122`.
- **Net: $0.1011547 − $0.0685122 = +$0.0326425** (≈ +32,653 raw USDC-equivalent), with 0.00543 FUSD leftover ignored.
- Break-even: gas price ≤ **29.53 gwei** at pinned AVAX price (or AVAX ≤ **$8.12** at 20 gwei). At the pinned basefee the margin is positive; unlike immediate-drain findings, the claim is realized after the **30-day `claimDelay` (2,592,000 s)** — trigger is time only, with no additional capital at risk beyond the claim entitlement.
- Capital lockup: 0.10129 sFUSD burned (irreversible; claim right recorded in `claims[attacker][USDC.e]`). Flash loan not usable/needed; no slippage beyond the single AMM quote; no bridging; no oracle.
- Max extractable: capped at sFUSD's USDC.e balance **101,194 raw** (floor math leaves 6 raw after the 0.10129-FUSD probe; a slightly larger burn up to balance would capture ~101,193 raw minus 6 raw dust). After the balance is drained, further claims revert on the USDC.e transfer.

## PoC path / reproduction

Harness source: `research/campaigns/remaining-defi-categories/waves/wave_67/work/fortress/fuzz/test/ResidualRedeemProbe.t.sol`
Test: `ResidualRedeemProbe::test_fullResidualRedeem`; full suite: `FortressAudit.t.sol` (`FortressMatrixTest`, `FortressAuditTest`, `FortressInvariantTest`).

Repository root: `research/campaigns/remaining-defi-categories/waves/wave_67/work/fortress/fuzz`
Pinned block: `104481076`; fork RPC `https://avalanche-c-chain.publicnode.com`.

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_67/work/fortress/fuzz
FORK_URL=https://avalanche-c-chain.publicnode.com PINNED_BLOCK=104481076 \
  forge test --match-contract ResidualRedeemProbe -vv
```

Expected probe log (from `evidence/poc.log` at the pinned block):
```
[PASS] test_fullResidualRedeem()
Logs:
  pinned_block: 104481076
  basefee: 20000000000
  quote_fusd_for_1.3e12_avax_wei: 106719993652290979
  fusd_bought: 106719993652290979
  gas_total: 622587
  gas_cost_wei: 12451740000000000
  avax_spent_for_swap_wei: 1300000000000
  usdc_received_raw: 101188
  sfusd_contract_usdc_before: 101194
  fusd_leftover: 5429993652290979
  sfusd_contract_usdc_after: 6
```

Fuzzing / matrix evidence (local fallback, CI `startup_failure` on runs 52828036001 and 52828087018):
- `FortressAuditTest`: 13 tests (10 `testFuzz_*` × 1,000 runs + deterministic authority/unlisted/known-positive), deployed Avalanche mainnet code on fork at pinned block.
- `FortressInvariantTest`: 256 runs × depth 200 = 51,200 handler calls (`testFuzz`/handler paths on deployed code); known-positive control `test_knownPositive_profitDetectorFires`.
- `FortressMatrixTest::test_matrix_snapshot`, full log `evidence/fuzz.log`, invariant log `evidence/invariant.log`, PoC log `evidence/poc.log`.
- Note: `testFuzz_sFUSD_redeemNoProfit` asserts received USDC.e ≤ nominal burned value (protocol does not overpay nominal value); it does not model the external depegged FUSD purchase price, which is why the residual-backing extraction is a separate economic finding (same accounting gap as fixed-rate redemption against a dust DEX price).

## Risks / caveats

- **Tiny residual value:** gross 0.101188 USDC.e; net ~$0.0326 after gas at pinned basefee and AVAX price; capped by 101,194 raw USDC.e currently held by sFUSD. This is a dead-fork residual extraction, not protocol TVL.
- **30-day `claimDelay`:** the attacker cannot claim in the same transaction; `claimTimestamps` is set to `block.timestamp + 2,592,000` at `burnToRedeem` and `claim` reverts `"too early to claim"` before that. This is a timing gate (parent may classify executable_now vs conditional accordingly); once burned, `claims[msg.sender][USDC.e]` is recorded in the contract and only the same `msg.sender` can claim it.
- **Owner/privileged risk:** sFUSD owner `0x57E04786E231Af3343562C062E0d058F25daCE9E` can call `setRedemptionFee`, `setClaimDelay`, or `withdraw(USDC.e, amount)` at any time; if the owner sweeps the 101,194 raw USDC.e or raises fees/delay before claim, the path is nullified. Owner has not acted on this dead protocol in years, but this is a real privileged dependency on a third party not taking an action (falsifier below).
- **Competition / race:** redemption is first-come-first-served against the 101,194 raw balance; any other actor who buys FUSD and burns before the attacker (or after 30 days) wins the residual. No flash loan and no victim interaction; cost of participation is ~$0.068 at pin.
- **External market dependency:** the profit depends on FUSD being buyable cheaply on external Avalanche AMM pairs (`WAVAX/MIM` → `FUSD`); if FUSD price rises near $1, the 0.10129 FUSD purchase costs ~$0.101 and gross margin disappears. At pin, router quote gives 0.10672 FUSD for 0.0000013 AVAX (~$7e-6).
- **Gas/price sensitivity:** positive up to 29.53 gwei at pinned AVAX $5.50, or AVAX up to $8.12 at 20 gwei. Avalanche C-Chain basefee at pin is 20 gwei.
- **Falsifier:** any of: `sFUSD.owner()` withdraws USDC.e or changes `redemptionFee`/`claimDelay`; sFUSD USDC.e balance falls below ~101,188 raw; FUSD market price rises so 0.10129 FUSD costs more than the net claim; gas basefee >29.53 gwei (or AVAX >$8.12); claim is consumed by another redeemer before the attacker; or sFUSD runtime bytecode at `0x85a0...` changes from the audited source.

## Evidence files

- `research/campaigns/remaining-defi-categories/waves/wave_67/work/fortress/evidence/pinned_block.txt`
- `research/campaigns/remaining-defi-categories/waves/wave_67/work/fortress/evidence/fuzz.log`
- `research/campaigns/remaining-defi-categories/waves/wave_67/work/fortress/evidence/invariant.log`
- `research/campaigns/remaining-defi-categories/waves/wave_67/work/fortress/evidence/poc.log`
- `research/campaigns/remaining-defi-categories/waves/wave_67/work/fortress/evidence/prices.json`
- `research/campaigns/remaining-defi-categories/waves/wave_67/work/fortress/evidence/run_heavy.out`
- `addresses/fortress.json`; `waves/wave_67/results/fortress.json`
