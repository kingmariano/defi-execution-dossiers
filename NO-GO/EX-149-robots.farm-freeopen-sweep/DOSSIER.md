# Robots.Farm — FreeOpen `revealAndClaim` cross-batch item sweep

- **Status:** EXTRACTABLE (confidence MEDIUM: exploit path verified on deployed bytecode; economics are drop-dependent — see Economics/Trigger)
- **Campaign:** remaining-defi-categories, wave 23 agent 2 — target A (`robots.farm`, queue rank 1103)
- **Primary track:** `nft-gaming` (category in queue: Gaming)
- **Chain(s):** Robinhood Chain (4663); relevant Base (8453) legacy tokens/staking are mapped in `addresses/robots.farm.json` but not involved in the bug.
- **No EX number assigned** (parent assigns from EX-01).

## Protocol / addresses

Robinhood Chain (all verified on Blockscout; live code read at pins):

| Contract | Address | Code size | Owner / keeper |
|---|---|---:|---|
| Farm | `0x8F0A83Ef95c253FcEd8fEdC440e70fF378155830` | 17,529 B | owner `0xe67Be47dD0A6dabA4115e82b827143F7144B0FBe`; keeper `0xf1f4a172C02670C3964494C87EA2F87F3894Bb13` |
| Items (ERC-1155) | `0xb9754377F3F07d2750F41B4f5A72792d0F1D24f0` | 6,769 B | owner `0xe67Be...` |
| Credits/OIL (PonsV2LauncherToken) | `0xa3647aa0d193306b96286270f8675398a4bfef6d` | 3,248 B | fixed supply Pons launch token; no owner/mint; immutable curve |
| FreeOpen | `0x76F6DAb224225Ab5F9c7a5C5F14BC34af08aDd29` | 5,381 B | owner `0xf1f4a172...`; holds 132,650 OIL at block 88537565 |
| Legacy | `0xE2CA6b88D6C7678EB046e06B1b96Ae063386a02f` | 6,872 B | owner `0xf1f4a172...`; holds 5,890,000 OIL; legacy proof is bound to caller |

Lineage: `0xf1f4a172...` created Items (block 85,131,007), Farm (85,131,065), FreeOpen (86,158,246), Legacy (96,723,144) on Robinhood. OIL was created by Pons deployer `0x3711ceA4feaDE896C913C68F01Eda97Cb06D1A42` at block 26,841,846. Base contracts (RBF, LRBF, three RobotsStaking at corrected explorer addresses, staking helper, minter, Uniswap V2 factory/router, RBF/WETH pair) were deployed by `0xAd1613...` and are mapped in `addresses/robots.farm.json`.

## Bug

