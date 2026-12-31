# Monster Gameverse — ACDice predictable-roll + revert-on-loss free spin drains the NPC house Copper bankroll

- **Protocol:** Monster Gameverse (Metaland), DefiLlama category Gaming, queue rank 2082, TVL reported $0 (pool2 ~$611 at snapshot)
- **Chain:** Fantom Opera (chain_id 250)
- **Core target contract (attack surface):** ACDice proxy `0xf2B9729d9a8D833bEF161D3550EFEFD496f256E2` (TransparentUpgradeableProxy; implementation `0x16f6f373baE5945F7c1796Ba24Cf29dDF6c89EB1` verified `ACDice.sol` on FtmScan; proxy admin `0xA087CBB91A38Fe89C1e36EAA0790cF4fEC52344B`), initialized (slot5 = 1) and whitelisted in the Copper AssetBox. State pinned at **block 124500000**; exploit PoC at **block 124500012** (same state; ACDice `_flag` = 638; NPC balance unchanged).
- **Asset / house bankroll contract:** Copper AssetBox `0x53D55024E171D4E80a319e237DBFd26041B86873` (`AssetBox.sol`, verified FtmScan, solc 0.8.7). Roles: role 1 = Rarity summoner NFT `0xce761D788DF608BD21bdd59d6f4B54b2e27F25Bb`; role 3 = Monster Reborn NFT `0x881c9c392F4E02Dd599dE22CaDAa98977c4CFB90`.
- **Verdict:** EXTRACTABLE (MEDIUM — deterministic deployed-code PoC; zero capital to execute; direct asset value is in-game Copper whose USD liquidation is bounded/illiquid, measured at protocol quote and Meat conversion).
- **Dossier path:** `extractables/monster-gameverse-acdice.md`
- **Address discovery:** 83 protocol addresses verified at pinned block 124500000: 80 direct creator contracts from `0xd41DfD22E5d1f1A223dF011AC3200585E5958148` (nonces 1..713) + 3 Safe multisig proxies created by Safe factories (Foundation 2/3 `0xcF62…2FfD` 369,114.68 MST; Game 3/5 `0x874e…01a8` 0 MST; Vault 2/3 `0xEFF9…F337` 95,596,786.80557077 MST); 69 runtime code-hash clusters; full map in `research/campaigns/remaining-defi-categories/addresses/monster-gameverse.json` and `…/work/monster-gameverse/evidence/`.
- **PoC / harness:** `research/campaigns/remaining-defi-categories/waves/wave_42/work/monster-gameverse/poc/` (`test/ACDiceExploit.t.sol`; fork at Fantom block 124500012; local run passed; output copied in `poc/evidence/`).

## 1. State at pin

ACDice state at block 124500000 / 124500012 (read on the deployed proxy):

| Field | Value |
|---|---|
| `copper()` | `0x53d5…6873` (Copper AssetBox) |
| `NPC()` | `0` (NPC account is AssetBox role 3, tokenId 0) |
| `NPCRole()` | `3` |
| `base()` | `98` (98% of fair odds) |
| `initialized` (slot 5) | `1` (implementation slot 5 = 0, but the live proxy is initialized) |
| `_flag` (slot 0) | `638` at pin, private but publicly readable via `eth_getStorageAt` |
| `Copper.getbalance(3, 0)` (NPC bankroll) | **1,211,692 Copper** |
| `isApproved(ACDice proxy)` on Copper | **true** |

Copper total supply is 100,659,486 (role 3 holds 87,203,925), so the NPC bankroll is 1.2% of Copper supply and 1.39% of role-3 Copper. Rarity (`summon(uint256)`) is a free external Fantom contract (next_summoner = 4,229,958 at pin) and any EOA can obtain a role-1 NFT for gas only; the PoC confirms `summon(1)` succeeds with `msg.value = 0`.

## 2. Bug

`ACDice.roll(roleIndex, tokenId, expect, amount)` is a public dice game paying from the protocol's NPC Copper balance:

```solidity
uint256 random = _diceRoll(100);            // keccak256(abi.encodePacked(blockhash(block.number-1), ++_flag)) % 100
if (_isContract(msg.sender)) random = 98;   // only blocks contracts, not EOA
bool result = expect > random;              // expect must be 3..95
if (result) {
    uint odds = base * 10000 / expect - 10000;  // base = 98
    uint win  = odds * amount / 10000;
    uint fee  = win * 10 / 100;
    uint gain = win - fee;
    IAssetBox(copper).burn(NPCRole, NPC, gain);       // burns NPC (role 3, token 0) Copper
    IAssetBox(copper).mint(roleIndex, tokenId, gain); // mints player's role token Copper
} else {
    IAssetBox(copper).burn(roleIndex, tokenId, amount); // burns PLAYER's Copper
    IAssetBox(copper).mint(NPCRole, NPC, amount);       // pays NPC
}
```

