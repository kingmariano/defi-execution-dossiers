# CircleWarp (Warp) — pre-seeded WarpDex pair captures migrated bonding-curve liquidity and hijacks creator fees

**Verdict:** EXTRACTABLE (confidence HIGH; conditional/timing-gated on another buyer pushing a token to graduation)
**Target:** CircleWarp (`circlewarp`, DefiLlama Launchpad, prediction-launchpad track, queue rank 2290, wave 46 agent 21)
**Chain:** Arc mainnet (chain id 5042)
**Pinned block:** 38753200 (`0x24f53b0`), hash `0x914958f5c53bd1203294071c14061e69d7341d2ea52534cc46530a3197d518dd`, timestamp 1798469778
**PoC:** `research/campaigns/remaining-defi-categories/waves/wave_46/work/circlewarp/fuzz/test/Exploit.t.sol` — `test_preseedPairStealMigration()` PASS (gas 4,301,511); log `.../work/circlewarp/evidence/exploit_test_v5.log`

## 1. Contracts and addresses (verified on 2 RPCs at pin; explorer source unverified)

| Contract | Address | Runtime |
|---|---|---|
| Launch factory (UUPS ERC-1967 proxy) | `0x0dCad158e98bC24455f9e94F46709d8a5F6D1255` | 179 B, keccak `0xb434177b...` |
| Launch factory impl (current) | `0xb3b6fce7a8cc4442a43d52350851137fedfb334f` | 12,697 B, `0x1b7b05a1...` |
| Launch factory impl (legacy, docs) | `0x34988939648578a1d90Db742bc1C903fD6F7c1b0` | 19,934 B, `0xd01276fe...` |
| WarpDex factory (UUPS proxy) | `0x32330C2400a6e0830D56661169eBB6C147E3577a` | 179 B, `0xb434177b...` |
| WarpDex factory impl | `0xea4bf2f071d1de76a307224b67b488949eb0a4f7` | 15,308 B, `0x41f12159...` |
| WarpDex router | `0x9D93c1B22E3fa6C817835513E76082089E98A9D7` | 6,718 B, `0x6512cce0...` |
| CCTP destination router | `0x2093c42161793eC793a0d7b818e786e61D58074d` | 3,133 B, `0x8858e41a...` |
| WARP platform token | `0x384c60F98ecd4C26345499345c03d677E40f115e` | 1,734 B, `0x796a2f8e...` |
| Active example token `WARP`/FEF3 | `0xFEF3eB837089159CDdE89fBfd6978e392df27E1E` | 1,734 B, `0x155d48d9...` |
| Active example BondingCurve | `0x73115DF7a31142A4058AdA1BF2CD9c3f9B177dd2` | 7,517 B, `0x596f309b...` |
| WARP/USDC WarpDex pair | `0x507a494fdE26960cB36d50912cab83c71Ecc7ea7` | 10,739 B, `0xcc9c7894...` |
| USDC ERC-20 precompile facade | `0x3600000000000000000000000000000000000000` | native/18dec ↔ ERC20/6dec mapping |
| Uniswap v4 PoolManager (third-party) | `0x8366a39cc670b4001a1121b8f6a443a643e40951` | 24,009 B (not CircleWarp-deployed) |

Full address set, lineage, factory storage helper addresses and code-hash clusters are in `research/campaigns/remaining-defi-categories/addresses/circlewarp.json`. Source is not verified on Arc Blockscout/Sourcify; runtime metadata IPFS CIDs were extracted but gateways returned 403/Cloudflare, so the logic was recovered with heimdall/panoramix decompilation of the exact deployed runtime and confirmed by executing that runtime in a mainnet fork. The launch factory has 690 launch tokens/curves (`tokenCount()`=690 at pin) and the WarpDex factory has 4 pairs (`allPairsLength()`=4).

## 2. Root cause (exact code path)

Decompiled `BondingCurve` (template metadata CID `QmQETdwNzCphJ1tLFeaDeogabE6fuQvkcbgj4ckkZtXbmK`, 7,517 B; sample `0x73115...`):

