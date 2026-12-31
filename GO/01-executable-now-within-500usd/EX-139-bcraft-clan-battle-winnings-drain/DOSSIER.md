# BCraft (Base) — permissionless clan takeover + revertible battle RNG + permissionless winnings buy-out drains Clan7 treasury

- **Target:** BCraft (DefiLlama `Gaming`, queue rank 1055, wave 22 agent 3)
- **Chain / pinned block:** Base (chain id 8453), block **74277400** (`0xccbb4b74de82a8a06afb637592fa4072af9ade3f787d4566383b725fd5ac841e`)
- **Primary contract:** Clan proxy `0x0De0D0cF717af57D2101F6Be0962fA890c1FBeC6` (impl `0x53412C059B17FcBf71DeB837dbF359Fc22FAc256`, ProxyAdmin `0xf166437d702a59f49a4732206548f2a9bc4c3431` owner EOA `0xE27ba921672B9FC4E5FBCbC6DDACf0B55a78F22E`)
- **Supporting contracts:** ClanBattle proxy `0x1b558ceBd2dC02941d7B4e45c4C6De676750D54a` (impl `0xf09fc11856e71ee2bd81c972c96c9c2f06653620`), Mine proxy `0x7BaEA50509d5d742909592CF045101526b306bE4` (impl `0x93d5793DDc662D8B97EB7ba0feF3Dd2585a04511`), Coins proxy `0x4F1d9f2A5799287276F3f59e005d64fbcCAD37C6`, SoulboundPlayer ERC-721 `0xae419f8DE6D6080377b201bEc895b17624cBcC97` (BCP), protocolFeeDest Safe `0xECf791CB70dDDe0f61626bE2D0A1cB24Fb453b5f`.
- **Verdict:** **EXTRACTABLE** — confidence HIGH. Net attacker profit before gas **0.002715 ETH** (`2,715,000,000,000,000 wei`, ~$4.08 at the pin ETH price $1,503.40); net after gas ≈+0.0026 ETH. Profit is repeatable across multiple owned clans and over successive days (30% of remaining treasury each fight); TVL 0.06562875 ETH.

## Root causes (three coupled authorization/accounting defects)

1. **`transferClanOwnership(uint256,address)` is callable by anyone.** It only requires `sharesBalance[clanId][newOwner] != 0`; it never checks `msg.sender == clans[clanId].owner` or even membership. Any actor can buy 1 share of any clan (including the richest clan) and install themselves (or any address with 1 share) as owner of that clan. `clanFight` later authorizes solely as `clans[myClanId].owner == msg.sender`.
2. **`clanFight(myClanId, enemyClanId)` outcome is decided with in-transaction predictable randomness and no commit/reveal or binding.** ClanBattle `fight` draws `keccak256(block.timestamp, block.prevrandao, msg.sender /* the Clan proxy, constant */) % 100` and compares it with `offensivePower(myClan)/(offensivePower(myClan)+defensivePower(enemyClan))`, then transfers **30% of the loser's treasury** into the winner's `winnings` accounting. A caller can call `clanFight` from a contract and revert if the outcome is not the desired winner; a failed attempt rolls back `lastBattleTime` (cooldown not consumed), so the caller retries across blocks/blocks' `prevrandao` until the desired clan loses. A failed attempt costs only Base gas (~tens of thousands of wei at 0.006 gwei).
3. **`purchaseShareFromWinnings(uint256)` is permissionless and `sellShares` pays out its share.** Anyone can spend any clan's `winnings` accounting to buy 1 share credited to `msg.sender` (deducting `price + 3% protocolFee + 5% treasuryFee` from `clans[clanId].winnings`), then sell that share through `sellShares` for `price - 3% - 5% = 0.92 × price` ETH. The protocol/treasury fees leave the contract, the share sale pays real ETH out of the contract balance, and the attacker keeps 92% of the freshly minted share price. Combined with (2), battle-reward `winnings` credited to an attacker-owned clan become real ETH in the attacker's hands.

## Attack path (demonstrated on a Base fork at block 74277400)

Preconditions: attacker EOA/contract, ~0.00108 ETH to buy 1 share of clan 11, and a SoulboundPlayer NFT (free one-time `safeMint(uniqueName)`; implements `onERC721Received` if contract).

1. Attacker contract mints BCP: `SoulboundPlayer(0xae419f...).safeMint("attacker_bcraft_unique")`.
2. Attacker buys 1 share of clan 11 (`buyShares(11,1)`, cost `getBuyPriceAfterFee(11,1) = 1,080,000,000,000,000 wei`; supply 4→5).
3. Attacker calls `transferClanOwnership(11, attackerContract)` — no owner check; now attackerContract owns clan 11 (offensive power 588; defense 5395 for target clan 7).
4. Attacker calls `clanFight(11,7)` inside a helper that reverts if `clans[7].treasury` did not decrease. Win probability per block = `588/(588+5395) = 9.83%`. Our fork run found a win on attempt 19 (`vm.warp`/`vm.prevrandao` advancement); failed attempts revert and cost only gas. On the successful attempt:
   - Clan 7 treasury: `14,487,500,000,000,000 → 10,141,250,000,000,000 wei` (−`4,346,250,000,000,000` = 30%).
   - Clan 11 winnings: `231,759,120,937,500 → 4,578,009,120,937,500 wei` (+`4,346,250,000,000,000`).
