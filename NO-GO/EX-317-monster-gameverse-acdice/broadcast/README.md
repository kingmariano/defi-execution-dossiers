# EX-317 broadcast package — Monster Gameverse ACDice (Fantom Opera 250)

**Verdict in repository:** NO-GO — `no_go` (bug is live and fork-proven, but stolen Copper/Meat have **no observable exit**; realizable value $0; see `../REPORT.md`).

## What it does

`ACDice.roll(roleIndex, tokenId, expect, amount)` at proxy `0xf2B9729d9a8D833bEF161D3550EFEFD496f256E2` derives `random = uint(keccak256(abi.encodePacked(blockhash(block.number-1), ++_flag))) % 100`. At the next block, an EOA can read the latest block hash and `_flag` storage slot 0, choose `expect = random+1` (if `random <= 94`) and win deterministically. `_isContract(msg.sender)` is bypassed only by EOAs (or constructor callers). On a loss, `AssetBox.burn(roleIndex, tokenId, amount)` reverts when the caller's token Copper balance < amount; a freshly summoned Rarity token (free `summon(1)`) has 0 Copper, so losses cost only gas and never lose Copper. `expect = 3` wins with probability 3% per block and pays max `933,886 Copper` on `amount=32768` (`odds = 98*10000/3 - 10000 = 316,666`; `win=1,037,651`; 10% fee=103,765; gain=933,886), draining NPC role 3 tokenId 0 Copper balance `1,211,692`. Max-win probability is 3% per block; ~33 free revert attempts expected, so gas is dust (~$0.005). At fresh pin block 124561067 random=73 (expect 74 gave 9,564 Copper); at recent block 124558580 random=0 reproduces the max 933,886 Copper drain; state is identical/dormant (`_flag=638`, next_summoner=4,229,958, NPC Copper=1,211,692).

**Why NO-GO:** Copper is an internal non-transferable `AssetBox` ledger balance, not an ERC20; no DEX pair exists. `CopperNPC` (`AssetNPCERC20`) only lets players buy Copper from the protocol with MST (`claim` pulls MST via transferFrom; `withdrawal` owner-only); there is no sell/redeem/buyback. `AssetMarket` (`0x1cAe...` and old `0xa574...`) is ask-only P2P: seller burns Copper into an ask and an external buyer must call `bid()` with MST. There are no resting bids by design and zero `Asked`/`Bidded`/`Rolled` logs in the last 1,000,000 blocks (protocol dormant). Meat conversion (`MeatNPC.claim`) burns 12 Copper per 1 Meat and Meat also has no DEX/market/redemption. Per campaign rule, no observable exit → realizable value $0. The package is included so the live path is reproducible/auditable.

## Files

- `script/Ex317Attack.s.sol` — standalone Foundry script. Dry-run (default) forks at `FORK_BLOCK` (default 124558580) and proves `summon(1)` + `roll` max gain 933,886 + Meat conversion. Live supports `PHASE=summon` or `PHASE=roll` (with `TOKEN_ID` and `EXPECT`) using `vm.startBroadcast(pk)` when `CONFIRM_BROADCAST=YES`. Reads `PRIVATE_KEY`, `RPC_URL`, `AMOUNT`, `TOKEN_ID`, `EXPECT`.
- `attack_eoa.py` — timing-correct live EOA driver: preflight reads chainId/flag/NPC balance/next_summoner, dry-run computes next-block random/expect, live loop sends summon (if no TOKEN_ID) then polls each Fantom block, computes `expect` from latest block hash + flag, sends signed roll tx via `eth_account`, retries free reverts, never prints the key. Requires `RPC_URL`; `PRIVATE_KEY` and `--broadcast` + `CONFIRM_BROADCAST=YES` only for live.
- `foundry.toml`, `run.sh` (dry-run default; broadcast requires `CONFIRM_BROADCAST=YES` and `PRIVATE_KEY`), `submit.sh` (default dynamic Python loop; `METHOD=foundry PHASE=...` for Foundry), `unsigned_txs.json` (summon/roll/drain templates).

## Exact commands

```bash
cd execution-campaign/reports/EX-317-monster-gameverse-acdice/broadcast
export RPC_URL="<your Fantom Opera mainnet RPC URL (chainId 250)>"

# Dry-run (no key needed; fork at live-state block 124558580 where random=0):
./run.sh --dry-run
# or dynamic preflight against live head (no signing):
python3 attack_eoa.py

# Live (only if you have a verified Copper/Meat buyer/exit that makes it economic; otherwise do not send):
export PRIVATE_KEY="<your EOA private key from a secret manager>"   # NEVER commit/share
export CONFIRM_BROADCAST=YES
python3 attack_eoa.py --broadcast          # recommended dynamic loop, one win then stops
# Optional Foundry variant (timing-sensitive; compute EXPECT from latest block hash + flag first):
METHOD=foundry PHASE=summon ./submit.sh
METHOD=foundry PHASE=roll TOKEN_ID=4229958 EXPECT=3 AMOUNT=32768 ./submit.sh
```

Dry-run uses a local Fantom fork or read-only RPC calls; it never signs/broadcasts and does not require `PRIVATE_KEY`.

## Expected dry-run / live output