1. **`buy(uint256 minOut)` / `buyFor(address,uint256)`** compute constant-product buy (fee 1% of `msg.value`; 50% creator / 50% protocol), update `vUsdc`, `vTokens`, `usdcReserve`, accrued fees, transfer tokens to buyer, and then:
   ```
   if (totalSupply * vUsdc / vTokens >= graduationMcap /*69000e18*/) {
       graduated = true;
       migrate inline:
         pair = WarpDexFactory.getPair(token, USDC);
         if (pair == 0) pair = WarpDexFactory.createPair(token, USDC, creator)
                        else fallback createPair(token, USDC);
         require(token.balanceOf(this) > 0 && usdcReserve / 1e12 > 0);
         usdcReserve = 0;
         token.transfer(pair, token.balanceOf(this));
         USDC.transfer(pair, usdcReserve / 1e12);
         WarpDexPair(pair).mint(0x000000000000000000000000000000000000dEaD);
         emit Migrated(...);
   }
   ```
   `migrate()` exposes the same path publicly when graduated. **It never checks whether the pair returned by `getPair` is newly created / has zero reserves / has expected `creatorOf(pair) == creator`.** If an attacker pre-created the pair, migration transfers all remaining tokens and USDC into the attacker-seeded pair and calls `pair.mint(0xdEaD)` on top of pre-existing reserves.

2. **`WarpDexFactory.createPair(address tokenA,address tokenB,address feeOwner)`** (selector `0x76f79738`) and `createPair(address,address)` (`0xc9c65396`) are permissionless. The three-argument version writes the caller-supplied `feeOwner` into the `creatorOf[pair]` mapping (slot 5). Fork trace: attacker EOA called `createPair(TOKEN, USDC, attacker)` and `creatorOf(pair)` returned attacker.

3. Standard `WarpDexPair.mint(address)` (`0x6a627842`) mints LP pro-rata against existing `reserves`; `burn(address)` (`0x89afcb44`) is public. WarpDex pair is a Uniswap V2 fork (1% swap fee split 0.4 LP / 0.3 creatorOf / 0.3 protocol).

Because the first mint sets `L = sqrt(X*Y)` and the migration mint uses `min(U*L/reserve0, T*L/reserve1)`, seeding the pair with **1 unit (1e-6 USDC) of USDC and a large token balance** makes the migration-minted burn LP small relative to the attacker's LP, giving the attacker the majority of the post-migration pool. The attacker then burns LP to take most migrated USDC and all seeded tokens, and dumps the tokens through WarpDex router into the remaining pool, extracting more USDC.

## 3. Attack sequence and pinned-state numbers (PoC at block 38753200)

- At pin, active curve `0x73115...` for token `0xFEF3...`: `vUsdc=3281657682037435847836`, `vTokens=980906697739864668226014963`, `usdcReserve=281657682037435847836`, `accruedCreatorFees=2872201589812820758`, `graduated=false`. Native balance `284529883627248668594` wei = `usdcReserve + accruedCreatorFees` exactly (ERC20 facade balance 284,529,883 units).
- **Step 1** attacker `buy{value: 1000e18}(0)`: receives `227,335,077,631,802,505,510,259,051` tokens (~22.7% supply) for 1,000 USDC.
- **Step 2** attacker `WarpDexFactory.createPair(TOKEN, USDC, ATTACKER)`: pair `0xd28C81e2794d66a3605240e7A66a84A6d55034c4`; `creatorOf(pair) == ATTACKER`.
- **Step 3** attacker transfers `1` unit USDC6 + all `227.335M` tokens to pair and calls `pair.mint(attacker)` -> `seedLP = 15,077,635,013,543`.
- **Step 4** victim (ordinary buyer) calls `curve.buy{value: 15000e18}(0)`: market cap crosses `69000e18`, `graduated=true`, migration inline. Curve transfers `95,343,145,428,436,079,019,317,610` tokens and `16,121,216,683` USDC6 units to the pre-seeded pair and calls `pair.mint(0xdEaD)`. `deadLP = 6,323,481,456,903`; attacker holds `15,077,635,013,543` (~70.46%). Pair reserves: `16,121,216,683` USDC6 / `322,678,223,060,238,584,529,576,661` tokens.
- **Step 5** attacker transfers LP to pair, calls `pair.burn(attacker)` -> `11,358,120,997` USDC6 (11,358.120997 USDC) + `227,335,077,616,731,695,826,550,525` tokens. Attacker approves and calls router `swapExactTokensForTokens(tokens, 0, [TOKEN,USDC], attacker, deadline)` -> `3,346,047,095` USDC6 (3,346.047095 USDC).
- **Net PnL**: attacker starts 100,000 USDC18 native + 10 USDC6 mock; ends 99,000 USDC18 native + 14,714,168,091 USDC6; gain `13,704.168091 USDC` after paying 1,000 USDC for the token buy. Victim spent 15,000 USDC and received `585,228,474,679,626,083,696,438,302` tokens whose backing pool was reduced to ~1.42k USDC after the dump (approx. 14k USDC loss).
- Future pair fees also route the 0.3% `creatorOf(pair)` share to the attacker because `creatorOf(pair)=ATTACKER`, even without the LP theft.