5. Attacker calls `purchaseShareFromWinnings(11)` then `sellShares(11,1)` twice (supply 5; share price `1,562,500,000,000,000 wei`; each cycle deducts `1,687,500,000,000,000` from winnings and pays attacker `1,437,500,000,000,000`). Two cycles pay attacker `2,875,000,000,000,000 wei`; clan 11 winnings remain `1,203,009,120,937,500 wei` (third cycle would underflow winnings).
6. Attacker transfers clan 11 ownership to existing shareholder `0x0da045DF5429C6494169D39A38da04591dA97291` (allowed since that address holds shares; attacker is therefore no longer owner) and calls `sellShares(11,1)` as a non-owner: receives `920,000,000,000,000 wei` (`0.92 × getPrice(4,1)`), exiting the initial 1 share.
7. Attacker contract balance = `3,795,000,000,000,000 wei`. Minus initial share cost `1,080,000,000,000,000 wei` → **net `2,715,000,000,000,000 wei = 0.002715 ETH** at pinned block. Fork test gas was 3,706,139 gas for the whole suite (setup + 19 fight attempts + 2 cashout cycles + exit); at Base gas price ~0.006 gwei plus L1 data fee, total gas is ≪0.0002 ETH, leaving net ≈+0.0026 ETH. Repeating with clan 13 (off 197, supply 1, cheaper 1-share entry) or additional owned clans, or waiting out the 1-day per-clan cooldown, can move further 30% slices of clan 7 treasury (and other clans' treasuries).

## Why the random outcome can be selectively reverted

ClanBattle `fight` is called by the Clan proxy (`msg.sender` inside fight is the Clan proxy address, a constant per chain), and draws from `block.timestamp` and `block.prevrandao`. Both are known inside the transaction. The attacker's helper calls `clanFight(11,7)`, then reads `clans(7).treasury`; if it did not drop it `revert`s, rolling back `lastBattleTime`, treasury and winnings writes. In `clanFight` the loser's treasury is debited 30% and the winner's `winnings` credited atomically before returning. No commit-reveal, VRF, or private mempool requirement exists.

## On-chain evidence at block 74277400

- `clans(7)` = `("ggClan", supply 13, owner 0x9D91Afea53BFF89c4fb734a78E78FcfC2aAdB3D6, treasury 14,487,500,000,000,000, winnings 0, true)`.
- `clans(11)` = `("Retarted", supply 4, owner 0x0da045DF5429C6494169D39A38da04591dA97291, treasury 3,603,000,625,000, winnings 231,759,120,937,500, true)`.
- Clan proxy native balance = `65,628,750,000,000,000 wei` (0.06562875 ETH). Clan 7 treasury is 22.1% of this balance; the attack moves 6.6% of the Clan contract's ETH out to the attacker in the first round.
- `transferClanOwnership`, `purchaseShareFromWinnings`, `sellShares`, `clanFight` are all exposed on the current implementation `0x53412C...`; `clanFight` owner authorization is only `clans[arg0].owner == msg.sender`; `transferClanOwnership` has no caller check (decompiled disassembly `decomp/clan_asm/disassembled.asm` offsets 0x14c3-0x159b); `purchaseShareFromWinnings` internal 0x1b07 has no caller check.
- Battle randomness: implementation `0xf09fc1...` disassembly offsets 0x790-0x7e7 (`keccak256` of `block.timestamp`, `block.prevrandao`, `caller`), 0x5c5-0x615 (`% 100`, compare with `offPow*100/(offPow+defPow)`).

## PoC files / reproduction

- Fork harness: `research/campaigns/remaining-defi-categories/waves/wave_22/work/bcraft/fuzz/test/BcraftExploit.t.sol`
- Run:
  ```
  cd research/campaigns/remaining-defi-categories/waves/wave_22/work/bcraft/fuzz
  forge test --fork-url https://base-rpc.publicnode.com --fork-block-number 74277400 -vv
  ```
- Captured output: `work/bcraft/evidence/exploit_test.log` (PASS; `net vs initial cost: 2715000000000000`; `attempts to win: 19`).
- Implementation decompilation: `work/bcraft/decomp/{clan_out,mine_out,battle_out,coins_out}/decompiled.sol`, disassembly `clan_asm/`, `battle_asm/`, `mine_asm/`.

## Risks / caveats

- Attacker must send a contract (or otherwise selectively revert) for the fight; our helper requires `onERC721Received` to mint BCP and `receive()` to cash out.
- The first successful `clanFight` sets `lastBattleTime[11]` and starts the 86400s cooldown on clan 11 (attacker can use other owned clans or wait one day); failed attempts revert the cooldown write.
- Win probability depends on Mine clan powers; if owners upgrade defenses via Mine the odds fall, but the logic and permissionless takeover/cashout remain; even at 1% per block an expected ~100 cheap reverts still nets positive versus 0.0027 ETH extraction.
- The same `transferClanOwnership` missing auth also lets anyone seize ownership of any clan with 1 share; the same `purchaseShareFromWinnings` missing auth lets anyone cash out any clan's existing winnings once winnings ≥ 1.08×price (currently below first-share cost for all 16 clans, so not directly exploitable without a battle win).
- No admin/governance/insider path used; all calls are permissionless external functions. The deployer EOA and ProxyAdmins were not touched.