- Foundry dry-run at block 124558580: `fork_block=124558580`, `random=0`, `expect=3`, `npc_before=1211692`, `expected_gain=933886`, `Result(random=0, win=true, gain=933886)`, `npc_after=277806`, `meat_minted_for_1200_copper=100`, `copper_after_meat=932686`.
- Python dry-run at live head: `flag=638 npc_copper=1211692 next_summoner=4229958`; prints next-block predicted random/expect/gain; no tx signed.
- Live successful roll: tx status 1; `Rolled` event with `result=true`, `gain` = expected_gain; Copper balance on token rises by gain, NPC role 3 balance falls by gain; totalSupply conserved.
- Live losing roll: tx reverts (status 0), token remains 0 Copper; only gas spent.

## Preflight / abort conditions

- Chain id must be 250. Code hashes are enforced in the Foundry script: ACDice proxy `0xfc1ea81d...3986` (2,141 bytes), implementation `0x662bf571...eab5` (4,734), Copper AssetBox `0x3fb7647d...56d0` (6,090), Rarity `0x56979723...33ae` (8,314). Any change aborts.
- `Copper.getRole(1) == Rarity` and `Copper.getRole(3) == 0x881c9c...FB90`; `Copper.isApproved(ACDice) == true`; `ACDice.NPCRole()==3`, `NPC()==0`, `base()==98`; `Copper.getbalance(3,0) >= gain`.
- `roll` requirements: `expect` 3..95, `amount` multiple of 1024 in (0, 32768]; token owned by sender; if losing with 0 Copper the burn reverts (safe).
- If `random >= 95` no expect can win; loop skips that block.
- If self-destruct/contract sender is used, `_isContract` sets random=98 and the call always loses; use EOA (or constructor call only if implementing carefully). Python driver is EOA.
- Abort if `RPC_URL` wrong chain, code hash changed, `Copper` approval false, or NPC balance below gain.
- Gas: Fantom gas price at pin ~1.025 gwei; summon ~150k gas + roll ~250-450k gas = ~0.0004 FTM (~$0.00025) per attempt; 33 expected attempts still <$0.02. The economic blocker is exit liquidity, not gas.

## Explorer / addresses (Fantom)

- ACDice proxy: `https://ftmscan.com/address/0xf2B9729d9a8D833bEF161D3550EFEFD496f256E2`
- Implementation: `https://ftmscan.com/address/0x16f6f373baE5945F7c1796Ba24Cf29dDF6c89EB1`
- Copper AssetBox: `https://ftmscan.com/address/0x53d55024E171d4e80a319e237DBfd26041B86873`
- CopperNPC (one-way seller): `https://ftmscan.com/address/0x6b5C0412CF82Cc26F9Ef7349E6f3c950314a80ad`
- MeatNPC (Copper->Meat only): `https://ftmscan.com/address/0x9C5FC9e2016bFFA00DcE7F40eB0aa475238A39Ce`
- Copper/MST AssetMarket (ask-only): `https://ftmscan.com/address/0x1cAe50f669ce74998d4330235A53B8E916172459`
- Rarity: `https://ftmscan.com/address/0xce761D788DF608BD21bdd59d6f4B54b2e27F25Bb`

## Cross-chain funding and repatriation (ETH treasury)

- **ETH → Fantom:** live aggregator quote UNVERIFIED (LI.FI public API returned HTTP 429 at check). Candidate routes: LI.FI/Stargate/LayerZero or native Fantom Bridge from Ethereum ETH to FTM/WFTM, or a CEX withdrawal (e.g., FTM via exchange) as fallback; fee variable ~0.05-0.2% + gas, min generally ~$1-5, time seconds-minutes. Gas token is FTM; bridge ETH→FTM or use CEX. Attack gas is <$0.02, so funding cost dominates within a dust-value finding.
- **Fantom → ETH:** reverse via LI.FI/Stargate/deBridge to Ethereum ETH/WETH or CEX FTM deposit/withdraw; quotes UNVERIFIED (429); time minutes-hours depending on bridge. Since realizable value is $0, there is no profit to repatriate; worst-case loss is gas/funding ~$0.02-2.00.
- **Net repatriated value:** $0 (no market exit for Copper/Meat; theoretical MST quote cannot be reached because CopperNPC has no sell/redeem and AssetMarket has no buyers/bids; DEX MST price ~$0.0106/MST at pin but irrelevant without Copper→MST conversion).

## Private mempool / ordering

- Fantom Opera is an EVM L1 with public mempool/validator nodes; **no private mempool / Flashbots-style bundle endpoint** is available/assumed. Mitigation: submit directly to a low-latency/own Fantom RPC, send only the single roll tx per block, keep `amount` and token setup ready in advance (pre-summon token), and rely on zero-Copper revert so failed/missed predictions cost gas only; never reuse a token holding Copper for a loss (use fresh token).
- Copycat/front-run: roll outcome and `_flag` are public; a validator/searcher seeing the pending roll could copy/reorder or roll before it, changing `_flag` and making the original tx lose (revert, gas only). There is no private route to remove this risk; the bug is permissionless and low value in USD due no exit. Not worth defending.

## Rollback / exit plan

- If summon reverts: no NFT, gas only; retry.
- If roll tx reverts (missed prediction or other roll first): token stays 0 Copper, no Copper lost, gas only; loop retries next block.
- If roll wins: you hold `gain` Copper on your Rarity tokenId (e.g., 933,886). There is no on-chain cash exit; you can hold/use in-game (Meat conversion 12:1 one-way, breeding/feeding) or list on the ask-only AssetMarket (`ask(roleIndex, tokenId, amount, price)`) and hope for a buyer; if no buyer, value remains $0. Do not count on protocol redemption. Worst-case loss = gas + bridge/funding (dust); upside is illiquid in-game Copper with no observable USD exit.