## 4. Economics / gate

- **Capital:** 1,000 USDC (or any amount) buys tokens early; seed needs only 1 micro-USDC unit and the bought tokens. If a token does not graduate, attacker can burn LP and sell tokens back on the curve for ~2% round-trip fee; risk is small and optional across many tokens.
- **Trigger:** any active CurveToken with (or later receiving) other buyers' USDC such that a buy crosses `graduationMcap=69000e18` (`marketCap = totalSupply * vUsdc / vTokens`) after the attacker pre-creates/seeds the pair. The attacker must act before the triggering buy. In the PoC, a single 15,000 USDC victim buy yields 13,704 USDC profit; larger/other buyer volume increases the extractable migrated reserve up to `usdcReserve/1e12` minus attacker's seed/price impact.
- No admin role, no signature, no off-chain dependency; factory `createPair` and pair `mint`/`burn` are public. The only gate is timing/victim volume (attacker can also wait near graduation or seed many active tokens cheaply).
- `createPair(...,feeOwner)` also lets an attacker steal the future creator fee stream of any token they pre-create the pair for (creatorOf is permanently attacker), independent of LP capture.

## 5. Risks / reproduction notes

- Read-only audit; no mainnet broadcast.
- Foundry/revm cannot execute Arc's custom native-USDC precompile at `0x1800000000000000000000000000000000000000` (code `0xef`, `OpcodeNotFound` in revm). The PoC therefore etches a minimal 6-decimal ERC20 at the USDC facade `0x3600...`; all affected target contracts (launch factory proxy/impl, curve `0x73115...`, token `0xFEF3...`, WarpDex factory proxy/impl, pair creation/mint/burn, router) are executed as exact mainnet runtime at block 38753200. Observed on-chain equivalent: `IERC20(0x3600).balanceOf(curve) = floor(nativeBalance/1e12)` (curve native 284,529,883,627,248,668,594 -> ERC20 284,529,883; pair reserve+fees reconcile to ERC20 balance 5,778,705,659 = 5,778,678,651 + 13,504 + 13,504). Extra mock supply minted to the curve only covers the victim deposit that Arc's native precompile would create automatically; it does not alter pair reserve/mint/burn math or attacker economics.
- Reproduce: `cd research/campaigns/remaining-defi-categories/waves/wave_46/work/circlewarp/fuzz && forge test -vvvvv` (Foundry 1.10.1, solc 0.8.26, fork `https://rpc.mainnet.arc.io` block 38753200). Evidence log: `.../work/circlewarp/evidence/exploit_test_v5.log`.
- Mitigation: in BondingCurve migration require `pair == address(0)` before creating, or if pair exists require `IWarpxPair.getReserves()==(0,0)` and `creatorOf(pair)==creator` (or create the pair atomically and pass `creator` as feeOwner); restrict `createPair(...,feeOwner)` to the curve/factory or reject pre-created pairs at graduation.

## 6. Known-positive control / falsifier

- The PoC is a deterministic positive; it would revert if migration checked pair reserves/creator or if `createPair(...,feeOwner)` were restricted. No negative fuzzing is claimed for this EXTRACTABLE target.
- **Falsifier:** a mainnet (block ≥ 38753200) transaction where graduation migration rejects a pre-existing nonzero-reserve pair or ignores attacker-set `creatorOf`, or the same sequence yields attacker final USDC ≤ initial, or no active curve can be pushed to graduation.
