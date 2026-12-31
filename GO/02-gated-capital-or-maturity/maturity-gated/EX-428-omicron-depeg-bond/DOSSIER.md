# Omicron — depegged-MIM bond mispricing + protocol-owned LP drain (EXTRACTABLE)

- **Campaign:** remaining-defi-categories — Wave 67, Agent 23
- **Target:** Omicron (`omicron`), Reserve Currency / `stablecoins` track
- **Chain:** Arbitrum One (chainId 42161), pinned block **538148000** (timestamp 1798661320, hash `0xe87c1274ac41f962c7b9b23345f0f95dc28bba85bb9fac95190e83a639eaf227`)
- **Primary contracts:**
  - OMIC token `0x86b3353387F560295a8Fa7902679735E5f076Bd5` (9 dec)
  - Treasury `0x9EF8600b0f107c083F9df557e0Ddf12E071E75fe`
  - Staking `0x51568924623E66110ffFAc620e948caD8555Ea98`, sOMIC `0x391000047d120E1144F2c275f334979f38851a25`
  - Active Z2O MIM bond `0xF4455Aa7447Bc4aC127E3593eAAEfE109Ede6f1a` (Treasury `isReserveDepositor=true`, principle MIM, fee=0, vesting 432000 s)
  - Active Z2O LP bond `0x490b7e951692A1e81017d9Cef82876d2894d7c49` (Treasury `isLiquidityDepositor=true`, principle Sushi OMIC/MIM LP `0xCF4f4f341b60587513b8fc01482237996C7E3Fd3`, fee=0, vesting 432000 s)
  - Protocol-owned exit pools: Sushi OMIC/USDC `0xe4aD045aBB586dbDaE6b11A4d2c6FF5434B93Ed1` (Treasury owns 207,959,784,137 / 208,153,528,936 = 99.907% of LP) and Sushi OMIC/MIM `0xCF4f4f341b60587513b8fc01482237996C7E3Fd3` (Treasury owns 317,065,886,166,909,602 / 320,021,139,646,014,200 = 99.077% of LP)

## Bug

`OmicronTreasury.valueOf(token, amount)` values any listed reserve token at **fixed 1:1 decimals parity** (`amount * 10^9 / 10^decimals`) and any listed liquidity token at `IBondCalculator.valuation` based on **nominal** LP reserves. It has no oracle/market-price check and does not account for depegged collateral.

At the pinned block MIM (Magic Internet Money, 18 dec) trades at **$0.01566** (DefiLlama `coins.llama.fi` oracle, corroborated on-chain by the Sushi WETH/MIM pair `0xb6DD...` reserves 313,508.148783 MIM / 3.135019520 WETH = 100,000 MIM/WETH and DexScreener MIM/WETH $9,739 TVL), while OMIC trades at **$0.028343** (Sushi OMIC/USDC reserves 1,216.372336 USDC / 42,915.512794 OMIC = $0.0283434/OMIC). MIM has depegged ~98.4% from $1.

The **active** Z2O bond depositories still call `Treasury.deposit` and price assets at nominal $1:
- `0xF445...` MIM bond: fee=0, maxPayout=120.006091774 OMIC (0.128% of supply), price floor 100 = 1 MIM = 1 OMIC nominal. At `bondPrice=100`, depositing 120 MIM mints **120 OMIC** to the bond payout, while 120 MIM costs only **$1.88** and 120 OMIC sells for **$3.40**.
- `0x490...` LP bond: fee=0, maxPayout=468.773795993 OMIC, price floor 100. Treasury values the Sushi OMIC/MIM LP at **21,448.239830 OMIC nominal for the full 0.320021 LP supply** (the calculator values the 14,403.097 MIM reserve at $1 each), while the entire LP's real market value is only **≈$451** (7,984.862 OMIC × $0.02834 + 14,403.097 MIM × $0.01566 = $226.3 + $225.6). Depositing newly minted LP tokens worth ≈$9.48 market mints 450 OMIC (worth ≈$12.75).

