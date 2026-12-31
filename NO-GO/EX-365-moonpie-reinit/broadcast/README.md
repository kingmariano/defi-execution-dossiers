# EX-365 — MoonPie permissionless `__initialize` takeover (Asset Chain, chain id 42420) — guarded broadcast package

**Verdict: NO-GO — category `no_go` — confidence HIGH.**
At fresh pin 2263857 (2026-12-30T04:22:53Z) the 44 exchange clones hold **6.831832530031055982 xRWA**: 2 V2 clones hold 0.001788630031055982 xRWA and 15 legacy clones hold 6.8300439 xRWA. All are extractable permissionlessly (V2 team allocation; legacy top-up to 1 whole token + fake-payment `buyTokens`). Realizable at the live Uniswap V3 xRWA/USDT pool price **$0.001478** (the oracle’s $0.012639 is 8.55× stale/overvalued) is **$0.0101 gross / $0.0101 net** on Asset Chain, far below the $5 floor. Net to the ETH treasury is **$0** after bridge/claim gas. This package is complete for audit/reproduction; do not broadcast for profit.

## What is live
- Asset Chain chain id 42420, pinned block **2263857** (`0x0000162c000018d2a681eca18043182d93354d3f78b7aa5d34fb74b26362e2a8`).
- `xRWA` `0x02afe9989D86a0357fbb238579FE035dc17BcAB0` (codehash `0xb1eacea0…2f36`, 18 decimals, isLockActive=false).
- V2 factory `0xac50ee7504C2609163C964dBE29933BefC54c056`, V2 exchange impl `0xcF31fe9Fd2FaB5Dc0cC20Fa8BD5f616038B0E5c3` (codehash `0xe4190ecf…0686`). Legacy factory `0x43264B907cE6A8214403F0a08Bb7Ee97ff7E0390`, legacy exchange impl `0x7e4064d6fC0961aa908C1f2EE9c605ab8ae26E40` (unverified; hash `0x1587b9c1…fec9`).
- 44 clones total (28 V2 + 16 legacy), no new `TokenDeployed` events after block 1748603 through pin. Active V2 clones: `0x752B…d08b` (1,682,685,485,759,220 raw xRWA), `0x9517…89fD` (105,944,545,296,762 raw). 15 legacy clones hold 0.05–0.9824262 xRWA each (`evidence/asset_chain_live_state.json`).
- V2 `__initialize` selector `0x388d5ca2` has no initialized guard; `teamAllocationPercentage=100`, `maxSupply=clone xRWA balance`, `token=xRWA`, fake payment token drains the full balance to `initialBuyer`.
- Legacy `__initialize` selector `0x4e1ed5b2` + `buyTokens` selector `0x3610724e`: each clone’s sub-1-token xRWA is unlocked by sending `1e18 - balance` xRWA first, then buying exactly 1 whole token with a fake payment token (quote selector `0xac762957`; per-clone payment thresholds verified in `evidence/legacy_topup_thresholds.log`).
- Live Uni V3 xRWA/USDT 3000 pool `0xD3133BC015E20DDbeF61205e8Cf1A577f966AB15`: xRWA balance 5,446,382.817089668232526079, USDT balance 7,569.227796751563962531, price **0.001478056 USDT/xRWA**. Oracle `0x67dFd90607711e98475e70f8B1B30A569d28D5Dc` `getLatestPrice` = 0.012639393948786844, updated 2026-09-30T20:00:02Z (stale).

## Exact commands
```sh
cd execution-campaign/reports/EX-365-moonpie-reinit/broadcast
export RPC_URL=<assetchain-mainnet-rpc-chain-42420>   # env only
./run.sh status
./run.sh --dry-run                                    # local fork simulation; PRIVATE_KEY MUST be unset
# NOT RECOMMENDED (NO-GO; double-gated, env only):
export PRIVATE_KEY=<signer-key-in-env>
export PRIVATE_RPC_URL=<private-assetchain-rpc-in-env>
export CONFIRM_BROADCAST=YES_I_UNDERSTAND
export ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_NET_0_01_USD
./run.sh --broadcast
```
`submit.sh` wraps `./run.sh --broadcast` with identical gates. All secrets read from env only.

## Requirements for broadcast mode
- Sender must hold ≥ **15,785,169,968,944,018 raw xRWA** (0.015785169968944018 xRWA; buys at live pool for ~$0.0000234 USDT) BEFORE running; the script drains V2 first (+0.001788630031055982 xRWA) reaching exactly the 0.0175738 xRWA needed for the first legacy top-up. Sender also needs ≥ **0.03 native RWA** for gas (~17M gas at ~1.025 gwei ≈ 0.0174 RWA; worth ~$0.00001).
- Dry-run self-funds the local fork actor with 0.02 xRWA from the xRWA/USDT pool and 1 RWA via cheatcodes; no key is read.
- Expected dry-run output: `SweepRun(actor=0x…bEEF, dryRun=true, v2Drained=1788630031055982, legacyDrained=6830043900000000000, totalGain=6831832530031055982, actorFinalXrwa=6851832530031055982)`, all 17 target clones xRWA balance 0. Real net after DEX exit ≈ **$0.01006 USD**.

