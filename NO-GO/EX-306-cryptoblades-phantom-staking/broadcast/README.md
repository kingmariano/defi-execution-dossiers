# EX-306 CryptoBlades phantom staking — broadcast package (NO-GO; reproduction only)

**Verdict: NO-GO (`no_go`)**. The coupled-state bug is live and fork-confirmed at Avalanche block
**104415600** (2026-12-30T01:37:00Z): `SkillStakingRewardsUpgradeable.unstakeToGame()` reduces
`_balances` and transfers SKILL to `Game` without calling `SpecialWeaponsManager.updateStakingReward()`,
leaving `userStakedSkill[user]` stale so phantom shards keep accruing. However there is **no
realizable exit** for the minted weapons (CryptoBlades NFTMarket has 10 asks, no bid/offer function,
and **0 `PurchasedListing` events in blocks 50,000,000..104,415,600**, i.e. since 2024-09-01), and
`orderSpecialWeaponWithShards` enforces **Limit 1 per address per event** (`userOrderOptionForEvent == 0`),
so the dossier's "repeat indefinitely per address" claim is false. Realizable profit = **$0**;
all-in setup cost is ~$2.89 (8.4977 SKILL via Pangolin = $1.70 + gas $1.19), worst-case loss ~$2.86.

Do not broadcast for profit. This folder exists so the path is auditable/reproducible.

## Addresses (Avalanche C-Chain, chain id 43114)
- Staking proxy `0xE8f14F0a5a5f059ae060664e0f165B7e5A52e4e5` (impl `0xd5Ec50b887F2d52Dc2fee54aaAFbD506378564Ff`, 13,340 B)
- SpecialWeaponsManager proxy `0x7825D5dA2Ce0dcA8733e40685a01Bd2eD90FC800` (impl `0x8c0199fa81e953494C25fFa857A23006Fd194684`, 16,676 B)
- CryptoBlades Game proxy `0x46419526a59ec1d73b72620ae16da091bE8486bd` (impl `0x93Afe8562C1F796f6334F8D50BE0509Db46D6AC0`, 21,345 B)
- Weapons proxy `0xe8f172B51186A4c8127D5eE05617dCA6aAf478fE` (impl `0xcF70d1264376e5D760F59af95ee99449C2a75188`)
- NFTMarket proxy `0x9469ED8d4b86e4442b4AA848bB94B9f9130f123E` (impl `0x3d69c00b917c01885657fd55550fe64ad1aec5bc`)
- SKILL `0x483416eB3aFA601B9C6385f63CeC0C82B6aBf1fb` (18 dp)
- Only real SKILL liquidity: Pangolin SKILL/USDT.e pair `0xF52B3Df311182F43202806ee0E72aCB92d777879`
  (392.6656 SKILL / 76.690119 USDT.e, fee 0.3%, spot $0.195/SKILL at pin)
- Explorer: https://snowtrace.io/address/0xE8f14F0a5a5f059ae060664e0f165B7e5A52e4e5

## Files
- `script/CryptoBladesPhantomDemo.s.sol` — preflight + guarded reproduction actions (`approve`, `stake`,
  `spend`, `claim`, `forge`). Dry-run by default; broadcast requires both
  `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX306_NO_GO` and `PRIVATE_KEY` env vars.
- `test/CryptoBladesFresh.t.sol` — fresh-pin fork proof at block 104415600 including the Limit-1 revert.
- `foundry.toml` — solc 0.8.20, no external libs.
- `run.sh` — preflight + fork test + script dry-run; explicit `--broadcast` path.
- `submit.sh` — refuses unless `RPC_URL`, `PRIVATE_KEY` and `CONFIRM_BROADCAST` are present.
- `unsigned_txs.json` — unsigned illustrative approve+stake template (do not broadcast for profit).