The inactive legacy `0x6F95...` MIM bond (fee=0) is **delisted** at the pinned block (`isReserveDepositor(0x6F95...)==false` despite appearing in the push-only `reserveDepositors` array) and cannot be used; see falsifier. The two Z2O bonds are approved and live (recent on-chain deposits/redeems observed on 0xF445, blocks 537,077,631–537,974,455).

## Path (permissionless, no admin/insider role)

PoC: `research/campaigns/remaining-defi-categories/waves/wave_67/work/omicron/fuzz/test/OmicronActiveBondPoC.t.sol` (forge test, fork of Arbitrum block 538148000; log `work/omicron/evidence/local-active-bonds-poc.log`).

1. **Timing gate (debt decay).** Both Z2O bonds price from `totalDebt` with `vestingTerm=432000s` using wall-clock seconds. At pinned timestamp 1798661320: `lastDecay(0xF445)=1798609347` (currentDebt 105.528175172 OMIC, bondPrice 156), `lastDecay(0x490)=1798623010` (currentDebt 848.671755377 OMIC, bondPrice 127). After `>=432000s` from each `lastDecay` (`>=1799055010`, i.e. **≥393,690 s ≈ 4.56 days** after pinned timestamp) all current debt decays to 0 and both `bondPrice()` return `100`. The PoC warps `block.timestamp + 432001` to model this state.
2. Start with **0.01 ETH** attacker capital (~$15.55 at WETH/USDC pool price $1,555/ETH); wrap to WETH; split 0.004 WETH → USDC (`0x905d...` Sushi WETH/USDC) and 0.006 WETH → MIM (`0xb6DD...` Sushi WETH/MIM). This yields 6.201966 USDC and 597.072537 MIM.
3. Compute LP fraction for 450 OMIC nominal value: `lpNeeded = 0.320021139646014200e18 * 450e9 / 21448239829968 + 1 = 6,714,281,170,965,499` LP raw; add proportional OMIC `167,528,339,076` raw + MIM `302,187,679,286,817,246,855` raw (302.187679 MIM) to the Sushi OMIC/MIM pair and `mint` 6,714,281,170,965,499 LP. Buy the OMIC leg with 4.781279 USDC on the Sushi OMIC/USDC pair (1 `swap` using exact-out math). `Treasury.valueOf(LP, lpMinted) = 450,000,000,000` raw OMIC (verified in trace/log).
4. Approve and call `0x490.deposit(lpMinted, type(uint256).max, attacker)` → `payout = 450,000,000,000` raw OMIC (450 OMIC); Treasury receives the LP tokens and mints 450 OMIC to the bond.
5. Approve and call `0xF445.deposit(120e18, type(uint256).max, attacker)` → `payout = 120,000,000,000` raw OMIC (120 OMIC); Treasury receives 120 MIM and mints 120 OMIC to the bond.
6. **Vesting gate.** Warp `+432001 s` (432,000 s vestingTerm); call `redeem(attacker,false)` on both bonds → 450 + 120 = **570 OMIC** transferred to attacker.
7. Sell 570 OMIC into the Sushi OMIC/USDC pair (`0xe4aD...`, 99.907% Treasury-owned): receives **16,020,985 USDC raw = 16.020985 USDC**. Convert all USDC → WETH via Sushi WETH/USDC: **11,179,863,362,630,654 wei WETH**. Convert leftover MIM → WETH via Sushi WETH/MIM: **1,749,263,100,347,895 wei WETH**. Withdraw all WETH to ETH.

## Before / after state