## Abort / preflight conditions
- `run.sh status` aborts unless chain id 42420, xRWA codehash matches, V2 impl codehash matches, `V2_1.xRWA == 1682685485759220`, `V2_2.xRWA == 105944545296762`, oracle price matches 12639303948786844.
- Script aborts on any clone codehash/balance/oracle/quote change, insufficient actor xRWA (15,785,169,968,944,018 pre-balance or 17,573,800,000,000,000 after V2), insufficient native RWA (<0.03), or final gain ≠ 6,831,832,530,031,055,982.
- Explorer: https://scan.assetchain.org/address/0x02afe9989D86a0357fbb238579FE035dc17BcAB0 , https://scan.assetchain.org/address/0x752B21A8280c121f52089B92a5c026775722d08b , https://scan.assetchain.org/address/0xd3133bc015e20ddbef61205e8cf1a577f966ab15

## Private mempool / ordering
Asset Chain is a Fantom-Lachesis aBFT EVM L1; there is **no documented Flashbots/MEV-Blocker-style public private relay**. Mitigation: run each `__initialize`/`buyTokens` directly through your own node/validator RPC via `PRIVATE_RPC_URL` (or the official RPC), keep per-clone calls short and ordered, and pre-buy top-up xRWA before the run. The path is permissionless: a copycat can call `__initialize` first, but the total prize is $0.01; loss is limited to gas (~$0.00001) and at most the top-up transferred to an un-initialized clone (~$0.0014). Submission command is the guarded `./run.sh --broadcast` above; no public-mempool privacy guarantee exists.

## Cross-chain funding / repatriation (ETH treasury)
- **ETH → Asset Chain:** Asset Chain Native Bridge (`https://bridge.assetchain.org`). Ethereum-source `BridgeAssistMintUpgradeable` contracts: USDC `0x85FCf4D25895Eeb5306643777F1205331415F51a` (token `0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48`), USDT `0x26fa2991f15473B3502D767b49e5805753b8F7F8` (`0xdAC17F958D2ee523a2206206994597C13D831ec7`), WETH `0x1B2322a56f43DBDcB19fcd97527EeB734EEeD119` (`0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2`). Destination Asset Chain assists: USDC `0xA6c8B33edD4894E42d0C5585fEC52aAC6FF9147d`, USDT `0x196434734f09DFE6D479b5a248a45cfbe516382a`, WETH `0x32cA10Bb1af2535937b8D84aAA6DBfe95dc15A5d`. Live: feeSend=0, feeFulfill=0, paused=false, limitPerSend USDC 1e12 raw (1,000,000 USDC at 6 dec), USDT/WETH 1e24 raw, exchangeRate evm.42420=1, 3-relayer consensus. Fallback: MoonPieV2 bridge proxy `0x3ef2Dfe905502b82b1f47bCF5D4B13C0Fc7CE10f` (MoonPieV2 impl `0x13cC0012863C34f7ba7ff4da6Ad79bdA65B70276`), other bridges, or CEX. Source Ethereum gas (~$0.3–$2) plus relayer/claim exceeds the $0.01 profit.
- **Gas-token acquisition:** bridge USDC/USDT/WETH from Ethereum, then swap on `swap.assetchain.org` to native **RWA** (coin price ~$0.00054857; 1.025 gwei). Or buy native RWA directly on a CEX/other bridge.
- **Asset Chain → ETH:** swap xRWA→USDT on Uni V3 pool `0xD313…AB15` (0.3%), then `BridgeAssist` USDT on Asset Chain `0x196434…382a` `send(amount,"evm.1")` → relayer signatures (3-of-3) → `fulfill` on Ethereum USDT assist `0x26fa…F7F8`; contract fees 0 but Ethereum fulfillment/claim gas is several cents to dollars > $0.01 profit. Alternative route: bridge xRWA 1:1 to Arbitrum via `0x14d65D3E8491E51742a237Ce84993897bBA13131` → Arbitrum assist `0x5116990d844bda038DBD037D943FcB7481b5Fee7`, sell RWA/WETH on Uni V3 `0x066b28f0c160935cf285f75ed600967bf8417035` at ~$0.001409/RWA (~$0.0096 net before Arbitrum gas; not better). Fallback MoonPie bridge or CEX. Live reads in `evidence/bridge_route_live_reads.json`.
- **Net repatriated to ETH:** **$0** (bridge/claim gas > $0.01 gross). Keep any test proceeds on Asset Chain.

## Rollback / partial-failure plan
Each external call in broadcast mode is its own tx. If a legacy top-up transfer lands but the following `__initialize`/`buyTokens` fails, re-run only that clone manually (or complete the top-up to 1e18 and call `__initialize` then `buyTokens` with the listed threshold); do not rerun the full script while clone balances differ from the pinned table — preflight will abort. Worst-case loss is gas (~$0.00001) plus at most the stranded top-up (~$0.0014) if abandoned. V2 `__initialize` calls are each one tx and revert cleanly on failure. Exit any extracted xRWA by swapping via the pool/`swap.assetchain.org`; you may lose at most DEX fee/slippage on $0.01. **Do not bridge funds from ETH to attempt this NO-GO.**