## Exact commands (env names only; never put keys or key-bearing URLs in files)
```bash
cd execution-campaign/reports/EX-306-cryptoblades-phantom-staking/broadcast
# Read-only dry-run (default; needs archive RPC at block 104415600 for fork test)
export RPC_URL="<your Avalanche C-Chain archive RPC>"
bash run.sh   # preflight + script dry-run; set AV_FORK_RPC=<archive-rpc> to also run the fork test
# Or directly:
AV_RPC="$RPC_URL" forge test --match-test test_fresh_pin_bug_and_limit_one -vv
forge script script/CryptoBladesPhantomDemo.s.sol:CryptoBladesPhantomDemo --rpc-url "$RPC_URL" -vv
# Guarded reproduction broadcast (NO-GO; sends real transactions; not for profit):
export PRIVATE_KEY="<from your own env; never commit>"
CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX306_NO_GO ACTION=stake STAKE_WEI=8497704519576622016 bash submit.sh
```
The script actions are separate because the game enforces one action per block (`oncePerBlock`):
`approve` -> `stake` -> `spend` (cycles) -> wait 353+ days -> `claim` -> next block -> `forge`.
Seed randomness (`SafeRandoms`) also requires a real prior block hash; the fork test rolls back 50
blocks for that reason.

## Expected output (dry-run)
Preflight prints `chain=43114`, code sizes, impl slots, `paused=false`, `failsafe=false`,
event #10 endTime `3372409269`, supply `0` (unlimited), pair reserves. Fork test logs
`phantom_shards_after_360d1h_wei 305952769806923295167`, `weapons_after_special 41`,
`second_order_success_expected_0 0` (Limit 1 revert) and `[PASS]`. Script preflight prints
`DRY_RUN: preflight OK. VERDICT NO-GO ...`. No transaction signed or broadcast.

## Abort conditions
- chain id != 43114; any code size/impl slot changed; `paused=true`; `failsafeModeActive=true`;
  minimum stake/time changed; event #10 inactive or supply != 0; fork test fails; `CONFIRM_BROADCAST`
  or `PRIVATE_KEY` missing for broadcast; `ACTION` invalid; `STAKE_WEI` below minimum or above
  wallet SKILL balance; `userOrderOptionForEvent != 0` on claim.

## Cross-chain funding / repatriation (ETH treasury)
- **ETH -> Avalanche:** Official Avalanche Bridge via Core UI (Ethereum bridge enclave address
  `0x8EB8a3b98659Cce290402893d0123abb75E3ab28`; Avalanche `0xEb1bB70123B2f43419d070d7fDE5618971cc2F8f`).
  ETH arrives as WETH.e `0x49D5c2BdFfac6CE2BFdB6640F4F80f226bc10bAB`; swap to AVAX/USDT.e on a DEX.
  Documented fee: $3 flat for WETH ETH->Avalanche (other tokens 0.025%, $3 min/$250 max); ~20 min
  (96 Ethereum confirmations), Avalanche side seconds. Fallback: CEX withdrawal to C-Chain,
  Stargate/LI.FI/Relay, Circle CCTP for USDC. Gas token AVAX can also be bought on a CEX or swapped
  from WETH.e.
- **Avalanche -> ETH:** SKILL -> USDT.e on Pangolin pair `0xF52B...7879` (only $76.69 USDT.e exit),
  then Avalanche Bridge USDT.e -> USDT/ETH (documented fee for WETH-out $20; other tokens ~0.1%,
  $12 min/$1,000 max; confirm live UI quote) or CEX deposit. No profit asset exists to repatriate.
- **Net repatriated value:** $0 (no weapon exit).

## Private mempool / ordering
Avalanche C-Chain has **no canonical Flashbots Protect/MEV Blocker/Titan/Merkle private relay**.
Mitigation: submit via your own node or a trusted/private RPC (`RPC_URL`), not a public mempool;
preflight and simulate on a fork first. Exploit state is keyed by `msg.sender`, so a copycat cannot
claim your phantom stake or front-run your accrual; however a copycat can observe the strategy and
compete for the same limited SKILL liquidity / dead weapon market. For this NO-GO path, do not use
public broadcast.

## Rollback / exit plan
- Staked SKILL is locked until `minimumStakeTime` 7 days; after 7 days call `withdraw(balance)` to
  recover only the residual ~0.18 SKILL (~$0.035). The 8.3177 SKILL spent on mint cycles is gone to
  `Game`; weapons can be listed on NFTMarket but there are no observed buyers/bids, so expect $0.
- If broadcast `stake` succeeds but later steps fail, wait 7 days and `withdraw`; do not spend more
  SKILL. No principal is recoverable from the 8.3177 SKILL spent. Worst-case loss = $2.86 on the
  8.4977-SKILL path (or up to the full stake if you scale up; do not).