| Item | Before | After | Delta |
|---|---:|---:|---:|
| Attacker ETH | 10,000,000,000,000,000 wei (0.01 ETH) | 12,929,126,462,978,549 wei (0.012929126 ETH) | **+2,929,126,462,978,549 wei = +0.002929126 ETH (~$4.56)** |
| OMIC totalSupply | 93,754.759198725 OMIC | +570 OMIC minted (450 + 120) | +570 OMIC |
| OMIC bond payouts realized | 0 | 450 + 120 = 570 OMIC | +570 OMIC |
| Sushi OMIC/USDC USDC reserve | 1,216.372336 USDC | −16.020985 USDC net (after 4.781279 USDC in, 16.020985 USDC out) | net −11.239706 USDC + OMIC side |
| Treasury assets received | — | +6,714,281,170,965,499 LP raw (~$9.48 market) + 120 MIM (~$1.88 market) = ~$11.36 market value | against +570 OMIC (~$16.15 market) minted |

The attacker extracts ~$4.56 net of all Sushi swap fees/slippage from OMIC holders and the Treasury-owned OMIC/USDC and OMIC/MIM liquidity, by converting ~$11.36 of market-value collateral into 570 OMIC sold for ~$16.16. The nominal Treasury accounting treats the deposited MIM/LP at $1 parity (~$570 nominal) while the market value is ~$11.36; the difference is the exploit.

## Economics / gate

- Net **+0.002929126 ETH (~$4.56)** on 0.01 ETH (~$15.55) capital: **+29.3% per full cycle**, after all AMM fees/slippage and both bonds' vesting; Arbitrum gas for ~10 transactions is <$0.10 and does not reverse the positive result.
- **Timing/capital gate (exact):**
  - Before deposit: `block.timestamp >= lastDecay + 432000` for each bond; from pinned block timestamp that is wait **≥393,690 s (4.56 days)** (0x490 lastDecay 1798623010; 0xF445 1798609347).
  - After deposit: wait `432000 s` for `percentVestedFor >= 10000` before `redeem`.
  - Repeatable every ~5 days per cycle (after initial decay): deposit 120 MIM + ~167.5 OMIC/302.2 MIM LP, wait 432000 s, redeem and sell. Existing actors actively interact with 0xF445/0x490; if another deposit occurs just before the attacker, bondPrice rises and the trigger condition is delayed until `totalDebt` decays again (falsifier/monitor lastDecay).
- No flash loan needed; capital lockup ~10 days for first cycle, then ~5 days per cycle. The OMIC/USDC pool quote reserve ($1,216 USDC) and OMIC/MIM pool ($225 MIM) bound aggregate long-run extraction; the per-cycle proof alone is already net positive.

## Risks / notes

- State is pinned at block 538148000; a later block where debt is not decayed or pools are drained could make immediate profit smaller/zero (the gate is state-dependent, not a code-level impossibility).
- Reference prices: WETH/USDC pool 66,883.048266 USDC / 43.003274 WETH = $1,555.3/WETH; OMIC/USDC = $0.0283434/OMIC; MIM/WETH = 100,000 MIM/WETH → $0.015553/MIM (DefiLlama coins oracle MIM $0.015307–$0.01566; both confirm >10x yield on nominal MIM parity).
- `Treasury.excessReserves()` = 307.722532237 OMIC at pin; `Distributor.distribute()` can mint 281.264277596 OMIC to Staking once, and `Staking.rebase()` can release 269.244725574 OMIC to sOMIC holders; this is an additional small dilution path, not needed for the proof.
- Unprivileged admin/upgrade paths: Treasury/Staking/OMIC manager is EOA `0x8fC6c84A45FBe82Ff368E3d3664F4436551C7D0f`; DAO Safe `0x7Fc56323df8A65453d772D94d7D411b96D1F1D25` (3/5 Gnosis Safe) holds 396.132665847 OMIC; these are privileged and excluded from the finding.
- Exact reproduction:
  `cd research/campaigns/remaining-defi-categories/waves/wave_67/work/omicron/fuzz && FORK_URL=https://arbitrum-one.public.blastapi.io forge test --match-test test_PoC_activeZ2OBonds_decayThenMint -vv`
  (pinned fork block 538148000; archived state served by `arbitrum-one.public.blastapi.io`; log shows `profit wei: 2929126462978549`).