`FreeOpen.open(...)` is permissionless (the caller submits a keeper-signed `commitDigest(batchId,h)` and the crate cost is paid from FreeOpen's own OIL balance). `FreeOpen.open` sets `batchUser[batchId] = msg.sender` and calls `Farm.requestBatch(...)` with `msg.sender = FreeOpen`.

`FreeOpen.revealAndClaim(batchId, serverSeed, ids)` is called by the attacker for the attacker's own pending batch after the seed is known. It reveals the attacker's batch through Farm and then, **for each caller-supplied `ids[i]`**, transfers `Items.balanceOf(address(this), ids[i])` — FreeOpen's **entire balance** of that item id — to `batchUser[batchId]` (the attacker). It does not restrict the ids to the attacker's batch drops, does not track per-batch entitlements, and does not require the ids to have been minted by this batch.

`Farm.revealBatch(batchId, serverSeed)` is permissionless once the server seed is known and sets `revealed = true` before minting the batch's items to FreeOpen. Therefore:

1. A victim's `FreeOpen` batch is pending; the victim's later reveal transaction makes the server seed public (or the backend reveal endpoint hands it to the victim). An attacker front-runs / observes the victim reveal with `Farm.revealBatch(victimBid, victimSeed)`. This mints the victim's drops to FreeOpen; the victim can no longer call `FreeOpen.revealAndClaim` for that batch (Farm batch already revealed).
2. The attacker creates their own pending FreeOpen batch (permissionless `FreeOpen.open`, paid by FreeOpen's OIL budget, not attacker OIL), then calls `FreeOpen.revealAndClaim(ownBid, ownSeed, victimItemIds)`.
3. For every id in the list, FreeOpen sends its whole balance of that id to `batchUser[ownBid] = attacker`. The attacker receives the victim's drops (and any other FreeOpen balance of those ids), with no entitlement check.

The same pattern exists in `Legacy.revealAndClaim` for Legacy crate drops (25 items per claim); the Legacy route additionally requires an eligible caller proof for its own batch, while FreeOpen is fully permissionless. The bug was root-caused from decompiled Farm/FreeOpen/Legacy runtime and confirmed with exact historical reveal calldata and deployed-contract fork tests.

## Path / state transition (proven in foundry)

- **Test 1 — mythic pending batch:** fork Robinhood block **88,537,565**.
  - Victim: `0x5431ec78f3E0ac856C3092101B4573F11B23045A`
  - Victim batch id: `494840627907292` (player `FreeOpen`, crateId 3, pending, `h = 0x5c6a0db4...`)
  - Victim's later real reveal tx: `0x77adb2ecde0a71d12dfbe0ae8516ec6ed04bba6e9709e51f5fb64c61500cb0ac` at block **88,537,566** (calls `FreeOpen.revealAndClaim`, selector `0x751340eb`), serverSeed `0xb4ca98aab11df2228fe17d1052c2ec04680d4fc85684d12f24979014272734b3`.
  - Drops observed in the real reveal tx at block 88,537,566: ids `[1003000001, 1002000004, 1001000004, 1001000005, 1000000001, 2004000092]`, each 1 unit. `2004000092` is a **MYTHIC egg** (class 2, rarity 4, recipe packed 92).
  - Fork test `test_Exploit_stealMythicEggBatch` passes: attacker sets up own FreeOpen batch, permissionlessly calls `Farm.revealBatch(victimBid,victimSeed)`, then calls `FreeOpen.revealAndClaim(ownBid,ownSeed,ids)` with the six victim ids; asserts attacker's Items balances increase by the exact six units and FreeOpen balances return to 0.
- **Test 2 — common pending batch:** fork Robinhood block **144,343,128**.
  - Victim: `0xE95d8A25C3AA2E2a1B5FE118c3734Cba05BDe615`
  - Victim batch id: `6266794170053628` (player FreeOpen, crateId 3, pending, `h = 0x2c9283f3...`)
  - Victim real reveal tx: `0x1cb4adb63ccd20f28b397a85da099ed148a6ba56e5078220eb578dcd721a5ee6` at block 144,343,174; serverSeed `0x181bc572be36c11f7d9af41c647ac5c27cd68acf1fd58878ecf0c5dad4a8553e`; 8 units across seven ids including common egg `2000000013`.
  - Fork test `test_Exploit_sweepVictimItems` passes with the same sequence; attacker receives all seven ids.

Before/after state (Test 1): victim batch pending (revealed=false), FreeOpen item balances for the six ids = 0; after attacker reveal: FreeOpen holds 1 each of the six ids, victim still 0 of the newly minted units; after attacker own-batch `revealAndClaim`: attacker holds all six units, FreeOpen = 0 for all six, victim batch `revealed=true` and the victim's later transaction would revert.

PoC source: `research/campaigns/remaining-defi-categories/waves/wave_23/work/robots.farm/fuzz/test/RobotsFarmExploit.t.sol`. Evidence/log: `work/robots.farm/lineage_block.json`, `work/robots.farm/freeopen_mints.json`, `freeopen_all_transfer_events.json`, `/tmp/robots_test2.log` (both tests PASS).

### Reproduction

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_23/work/robots.farm/fuzz
# RPC = an archive Robinhood Chain endpoint at block 88537565 / 144343128 (DRPC used in this run)
forge test --match-path test/RobotsFarmExploit.t.sol -vv
# -> test_Exploit_stealMythicEggBatch() PASS
# -> test_Exploit_sweepVictimItems() PASS
```

The PoC overrides Farm keeper slot `0x15` to a local test signer so the attacker's own `FreeOpen.open` commit signature can be produced deterministically. In production the attacker uses the normal public `/commit` + `/reveal` flow for their own batch; only the victim's serverSeed needs to come from the pending/observed victim reveal transaction. No funds move on mainnet; all work is read-only/fork simulation.

## Economics / trigger

- **Attack cost:** gas only for the attacker's own `FreeOpen.open` (FreeOpen pays the 100 OIL crate cost from its own 132,650 OIL balance), `Farm.revealBatch`, and `FreeOpen.revealAndClaim`. Test execution consumed ~1.08M gas for the full sequence; at the observed Robinhood gas price on the mythic victim reveal (~21.07M wei/gas) that is ~2.3e13 wei ≈ **0.000023 ETH** (~$0.068 at ETH=$3,000). No flash loan, capital lockup, or bridge fee.
- **OIL price:** Pons curve `0xA646B7b5E7Fe2fe68C34867aC11d417a5Aa00A6F` held 0.329135811741495378 ETH and 836,678,359.874541158335223059 OIL at read; marginal spot ≈ 3.93e-10 ETH/OIL (~$1.18e-6/OIL at ETH=$3,000).
- **Test 1 stolen bundle (mythic egg + legendary/epic/rare parts):** notional gameplay value ≈ 150,241 OIL using robot/part value schedule (mythic egg corresponds to the 150,000 OIL mythic robot tier; parts add ~241 OIL) ≈ 5.90e-5 ETH ≈ **$0.177**. Gross less gas ≈ $0.11 (~2.6× gas) if the egg/parts are realized at full notional; even at a conservative 50% liquidation value for the egg alone (≈75,000 OIL ≈ 2.95e-5 ETH ≈ $0.088), net remains positive (~$0.02). Realizing the mythic robot requires the egg's three mythic recipe parts; if the attacker must buy those at full value, the margin narrows, but the egg itself is transferable/valuable and price dislocation is attacker-favorable.
- **Test 2 stolen bundle (common/rare parts + common egg):** ≈100–110 OIL notional (~4e-8 ETH), far below ~2.3e-5 ETH gas — **not profitable standalone**. This is why confidence is MEDIUM, not HIGH: the bug is unconditional, but the economic trigger is a **pending FreeOpen reveal whose drops include a high-rarity egg/parts (legendary/mythic) or several batches swept together**. The attacker can also sweep multiple pending victim batches if several reveals are in-flight, and any existing FreeOpen balance of the supplied ids.
- **Trigger / gate:** (1) victim (or anyone) submits a reveal transaction with the serverSeed for a pending FreeOpen batch; attacker can read the seed from the pending tx / reveal flow and front-run `Farm.revealBatch`; (2) crate 3/4 high-rarity drop (mythic/legendary egg or parts) or aggregate pending value > gas; (3) attacker's own pending FreeOpen batch must be opened before claim (any time; permissionless, cost paid by FreeOpen). If drops are only common/low rarity, do not execute — gas exceeds value.

## Risks / handling

- Front-running requires observing the victim reveal tx / serverSeed; private orderflow (private mempool) reduces but does not eliminate exposure if the seed is otherwise public or the attacker is the one calling `Farm.revealBatch` first.
- FreeOpen's OIL subsidy is finite (132,650 OIL at block 88537565; ~132.6k at block 144m); opening attacker batches consumes 100 OIL each from FreeOpen, so mass exploitation can drain its OIL subsidy too.
- No privileged key is needed; owner/keeper cannot prevent a pending batch from being pre-revealed except by changing contract logic or pausing/upgrading (none found). The attacker doesn't need to own OIL.
- Base/Robinhood legacy contracts (Base staking/RBF/LP, RH Legacy) do not offer a cheaper permissionless path; Legacy requires proof bound to caller. `FreeOpen.open` is the permissionless entry.
- Fix direction (not applied): restrict `revealAndClaim` to only the item ids/drops minted by that specific batch (record mtinted ids/amounts per batch) and/or transfer only the delta caused by the batch's reveal; never transfer `balanceOf(this,id)` for caller-supplied ids. `Legacy.revealAndClaim` has the same class and needs the same bound.

## Falsifier (what would overturn this EX)

A deployed-code observation showing that `FreeOpen.revealAndClaim` does **not** transfer `Items.balanceOf(FreeOpen, id)` for a caller-supplied id to `batchUser[batchId]` (e.g. it reverts for non-batch drops or only transfers the batch's own minted delta), or that `Farm.revealBatch` cannot be called by a third party before the victim's reveal (e.g. requires `msg.sender == batch.player` or the seed is unavailable from the reveal flow). The fork tests against deployed contracts at blocks 88,537,565 and 144,343,128 show the opposite; the historical reveal tx at 144,343,174 also confirms the victim's own call sweeps all FreeOpen balances of the supplied ids.