Two coupled flaws make the house bankroll freely withdrawable:

1. **Predictable/forgeable outcome:** `random` depends only on `blockhash(block.number - 1)` (public at transaction-submission time for the next block) and the readable `_flag` counter (slot 0, incremented once per roll). An EOA can compute `random` before sending the tx and choose `expect = random + 1` (clamped at >= 3, skipped if random >= 95), so every submitted roll wins. No oracle/VRF/commit-reveal is used.
2. **Revert-on-loss with zero Copper:** In the loss branch the contract burns `amount` Copper from the caller's role token. `AssetBox.burn` reverts when `balance[roleIndex][tokenId] < amount`. If the caller uses a fresh Rarity token (free `summon`) with 0 Copper and calls with `amount = 32768` (maximum allowed: `amount <= 1024*32`), a loss reverts the entire transaction, so the attacker loses nothing; a win mints the full payout from the NPC balance without taking any Copper from the attacker. Even without predicting `random`, retrying across blocks yields a free positive-expected-value lottery; with prediction/spam it is deterministic.

`_isContract(msg.sender)` only forces `random=98` for an executing contract; the attacker is an EOA (or contract in constructor, where `extcodesize == 0`), so the guard does not prevent the exploit. `roll` is not pausable and has no nonReentrant issue preventing it (it has no reentrancy guard requirement, but the bug is independent of reentrancy).

## 3. Exploit path and observed state delta

At block **124500012** (`blockhash(124500011)` = `0x000574d7000004c2eb98c3955f0d04ca9426d161f29a036fc936c829fe7337c0`, `_flag=638`), `keccak256(abi.encodePacked(prevHash, 639)) % 100 = 0`. Steps executed by `test_poc_drain_house_copper_via_free_roll_and_revert_on_loss()`:

1. Attacker EOA `0xA11CE` calls `Rarity.summon(1)` (free) -> owns Rarity tokenId `4229958` with 0 Copper.
2. Compute `expect = 3` (`3 > random=0`), call `ACDice.roll(1, 4229958, 3, 32768)`.
3. Win branch: `odds = 98*10000/3 - 10000 = 316,666`; `win = 316,666*32768/10000 = 1,037,651`; `fee = 10%` = 103,765; **`gain = 933,886 Copper`**. ACDice burns 933,886 from NPC `(3,0)` and mints 933,886 to attacker tokenId in `(1,4229958)`.
4. Optional: attacker converts 100 Copper to 100 Meat via `Meat NPC` `0x9C5C…39Ce` (`claim(1, tokenId, 100)`, Copper:Meat = 12:1), proving stolen Copper is spendable in game.

Observed in the Foundry fork test (log `poc/evidence/poc_run_124500012.log`):

| State | Before | After | Delta |
|---|---:|---:|---:|
| `Copper.getbalance(3, 0)` (NPC house) | 1,211,692 | 277,806 | **−933,886** |
| `Copper.getbalance(1, 4229958)` (attacker) | 0 | 933,886 | **+933,886** |
| `Copper.totalSupply()` | 100,659,486 | 100,659,486 | 0 (burn+mint conserve) |
| Attacker Copper cost | 0 | 0 | 0 |

The PoC also passes at the pinned block **124500000** (`random = 45`, `expect = 46`, amount 32768) with attacker gain **33,336 Copper** and NPC balance 1,211,692 -> 1,178,356 (`poc_run_124500000.log`). The remaining 277,806 Copper at block 124500012 can be drained by a second win with a smaller amount (e.g. amount 8192 at `expect=3` yields gain ~233,472 Copper when `random < 3`), or by repeated fresh-token free-roll attempts across blocks (losses revert at zero balance). Both tests `test_poc_drain_house_copper_via_free_roll_and_revert_on_loss` and `test_poc_loss_reverts_with_zero_balance_so_attacker_risks_nothing` pass on the fork.

## 4. Economics

