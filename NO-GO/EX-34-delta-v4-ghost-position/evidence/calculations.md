# EX-34 calculations, live-state checks and difference table

## Pinned snapshot (all block timestamps 2026-12-22T00:26:00Z)
| Chain | RPC | Pinned block / hash | Notes |
|---|---|---|---|
| BSC (56) | `https://bsc-rpc.publicnode.com` | `140736546` / `0x81354f9cdda80f1e0375cc228f157bfe53729c6df4bcb137e56512bb7387e84a` | primary; archive state served |
| Base (8453) | `https://mainnet.base.org` | `73543926` / `0x66e54086e8cba1fe28771279f91fad803a8de63ca7e9fdcf8654c3fcf79bab22` | old paused; new fixed; fixed fork control run at latest Base block 73553324 (see fixed_control_base.log) |
| Arc (5042) | `https://rpc.mainnet.arc.io` | `37612011` / `0xb4fb4db924afaafaec264e6468e692cda1dc7b0d83dd05adc07ded41e393e061` | single manager |
| Robinhood (4663) | `https://rpc.mainnet.chain.robinhood.com` | latest-tag batch bracketed `143726710`–`143726720` (header block `143726715`, hash `0xed8e3a8fd3e39362ef53f9713e888dad13366be890ecaa2b09808355dc7badb7`, ts `0x6b29c72d`) | RPC does not serve historical state; fixed-block calls return `historical state ... is not available`; all 9 managers read in one batch at `latest` |
| Elysium (99901) | `https://rpc.elysium.kinetiq.xyz` | block header `29102616` / `0x4a31986e3624b0b73bc31f28951039d4ec6fd22f41c38d770413bc4c7e847ccd` | proxies at `latest`; impls 0x897a… / 0xdcf0… code hashes verified |

## Dossier vs live difference table
| Item | Dossier claim | Live observation | Difference |
|---|---|---|---|
| BSC V4 manager 0xc774…9430 | unpaused, 24,248 B, verified source | openPaused=false, feeBps=750, code 24,248 B SHA-256 `a8c19d20847bcb2cf19407c4636129ba0fd423d5012a98515909041073c5ba2f` | matches |
| Base old V4 0xc774…9430 | paused, same vulnerable code | openPaused=true, feeBps=750, code 24,248 B SHA-256 `8d5f4c13df88…` (hash differs from BSC because chain-specific immutables in runtime bytecode; same size/source) | hash not identical; paused confirmed |
| Base new V4 0x40415b…0199 | fixed | openPaused=false, code 24,434 B SHA-256 `3dc0981c8a15…`; fork callback test: openV4 succeeds with idsLength=1, ghost NFT minted to attacker but `ownerOfV4(ghost)=0x0` (no beneficiary), attacker close reverts | matches fix; fix is non-reverting exclusion for post-snapshot ghost IDs |
| Arc manager 0xc6F0…e62A | single manager unpaused; dossier address inventory says 11,254 B / hash `0cece2…` | live code 23,687 B SHA-256 `543d5d9c2a2652b0206879dc45495832fbc9e7510210597f1b0bb9bcbfe1437c` at block 37612011; openPaused=false, feeBps=750, USDC balance 15.565373 | **addresses/delta.json code_size/hash wrong for Arc** (11,254 B/`0cece2…` is the Robinhood legacy FarmFactory/helper hash); live and results/delta.json lineage size 23,687 confirmed; bug logic still pre-fix |
| Robinhood v1–v9 | 9 managers, pre-fix, unpaused | snapshot: all 9 have code, code hashes match dossier/addresses JSON (sizes 18,438–29,283), openPaused=false all, feeBps 100 except v8/v9 750; token balances: WETH total ~0.06098, USDG total ~231.10 | matches; historical block reads unavailable on public RPC (UNVERIFIED at fixed historical height; live latest batch used) |
| Elysium V4 proxy 0xb82F…40Da | fixed impl 0x897a…d053 | proxy openPaused=false; impl code 19,324 B SHA-256 `19728e5640d9…` matches dossier; V3 impl 0xdcf0… 19,253 B hash `be562e9642…` | matches |
| TVL | dossier approximate: RH ~$51k + ~$60k staking; BSC ~$1.1k; Arc ~$17; Elysium ~$41k; Base ~$42 | live DefiLlama: $88,106.62 excl staking ($50,324.19 RH + $36,703.67 Elysium + $1,020.01 BSC + $42.03 Base + $16.72 Arc) + $60,274.81 RH staking = $148,381.43 incl staking | Elysium lower, BSC slightly lower; all matches approximate |
| BSC manager native balances | 106.374 USDT + 0.021 USDC (from dossier result) | 106.374002882147308320 USDT + 0.021020961952742718 USDC | exact match |
| Live victim/ghost positions | none claimed | no live victim-funded ghost recorded; test reproduces only with synthetic victim at fork; manager TVL is legitimate custody positions/fees, not ghost-accessible | confirms victim gate |
| Profit now | dossier says victim supplies value; net USD 0 | $0 permissionless; 100% victim-funded, requiring victim action | no change |

