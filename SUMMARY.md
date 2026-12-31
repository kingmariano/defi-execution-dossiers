# Remaining DeFi categories execution campaign — GO / NO-GO package

**Campaign:** `remaining-defi-categories` · **Dossiers:** 418 EX · **Result:** **94 GO · 324 NO-GO**
**Packaged:** 2026-12-31 (Wave 1 EX-01…EX-83 2026-12-22; Wave 2 EX-84…EX-223 2026-12-24; Wave 3 EX-224…EX-416 2026-12-30; Wave 4 EX-417…EX-435 2026-12-31) · **No transaction was signed or broadcast; no key or secret was written.**

This package separates the 94 GO findings from the 324 NO-GO findings; every folder is a self-contained live-verified deliverable with guarded `broadcast/`, raw `evidence/`, `REPORT.md` §§0–11, `verdict.json`, `DOSSIER.md`, and `PACKAGE_META.json`.

## 1. Headline

| Metric | Value |
|---|---:|
| Dossiers reviewed | **418** |
| GO | **94** |
| NO-GO | **324** |
| Wave 1 (EX-01…EX-83) | 14 GO · 66 NO-GO |
| Wave 2 (EX-84…EX-223) | 28 GO · 105 NO-GO |
| Wave 3 (EX-224…EX-416) | 47 GO · 139 NO-GO |
| Wave 4 (EX-417…EX-435) | 5 GO · 14 NO-GO |
| GO within the $500 budget | **92** (EX-272 and EX-25 are capital-gated above $500) |
| GO `executable_within_budget` | **50** |
| GO `maturity_gated` | **35** |
| GO `triggerable_conditional` | **7** |
| GO `capital_gated` | **2** (EX-272 and EX-25) |
| Build/cache artifacts / secrets | none (validator + secret scan clean) |

## 2. GO findings — ranked by expected net now