- **Cost:** Rarity `summon(1)` is free (0 FTM; only gas); `ACDice.roll` cost measured 434,074 gas for the full PoC including Rarity summon and Meat conversion (roll alone ~300k gas). At a 20 gwei Fantom gas price, cost ≈ `434,074 * 20 gwei = 0.00868 FTM` (~$0.00015 at the observed FTM price ~$0.0174); no flash loan or capital lockup.
- **Direct asset value:** Copper NPC (`AssetNPCERC20`, `0x6b5C…0aad`) sells Copper at `ratio = 500` Copper per 1 MST (1e18 units), i.e. the stolen 933,886 Copper is quoted at **1,867.77 MST** at the protocol's own sale price; the full 1,211,692 NPC bankroll is quoted at **2,423.38 MST**.
- **MST market references at pin:** Spooky MST/WFTM pair `0x1a88…8b16` reserves 1,945,670.523 MST / 36,227.50 WFTM (≈$0.000324/MST at FTM $0.0174); Spooky USDC/MST pair `0x1f5c…06f1` reserves 17,191.0036 MST / 183.598093 USDC (≈$0.0107/MST with only $183.6 of USDC side liquidity). At these references the stolen 933,886 Copper corresponds to roughly **$0.60–$20** of gross reference value (full bankroll ~$0.78–$26), subject to realised market depth.
- **Utility / conversion:** Meat NPC `0x9C5C…39Ce` converts Copper to Meat at `ratio = 12` (Copper:Meat). 933,886 Copper is convertible to **77,823 Meat** (the PoC converts 100 Copper to 100 Meat). Copper/Meat are non-transferable AssetBox ledger balances used by Breeding/feeding, leveling, and markets; selling stolen Copper requires listing it on `AssetMarket` (`0x1cAe…2459` / old `0xa574…e2df`) into existing player demand (no protocol redemption path). Even under the lowest MST pair reference and conservative liquidity, the immediate cost of attack is only gas while the extraction is 933,886 Copper (and the entire 1,211,692 NPC bankroll is drainable across repeated blocks), so net value is strictly positive for an attacker able to sell/use Copper or Meat.
- **Why this is realizable:** the attack requires no approval, no admin role, no capital, and no other user's NFT; Rarity `summon` is external and free on Fantom, and ACDice's `_isApprovedOrOwner` check is satisfied by the attacker's own freshly summoned Rarity NFT.

## 5. Falsifier

The finding is falsified by any on-chain observation at block 124500012 that shows one of: (a) `Copper.getRole(1)` is not the Rarity contract or the attacker cannot own a Rarity token; (b) `Copper.getbalance(3, 0) == 0`; (c) `Copper.isApproved(ACDice proxy) == false`; (d) ACDice `roll` does not use `blockhash(block.number-1)` + `_flag` as implemented in verified `ACDice.sol`; or (e) loss branch does not revert when the caller's token Copper balance is below `amount`. At pin all five are disproved by direct `eth_call`/storage reads and the executed fork PoC: roles(1)=Rarity, NPC `(3,0)` balance 1,211,692, ACDice approved, `_flag=638`, initialized=true, `base=98`.

## 6. Reproduction

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_42/work/monster-gameverse/poc
# install lib/forge-std is present; fork at the block with random=0 (max one-tx drain)
FANTOM_RPC=https://rpcapi.fantom.network FORK_BLOCK=124500012 \
  forge test --match-test test_poc_drain_house_copper --fork-url https://rpcapi.fantom.network -vv
# pinned block 124500000 (smaller but same exploit)
FANTOM_RPC=https://rpcapi.fantom.network FORK_BLOCK=124500000 \
  forge test --match-test "test_poc_drain_house_copper|test_poc_loss_reverts" \
  --fork-url https://rpcapi.fantom.network -vv
```

Observed output at block 124500012: `[PASS] attacker Copper gained: 933886`, `npc Copper after: 277806`, `Meat minted from stolen Copper: 100` (`poc/evidence/poc_run_124500012.log`). At block 124500000: `attacker Copper gained: 33336`, `npc Copper after: 1178356` (`poc/evidence/poc_run_124500000.log`).

## 7. Risks / limits

- An EOA cannot submit two winning rolls in the same transaction; losses with a zero-balance token revert and cost only gas; after a win the token holds >32768 Copper so a later loss would burn Copper — the attacker should use a fresh free Rarity token per attempt, or transfer stolen Copper to another token ID via approved `AssetNPCERC20.transfer`, or use blockhash prediction and only send winnable rolls.
- `_isContract(msg.sender)` blocks ordinary contract callers (they get random=98 and always lose); contract-constructor callers have `extcodesize == 0` during construction, or use an EOA as in the PoC.
- Per-roll `amount <= 32768` and `expect` in 3..95; `gain` must not exceed NPC bankroll (`AssetBox.burn` reverts if insufficient, so size the winning roll to the remaining NPC balance).
- Mainnet execution was not broadcast (read-only fork PoC); no private keys or transactions were used.
- Secondary review: other Monster Gameverse contracts (LPIncentive, ve/ve_dist, AssetMarket/NFTMarket, AssetBox whitelists, EncounterMining v1/v2/v3, Level, MintBadge, CopperMigration) were mapped and checked; no other deployed value-holder showed a comparably direct unprivileged path in this pass (LPIncentive rewards period ended 2023; mining contracts have past `closeTime` and require `stakedNFT[role][id] == msg.sender`; markets only transfer caller funds/escrowed NFTs; admin multisigs are 2/3 and 3/5 Safe). The ACDice finding is the primary EXTRACTABLE result.
