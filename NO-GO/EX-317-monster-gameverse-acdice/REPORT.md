# EX-317 — Monster Gameverse (ACDice) — Fantom

**Verdict:** NO-GO · **Category:** `no_go`
**Confidence:** HIGH · **State checked at:** 2026-12-30T02:39:17Z / Fantom block **124,561,067** (hash `0x000574ff0000066ef62cb179ff72157eecda1fb28520df68d5b5e565d388a194`)
**Dossier:** `extractables/executable_now/EX-317-monster-gameverse-acdice.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- The bug is **live and fork-proven** in unchanged deployed code: `ACDice.roll(roleIndex, tokenId, expect, amount)` uses `keccak256(abi.encodePacked(blockhash(block.number-1), ++_flag)) % 100`, an EOA can compute the next-block result from the latest block hash + storage slot 0 and set `expect = random+1`, and a fresh zero-Copper Rarity token (free `summon(1)`) makes the loss branch revert rather than burn Copper. At fresh pin **124,561,067** (`_flag=638`, `next_summoner=4,229,958`, NPC Copper **1,211,692**), fork test with random=73/expect=74 won 9,564 Copper; at recent live-state block **124,558,580** (random=0, identical dormant state) the max roll `expect=3, amount=32768` won **933,886 Copper**, leaving 277,806; free `expect=3` retries win with 3% probability/block (~33 attempts, gas ~$0.005) so max drain is easily repeatable.
- **Decisive blocker: no realizable exit.** Copper is a non-transferable internal `AssetBox` ledger balance keyed by `(roleIndex, tokenId)`, not an ERC20; there is **no DEX pair**. `CopperNPC` (`AssetNPCERC20`) only **sells** Copper to players for MST (`claim` pulls MST via `transferFrom`; `withdrawal` is owner-only); there is no sell/redeem/buyback function. `AssetMarket` (`0x1cAe…` and old `0xa574…`) is a P2P **ask-only** book: `ask()` burns seller Copper into an order and an external buyer must call `bid()` paying MST; there is no resting bid book by contract design, and logs show **zero `Asked` / `Bidded` / `Rolled` events over the last 1,000,000 blocks** (protocol dormant; `_flag` unchanged). `MeatNPC` converts 12 Copper → 1 Meat one-way; Meat has no DEX pair, market, or redemption. Per campaign rule (no observable exit → realizable value $0), **expected net now = $0, max = $0; NO-GO `no_go`.**
- Even at the protocol's own quote, stolen Copper is worth only ~$19.76 for 933,886 Copper (1,867.77 MST × $0.01062/MST) or ~$25.63 for the full 1,211,692 bankroll — and that requires a non-existent buyer/redemption. Dossier's WFTM-pair USD reference ($0.000324/MST, "$0.60") is wrong by ~33× because it used stale FTM $0.0174; live WFTM/USDC pair implies **FTM $0.570325**, making MST/WFTM $0.010619 (USDC/MST agrees $0.010676).
- **What would flip:** a live buyer/bid/volume market paying ≥$5-equivalent for Copper or Meat, a new permissionless protocol sell/redeem function, or a verified off-chain buyer/OTC exit; none is observable on-chain now.
- **Flashloan:** unnecessary — attack capital is dust (free Rarity summon + roll gas ~$0.0003; no principal). No flashloan provider needed; all hypotheses tested below.

## 1. Dossier re-derivation against live state

**Chain/addresses/code at pin 124,561,067 (2026-12-30T02:39:17Z; parent `0x000574ff…cf0c`):**

| Role | Address | Live code size / codehash |
|---|---|---:|
| ACDice proxy (TransparentUpgradeableProxy) | `0xf2B9729d9a8D833bEF161D3550EFEFD496f256E2` | 2,141 / `0xfc1ea81db44e2de921b958dc92da921a18968ff3f3465bd475fb86dd1af03986` |
| ACDice implementation | `0x16F6f373BaE5945F7c1796Ba24Cf29dDF6c89EB1` | 4,734 / `0x662bf571b4b3397794bcc69b0f1cee052cd45479863e1e4d243deec2509eeab5` |
| Copper AssetBox | `0x53d55024E171d4e80a319e237DBfd26041B86873` | 6,090 / `0x3fb7647d0012721d4ea505cb0cd2d5912d6940c60ce4062577f3b0c578c156d0` |
| Meat AssetBox | `0x9F0D3E73f3b5265ea8c1DB7F2D59883062d463ad` | 6,090 / `0x3fb7647d0012721d4ea505cb0cd2d5912d6940c60ce4062577f3b0c578c156d0` |
| CopperNPC (AssetNPCERC20) | `0x6b5C0412CF82Cc26F9Ef7349E6f3c950314a80ad` | 6,157 / `0x0f0f4008d9e1f009d4cbdbcd081fa4b08da01c92ffa5126cdbf30eb75cb5fa77` |
| MeatNPC (AssetNPC) | `0x9C5FC9e2016bFFA00DcE7F40eB0aa475238A39Ce` | 3,498 / `0x4ad13601cd90715a0c7f3b8040812ae740bd4b6613d54c0cb6f044b153818d5d` |
| Copper/MST AssetMarket | `0x1cAe50f669ce74998d4330235A53B8E916172459` | 7,991 / `0x5aabbbdc193eacbf5aa557d3eb87e3807c87e5d1bf7bd6295d721c8b25f5e8b6` |
| Old AssetMarket | `0xa574592D7ed9f8527986F57e42ac3c52B59Ae2df` | 7,964 / `0xa4e42ab72187f0965a90d97eace96ad35fd47c096924090968d0990acc431e0e` |
| Rarity (Rarity Manifested) | `0xce761D788DF608BD21bdd59d6f4B54b2e27F25Bb` | 8,314 / `0x56979723eddbfd046ef3183dfdd7180284065b785192ae5e445dc7afc96133ae` |
| MST ERC20 | `0x152888854378201e173490956085c711f1DeD565` | 8,893 / `0x37af1c21043f5c2c08e66eb1fc9805455d3739f4ad0ffb33c3e607a0297005fd` |
| ProxyAdmin (ACDice) | `0xA087CBB91A38Fe89C1e36EAA0790cF4fEC52344B` | 1,881 / `0xc3da5c69ac710b0d019eb4eda3b4dd9d469dbe163db20b916f855a6110e9d307` |

Proxy admin slot `0xb531…103` = `0xa087…344b`; implementation slot `0x3608…bbc` = `0x16f6…9eb1`; proxy slot 5 (`initialized`) = 1; implementation slot 5 = 0 (implementation standalone not initialized, but holds no state/value and proxy uses its own slot 5 = 1, so `initialize` on proxy reverts `already initialized`). ProxyAdmin owner = `0xd41DfD22E5d1f1A223dF011AC3200585E5958148` (deployer, same creator of 80 protocol contracts).

**Deployed bug path (source in `evidence/ACDice.sol`, verified FtmScan/exploratory source; matches live bytecode selectors):**
1. `roll(uint8 roleIndex, uint tokenId, uint expect, uint amount)` requires `expect 3..95`, `amount > 0`, `amount % 1024 == 0`, `amount <= 32768`, and `_isApprovedOrOwner(Copper.getRole(roleIndex), msg.sender, tokenId)`.
2. `_diceRoll(100)` increments storage slot 0 `_flag` and returns `uint(keccak256(abi.encodePacked(blockhash(block.number-1), _flag))) % 100`. If `_isContract(msg.sender)` (extcodesize > 0) it forces `random = 98`, so contracts always lose (EOA required, or constructor caller before code is deployed).
3. `result = expect > random`. On win: `odds = base*10000/expect - 10000` (base=98), `win = odds*amount/10000`, `fee = win*10/100`, `gain = win - fee`; burns NPC role 3 tokenId 0 Copper `gain`, mints `gain` to player's roleIndex/tokenId. On loss: burns `amount` Copper from player's tokenId and mints to NPC; `AssetBox.burn` reverts if `balance[role][tokenId] < amount`, so a fresh 0-Copper Rarity token makes losses revert whole tx (gas only, no Copper risk).
4. Max single-roll: `expect=3, amount=32768` → `odds=316,666`, `win=1,037,651`, `fee=103,765`, `gain=933,886 Copper`. Max roll happens when `random < 3` (3% of blocks); because losses with a 0-Copper token revert safely, an EOA can retry each block for ~33 attempts expected (gas ~0.00026 FTM/attempt ≈ $0.00015, ~$0.005 total) or pick `expect=random+1` on any block with random≤94 to guarantee a smaller win (fresh pin random=73 → expect 74 → 9,564 Copper). A second roll in the same block uses `_flag+2` (fork test at pin: random2=33, gain 55,511, NPC 1,202,128 → 1,146,616).

**Live state read (raw calls in `evidence/raw_state_pin_124561067.json`):**

```
ACDice @ proxy: copper()=0x53d5…6873, NPC()=0, NPCRole()=3, base()=98
storage slot0 (_flag) @124561067 = 0x27e = 638 ; slot5 initialized = 1
Copper.getRole(1)=0xce761D…F25Bb (Rarity); getRole(3)=0x881c9c392F4E02Dd599dE22CaDAa98977c4CFB90 (Monster Reborn)
Copper.getbalance(3,0) = 1,211,692 Copper ; totalSupply = 100,659,486 ; role3 supply = 87,203,925
Copper.isApproved(ACDice) = true
Rarity.next_summoner() = 4,229,958 ; Rarity.name = "Rarity Manifested", symbol "RM"
CopperNPC: assetBox=Copper, token=MST 0x152888…d565, ratio=500 (Copper per MST), supplyLimit=300,000,000, totalSupply=61,373,591 sold, eFee=5, eCrossFee=10, transferMinimumAmount=100
MeatNPC: currency=Copper, goods=Meat, ratio=12 (Copper per Meat), totalSupply=16,598,224
Copper/MST AssetMarket: asset=Copper, token=MST, tfee=500 (5%), minimumPrice=1e14 wei MST; MST balance=2,640.881829618135931582
Old AssetMarket 0xa574…: asset=Copper, token=MST, tfee=500
MST: name "Monster", symbol "MST", decimals 18, totalSupply 100,000,000 MST; CopperNPC holds 68,347.1819999999999456 MST
pairs @pin: MST/WFTM 0x1a88…8b16 reserves 1,945,667.225942 MST / 36,227.5655125 WFTM; USDC/MST 0x1f5c…06f1 reserves 183.565063 USDC / 17,194.300725 MST; USDC/WFTM 0xA488…0140 reserves 8,583.301820 USDC / 15,049.834685 WFTM -> FTM $0.570325; MST $0.010619 (WFTM) / $0.010676 (USDC)
logs last 1,000,000 blocks [123561067..124561067]: ACDice Rolled = 0; AssetMarket Asked = 0; Bidded = 0
```

**Reachability/guards:** no pause/role/allowlist on `roll`; Rarity `summon(uint256)` is external payable with no minimum value and our fork test called `summon(1)` with `msg.value=0` successfully, minting a fresh Rarity NFT (tokenId 4,229,958 at pin). `_isApprovedOrOwner` satisfied by own token. ACDice proxy not upgraded since deployment (implementation codehash stable; no events in last 1M blocks). Protocol appears dormant (identical flag/next_summoner/NPC balance to dossier; zero recent logs).

**Difference table — dossier vs live:**

| Dossier claim (pin 124,500,000 / 124,500,012) | Live observation at 124,561,067 (and 124,558,580) | Difference / correction |
|---|---|---|
| ACDice `_flag=638`, NPC Copper 1,211,692, next_summoner 4,229,958, initialized=1, base=98, approved=true | **Identical at pin 124,561,067** (and at 124,558,580): flag 638, NPC 1,211,692, next_summoner 4,229,958, approved true, base 98, initialized 1 | No state change since dossier pin; protocol completely dormant (no rolls/summons/trades in last 1M blocks) |
| Code/proxy implementation `0x16f6…9eb1`, ProxyAdmin `0xA087…344b` | **Identical**; proxy codehash `fc1ea81d…`, impl codehash `662bf571…`, sizes 2,141/4,734 | Unchanged |
| Copper NPC ratio 500 Copper/MST; Copper totalSupply 100,659,486; role3 87,203,925 | **Identical**: ratio 500, totalSupply 100,659,486, role3 87,203,925, isApproved true | Unchanged |
| PoC block 124,500,012: `blockhash(124500011)` + flag 638 → random 0, expect 3, amount 32768, gain 933,886; NPC 277,806 | **Reproduced in live-state fork at block 124,558,580** (random 0, gain 933,886, NPC 277,806). At fresh pin 124,561,067 random=73, expect=74, gain 9,564; 3% of blocks have random<3 for max gain, free retry | Live state supports exact max drain; arbitrary block random differs; script must compute/retry (free losses) |
| Dossier “Copper NPC sells Copper at ratio 500 Copper per 1 MST (1 MST=1e18) i.e. stolen 933,886 quoted 1,867.77 MST” | **Confirmed quote arithmetic**, but no reverse function: `claim` only pulls MST from caller via `transferFrom(amount*1e18/ratio)` and mints Copper; `withdrawal` owner-only | Dossier correctly notes no protocol redemption path; corrected USD mark below |
| Dossier MST market: WFTM pair ≈$0.000324/MST at FTM $0.0174; USDC pair ≈$0.0107/MST; “$0.60–$20” | **WFTM/USDC pair at pin implies FTM $0.570325**; MST/WFTM pair = **$0.010619/MST**; USDC/MST = **$0.010676/MST**; 933,886 Copper = 1,867.77 MST ≈ **$19.76–$19.94**; full bankroll 2,423.38 MST ≈ **$25.63–$25.83** | Dossier FTM price $0.0174 is wrong/stale by ~33×; corrected WFTM and USDC pairs agree ~$0.0106–0.0107/MST. Still no Copper→MST redemption/buyer, so realizable $0 |
| Dossier: “attacker converts 100 Copper to 100 Meat via Meat NPC `claim(1, tokenId, 100)`, Copper:Meat = 12:1” | **Fork pin**: `claim(1, tokenId, 100)` burns **1,200 Copper** (100×12) and mints 100 Meat; 933,886 → 77,823 Meat; Meat totalSupply 16,598,224 | Dossier wording mixes amount units: 100 Meat costs 1,200 Copper, not 100 Copper. One-way conversion has no cash exit |
| Dossier: `Copper.getbalance(3,0)=1,211,692` is “1.2% of Copper supply / 1.39% role-3”; asset is non-transferable ledger balance; selling requires AssetMarket listing “into existing player demand (no protocol redemption path)” | **Confirmed**; no observable demand: AssetMarket ask-only (no bid storage), zero Asked/Bidded logs last 1M blocks, no DEX pair for Copper/Meat | Dossier understates exit blocker by treating “subject to realised market depth” as potentially $0.60–$20; per campaign rule no observable exit = $0 |
| Dossier says primary finding EXTRACTABLE / MEDIUM; USD realization depends on Copper/Meat liquidity | **Verdict corrected to NO-GO `no_go`**: live bug but realizable value $0; theoretical mark is illiquid in-game Copper with no buyer/redemption | Dossier's own caveat is decisive after checking no bids/volume/redemption |

**Still live / reachable?** Yes technically: code unchanged, Rarity summon free, ACDice approved, NPC Copper 1,211,692, `_flag` 638. No pause/upgrade/owner gate. The blocker is purely economic exit.

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Fantom:** live third-party quote **UNVERIFIED** — LI.FI public API returned HTTP 429 at 2026-12-30T~02:55Z (`evidence/bridge_quotes.json`). Candidate routes: LI.FI/LayerZero-Stargate aggregator or native Fantom Bridge from Ethereum ETH to Fantom FTM/WFTM; fallback CEX (exchange FTM withdrawal) or another intent bridge; typical fee ~0.05–0.2% + gas, minimum ~$1–5, time seconds–minutes. Gas token is FTM; acquire via the same bridge or CEX. Attack gas is dust (~0.0003–0.0005 FTM ≈ $0.0002/attempt; ~$0.005 expected for max-win retries), so funding/bridge minimum dominates any small operation.
- **Fantom → ETH:** reverse route via LI.FI/Stargate/deBridge to Ethereum ETH/WETH or CEX FTM deposit → ETH/USDT; quotes **UNVERIFIED (429)**; time minutes (bridge) to hours (CEX), fee variable; fallback another bridge or CEX. Because realizable attack value is $0, there is no profit to repatriate; worst-case loss is only gas/funding ~$0.02–$2.00.
- **Gas-token acquisition:** bridge a small ETH amount to FTM (or use CEX); FTM price at pin $0.570325 from WFTM/USDC pair. Minimum practical funding ~$1–5 depending on route; does not change NO-GO.
- **Net repatriated value:** **$0** — stolen Copper/Meat has no DEX pair, no protocol redemption, and no observable P2P buyer; theoretical MST sale proceeds cannot be reached.

## 3. Private mempool / front-running

- Fantom Opera is an EVM L1 with public mempool/validator nodes; **no private mempool / Flashbots-style bundle endpoint** is available or assumed. Mitigation: submit directly to a low-latency/own Fantom RPC; pre-summon the Rarity token in advance; send a single roll tx per block; failed predictions revert at zero Copper (gas only); never reuse a token holding Copper for a losing attempt (use a fresh free summon each post-win attempt).
- Copycat/front-run: `roll` outcome and `_flag` are public; a validator/searcher seeing the pending roll could roll first or reorder, changing `_flag` and making your tx lose (revert, gas only). There is no private route to remove this; because realizable value is $0, defending ordering is not economic. If a copycat wins the NPC Copper first, the NPC balance drops and our max-gain sizer reduces/reverts; no loss beyond gas.

## 4. Flashloan feasibility

Tested all hypotheses with live reads (`evidence/raw_state_pin_124561067.json`) and fork proofs (`evidence/fork_test_pin_124561067.log`, `fork_test_max_roll_124558580.log`):

| Hypothesis | Provider / asset / amount | Fee / repayment | Result |
|---|---|---|---|
| 1. Atomic flashloan of required asset | Attack requires **zero principal**: Rarity `summon(1)` is free (0 FTM, gas only, fork-verified) and `roll` debits 0 Copper on win. There is no required borrow asset; Copper is an internal AssetBox ledger balance (not ERC20, no lender/pool) | 0 | **Unnecessary**: exact capital is gas only: summon ~150k gas + roll ~250–450k gas at ~1.025 gwei = ~0.0004 FTM/attempt (~$0.00025); max-win expected ~33 attempts ~$0.005. No flashloan can or needs to borrow Copper because it is non-transferable/not a token. |
| 2. Acquisition-only flashloan | Borrow FTM/ETH to pay gas: borrow 0.001 FTM or 0.0005 FTM; flashloan fee > gas cost and requires repayment in same tx; attack has no revenue in ETH/FTM to repay | any positive fee loses | **Worse than own dust gas**; unnecessary. |
| 3. LP / receipt / PT token flashloan | Copper/Meat are internal `AssetBox` balances keyed `(roleIndex,tokenId)`, not ERC20/ERC4626/PT; no LP token, no lending market, no DEX pair for Copper/Meat; Rarity NFT is a free-mint ERC721 (no value) | n/a | **Not applicable / nonexistent**. |
| 4. Flashloan + collateralized loop | No lending market accepts Copper/Meat/Rarity as collateral; no yield/loop mechanism; no reason to borrow | n/a | **Not applicable**. |
| 5. Cross-chain / non-atomic substitute | Own dust FTM on Fantom (bridge/CEX ~$1–5) or a pre-funded Fantom wallet; keep Rarity token; retry rolls across blocks | gas only | **Used if executed**: non-atomic/single-tx attack from EOA; no atomic flashloan needed. |
| 6. Final determination | — | — | **`flashloan_feasible=false`** (not needed; zero principal/gas dust; Copper non-borrowable). `flashloan_provider="none - zero capital attack (free Rarity summon + gas only)"`, `flashloan_fee_usd=0`. |

## 5. Minimum capital and loopability

- **All-in minimum capital:** ~$0.01–$0.02 in FTM gas if already on Fantom (summon + ~33 expected retry rolls at 1.025 gwei ≈ 0.0004 FTM/attempt → ~0.013 FTM ≈ $0.0075 + cushion), plus any cross-chain funding/CEX minimum ~$1–5 to acquire FTM from ETH treasury. Fits $500 trivially, but expected profit is **$0** because no exit.
- **Loopability:** technically the drain is repeatable/loopable: after each win, summon a fresh free Rarity token (or use a zero-balance token) and repeat; NPC bankroll 1,211,692 Copper drains in ~2–3 max/sized wins (e.g., 933,886 at expect=3/amount=32768 leaves 277,806; then 8192 at expect=3 pays 233,472 leaving 44,334; then smaller amounts/expects drain residue). Stop when remaining NPC balance < minimum possible gain or on code/state change. **But cumulative realizable USD remains $0 at every loop/epoch** until a buyer/redemption exists; there is no time-accrual stream (Copper is a fixed stock, not yield). Therefore `loopable=false` for economic purposes, `loops=0`.
- **Binding constraint:** exit liquidity/demand, not capital, gas, or lock.

## 6. Maximum profit and siblings

- **Live realizable extraction at pin: $0.** The entire NPC bankroll 1,211,692 Copper is drainable (technically) but cannot be converted to USD on-chain: no DEX pair, no protocol sell/redeem, ask-only AssetMarket with zero trades/bids in last 1M blocks, Meat one-way with no market. Theoretical mark (not realizable cash) at CopperNPC sale quote 500 Copper/MST and live MST prices: 933,886 Copper = 1,867.77 MST ≈ **$19.76** (WFTM pair) / **$19.94** (USDC pair); full 1,211,692 Copper = 2,423.38 MST ≈ **$25.63–$25.83**. DEX exit depth if one somehow held MST: selling 1,867.77 MST on USDC/MST pair yields ~17.94 USDC; WFTM pair ~34.64 WFTM ≈ $19.76; full 2,423 MST yields ~22.62 USDC / 44.93 WFTM ≈ $25.63. These are **not reachable** without a Copper buyer/redemption.
- **Sibling / duplicate table:**

| Target | Chain | Address | TVL / liquidity | Estimated extractable | Status | Evidence |
|---|---|---|---:|---:|---|---|
| ACDice proxy (primary) | Fantom | `0xf2B9729d9a8D833bEF161D3550EFEFD496f256E2` | NPC Copper 1,211,692; no USD exit | $0 (theoretical $19.8–$25.8 illiquid) | Bug live; value $0 | `raw_state_pin_124561067.json`, fork logs |
| CopperNPC (one-way seller) | Fantom | `0x6b5C0412CF82Cc26F9Ef7349E6f3c950314a80ad` | holds 68,347.18 MST; no sell/redeem; owner-only withdrawal | $0 | not an exit | `AssetNPCERC20.sol`, raw state |
| Copper/MST AssetMarket current + old | Fantom | `0x1cAe50f669ce74998d4330235A53B8E916172459`, `0xa574592D7ed9f8527986F57e42ac3c52B59Ae2df` | 2,640.88 MST fees; 0 Asked/Bidded logs last 1M blocks; ask-only book | $0 | no bids/volume/buyer | `AssetMarket.sol`, raw logs |
| MeatNPC / Meat AssetBox | Fantom | `0x9C5FC9e2016bFFA00DcE7F40eB0aa475238A39Ce`, `0x9F0D3E73f3b5265ea8c1DB7F2D59883062d463ad` | 16,598,224 Meat totalSupply; no DEX/market/redemption | $0 | Copper→Meat one-way | `AssetNPC.sol`, raw state |
| Other Monster Gameverse deployments (83) | Fantom | see `addresses/monster-gameverse.json` | LPIncentive ended 2023; mining closed; admin Safes 2/3 & 3/5 | $0 | no other direct unprivileged value path verified | dossier/address map |
| Duplicate/overlap check | — | 416 `pocs/INDEX.csv`, `extractables/`, reports | — | — | only EX-317 for Monster Gameverse/ACDice/Copper; no overlap with EX-01…EX-416 | grep + `siblings_dupes.json` |

- **What caps total:** absence of any observable exit/buyer; protocol dormancy (zero logs last 1M blocks); Copper non-transferability; owner-only withdrawals from CopperNPC/AssetMarket.

## 7. Timing, locks and maturity

- **Gate:** none. `roll` is callable immediately by any EOA owning a Rarity token; Rarity `summon(1)` is free and succeeds at pin. `_flag=638`, NPC Copper 1,211,692, ACDice approved. No oracle/keeper/victim/epoch. The only timing element is blockhash prediction: for the block your tx lands in, compute `keccak256(abi.encodePacked(blockhash(block.number-1), _flag+1)) % 100`; use `expect=random+1` if random≤94; if random≥95 skip; or spam `expect=3` for max payout (3% chance, free loss reverts). At live pin random for next block changes every block (dry-run observed random=20/31/97 across minutes); `attack_eoa.py` handles per-block loop.
- **Locks >24h:** none; no capital lock; maturity_days=0. No secondary/early-exit needed.
- **Calendar if one insisted (all times UTC, illustrative):** T0=2026-12-30T02:39Z pin → acquire FTM gas (already on Fantom) → `Rarity.summon(1)` (~1 block) → loop roll txs against next block until win (~33 blocks/~35s expected for max; or immediate smaller win if current block random≤94), → Copper credited to token (no cash exit; stop/rescue or list on AssetMarket and wait indefinitely for a buyer). Because there is no observable exit, the calendar does not produce USD.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: ACDice proxy upgrade/initialize/admin change (`ProxyAdmin` owner deployer `0xd41D…8148`; implementation slot 5=0 but proxy initialized=1), pause/whitelist added | L | M | Codehashes enforced in script; proxy initialized=1; no pause role; monitor `_flag`/NPC/impl before tx | L |
| Smart contract: unexpected revert on roll due to ownership/role/token state or rounding; NPC balance changed | L | L | Preflight reads getRole(1)=Rarity, ownerOf token, isApproved, NPC balance, expect/amount constraints; zero-Copper loss reverts atomically | L |
| Market/liquidity: **no DEX pair, no protocol redemption, no resting bids; protocol dormant; stolen Copper/Meat cannot be converted to USD** | H | H | None on-chain; would need external buyer/OTC/new redeem function; do not count theoretical MST quote as cash | H (decisive NO-GO) |
| Execution: RPC latency misses next block; random prediction stale; another roll increments `_flag` first; tx reverts | H | L | Zero-Copper token makes loss revert (gas only ~$0.0002); loop retries; pre-summon token; own/low-latency RPC; use fresh token after win | L |
| MEV/front-running: public Fantom mempool/validator sees pending roll, reorders or rolls first, changing `_flag` or stealing NPC Copper | M | L | No private mempool; low value in USD; accept gas-only loss; no profitable MEV target | M |
| Token/asset behavior: Copper/Meat non-transferable AssetBox ledger; Rarity free mint dilutes NFT value; Meat conversion 12:1 one-way; totalSupply conserved | M | H | Verified source and fork; do not assume Copper is ERC20 or sellable | H (feeds NO-GO) |
| Bridge/funding: ETH→Fantom route quotes UNVERIFIED (LI.FI 429); bridge/CEX minimum $1–5; wrapped FTM/CEX delay | M | L | Use CEX/aggregator fallback; gas is dust; since profit $0, no funds should be bridged | M |
| Regulatory/legal: in-game asset gambling/dice mechanics; sanctions/KYC; jurisdiction | L | M | Permissionless contracts; user confirms jurisdiction; no action recommended due $0 | L |
| Counterparty/admin: owner of CopperNPC/AssetMarket can withdraw MST balances; Safe admins (2/3 Foundation, 3/5 Game, 2/3 Vault) | L | M | No admin funds relied on; owner-only withdrawals not attacker path | L |

- **Worst-case loss:** if executed, gas/funding only: ~0.0004 FTM/attempt (~$0.00025) × ~33 attempts ≈ $0.008 plus bridge/CEX funding ~$1–5 if not already on Fantom. There is no principal at risk (free summon, zero-Copper loss reverts). Upside is $0 realizable because Copper/Meat have no observable exit; carrying/listing costs more gas than any expected sale.

## 9. Execution package

- **Files:** `broadcast/script/Ex317Attack.s.sol` (standalone Foundry dry-run/live fixed-expect runner), `broadcast/attack_eoa.py` (timing-correct EOA loop using `eth_account`, signed raw txs, never prints key; dry-run default), `broadcast/foundry.toml`, `broadcast/run.sh`, `broadcast/submit.sh`, `broadcast/unsigned_txs.json`, `broadcast/README.md`.
- **Exact commands:**
  - `cd execution-campaign/reports/EX-317-monster-gameverse-acdice/broadcast && export RPC_URL="<Fantom RPC>"`
  - Dry-run Foundry fork at block 124558580: `./run.sh --dry-run` (no key needed; expected `Result(random=0, win=true, gain=933886)`, `npc_after=277806`, Meat 100 for 1,200 Copper).
  - Dry-run live preflight Python: `python3 attack_eoa.py` (reads state, prints predicted random/expect/gain, never signs; no key needed).
  - Live (only with a verified Copper/Meat buyer/exit): `export PRIVATE_KEY=...; export CONFIRM_BROADCAST=YES; python3 attack_eoa.py --broadcast` (dynamic per-block loop, one win then stops). Optional Foundry: `METHOD=foundry PHASE=summon ./submit.sh`, then `METHOD=foundry PHASE=roll TOKEN_ID=... EXPECT=... AMOUNT=32768 ./submit.sh`.
- **Env vars (names only):** `RPC_URL`, `PRIVATE_KEY` (live only), `CONFIRM_BROADCAST=YES`, `PHASE`/`TOKEN_ID`/`EXPECT`/`AMOUNT` (Foundry live), `AMOUNT` (Python, default 32768), `MAX_ATTEMPTS` (default 120), `MIN_NPC_BALANCE` (default 1), `FORK_BLOCK` (default 124558580).
- **Preflight / abort conditions:** chainId 250; codehash match for ACDice proxy/impl, Copper AssetBox, Rarity (hardcoded in Solidity script); getRole(1)=Rarity, role(3)=0x881c…FB90, `isApproved(ACDice)=true`, `NPCRole=3`, `NPC=0`, `base=98`; expect 3..95; amount multiple of 1024 ≤32768; sender EOA (contracts forced lose); abort if NPC balance below expected gain. Python driver verifies chainId, code presence, flag, NPC balance, sender FTM balance; no key printed.
- **Simulation/fork evidence:** `evidence/fork_test_pin_124561067.log`, `evidence/fork_test_max_roll_124558580.log`, `evidence/broadcast_dryrun_foundry.log`, `evidence/broadcast_dryrun_python.log`.
- **Private-mempool submission:** none on Fantom; direct low-latency/own RPC; pre-summon token; single roll tx per attempt; failed predictions revert at zero Copper (gas only).
- **Rollback/exit plan:** if summon reverts → no token, gas only, retry; if roll reverts (missed prediction/competitor roll) → token stays 0 Copper, no Copper loss, loop retries; if roll wins → token holds Copper/Meat (illiquid); optional ask listing on AssetMarket (`ask(1, tokenId, amount, price)`) requires a buyer and costs gas; worst case gas/funding only (~$0.01–$5), upside not realizable.

## 10. Verdict and reasoning

**NO-GO — `no_go`.**
- The ACDice RNG/revert-on-loss bug is real, live, unchanged, and fork-proven at fresh state pin 124,561,067 and recent max-roll block 124,558,580 (933,886 Copper drain; NPC left 277,806; free retries). Technical exploitation is permissionless and zero-capital.
- **Single blocking fact:** stolen Copper/Meat have **no observable exit**: non-transferable internal AssetBox balances (not ERC20), no DEX pair, no protocol redemption/sell (CopperNPC `claim` only sells Copper for MST and pulls MST from the caller; `withdrawal` owner-only), an ask-only AssetMarket with no resting bids and **zero Asked/Bidded/Rolled logs in the last 1,000,000 blocks**, and one-way Copper→Meat with no Meat market/redemption. Per campaign rule realizable value is **$0**; `expected_profit_now_usd=0`, `max_profit_usd=0`.
- **What would flip:** a live buyer/bid/volume market paying ≥$5-equivalent for Copper or Meat (e.g., active AssetMarket bids/trades with real MST depth), a permissionless protocol redeem/sell function or new liquidity venue, or a verified off-chain buyer/OTC arrangement; none is observable on-chain at pin. Corrected theoretical illiquid mark is ~$19.8 for one max roll and ~$25.6 for full bankroll (MST $0.0106; dossier's $0.60 WFTM reference was wrong due stale FTM $0.0174 vs live $0.5703).
- **Residual caveats for parent:** (i) off-chain demand could exist for in-game Copper/Meat but is not observable/guaranteed and cannot justify a GO; (ii) Fantom bridge quote is UNVERIFIED (LI.FI 429) but profit is $0 so it does not change verdict; (iii) protocol is dormant, so any future activity could change demand/state but must be re-verified before reconsideration.

## 11. Evidence index

- `evidence/raw_state_pin_124561067.json` — block header, code sizes/hashes for 11 contracts, all raw calls/storage slots, Copper/Meat/NPC/market getters, MST pair reserves, last-1M-block log counts (Rolled/Asked/Bidded = 0).
- `evidence/calculations.json` — live state, fork results, theoretical protocol-quote economics vs realizable $0, dossier errors, blockers, verdict reason.
- `evidence/bridge_quotes.json` — live FTM/MST prices from three pairs, route text, LiFi 429 UNVERIFIED note, gas costs.
- `evidence/siblings_dupes.json` — contract value-holder table, duplicate/overlap check over 416 pocs/reports, sibling table.
- `evidence/ACDice.sol`, `AssetBox.sol`, `AssetNPCERC20.sol`, `AssetMarket.sol`, `AssetNPC.sol` — verified source snapshots (FtmScan/GitHub `monster-contracts`), codehash-pinned.
- `evidence/Ex317Fork.t.sol`, `evidence/fork_test_pin_124561067.log`, `evidence/fork_test_max_roll_124558580.log` — Foundry fork tests (win, Meat conversion, loss revert, second roll).
- `evidence/broadcast_dryrun_foundry.log`, `evidence/broadcast_dryrun_python.log` — final guarded dry-runs (no signing/broadcast).
- **UNVERIFIED:** ETH→Fantom and Fantom→ETH live bridge quotes (LI.FI HTTP 429); off-chain Copper/Meat buyer demand (not observable on-chain — the reason for NO-GO, not a code uncertainty); Rarity external game's off-chain marketplace (not part of this protocol; no on-chain Copper/Meat market exists).
