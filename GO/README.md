# GO findings — 94

These findings survived the campaign (94 GO total: 14 Wave 1 + 28 Wave 2 + 47 Wave 3 + 5 Wave 4). Every GO requires local preflight and re-validation of live state before any action; no GO is a guarantee.

## 01 — executable now, within $500 (50)

Folders are under `01-executable-now-within-500usd/`.

| EX | Protocol | Chain | Net now | Max | Min cap | Maturity | Caveat |
|---|---|---|---:|---:|---:|---:|---|
| EX-327 | StarCrazy | IoTeX EVM (chainId 4689) | $715.41 | $715.41 | $71.35 | 0 d | StarCrazy AlianaMint reentrancy: 8,476 child cycles -> 482,852 GFT; Mimo sale; not loopable; no lock |
| EX-88 | Roketo | NEAR | $388.00 | $388.00 | $61.98 | 0 d | 13 optimized passes (DAI 3, REF 2, PARAS 4, DBIO 4) on NEAR; exact WASM PoC; Ref/1Click exit; $388.00 net |
| EX-55 | Universe Finance (legacy v1 UNIVERSE-LP vaults) | Ethereum mainnet (chain ID 1) | $352.24 | $918.63 | $489.82 | 0 d | Two legacy Universe v1 vaults hidden tokensOwed; 0.33 WETH all-in $489.82; EOA-only Flashbots bundle |
| EX-118 | CALC | osmosis | $276.93 | $276.93 | $0.30 | 0 d | Osmosis genuine exchange code 884 TWAP path (code upload permissioned); 49-msg sim; net $276.93 |
| EX-150 | Poolz Network | BSC | $258.73 | $274.55 | $0.80 | 0 d | Poolz Network RTF vault via Kyber limit-order exit 260.15 USDT + GBCK sibling est. $15.82; net $258.73 |
| EX-141 | Silo Protocol | Algorand (mainnet-v1.0) | $145.10 | $145.10 | $0.13 | 0 d | GO caveat: victim local state is first-come race on Algorand gossip (no private mempool); copycat can take individual pair(s) before our group lands; loss bounded to that unclaime… |
| EX-268 | NanoPort Aggregator | Base/Arbitrum | $104.83 | $104.83 | $1.01 | 0 d | NanoPort aggregator unauthenticated executor: Base+Arbitrum residual drain; $104.83 net; one-shot |
| EX-338 | Unlock Protocol — PublicLock V14/V15 empty purchase() gas-refund drain | Gnosis (chain id 100) | $97.40 | $97.40 | $0.78 | 0 d | Unlock Protocol PublicLock V14/V15 empty purchase() gas-refund drain on Gnosis; $97.40 net; min $0.78 |
| EX-140 | Balus | TON (ton-mainnet) | $86.52 | $86.53 | $0.81 | 0 d | GO caveat: front-run race after Create content 225 lands; no TON private mempool; worst-case loss bounded to ~0.12 TON Create + gas (~$0.09-0.17) and script sends Buy/Sell immedia… |
| EX-209 | ApStation | HyperEVM | $68.05 | $68.13 | $1.58 | 0 d | ApStation HyperEVM whype sweep fee bypass; net $68.05; max $68.13 |
| EX-38 | BasketDAO (BDIBurner) | Ethereum mainnet (chain id 1) | $59.85 | $59.85 | $0.39 | 0 d | BasketDAO BDIBurner arbitrary call; live ETH exit; 0.39 capital; 0d |
| EX-280 | EMIT — EmitZap | PulseChain | $54.25 | $54.79 | $27.76 | 0 d | EMIT EmitZap 32-token sweep: 11,044,245 WPLS -> $54.25 net; one-shot; min $27.76 all-in |
| EX-332 | Exa Card (legacy ExaPlugin v0.0.2) | Optimism | $50.23 | $50.23 | $0.49 | 0 d | Exa Card legacy ExaPlugin v0.0.2 hook() allowance drain on Optimism: 3 plugins, 40 eligible rows; $50.23 net |
| EX-256 | SuiDollar Basis | Sui | $49.67 | $49.67 | $5.00 | 0 d | SuiDollar Basis public getter/PTB claim: 84,694,332,195 vSUI raw; $49.67 net; one-time gas-only |
| EX-385 | Bepro Network | Moonbeam | $48.73 | $48.73 | $93.71 | 0 d | Bepro Network Moonbeam cancel-update drain + Meter Bridge exit; $48.73 net; min $93.71 |
| EX-321 | PandaLand | smartBCH | $46.62 | $46.62 | $1.50 | 0 d | PandaLand smartBCH forged withdraw/authmint; BenSwap WBCH/bbUSDT exit; $46.62 net; min $1.50 |
| EX-04 | Mezo Earn — legacy veBTC (vote-escrow) + MezoForwarder | Mezo mainnet (chain id 31612) | $41.33 | $41.33 | $4.56 | 0 d | Mezo legacy veBTC; exact-bytecode AVM proof; 0d; $4.56 capital |
| EX-224 | Ooga Booga | Berachain | $40.51 | $41.08 | $2.82 | 0 d | Ooga Booga OBExecutor executePath 20-byte path sweep; rswETH→Ethereum LayerZero exit; $40.51 net |
| EX-193 | Zebec Network (legacy AJnd bridge + zbcK vault) | Solana / BSC | $34.53 | $34.53 | $5.61 | 0 d | Zebec legacy Solana+BSC bridge VAA drain; 3-tx proof split; net $34.53; old ZBC $0 |
| EX-236 | SuperBoring | Base | $23.51 | $23.51 | $0.51 | 0 d | SuperBoring stranded outToken sweep on Base; $23.51 net; one-shot |
| EX-395 | DeNet File Token | Polygon | $23.23 | $24.00 | $1.64 | 0 d | DeNet File Token inflation fake-proof; DE/USDT V4 exit; $23.23 net; one-shot |
| EX-135 | GroveCoin (GRVSFeeHandler) | BSC / Ethereum | $21.89 | $21.89 | $1.64 | 0 d | GroveCoin GRVS uninitialized fee handlers on BSC + Ethereum; both fork-proven; net $21.89 incl. Relay bridge |
| EX-301 | Tetu Pawnshop | Polygon (chain id 137) | $21.30 | $21.30 | $0.32 | 0 d | Live-verified; see REPORT.md §0/§9 for abort conditions. |
| EX-90 | Silent Protocol | Ethereum | $19.17 | $593.18 | $1.07 | 7 d | 20-stake 7-day cycle; 65 loops; existing pending not attacker-claimable; max $593.18 at pool cap |
| EX-265 | Mach | Arbitrum/Optimism/Base/Polygon (+Avalanche/Celo) | $18.51 | $18.51 | $13.62 | 0 d | Live-verified; see REPORT.md §0/§9 for abort conditions. |
| EX-186 | Colors | Sonic (chain id 146) | $15.62 | $15.89 | $156.90 | 0 d | No blocking issue for GO; boundary wait <=8h and capital $156.90<$500. |
| EX-262 | Kwenta (deprecated Smart Margin v3 Engine implementation) | Base (chain id 8453) | $15.35 | $15.35 | $0.52 | 0 d | Live-verified; see REPORT.md §0/§9 for abort conditions. |
| EX-371 | Poolz Vesting | BSC | $14.36 | $15.20 | $0.84 | 0 d | Live-verified; see REPORT.md §0/§9 for abort conditions. |
| EX-95 | Ethereum Classic Stable Dollar (Djed legacy zero-supply RC deployments) | Ethereum Classic (chain id 61) | $14.24 | $14.24 | $0.17 | 0 d | Ethereum Classic legacy zero-supply RC drain; live fork + ETH exit; min capital $0.17 |
| EX-139 | BCraft | Base | $14.00 | $14.25 | $2.62 | 0 d | BCraft 4-clan burst [15,16,13,11] on Base; exact preimage formula; net $14.00, max $14.25 |
| EX-299 | Bright Union | Ethereum | $13.51 | $13.51 | $0.64 | 0 d | Live-verified; see REPORT.md §0/§9 for abort conditions. |
| EX-279 | Primus | Base | $12.34 | $12.34 | $1.54 | 0 d | Live-verified; see REPORT.md §0/§9 for abort conditions. |
| EX-175 | MAYZ Protocol (MAYZ Trustless OTC sibling) | Cardano mainnet | $12.07 | $12.12 | $0.78 | 0 d | MAYZ Cardano trustless OTC admin bypass; unsigned tx built; net $12.07 after 0.591 ADA fee |
| EX-53 | Clip Finance — PCLBase 0x7811 (Pancake USDC/USDT) | Linea mainnet (chain id 59144) | $11.34 | $11.34 | $492.77 | 0 d | Clip PCLBase 0x7811 Linea; Aave flashloan raises gross; $492.77 capital and 0.1 gwei gas; tight gas sensitivity |
| EX-375 | RobinFlow (FlowPad synthetic factory) | Robinhood Chain | $11.10 | $11.10 | $0.40 | 0 d | Live-verified; see REPORT.md §0/§9 for abort conditions. |
| EX-372 | Prynt | Robinhood Chain (chain id 4663) | $10.93 | $10.93 | $0.83 | 0 d | Live-verified; see REPORT.md §0/§9 for abort conditions. |
| EX-330 | b402 Solana shielded pool + Kamino per-user adapter | Solana | $10.68 | $11.15 | $1.60 | 0 d | NOT a blocker to GO: full end-to-end proof/tx bundle not executed on local validator; requires local Groth16 proofs from public repo mmchougule/b402-solana commit b29f3f6 zkeys (a… |
| EX-22 | Goose Finance | BSC | $7.99 | $7.99 | $0.77 | 0 d | Goose Finance BSC V1 share accounting; $7.99 net; no immediate loop |
| EX-146 | Arena of Faith (FASP v2 share-profit inflation) | Metis | $7.97 | $8.25 | $8.35 | 0 d | Arena of Faith FASP v2 share-profit inflation on Metis; optimized A=4.83749 METIS; net $7.97 |
| EX-155 | Compx Streaming | Algorand | $7.80 | $7.80 | $0.60 | 0 d | Compx Streaming 221 apps (incl. 91 new siblings) atomic updateApplication drain; net $7.80 |
| EX-323 | Pizza City | Base | $7.76 | $7.76 | $0.05 | 0 d | Live-verified; see REPORT.md §0/§9 for abort conditions. |
| EX-366 | OnOne (legacy Base LaunchLane DividendVault) | Base (chain id 8453) | $7.74 | $7.74 | $0.09 | 0 d | Live-verified; see REPORT.md §0/§9 for abort conditions. |
| EX-69 | Chainchat | Base | $7.18 | $7.25 | $5.26 | 0 d | Chainchat old ChannelShares Base; optimized cycles 4,3,2,2; $7.18 net after Base gas + Relay bridge |
| EX-44 | Antseed | Base | $7.10 | $7.10 | $10.53 | 0 d | Antseed Base position init drain; 51 loop pot; $7.10 net |
| EX-308 | GhostMarket | Neo N3 | $6.52 | $6.52 | $5.02 | 0 d | Non-blocking externality: CEX off-ramp depends on Binance/OKX KYC and availability; fee values from public trackers (live authenticated quote UNVERIFIED); net stays >=$5 unless fi… |
| EX-432 | Warp | Polygon | $6.35 | $6.70 | $1.76 | 0.0417 d | Warp Earth Test7 t7 stale excess rebase: 10 fuel parts → exact 1h travel; Polygon; $6.35 all-in, min $1.76 |
| EX-161 | Fixes Launchpad | Flow | $6.34 | $6.34 | $7.53 | 0 d | Fixes Launchpad 15 active pools reentrant sell; 15 loops; net $6.34 |
| EX-169 | Factor V1 (VaultGenesis) | Arbitrum One (chain id 42161) | $5.53 | $5.53 | $0.79 | 0 d | Factor V1 VaultGenesis 3 atomic rounds on Arbitrum; live-calibrated caps; net $5.53 |
| EX-130 | Ithil | Arbitrum One | $5.27 | $5.27 | $52.99 | 0 d | Ithil fake-collateral on Arbitrum via Aave V3 USDT flashloan (5 bps); all-in net $5.27; thin margin |
| EX-156 | Bagel Finance V2 | TON | $5.13 | $5.18 | $0.52 | 0 d | GO caveat: expected net $5.13 is razor-thin (1% bridge-min case $5.07; max $5.18); >2% adverse price/slippage or extra fee drops below $5 |

## 02 — gated capital / maturity / conditional (44)

Folders are under `02-gated-capital-or-maturity/` split into `capital-gated/` (2), `maturity-gated/` (35), and `triggerable-conditional/` (7).

| EX | Protocol | Chain | Category | Net now | Max | Min cap | Maturity (d) | Notes |
|---|---|---|---|---:|---:|---:|---:|---|
| EX-02 | Reti Pooling | Algorand | `maturity_gated` | $6.82 | $7.66 | $241.76 | 12.08 | Reti Pooling Algorand; 3 empty-pool residual rewards; 12.08d maturity; CEX fee-tier sensitivity (MEDIUM) |
| EX-10 | The Idols — IdolMain self-transfer reward double-claim | Ethereum | `triggerable_conditional` | $167.72 | $215.29 | $269.87 | 0.51 | Daily Lido oracle report expected ~12h; same-block MEV race H; constructor helper buys NFT + claims; current state unarmed (MEDIUM) |
| EX-25 | Atrium (Diffusion staking basket) | Cardano mainnet | `capital_gated` | $5.00 | $50.46 | $22,039.27 | 3.89 | Atrium Diffusion Cardano; capital-gated $22,039 min; $5.00/epoch after fees; admin epoch workflow + FX drag (MEDIUM) |
| EX-26 | Alpha Arcade (Oracle-Lite prediction market) | Algorand mainnet | `maturity_gated` | $505.91 | $9,167.96 | $322.05 | 1 | Algorand Oracle-Lite early resolution; 24h dispute window -> 2026-12-23; target resolution 2027-01-01; dispute loss $40.79 |
| EX-36 | Indexed Finance UnboundTokenSeller (DEGEN pool) | Ethereum mainnet (chain id 1) | `triggerable_conditional` | $30.24 | $124.13 | $169.29 | 0.0139 | Indexed UnboundTokenSeller dual-venue TWAP pump; 20-min permissionless window; $462 capital; $30.24 net |
| EX-59 | Nsure (Nsure Network) — CapitalConverter nETH / CapitalStake | Ethereum mainnet (chain ID 1) | `maturity_gated` | $11.91 | $64.92 | $0.09 | 365 | Nsure nETH share inflation; 17 wei setup; 365d maturity 2027-12-22; $11.91 net at 1y; owner/price risk |
| EX-60 | GlazeCorp Launchpad (current V2 Auction family) | Robinhood Chain (chain ID 4663) | `maturity_gated` | $652.17 | $3,547.28 | $1.49 | 1.51 | 18 live zero-price auction windows; next-zero sweep $652; active preemption bots observed 12/12 (MEDIUM) |
| EX-99 | Oddz | Avalanche | `maturity_gated` | $11.48 | $11.53 | $499.94 | 13.16 | 14-day premium lockup → 2027-01-07T00:00Z; ~33.4M gas; LP-manager insolvency risk; min cap $499.94 |
| EX-101 | BNBMiner Finance | BSC (chain id 56) | `maturity_gated` | $43.10 | $401.19 | $151.31 | 60 | Maturity/time gate (why maturity_gated, not executable now): each sellEggs requires block.timestamp-lastHatch >= 2,592,000 s (30 days); first profitable exit after 2 cycles = 60 d… |
| EX-120 | Rivera Money (RiveraAutoCompoundingVaultV2Public / RiveraConcNoStaking) | Telos EVM (chain id 40) | `maturity_gated` | $66.33 | $67.00 | $426.67 | 10 | 10-day TelosEscrow lock: STLOS redemption locks 42,221.076277540226192262 TLOS until T0+864,000s (2027-01-03T20:02:14Z from pinned state); cannot shorten/bypass economically (STLO… |
| EX-122 | Suterusu (Suter Shield V2) | BNB Smart Chain (BSC, chain id 56) | `triggerable_conditional` | $24.94 | $24.94 | $38.34 | 0.0003 | Suterusu V2 nonce replay across epoch boundaries (~22s / two blocks); triggerable conditional; net $24.94 |
| EX-143 | ZLP | Base | `triggerable_conditional` | $15.16 | $15.67 | $498.19 | 0.46 | Requires ~10.5-11h unlock+vest (not atomic; under 24h so not maturity_gated) |
| EX-165 | Quantum Unit | BNB Smart Chain (56) | `maturity_gated` | $21.96 | $21.96 | $7.67 | 186.4 | 186.4d maturity to 2027-06-29T05:32:19Z; BSC self-referral compounding; confidence MEDIUM. |
| EX-179 | Multi-Chain Miner | BSC (+ Polygon secondary) | `maturity_gated` | $26.45 | $26.45 | $10.48 | 197.81 | Maturity/time gate: 65 three-day compound() calls (195d) + 242,786s final wait = 197.810023d; maturity 2027-07-10T17:18:36Z from BSC pin 2026-12-24T21:52:10Z. Daily-compound short… |
| EX-183 | ApplePie | BNB Smart Chain (56) | `maturity_gated` | $6.47 | $7.45 | $7.76 | 90 | 90-day wall-clock maturity: PIES_TO_OVEN_1MINERS=86400s accrual cap, no permissionless shortcut; atomic flashloan impossible (same-block deposit loses 77.65% and sellPies reverts… |
| EX-203 | GoldMiner | Sonic | `maturity_gated` | $8.17 | $8.23 | $0.37 | 15 | Maturity gate: 14 daily hatch compounding cycles + sell phase; full extraction matures 2027-01-08T20:01:33Z (15 days) from pin 2026-12-24T20:01:33Z; cannot be accelerated on-chain… |
| EX-228 | Plexus | Arbitrum + Polygon (BSC stranded) | `maturity_gated` | $8.90 | $8.90 | $6.80 | 6.45 | Dossier cBridge path is dead live: cBridge minSend[USDT]=max_uint256/maxSend[USDT]=1 on BSC/Arbitrum/Polygon and token transfer_disabled; replaced by live HopFacet fallback path. |
| EX-244 | Vooi | Ethereum | `maturity_gated` | $6.33 | $18.01 | $305.51 | 117 | Maturity-gated: reward accrues linearly at 20% APR; withdraw sets 7-day cooldown (604800s); no shortcut (VS non-transferable, cancelWithdraw only removes request). Earliest net >=… |
| EX-249 | Arable Protocol | Avalanche C-Chain (43114) | `maturity_gated` | $8.68 | $8.88 | $448.02 | 14 | Maturity gate: both pool0 and pool2 LP principals locked 14 days (TokenLocker lockupDuration=1,209,600s, no admin early release); maturity 2027-01-13T05:40:48Z from state pin 2026… |
| EX-272 | Gnosis DAO (legacy Safe RealityModuleERC20 -> Disbursement vesting) | Ethereum mainnet | `capital_gated` | $4,476.13 | $92,679.83 | $7,237.14 | 4 | Gnosis DAO RealityModule: 1.95M GNO withdraw; liquid exit via Kyber; min bond+gas $7,237; capital_gated; maturity ~4d |
| EX-274 | Axia Protocol (LonePool unfunded SPT dividend drain) | Polygon | `triggerable_conditional` | $13.51 | $13.52 | $18.97 | 0.9093 | Timing gate at pin: nextDayTime=1,798,673,098 (2026-12-30T23:24:58Z, 21h49m22s = 0.9093 day after pin 99926000); MIN_DIVIDENDS_DUR=64800s; stake now matures by emission; category… |
| EX-283 | JVault | TON | `maturity_gated` | $43.59 | $70.37 | $17.83 | 50.98 | JVault TON self-referral 51 daily epochs: $43.59 net at 50.98d; stream yield (bug-incremental ~$2.90); operator co-sign |
| EX-284 | Marlin Protocol | Arbitrum One (42161) | `maturity_gated` | $10.19 | $328.70 | $137.42 | 9 | Mandatory 45,818-L1-block (~6.36d, typical ~7d) canonical L2->L1 bridge delay for POND exit; no economical fast route (Relay/Across fail; Arbitrum UniV3 depth ~$2.28; UniV4 fees 7… |
| EX-297 | Verified Credits | Kava | `maturity_gated` | $10.47 | $10.55 | $50.40 | 31 | 31-day maturity gate: seed(2,0) at T0 sets nextHarvestUntil=T0+2,678,400s; harvest only at block.timestamp >= readyAt; earliest 2027-01-30T04:00:00Z for T0=2026-12-30T04:00:00Z; n… |
| EX-298 | Weld Finance | Kava | `maturity_gated` | $6.54 | $7.49 | $0.54 | 31 | Live-verified; see REPORT.md §0/§9 for abort conditions. |
| EX-309 | GODL Protocol | Solana | `maturity_gated` | $12.55 | $141.08 | $100.61 | 90 | Maturity/time gate: 90-day reward accrual to reach >=$5 net after DEX roundtrip, bridges and gas; maturity 2027-03-30T01:51:56Z from pin 2026-12-30T01:51:58Z (earliest ~63d at C~2… |
| EX-310 | Jade | Solana | `maturity_gated` | $5.01 | $60.48 | $0.79 | 249 | Maturity-gated: on-chain 86,400s cooldown per stake (ELF r4+=0x15180 / ORE ONE_DAY guard); first >=$5 cumulative net after bridge at cycle 250 (249.0 days) -> 2027-09-05T02:24:00Z… |
| EX-316 | MineBean | Base | `triggerable_conditional` | $26.05 | $26.28 | $492.31 | 0.21 | MineBean JIT staking yield / TWAP snapshot weakness; buyback trigger ~5h; $26.05 net |
| EX-331 | City (Obyte DAG autonomous agents; legacy City AA + new-City governance takeover) | Obyte DAG | `maturity_gated` | $112.98 | $116.54 | $21.89 | 3 | City Obyte governance takeover: new-City 3d challenge; 512 plots -> $113 net; 8 doubling rounds; capital $21.89 |
| EX-340 | Delphi | Gensyn | `maturity_gated` | $33.47 | $33.47 | $86.88 | 46.5 | Delphi/Gensyn LMSR settlement sweep; 121 shares optimized; 46.5d → 2027-02-14; $33.47 net |
| EX-344 | EclipseFi | Neutron | `maturity_gated` | $13.90 | $302.03 | $5.75 | 1 | Live-verified; see REPORT.md §0/§9 for abort conditions. |
| EX-362 | LoTerra | Terra Classic | `maturity_gated` | $5.74 | $5.74 | $10.18 | 6.21 | Maturity-gated: poll end_height = proposal block + 90,000 blocks; measured 5.96295 s/block -> 536,670 s = 6.2115 days. At fresh pin 31942428 expected poll expiry ~2027-01-05T09:25… |
| EX-370 | Pools | Robinhood Chain | `triggerable_conditional` | $5.50 | $39.05 | $47.20 | 0.191 | Live-verified; see REPORT.md §0/§9 for abort conditions. |
| EX-374 | Reppo | Base | `maturity_gated` | $5.01 | $149.60 | $0.40 | 26.33 | Live-verified; see REPORT.md §0/§9 for abort conditions. |
| EX-379 | Streme | Base | `maturity_gated` | $43.55 | $44.73 | $20.80 | 20 | Streme Base stakeAndDelegate self-call; 900 unit acquisitions; 20d harvest → $43.55 net |
| EX-387 | Blitz Labs (BlitzMiner) | BSC (chain id 56) | `maturity_gated` | $6.33 | $41.89 | $6.43 | 27 | Maturity/time gate: getQubicSinceLastCompound caps at 86,400s and dailyCompoundBonus threshold live=2 with COMPOUND_STEP 43,200s; earliest cumulative net >=$5 is day 25 (2027-01-2… |
| EX-390 | Arbius | Arbitrum | `maturity_gated` | $36.33 | $36.33 | $84.99 | 3.07 | Arbius emission farm 1,700-task batch; $36.33 net; 3.07d maturity; thin AIUS exit |
| EX-400 | Fan App Perps (shared fan.fun Keys contract) | HyperEVM / Hyperliquid L1 (chain id 999) | `maturity_gated` | $5.11 | $109.61 | $10.11 | 62 | Maturity gate: earliest >=$5 after gas + Relay funding + ETH exit at day 62 = 2027-03-02T04:56:19Z (on-chain $5.3935, after-bridge $5.1110; recommended buffer day 65 = 2027-03-05T… |
| EX-405 | AltLayer | Ethereum | `maturity_gated` | $21.72 | $49.42 | $61.88 | 111 | AltLayer 90-day daily JIT rewards: $21.72 net; 111d → 2027-04-20; min $61.88 |
| EX-410 | Revoluzion | BSC | `maturity_gated` | $12.34 | $12.34 | $7.63 | 1 | Maturity gate: 86,400s lottery duration after permissionless kickoff; earliest maturity 2026-12-31T05:40:01Z for T0=2026-12-30T05:40:00Z; cannot be shortened |
| EX-419 | Zero1 Labs (DEAI DailyVesting staking vaults) | Ethereum | `maturity_gated` | $71.30 | $268.89 | $499.22 | 273.93 | Zero1 Labs DEAI DailyVesting v3: 0.3115 ETH (~$499.22 all-in); 273.93d linear vest → 2027-09-30; loopable, claims actively draining vault |
| EX-428 | Omicron | Arbitrum | `maturity_gated` | $8.55 | $53.97 | $37.52 | 9.88 | Omicron depeg bond: 31 modeled 5-day cycles; first maturity 2027-01-09; gate reset 2027-01-04; min capital $37.52 |
| EX-430 | UnusDao | BSC | `maturity_gated` | $5.00 | $6.89 | $1.90 | 151.84 | UnusDao treasury mint/rebase backlog: epoch-accruing, 155 mints at pin; first all-in ≥$5 at N=3,186 (~151.84d → 2027-05-31) |
| EX-434 | Tokamak Network Staking | Ethereum | `maturity_gated` | $28.68 | $31.80 | $101.52 | 12.92 | Tokamak staking JIT seigniorage: 12.92d → 2027-01-12; CEX-only TON exit (zero Ethereum DEX pools); min $101.52 |

## What to read first in each GO folder

1. `REPORT.md` §0 TL;DR — one-number answer and exact gate/caveat.
2. `REPORT.md` §1 — live-state verification and difference from dossier.
3. `REPORT.md` §4–§8 — flashloanability proof, minimum capital, max profit/siblings, cross-chain routes, timing, risk.
4. `REPORT.md` §9 and `broadcast/README.md` — guarded execution package and abort conditions.
5. `verdict.json` — exact machine-readable verdict and blockers/caveats.