| # | EX | Protocol | Chain | Category | Net now | Max | Min capital | Loops | Maturity (d) | Confidence | Gate / caveat |
|---:|---|---|---|---|---:|---:|---:|---:|---:|---|---|
| 1 | **EX-272** | Gnosis DAO (legacy Safe RealityModuleERC20 -> Disbursement vesting) | Ethereum mainnet | `capital_gated` | **$4,476.13** | $92,679.83 | $7,237.14 | 0 | 4 | MEDIUM | Gnosis DAO RealityModule: 1.95M GNO withdraw; liquid exit via Kyber; min bond+gas $7,237; capital_gated; maturity ~4d |
| 2 | **EX-327** | StarCrazy | IoTeX EVM (chainId 4689) | `executable_within_budget` | **$715.41** | $715.41 | $71.35 | 0 | 0 | MEDIUM | StarCrazy AlianaMint reentrancy: 8,476 child cycles -> 482,852 GFT; Mimo sale; not loopable; no lock |
| 3 | **EX-60** | GlazeCorp Launchpad (current V2 Auction family) | Robinhood Chain (chain ID 4663) | `maturity_gated` | **$652.17** | $3,547.28 | $1.49 | 7 | 1.51 | MEDIUM | 18 live zero-price auction windows; next-zero sweep $652; active preemption bots observed 12/12 (MEDIUM) |
| 4 | **EX-26** | Alpha Arcade (Oracle-Lite prediction market) | Algorand mainnet | `maturity_gated` | **$505.91** | $9,167.96 | $322.05 | 37 | 1 | HIGH | Algorand Oracle-Lite early resolution; 24h dispute window -> 2026-12-23; target resolution 2027-01-01; dispute loss $40.79 |
| 5 | **EX-88** | Roketo | NEAR | `executable_within_budget` | **$388.00** | $388.00 | $61.98 | 13 | 0 | HIGH | 13 optimized passes (DAI 3, REF 2, PARAS 4, DBIO 4) on NEAR; exact WASM PoC; Ref/1Click exit; $388.00 net |
| 6 | **EX-55** | Universe Finance (legacy v1 UNIVERSE-LP vaults) | Ethereum mainnet (chain ID 1) | `executable_within_budget` | **$352.24** | $918.63 | $489.82 | 0 | 0 | HIGH | Two legacy Universe v1 vaults hidden tokensOwed; 0.33 WETH all-in $489.82; EOA-only Flashbots bundle |
| 7 | **EX-118** | CALC | osmosis | `executable_within_budget` | **$276.93** | $276.93 | $0.30 | 0 | 0 | HIGH | Osmosis genuine exchange code 884 TWAP path (code upload permissioned); 49-msg sim; net $276.93 |
| 8 | **EX-150** | Poolz Network | BSC | `executable_within_budget` | **$258.73** | $274.55 | $0.80 | 0 | 0 | HIGH | Poolz Network RTF vault via Kyber limit-order exit 260.15 USDT + GBCK sibling est. $15.82; net $258.73 |
| 9 | **EX-10** | The Idols — IdolMain self-transfer reward double-claim | Ethereum | `triggerable_conditional` | **$167.72** | $215.29 | $269.87 | 1 | 0.51 | MEDIUM | Daily Lido oracle report expected ~12h; same-block MEV race H; constructor helper buys NFT + claims; current state unarmed (MEDIUM) |
| 10 | **EX-141** | Silo Protocol | Algorand (mainnet-v1.0) | `executable_within_budget` | **$145.10** | $145.10 | $0.13 | 0 | 0 | HIGH | GO caveat: victim local state is first-come race on Algorand gossip (no private mempool); copycat can take individual pair(s) before our group lands; loss bounded to that unclaime… |
| 11 | **EX-331** | City (Obyte DAG autonomous agents; legacy City AA + new-City governance takeover) | Obyte DAG | `maturity_gated` | **$112.98** | $116.54 | $21.89 | 8 | 3 | MEDIUM | City Obyte governance takeover: new-City 3d challenge; 512 plots -> $113 net; 8 doubling rounds; capital $21.89 |
| 12 | **EX-268** | NanoPort Aggregator | Base/Arbitrum | `executable_within_budget` | **$104.83** | $104.83 | $1.01 | 0 | 0 | HIGH | NanoPort aggregator unauthenticated executor: Base+Arbitrum residual drain; $104.83 net; one-shot |
| 13 | **EX-338** | Unlock Protocol — PublicLock V14/V15 empty purchase() gas-refund drain | Gnosis (chain id 100) | `executable_within_budget` | **$97.40** | $97.40 | $0.78 | 0 | 0 | HIGH | Unlock Protocol PublicLock V14/V15 empty purchase() gas-refund drain on Gnosis; $97.40 net; min $0.78 |
| 14 | **EX-140** | Balus | TON (ton-mainnet) | `executable_within_budget` | **$86.52** | $86.53 | $0.81 | 0 | 0 | HIGH | GO caveat: front-run race after Create content 225 lands; no TON private mempool; worst-case loss bounded to ~0.12 TON Create + gas (~$0.09-0.17) and script sends Buy/Sell immedia… |
| 15 | **EX-419** | Zero1 Labs (DEAI DailyVesting staking vaults) | Ethereum | `maturity_gated` | **$71.30** | $268.89 | $499.22 | 1 | 273.93 | MEDIUM | Zero1 Labs DEAI DailyVesting v3: 0.3115 ETH (~$499.22 all-in); 273.93d linear vest → 2027-09-30; loopable, claims actively draining vault |
| 16 | **EX-209** | ApStation | HyperEVM | `executable_within_budget` | **$68.05** | $68.13 | $1.58 | 0 | 0 | HIGH | ApStation HyperEVM whype sweep fee bypass; net $68.05; max $68.13 |
| 17 | **EX-120** | Rivera Money (RiveraAutoCompoundingVaultV2Public / RiveraConcNoStaking) | Telos EVM (chain id 40) | `maturity_gated` | **$66.33** | $67.00 | $426.67 | 1 | 10 | HIGH | 10-day TelosEscrow lock: STLOS redemption locks 42,221.076277540226192262 TLOS until T0+864,000s (2027-01-03T20:02:14Z from pinned state); cannot shorten/bypass economically (STLO… |
| 18 | **EX-38** | BasketDAO (BDIBurner) | Ethereum mainnet (chain id 1) | `executable_within_budget` | **$59.85** | $59.85 | $0.39 | 0 | 0 | HIGH | BasketDAO BDIBurner arbitrary call; live ETH exit; 0.39 capital; 0d |
| 19 | **EX-280** | EMIT — EmitZap | PulseChain | `executable_within_budget` | **$54.25** | $54.79 | $27.76 | 0 | 0 | HIGH | EMIT EmitZap 32-token sweep: 11,044,245 WPLS -> $54.25 net; one-shot; min $27.76 all-in |
| 20 | **EX-332** | Exa Card (legacy ExaPlugin v0.0.2) | Optimism | `executable_within_budget` | **$50.23** | $50.23 | $0.49 | 0 | 0 | HIGH | Exa Card legacy ExaPlugin v0.0.2 hook() allowance drain on Optimism: 3 plugins, 40 eligible rows; $50.23 net |
| 21 | **EX-256** | SuiDollar Basis | Sui | `executable_within_budget` | **$49.67** | $49.67 | $5.00 | 1 | 0 | HIGH | SuiDollar Basis public getter/PTB claim: 84,694,332,195 vSUI raw; $49.67 net; one-time gas-only |
| 22 | **EX-385** | Bepro Network | Moonbeam | `executable_within_budget` | **$48.73** | $48.73 | $93.71 | 1 | 0 | MEDIUM | Bepro Network Moonbeam cancel-update drain + Meter Bridge exit; $48.73 net; min $93.71 |
| 23 | **EX-321** | PandaLand | smartBCH | `executable_within_budget` | **$46.62** | $46.62 | $1.50 | 0 | 0 | MEDIUM | PandaLand smartBCH forged withdraw/authmint; BenSwap WBCH/bbUSDT exit; $46.62 net; min $1.50 |
| 24 | **EX-283** | JVault | TON | `maturity_gated` | **$43.59** | $70.37 | $17.83 | 51 | 50.98 | MEDIUM | JVault TON self-referral 51 daily epochs: $43.59 net at 50.98d; stream yield (bug-incremental ~$2.90); operator co-sign |
| 25 | **EX-379** | Streme | Base | `maturity_gated` | **$43.55** | $44.73 | $20.80 | 900 | 20 | HIGH | Streme Base stakeAndDelegate self-call; 900 unit acquisitions; 20d harvest → $43.55 net |
| 26 | **EX-101** | BNBMiner Finance | BSC (chain id 56) | `maturity_gated` | **$43.10** | $401.19 | $151.31 | 12 | 60 | HIGH | Maturity/time gate (why maturity_gated, not executable now): each sellEggs requires block.timestamp-lastHatch >= 2,592,000 s (30 days); first profitable exit after 2 cycles = 60 d… |
| 27 | **EX-04** | Mezo Earn — legacy veBTC (vote-escrow) + MezoForwarder | Mezo mainnet (chain id 31612) | `executable_within_budget` | **$41.33** | $41.33 | $4.56 | 0 | 0 | HIGH | Mezo legacy veBTC; exact-bytecode AVM proof; 0d; $4.56 capital |
| 28 | **EX-224** | Ooga Booga | Berachain | `executable_within_budget` | **$40.51** | $41.08 | $2.82 | 0 | 0 | MEDIUM | Ooga Booga OBExecutor executePath 20-byte path sweep; rswETH→Ethereum LayerZero exit; $40.51 net |
| 29 | **EX-390** | Arbius | Arbitrum | `maturity_gated` | **$36.33** | $36.33 | $84.99 | 1700 | 3.07 | MEDIUM | Arbius emission farm 1,700-task batch; $36.33 net; 3.07d maturity; thin AIUS exit |
| 30 | **EX-193** | Zebec Network (legacy AJnd bridge + zbcK vault) | Solana / BSC | `executable_within_budget` | **$34.53** | $34.53 | $5.61 | 0 | 0 | HIGH | Zebec legacy Solana+BSC bridge VAA drain; 3-tx proof split; net $34.53; old ZBC $0 |
| 31 | **EX-340** | Delphi | Gensyn | `maturity_gated` | **$33.47** | $33.47 | $86.88 | 1 | 46.5 | MEDIUM | Delphi/Gensyn LMSR settlement sweep; 121 shares optimized; 46.5d → 2027-02-14; $33.47 net |
| 32 | **EX-36** | Indexed Finance UnboundTokenSeller (DEGEN pool) | Ethereum mainnet (chain id 1) | `triggerable_conditional` | **$30.24** | $124.13 | $169.29 | 0 | 0.0139 | MEDIUM | Indexed UnboundTokenSeller dual-venue TWAP pump; 20-min permissionless window; $462 capital; $30.24 net |
| 33 | **EX-434** | Tokamak Network Staking | Ethereum | `maturity_gated` | **$28.68** | $31.80 | $101.52 | 28 | 12.92 | MEDIUM | Tokamak staking JIT seigniorage: 12.92d → 2027-01-12; CEX-only TON exit (zero Ethereum DEX pools); min $101.52 |
| 34 | **EX-179** | Multi-Chain Miner | BSC (+ Polygon secondary) | `maturity_gated` | **$26.45** | $26.45 | $10.48 | 65 | 197.81 | HIGH | Maturity/time gate: 65 three-day compound() calls (195d) + 242,786s final wait = 197.810023d; maturity 2027-07-10T17:18:36Z from BSC pin 2026-12-24T21:52:10Z. Daily-compound short… |
| 35 | **EX-316** | MineBean | Base | `triggerable_conditional` | **$26.05** | $26.28 | $492.31 | 1 | 0.21 | MEDIUM | MineBean JIT staking yield / TWAP snapshot weakness; buyback trigger ~5h; $26.05 net |
| 36 | **EX-122** | Suterusu (Suter Shield V2) | BNB Smart Chain (BSC, chain id 56) | `triggerable_conditional` | **$24.94** | $24.94 | $38.34 | 0 | 0.0003 | HIGH | Suterusu V2 nonce replay across epoch boundaries (~22s / two blocks); triggerable conditional; net $24.94 |
| 37 | **EX-236** | SuperBoring | Base | `executable_within_budget` | **$23.51** | $23.51 | $0.51 | 0 | 0 | HIGH | SuperBoring stranded outToken sweep on Base; $23.51 net; one-shot |
| 38 | **EX-395** | DeNet File Token | Polygon | `executable_within_budget` | **$23.23** | $24.00 | $1.64 | 1 | 0 | MEDIUM | DeNet File Token inflation fake-proof; DE/USDT V4 exit; $23.23 net; one-shot |
| 39 | **EX-165** | Quantum Unit | BNB Smart Chain (56) | `maturity_gated` | **$21.96** | $21.96 | $7.67 | 0 | 186.4 | MEDIUM | 186.4d maturity to 2027-06-29T05:32:19Z; BSC self-referral compounding; confidence MEDIUM. |
| 40 | **EX-135** | GroveCoin (GRVSFeeHandler) | BSC / Ethereum | `executable_within_budget` | **$21.89** | $21.89 | $1.64 | 0 | 0 | HIGH | GroveCoin GRVS uninitialized fee handlers on BSC + Ethereum; both fork-proven; net $21.89 incl. Relay bridge |
| 41 | **EX-405** | AltLayer | Ethereum | `maturity_gated` | **$21.72** | $49.42 | $61.88 | 90 | 111 | MEDIUM | AltLayer 90-day daily JIT rewards: $21.72 net; 111d → 2027-04-20; min $61.88 |
| 42 | **EX-301** | Tetu Pawnshop | Polygon (chain id 137) | `executable_within_budget` | **$21.30** | $21.30 | $0.32 | 0 | 0 | MEDIUM | Live-verified; see REPORT.md §0/§9 for abort conditions. |
| 43 | **EX-90** | Silent Protocol | Ethereum | `executable_within_budget` | **$19.17** | $593.18 | $1.07 | 65 | 7 | HIGH | 20-stake 7-day cycle; 65 loops; existing pending not attacker-claimable; max $593.18 at pool cap |
| 44 | **EX-265** | Mach | Arbitrum/Optimism/Base/Polygon (+Avalanche/Celo) | `executable_within_budget` | **$18.51** | $18.51 | $13.62 | 0 | 0 | HIGH | Live-verified; see REPORT.md §0/§9 for abort conditions. |
| 45 | **EX-186** | Colors | Sonic (chain id 146) | `executable_within_budget` | **$15.62** | $15.89 | $156.90 | 0 | 0 | HIGH | No blocking issue for GO; boundary wait <=8h and capital $156.90<$500. |
| 46 | **EX-262** | Kwenta (deprecated Smart Margin v3 Engine implementation) | Base (chain id 8453) | `executable_within_budget` | **$15.35** | $15.35 | $0.52 | 0 | 0 | HIGH | Live-verified; see REPORT.md §0/§9 for abort conditions. |
| 47 | **EX-143** | ZLP | Base | `triggerable_conditional` | **$15.16** | $15.67 | $498.19 | 0 | 0.46 | HIGH | Requires ~10.5-11h unlock+vest (not atomic; under 24h so not maturity_gated) |
| 48 | **EX-371** | Poolz Vesting | BSC | `executable_within_budget` | **$14.36** | $15.20 | $0.84 | 0 | 0 | MEDIUM | Live-verified; see REPORT.md §0/§9 for abort conditions. |
| 49 | **EX-95** | Ethereum Classic Stable Dollar (Djed legacy zero-supply RC deployments) | Ethereum Classic (chain id 61) | `executable_within_budget` | **$14.24** | $14.24 | $0.17 | 0 | 0 | HIGH | Ethereum Classic legacy zero-supply RC drain; live fork + ETH exit; min capital $0.17 |
| 50 | **EX-139** | BCraft | Base | `executable_within_budget` | **$14.00** | $14.25 | $2.62 | 4 | 0 | HIGH | BCraft 4-clan burst [15,16,13,11] on Base; exact preimage formula; net $14.00, max $14.25 |
| 51 | **EX-344** | EclipseFi | Neutron | `maturity_gated` | **$13.90** | $302.03 | $5.75 | 43087 | 1 | MEDIUM | Live-verified; see REPORT.md §0/§9 for abort conditions. |
| 52 | **EX-274** | Axia Protocol (LonePool unfunded SPT dividend drain) | Polygon | `triggerable_conditional` | **$13.51** | $13.52 | $18.97 | 1 | 0.9093 | MEDIUM | Timing gate at pin: nextDayTime=1,798,673,098 (2026-12-30T23:24:58Z, 21h49m22s = 0.9093 day after pin 99926000); MIN_DIVIDENDS_DUR=64800s; stake now matures by emission; category… |
| 53 | **EX-299** | Bright Union | Ethereum | `executable_within_budget` | **$13.51** | $13.51 | $0.64 | 0 | 0 | HIGH | Live-verified; see REPORT.md §0/§9 for abort conditions. |
| 54 | **EX-309** | GODL Protocol | Solana | `maturity_gated` | **$12.55** | $141.08 | $100.61 | 90 | 90 | MEDIUM | Maturity/time gate: 90-day reward accrual to reach >=$5 net after DEX roundtrip, bridges and gas; maturity 2027-03-30T01:51:56Z from pin 2026-12-30T01:51:58Z (earliest ~63d at C~2… |
| 55 | **EX-279** | Primus | Base | `executable_within_budget` | **$12.34** | $12.34 | $1.54 | 0 | 0 | MEDIUM | Live-verified; see REPORT.md §0/§9 for abort conditions. |
| 56 | **EX-410** | Revoluzion | BSC | `maturity_gated` | **$12.34** | $12.34 | $7.63 | 0 | 1 | HIGH | Maturity gate: 86,400s lottery duration after permissionless kickoff; earliest maturity 2026-12-31T05:40:01Z for T0=2026-12-30T05:40:00Z; cannot be shortened |
| 57 | **EX-175** | MAYZ Protocol (MAYZ Trustless OTC sibling) | Cardano mainnet | `executable_within_budget` | **$12.07** | $12.12 | $0.78 | 0 | 0 | HIGH | MAYZ Cardano trustless OTC admin bypass; unsigned tx built; net $12.07 after 0.591 ADA fee |
| 58 | **EX-59** | Nsure (Nsure Network) — CapitalConverter nETH / CapitalStake | Ethereum mainnet (chain ID 1) | `maturity_gated` | **$11.91** | $64.92 | $0.09 | 1 | 365 | MEDIUM | Nsure nETH share inflation; 17 wei setup; 365d maturity 2027-12-22; $11.91 net at 1y; owner/price risk |
| 59 | **EX-99** | Oddz | Avalanche | `maturity_gated` | **$11.48** | $11.53 | $499.94 | 0 | 13.16 | HIGH | 14-day premium lockup → 2027-01-07T00:00Z; ~33.4M gas; LP-manager insolvency risk; min cap $499.94 |
| 60 | **EX-53** | Clip Finance — PCLBase 0x7811 (Pancake USDC/USDT) | Linea mainnet (chain id 59144) | `executable_within_budget` | **$11.34** | $11.34 | $492.77 | 0 | 0 | HIGH | Clip PCLBase 0x7811 Linea; Aave flashloan raises gross; $492.77 capital and 0.1 gwei gas; tight gas sensitivity |
| 61 | **EX-375** | RobinFlow (FlowPad synthetic factory) | Robinhood Chain | `executable_within_budget` | **$11.10** | $11.10 | $0.40 | 0 | 0 | HIGH | Live-verified; see REPORT.md §0/§9 for abort conditions. |
| 62 | **EX-372** | Prynt | Robinhood Chain (chain id 4663) | `executable_within_budget` | **$10.93** | $10.93 | $0.83 | 0 | 0 | MEDIUM | Live-verified; see REPORT.md §0/§9 for abort conditions. |
| 63 | **EX-330** | b402 Solana shielded pool + Kamino per-user adapter | Solana | `executable_within_budget` | **$10.68** | $11.15 | $1.60 | 0 | 0 | MEDIUM | NOT a blocker to GO: full end-to-end proof/tx bundle not executed on local validator; requires local Groth16 proofs from public repo mmchougule/b402-solana commit b29f3f6 zkeys (a… |
| 64 | **EX-297** | Verified Credits | Kava | `maturity_gated` | **$10.47** | $10.55 | $50.40 | 1 | 31 | MEDIUM | 31-day maturity gate: seed(2,0) at T0 sets nextHarvestUntil=T0+2,678,400s; harvest only at block.timestamp >= readyAt; earliest 2027-01-30T04:00:00Z for T0=2026-12-30T04:00:00Z; n… |
| 65 | **EX-284** | Marlin Protocol | Arbitrum One (42161) | `maturity_gated` | **$10.19** | $328.70 | $137.42 | 192 | 9 | MEDIUM | Mandatory 45,818-L1-block (~6.36d, typical ~7d) canonical L2->L1 bridge delay for POND exit; no economical fast route (Relay/Across fail; Arbitrum UniV3 depth ~$2.28; UniV4 fees 7… |
| 66 | **EX-228** | Plexus | Arbitrum + Polygon (BSC stranded) | `maturity_gated` | **$8.90** | $8.90 | $6.80 | 0 | 6.45 | MEDIUM | Dossier cBridge path is dead live: cBridge minSend[USDT]=max_uint256/maxSend[USDT]=1 on BSC/Arbitrum/Polygon and token transfer_disabled; replaced by live HopFacet fallback path. |
| 67 | **EX-249** | Arable Protocol | Avalanche C-Chain (43114) | `maturity_gated` | **$8.68** | $8.88 | $448.02 | 0 | 14 | MEDIUM | Maturity gate: both pool0 and pool2 LP principals locked 14 days (TokenLocker lockupDuration=1,209,600s, no admin early release); maturity 2027-01-13T05:40:48Z from state pin 2026… |
| 68 | **EX-428** | Omicron | Arbitrum | `maturity_gated` | **$8.55** | $53.97 | $37.52 | 31 | 9.88 | MEDIUM | Omicron depeg bond: 31 modeled 5-day cycles; first maturity 2027-01-09; gate reset 2027-01-04; min capital $37.52 |
| 69 | **EX-203** | GoldMiner | Sonic | `maturity_gated` | **$8.17** | $8.23 | $0.37 | 0 | 15 | HIGH | Maturity gate: 14 daily hatch compounding cycles + sell phase; full extraction matures 2027-01-08T20:01:33Z (15 days) from pin 2026-12-24T20:01:33Z; cannot be accelerated on-chain… |
| 70 | **EX-22** | Goose Finance | BSC | `executable_within_budget` | **$7.99** | $7.99 | $0.77 | 0 | 0 | HIGH | Goose Finance BSC V1 share accounting; $7.99 net; no immediate loop |
| 71 | **EX-146** | Arena of Faith (FASP v2 share-profit inflation) | Metis | `executable_within_budget` | **$7.97** | $8.25 | $8.35 | 0 | 0 | HIGH | Arena of Faith FASP v2 share-profit inflation on Metis; optimized A=4.83749 METIS; net $7.97 |
| 72 | **EX-155** | Compx Streaming | Algorand | `executable_within_budget` | **$7.80** | $7.80 | $0.60 | 0 | 0 | HIGH | Compx Streaming 221 apps (incl. 91 new siblings) atomic updateApplication drain; net $7.80 |
| 73 | **EX-323** | Pizza City | Base | `executable_within_budget` | **$7.76** | $7.76 | $0.05 | 0 | 0 | MEDIUM | Live-verified; see REPORT.md §0/§9 for abort conditions. |
| 74 | **EX-366** | OnOne (legacy Base LaunchLane DividendVault) | Base (chain id 8453) | `executable_within_budget` | **$7.74** | $7.74 | $0.09 | 0 | 0 | HIGH | Live-verified; see REPORT.md §0/§9 for abort conditions. |
| 75 | **EX-69** | Chainchat | Base | `executable_within_budget` | **$7.18** | $7.25 | $5.26 | 4 | 0 | HIGH | Chainchat old ChannelShares Base; optimized cycles 4,3,2,2; $7.18 net after Base gas + Relay bridge |
| 76 | **EX-44** | Antseed | Base | `executable_within_budget` | **$7.10** | $7.10 | $10.53 | 51 | 0 | HIGH | Antseed Base position init drain; 51 loop pot; $7.10 net |
| 77 | **EX-02** | Reti Pooling | Algorand | `maturity_gated` | **$6.82** | $7.66 | $241.76 | 0 | 12.08 | MEDIUM | Reti Pooling Algorand; 3 empty-pool residual rewards; 12.08d maturity; CEX fee-tier sensitivity (MEDIUM) |
| 78 | **EX-298** | Weld Finance | Kava | `maturity_gated` | **$6.54** | $7.49 | $0.54 | 0 | 31 | MEDIUM | Live-verified; see REPORT.md §0/§9 for abort conditions. |
| 79 | **EX-308** | GhostMarket | Neo N3 | `executable_within_budget` | **$6.52** | $6.52 | $5.02 | 0 | 0 | MEDIUM | Non-blocking externality: CEX off-ramp depends on Binance/OKX KYC and availability; fee values from public trackers (live authenticated quote UNVERIFIED); net stays >=$5 unless fi… |
| 80 | **EX-183** | ApplePie | BNB Smart Chain (56) | `maturity_gated` | **$6.47** | $7.45 | $7.76 | 90 | 90 | MEDIUM | 90-day wall-clock maturity: PIES_TO_OVEN_1MINERS=86400s accrual cap, no permissionless shortcut; atomic flashloan impossible (same-block deposit loses 77.65% and sellPies reverts… |
| 81 | **EX-432** | Warp | Polygon | `executable_within_budget` | **$6.35** | $6.70 | $1.76 | 0 | 0.0417 | MEDIUM | Warp Earth Test7 t7 stale excess rebase: 10 fuel parts → exact 1h travel; Polygon; $6.35 all-in, min $1.76 |
| 82 | **EX-161** | Fixes Launchpad | Flow | `executable_within_budget` | **$6.34** | $6.34 | $7.53 | 15 | 0 | HIGH | Fixes Launchpad 15 active pools reentrant sell; 15 loops; net $6.34 |
| 83 | **EX-244** | Vooi | Ethereum | `maturity_gated` | **$6.33** | $18.01 | $305.51 | 1 | 117 | MEDIUM | Maturity-gated: reward accrues linearly at 20% APR; withdraw sets 7-day cooldown (604800s); no shortcut (VS non-transferable, cancelWithdraw only removes request). Earliest net >=… |
| 84 | **EX-387** | Blitz Labs (BlitzMiner) | BSC (chain id 56) | `maturity_gated` | **$6.33** | $41.89 | $6.43 | 52 | 27 | MEDIUM | Maturity/time gate: getQubicSinceLastCompound caps at 86,400s and dailyCompoundBonus threshold live=2 with COMPOUND_STEP 43,200s; earliest cumulative net >=$5 is day 25 (2027-01-2… |
| 85 | **EX-362** | LoTerra | Terra Classic | `maturity_gated` | **$5.74** | $5.74 | $10.18 | 1 | 6.21 | MEDIUM | Maturity-gated: poll end_height = proposal block + 90,000 blocks; measured 5.96295 s/block -> 536,670 s = 6.2115 days. At fresh pin 31942428 expected poll expiry ~2027-01-05T09:25… |
| 86 | **EX-169** | Factor V1 (VaultGenesis) | Arbitrum One (chain id 42161) | `executable_within_budget` | **$5.53** | $5.53 | $0.79 | 3 | 0 | HIGH | Factor V1 VaultGenesis 3 atomic rounds on Arbitrum; live-calibrated caps; net $5.53 |
| 87 | **EX-370** | Pools | Robinhood Chain | `triggerable_conditional` | **$5.50** | $39.05 | $47.20 | 1 | 0.191 | MEDIUM | Live-verified; see REPORT.md §0/§9 for abort conditions. |
| 88 | **EX-130** | Ithil | Arbitrum One | `executable_within_budget` | **$5.27** | $5.27 | $52.99 | 0 | 0 | HIGH | Ithil fake-collateral on Arbitrum via Aave V3 USDT flashloan (5 bps); all-in net $5.27; thin margin |
| 89 | **EX-156** | Bagel Finance V2 | TON | `executable_within_budget` | **$5.13** | $5.18 | $0.52 | 0 | 0 | MEDIUM | GO caveat: expected net $5.13 is razor-thin (1% bridge-min case $5.07; max $5.18); >2% adverse price/slippage or extra fee drops below $5 |
| 90 | **EX-400** | Fan App Perps (shared fan.fun Keys contract) | HyperEVM / Hyperliquid L1 (chain id 999) | `maturity_gated` | **$5.11** | $109.61 | $10.11 | 25 | 62 | MEDIUM | Maturity gate: earliest >=$5 after gas + Relay funding + ETH exit at day 62 = 2027-03-02T04:56:19Z (on-chain $5.3935, after-bridge $5.1110; recommended buffer day 65 = 2027-03-05T… |
| 91 | **EX-310** | Jade | Solana | `maturity_gated` | **$5.01** | $60.48 | $0.79 | 250 | 249 | MEDIUM | Maturity-gated: on-chain 86,400s cooldown per stake (ELF r4+=0x15180 / ORE ONE_DAY guard); first >=$5 cumulative net after bridge at cycle 250 (249.0 days) -> 2027-09-05T02:24:00Z… |
| 92 | **EX-374** | Reppo | Base | `maturity_gated` | **$5.01** | $149.60 | $0.40 | 14 | 26.33 | MEDIUM | Live-verified; see REPORT.md §0/§9 for abort conditions. |
| 93 | **EX-430** | UnusDao | BSC | `maturity_gated` | **$5.00** | $6.89 | $1.90 | 1 | 151.84 | MEDIUM | UnusDao treasury mint/rebase backlog: epoch-accruing, 155 mints at pin; first all-in ≥$5 at N=3,186 (~151.84d → 2027-05-31) |
| 94 | **EX-25** | Atrium (Diffusion staking basket) | Cardano mainnet | `capital_gated` | **$5.00** | $50.46 | $22,039.27 | 73 | 3.89 | MEDIUM | Atrium Diffusion Cardano; capital-gated $22,039 min; $5.00/epoch after fees; admin epoch workflow + FX drag (MEDIUM) |

### GO folder split

- **`GO/01-executable-now-within-500usd/`** — 50 `executable_within_budget` findings.
- **`GO/02-gated-capital-or-maturity/`** — 35 `maturity_gated`, 7 `triggerable_conditional`, 2 `capital_gated`.

## 3. NO-GO findings — 324

All 324 NO-GOs are full auditable folders under `NO-GO/EX-*` with `REPORT.md` sections 0–11, `verdict.json`, `DOSSIER.md`, `PACKAGE_META.json`, guarded `broadcast/`, and `evidence/`.

### Wave 1 NO-GOs (66, EX-01…EX-83) — primary reason groups (overlap possible)

| Group | Count | EX IDs |
|---|---:|---|
| Below $5 / dust / negative after costs | 44 | EX-01, 06, 07, 11, 13, 14, 17, 19, 23, 27, 31, 32, 33, 35, 37, 39, 40, 41, 43, 45, 46, 47, 48, 49, 51, 54, 56, 57, 63, 64, 65, 66, 67, 68, 71, 74, 75, 76, 77, 78, 79, 80, 82, 83 |
| Victim / privileged / state / event / non-transferable gate | 18 | EX-03, 05, 12, 18, 21, 28, 29, 30, 34, 42, 50, 52, 58, 61, 62, 70, 72, 73 |
| Capital-gated / unacquirable / insolvent | 4 | EX-08, 16, 20, 81 |

Wave 2 (105), Wave 3 (139) and Wave 4 (14) NO-GO per-EX tables are in `NO-GO/README.md`; exact blockers are in each folder's `verdict.json` and `REPORT.md` §0/§10.

## 4. Key corrections recorded in this package

### Wave 1
- **EX-35 Magic Eden** — revised from initial GO to **NO-GO** after live marketplace verification: best evidence-based net **$4.82**, conservative expected **$2.52** (<$5); zero verified bids/volume on XRC/Merge/Escher and GoT 30d sales well below optimistic floor.
- **EX-39 Fractional Art** — zero live order-book exit; realizable $0.
- **EX-16 Arrakis V1** — historical exploit replays 2.9413503529 WETH, but every live vault is negative/dust after costs.
- **EX-54 Single Finance** and **EX-70 Rain** — gross-positive conditional paths fail on forced long/arbitrage or owner-voter dispute risk.

### Wave 2 (selected; full dossier diffs in each `REPORT.md` §1 and `evidence/`)
- **EX-88 Roketo** — dossier claimed all 10 FTs are 18 decimals; live `ft_metadata` shows USDT.e is 6 decimals (zero balance). Optimized gas-aware plan uses 13 passes instead of 85; live Ref/1Click exit yields net **$388.00** after bridge/CP costs (not ~$395).
- **EX-90 Silent Protocol** — bug, reserve and rate confirmed live, but existing exploiter pending is not attacker-claimable; optimized 20-stake 7-day cycle nets **$19.17** now (1-day single stake only $1.47), max **$593.18** at pool cap.
- **EX-100 Payy** — dossier labelled EXTRACTABLE, but `verifyRollup` is `onlyProver` and unprivileged call reverts; live extractable now **$0** (conditional $710.76 USDC frozen).
- **EX-118 CALC** — dossier assumed attacker could deploy a custom exchange contract, but Osmosis `code_upload_access=AnyOfAddresses`; used genuine exchange code 884. Listed active vaults are $0 because stored pools have zero tick liquidity; live 49-message sim gross $279.82 → net **$276.93**.
- **EX-135 GroveCoin** — both BSC and Ethereum `GRVSFeeHandler` instances remain uninitialized, verified source identical; `WETH()` getter reverts (not `0`); all-in net after Relay bridge **$21.89**.
- **EX-139 BCraft** — dossier understated live extractable value 3.44× and mis-modeled RNG; exact preimage `keccak256(abi.encodePacked(timestamp, prevrandao, clan)) % 100 < floor(off*100/(off+def))`. Live optimized 4-clan burst yields net **$14.00** / max **$14.25**.
- **EX-150 Poolz Network** — dossier’s ~$300+ relied on V3-only exit (~$16.6 spot); live Kyber limit-order route fills 114,319.019 RTF for **260.15 USDT** fork-tested. Also found profitable sibling Vault 35 (GBCK, est. $15.82); corrected net **$258.73**, max $274.55.
- **EX-155 Compx Streaming** — dossier missed 91 same-creator sibling stream apps (221 exploitable apps total); 13 apps revert with Note 0 and require current-timestamp Note; actual group fees 1.379 ALGO. Live net **$7.80**.
- **EX-156 Bagel Finance V2** — dossier swapped TOI_Es basket indices 2/4 (REDO=2, CATS=4 live); registration 0.005 TON fails at fresh state; fresh oracle gross $5.6736, live DEX exit 7.7122 TON; razor-thin net **$5.13** (max $5.18).
- **EX-186 Colors** — dossier missed a 172-epoch Treasury backlog (epoch 1829, 55 days stale); fresh fork captures **+655.4312 wS** net **$15.62**. Sibling GREEN/Oracle is capital-gated >$500.
- **EX-193 Zebec** — dossier claimed full 0.09843334 BNB drain; live stream `withdraw_state.amount` locks 100,000/1,000,000 raw so only **0.08743334 BNB** is drainable. Live rent 2,575 lamports/byte gives $1.3168/drain (not $1.72); proof needs 3 Solana txs. Net **$34.53**.
- **EX-214 Conveyor / EX-215 Dirol** — both NO-GO: Conveyor dust gross ~$0.0096 Polygon + $0.0018 Optimism with bridge minimums above value (realizable $0); Dirol’s quoted-fee bypass saves no net fees (live 1 WMON path −$0.000604, route already sets `quotedAmountOut=0`).
- **EX-216 DZap** — WPOL has 18 decimals; dossier’s `7,737,538,249` raw is 7.7375e-9 WPOL (~$4.3e-10), overstating by ~$0.44. Added Arbitrum USD₮0/WETH holdings; corrected max on-chain net **$0.377**, all-in primary **$0.095**.
- **EX-220 Guave / EX-221 Haiku** — Guave gas was mis-scaled 1,000×; live gas 117,883 × 280 gwei ≈ $0.001857/call; Base router has 22 nonzero tokens (9 revert invalid 1-byte `0xef` code). Haiku’s legacy fee bypass is own-swap saving (~20 bps); live CoW/USDC dust is $0.000042. Both NO-GO.
- **EX-97 InoVaults** — index mislabeled chain Avalanche; all live contracts are Cronos (chainId 25). Fresh pin confirms no pending prefix; archive re-run at block 112,984,658 yields 22.6303 USDC (profit 2.6303) vs dossier 2.7988; trigger gated by EOA signatures.
- **EX-98 Jackson Protocol** — dossier face value ~$121k is stale-oracle paper; live face $115,929.73 but `is_redeem_open=false` on all 9 distributors and no Coin payout → realizable **$0**.

### Wave 3 (selected; full dossier diffs in each `REPORT.md` §1 and `evidence/`)
- **EX-272 Gnosis DAO** — dossier's $128.69M spot mark is not realizable cash; live withdraw capacity is 1,950,575 GNO, but exit via Kyber/Uniswap is limited (~$92.7k max at 1.95M GNO; ~$4,476 net on the bond+gas all-in path with min capital ~$7,237) → GO `capital_gated`, not executable within $500.
- **EX-356 Cabal** — dossier's $1.43M max assumed an impossible stale cache state; live-achievable max $804,970 on $1.74M capital; L1 halted/sunset and no bridge funding → NO-GO. (Echoes the $1.4M headline.)
- **EX-391 OpenLedger** — dossier's $5.48M notional is unreachable: request digest binds msg.sender; all 4,616 recipients are EOAs/EIP-7702; no public permits; realizable $0.
- **EX-327 StarCrazy** — dossier had stale rewardPerBlock (2× high) and missed the live 8,476-child reentrancy path; corrected by live fork to $715.41 net.
- **EX-331 City** — dossier wrongly labelled the legacy rent path executable (requires 1,375 CITY_OLD vs 506 liquid); secondary new-City governance path is live with a 3-day challenge → GO `maturity_gated` at $112.98 net.
- **EX-338 Unlock Protocol** — $97.99 headline becomes $97.40 after live Curve exit + Relay bridge; 3.78M actual helper gas (not 12.3M); GO within budget.
- **EX-329 / EX-313 / EX-359 / EX-358** — fixed tutorial marks/book values or victim-funded PoCs were overstated: live realizable values $2.10 / $0 / $0.031 / $0 respectively.
- **EX-400 / EX-401 / EX-51** — same shared Keys contract bug: EX-400 is canonical GO (62d maturity, $5.11 net), EX-401 is a duplicate NO-GO, EX-51 prior NO-GO. EX-371 is the fork-proven GBCK sibling of EX-150 (VON target was ~$0.06 net).
- **EX-296 / EX-350** — duplicate target (TokenFi Diamond processPayment): both NO-GO; live funded approvals total only ~$0.007 and the $50 setup fee dominated.
- **EX-311 / EX-382** — duplicate WINREscrow targets: both NO-GO; proof-gated off-chain proof unavailable and Kyber exit haircut ~78%.
- **EX-307 Foundation / EX-306 CryptoBlades / EX-326 / EX-309 / EX-326 / EX-291** — stale state / inflation of current value / protocol limits corrected; see each REPORT §1.

### Wave 4 (selected; full dossier diffs in each `REPORT.md` §1 and `evidence/`)
- **EX-419 Zero1 Labs** — vault claims actively draining (Vault4 balance 6,764,574.96 → 6,751,785.11 DEAI; 12,789.86 DEAI claimed at block 26745952); full-budget 0.3115 ETH ($499.22 all-in) vests 273.93d to 2027-09-30 for **$71.30 net / $268.89 max** → GO `maturity_gated`.
- **EX-432 Warp** — dossier's 1-hour travel wait was actually 10 hours with 1 fuel part; corrected package buys 10 parts (0.001 DAI) for exact 3,600s. Optimized borrow 16.88 t7 and measured 12.182M gas at 280 gwei give **$6.35 all-in net / $6.70 max**, min capital $1.76 → GO `executable_within_budget`.
- **EX-430 UnusDao** — dossier wrongly said NO-GO: live `swapFee()=2` (0.2%, not 0.25%), 153→155 mint backlog, and Pancake pair2 improve split. Epoch-accruing stream reaches ≥$5 at N=3,186 mints (~151.84d → 2027-05-31): **$5.0005 net / $6.8886 max** → GO `maturity_gated`.
- **EX-428 Omicron** — dossier understated ~$4.56/cycle; stacking 3 LP max deposits + 2 MIM deposits yields 0.0057748686 ETH (~$9.25 gross) on 0.022284 ETH working capital; 31 modeled 5-day cycles give **$8.55 net / $53.97 max** after a competitor deposit moved the gate to 2027-01-04 → GO `maturity_gated`.
- **EX-434 Tokamak Network Staking** — dossier used an implied $0.2136 TON without checking exit; live TON is $0.1929–$0.1945 and there are **zero Ethereum DEX pools** (CEX-only exit). Sibling 0x3610 is 1 raw WTON below the 1000 WTON minimum; 10% commissions on 0x2B67/0x2c25. Sizing to $101.52 min capital gives **$28.68 net / $31.80 max** over 12.92d → GO `maturity_gated`.
- **EX-421 Empyrean DAO** — INDEX/assignment chain is wrong: actual deployment is **Aurora (1313161554)**, not Avalanche. Exact floor drain is 49,979,921 raw EMPYR → 69,978 raw USDC; on-Aurora net $0.02774, all-in ETH-treasury negative → NO-GO.
- **EX-422 Fortress** — full drain is 101,194 raw USDC.e (not 101,188); live 1.3e12 wei quote 0.12660 FUSD; 30-day claim lock; all-in ETH-treasury funding exceeds the $0.101 gross → NO-GO.
- **EX-427 O2 DAO** — dossier assumed an attacker already funded on Avalanche; fresh ETH→Avalanche bridge quote $0.436 exceeds the $0.515 gross; 5-day vesting blocks atomic flashloan; net $0.35 on-Avalanche only → NO-GO.
- **EX-425 Manifesto** — dossier WCANTO address is 39-hex (invalid); real contract is 40-hex `0x8265…07B`; AMM price impact raises cost to 1.073251 NOTE. Fork max $18.36 but Canto is halted and has no live bridge (LayerZero Canto ended 2026-07-31) → NO-GO ($0).
- **EX-426 MidasDAO** — dossier's $0.592 was the already-executed block 104,382,153 exploit (tx 0xd602…). Fresh observable exit liquidity is $0.0991, below $0.184–$0.223 gas; first `stake()` rebases residual to a pre-existing 1-wei sCROWN holder → NO-GO ($0).
- **EX-431 WagmiDAO** — dossier valued WONE at $0.1812; live is $0.00088–$0.00089 (~200× lower). Even the $0.692 1USDC gross is <$5 and Harmony is permanently halted → NO-GO ($0).
- **EX-423 Jade Protocol** — stale-price redeem hard cap $0.03198 gross; fresh fork net **$0.01955** after BSC gas; no BSC→ETH route at that size; non-target Jade bonds not re-derived → NO-GO.
- **EX-424 Kronos DAO** — dossier's 3,500 KRNO slice gave 15.28 KLAY; optimizing to 400 KLAY gives 16.73 KLAY (**$0.411**) but the sole exit pool holds only 33.16 KLAY ($0.81 cap) → NO-GO.
- **EX-433 SoarPLS** — tx count is 32 (30 withdrawals + 2 invests), not 31; whole pool is $0.17, net **$0.1155** at 2× basefee ($0.1335 at 1×) → NO-GO.
- **EX-435 xApp** — CrossFi mainnet halted at Tendermint height 10,748,935 (106 days); max USDC-realizable exit at pinned xSwap reserves is **$4.0303** (<$5); token0 symbol is XUSD, not lpUSD-minimal-proxy-8bd5 → NO-GO.
- **EX-429 Reverse** — $17.84 headline is 277.5× overstated: true 1USDC ≈ $0.003603 (WONE $0.000647). Historical fork net $0.0643; pair `0x4dab…` has no code; Harmony permanently halted → NO-GO ($0).
- **EX-417 World Mobile Token** — dossier's +$0.0775 omitted L1↔Base funding/repatriation; on-Base net $0.072888 but all-in ETH-treasury is **−$0.053812** → NO-GO.
- **EX-418 XANA** — all dossier codehashes are wrong (diamond/facet/pair/bridge); live `0x885c…` diamond; fresh net **−$0.487287** after gas/exit → NO-GO.
- **EX-420 ZNS Connect** — dossier's $3.80 cost used ZNS stale $2,155/ETH oracle; live Chainlink $1,614 makes cost $2.88. Exact-expiry bug is real but only 4 active names, no bids, floor sale nets ~$0.12/name → NO-GO ($0).

## 5. How to use

1. Read this summary and `GO/README.md`; open a GO folder and read `REPORT.md` §0/§1/§5/§6/§7/§8/§9 and `verdict.json`.
2. Run the package dry-run/preflight locally before any action; never broadcast from this repo or with committed keys.
3. Re-pin live state: blocks/timestamps in the packages are pinned at `state_checked_at`; any state drift invalidates expected numbers and triggers abort conditions in `broadcast/README.md`.
4. All work is preparation only: **no transactions were signed or broadcast, and no keys or secrets are stored.**
5. `INDEX.csv` has one machine-readable row per EX (verdict, bucket, category, economics, primary blocker, package path).