## Economics / min capital
- PoC full-flow gas on BSC fork = 2,188,617 gas; broadcast-style ghost record setup trace = ~2.86M script gas (deployment + init + approvals + openV4) at 0.05 gwei = 0.000143 BNB × $440.88 = **$0.0631**; plus WBNB dust/working capital default 10,000,000,000,000 wei (0.00001 BNB = $0.0044) split between ghost mint and rung max 2,000,000,000,000 wei; callback token free. On-chain BSC min all-in ≈ **$0.064**. From ETH via LiFi/Cex, fixed fees/bridging add ~$0.03–$0.05 on a small transfer, so ~**$0.10–$0.15** all-in; verdict min_capital_usd set to **0.10** (round).
- LiFi ETH→BSC `0.01 ETH` ($14.8557) quote 00:39Z: Layerswap => $14.8134, LiFi fixed fee $0.0371, LayerSwap $0.007825, source gas $0.0194, duration ~21 s, loss ~$0.042 (0.28% + fixed). Smaller amounts pay same ~$0.037 fixed fee ⇒ dust bridging is expensive relative to $0.064 gas.
- LiFi BSC→ETH `0.01 BNB` ($4.4098) quote: RelayDepository => $4.3444, LiFi fixed $0.0110 + relayer gas $0.0046 + service $0.0292 = $0.0448, source gas $0.0029, duration ~5 s, loss ~$0.0654 (1.48%).
- Binance public network fees at 00:41Z: BNB BSC withdrawal fee 0.00001 BNB min 0.0001; ETH on Ethereum withdrawal fee 0.00015 ETH min 0.001 ETH; USDC BSC fee 0 min 5 USDC; USDC Ethereum fee 0.7 min 3 USDC; BABY Babylon fee 0.01 min 10 BABY.
- Maximum extractable **permissionlessly now = $0**. Theoretical victim-funded value = victim's added liquidity (unbounded by protocol; victim can lose 100% of what they add). Protocol TVL $148,381 incl staking is not reachable through M-01; manager token balances on BSC (106.37 USDT + 0.021 USDC) are not touchable by ghost closeV4Batch (only position principal/fees). No flashloan helps because the blocker is victim custody/approval, not capital.

## Fork evidence arithmetic
- Fresh BSC fork block 140736546: `test_Positive_CurrentBlock_GhostRecordAndTheft` PASS: openV4 ids length 4 (1 real + 3 ghost); attacker held ghost ownerOf while manager recorded `ownerOfV4(ghost)=attacker`; victim added 2e21 liquidity; victim plain transferFrom to manager; attacker close got `59106021787827350240` cb and same WBNB-as-ETH (~59.1060217878 each) — identical to dossier magnitude; trailing 3e12 dust rounding.
- Negative controls PASS: (a) `ghosts=0` => ids length 1, manager holds real id, attacker beneficiary only real; (b) ghost never moved to manager => `closeV4Batch` reverts; (c) non-beneficiary close reverts.
- Patched control PASS at Base latest block: Base old openPaused=true; Base new fixed openPaused=false; callback still mints ghost NFT to attacker (posm.ownerOf ghost = attacker) but returned ids length 1 and `ownerOfV4(ghost)=0x0`; attacker close reverts. Note: fix excludes post-`mintedThrough` ghosts instead of reverting openV4 (dossier said `NotCustodied`; live fixed manager still has the check but snapshot taken before `_disarmPermit2` means callback ghosts never enter recorded range).
- Fresh fork log sits at BSC block 140736546; Base fixed control fork ran at block 73553324 (logged); Base old paused and new fixed state code hash 3dc098… also confirmed at pinned block 73543926.

## Risk / worst-case loss
- Attacker worst-case loss (no victim): setup gas + dust ≈ **$0.064** on BSC (~$0.10–0.15 if funding from ETH), plus legal/reputational exposure if attempting social engineering. Attacker adding their own liquidity into a ghost position risks 100% of that self-added liquidity (not recommended).
- Victim worst-case loss: 100% of liquidity added to a ghost NFT that is transferred/approved to the manager, bounded by victim's own capital. Protocol-held TVL not drained.
- Decisive blocker: requires victim to accept the attacker's NFT, add liquidity, and move/approve it to the manager; no permissionless trigger or live victim at pinned blocks.
