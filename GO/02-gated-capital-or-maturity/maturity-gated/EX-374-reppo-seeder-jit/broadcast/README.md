# EX-374 Reppo 1-wei external seeder capture — broadcast package (GO, maturity_gated)

**Verdict: GO (`maturity_gated`)** at Base block **77,089,636** (timestamp 1798608302 = 2026-12-30T05:25:02Z), chain id **8453**.
`PodManagerV2.seedREPPOEmissionsExternal(subnetId,amount)` is permissionless for any non-owner and accepts **1 wei REPPO** with no minimum; the caller becomes the sole external seeder for the current epoch, and after rollover `SubnetManager.claimReppoEarnings` / `claimPrimaryTokenEarnings` pays the seeder `seederFeeShare%` (50% on all targeted subnets) of epoch earnings. **Epoch 201 ends at 2026-12-30T13:26:01Z** (28,859s after pin). Seeding 5 subnets now yields +175.5 REPPO, +780 EXY, +1,950 LBM at rollover -> **3.187529 USDC** on fork after exits (~$3.45 including released Base ETH); **single-epoch net after funding/gas/bridge is only ~$2.89 (<$5)**. Repeating the permissionless epoch stream at the conservative last-49-epoch gross rate ($0.1748/epoch after filtering prior external seeders) crosses **$5 expected net at epoch 214 claim = 2027-01-25T13:26:01Z (26.33 days)** (expected **$5.01**; earliest conditional crossing epoch 202 = 2027-01-01T13:26:01Z). Min capital ~**$0.40**. Read `REPORT.md` before broadcasting.

## Addresses (Base chain 8453; explorer https://basescan.org)
| Role | Address |
|---|---|
| `SubnetManager` proxy / impl | `0x2629A8083065938B533b117704935D727270eE7A` / `0xeAd1A577B02829b7F634aD7eE30Fbbc2CDF7e478` |
| `PodManagerV2` proxy / impl | `0x5C563f853eb4db33005A5C1aD9290e8560254A80` / `0x474d4f03dac62C9444610ba0a2325bFb4cA57D9A` |
| `VeReppo` proxy / impl | `0x0EFBE19Cb7B07D934D01990a8989E9CaA98b9009` / `0x0Ace0E652aDD81C8907E4AE8Fd07aDbDec1bF988` |
| REPPO token (EIP-1167 clone) / impl | `0xFf8104251E7761163faC3211eF5583FB3F8583d6` / `0x7BaB5D2e3EbdE7293888B3f4c022aAAAD88Ae2db` |
| Primary tokens | EXY `0xA35Cd1e7e0411986FDfb1E4E0f76741DaF66b075`; LBM `0x15B15FA54b629C634958E8BD639b2fc8af654974`; RELY `0xfc28f881426a2931ec01b7392fe7bd87de220222` |
| Targeting subnets (enabled, epoch-201 earnings) | 13, 17, 18 (REPPO) and 21, 22 (EXY/LBM) |
| Exit pools | REPPO/USDC V3 fee 3000 `0xdf7470b0Fc66F216aD687416958C115e72AaD1fb`; EXY/WETH Aerodrome `0xd5310f07c773e6cfb6a332dc126f983e65cd5bcd`; LBM/USDC UniV2 `0x674814cfc81f9415859e814c7cf103c8b897cacb`; WETH/USDC V3 fee 500 pool via SwapRouter02 `0x2626664c2603336E57B271c5C0b26F421741e481` |
| Swaps | SwapRouter02 `0x2626664c2603336E57B271c5C0b26F421741e481`; Aerodrome router `0xcF77a3Ba9A5CA399B7c97c74d54e5b1Beb874E43` (factory `0x420DD381b31aEf6683db6B902084cB0FFECe40Da`); UniV2 router `0x4752ba5DBc23f44D87826276BF6Fd6b1C372aD24` |
| Base WETH / USDC | `0x4200000000000000000000000000000000000006` / `0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913` |

## Files
- `script/ReppoExecute.s.sol` — read-only `preflight()`, guarded `seed()` (acquires REPPO dust if needed via WETH/V3, approves PM, seeds 5 subnets with 1 wei; refuses if external seedings already non-zero or epoch ended), guarded `claim()` (requires rollover, claims all 5, sells REPPO/EXY/LBM to USDC on Base).
- `run.sh` — preflight with chain/proxy code sizes, epoch/epochEnd countdown, seedingEnabled/seederShare/externalSeedings checks; default **DRY-RUN** (no broadcast); guarded broadcast with confirmation + env key.
- `submit.sh` — requires `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX374_RISK`, `PRIVATE_KEY`, `RPC_URL`, and arg `seed|claim`.
- `foundry.toml` — solc 0.8.28, out/cache in `/tmp/ex374-broadcast-*`.
- `tx_unsigned.json` — unsigned seed/claim calldata template; placeholder sender; not signed.
- `evidence/` — live state reads at pin, historical epoch scan, fork test/log with exact exits, flashloan lender proof, bridge quotes, calculations, siblings/overlap, dry-run log.

## Exact commands
```bash
cd execution-campaign/reports/EX-374-reppo-seeder-jit/broadcast
export RPC_URL="https://mainnet.base.org"   # or your private Base RPC (e.g. base.merkle.io) / own node
bash run.sh                                # DRY-RUN preflight; no tx

# STEP 1 — seed current epoch BEFORE 2026-12-30T13:26:01Z (run now; each future epoch too):
# export PRIVATE_KEY="<from your own secured environment; never commit/paste>"
CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX374_RISK RPC_URL="$RPC_URL" PRIVATE_KEY="$PRIVATE_KEY" bash submit.sh seed

# STEP 2 — after epoch rollover (at/after 2026-12-30T13:26:01Z) claim + swap to USDC on Base:
CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX374_RISK RPC_URL="$RPC_URL" PRIVATE_KEY="$PRIVATE_KEY" bash submit.sh claim

# Repeat: seed in each subsequent epoch before its epochEnd (every 2 days 13:26:01Z), claim after rollover;
# accumulate USDC on Base and bridge at the maturity target (epoch 214 claim 2027-01-25T13:26:01Z).
```
Env names only: `RPC_URL`, `PRIVATE_KEY`, `CONFIRM_BROADCAST`. Never store keys in files.

## Expected output
- Preflight: `chain=8453 epoch=201 epochEnd=1798637161`, each subnet `seedingEnabled=true seederShare=50% externalSeedings=0`, then read-only Forge preflight `true`.
- `seed`: if REPPO balance <5, 3 setup txs (WETH deposit 0.000001 ETH, approve router, swap WETH->REPPO fee 10000), approve PM, 5 `seedREPPOEmissionsExternal(sid,1)` txs (~0.008 ETH gas total). Fork proves sole seeder contribution =1 on each subnet.
- `claim` at 2026-12-30T13:26:01Z+: 3 `claimReppoEarnings(13/17/18,201)` + 2 `claimPrimaryTokenEarnings(21/22,201)`; receives **175.5 REPPO + 780 EXY + 1,950 LBM**; swaps yield **3.187529 USDC** (fork `usdc_final=3187529`; 2.857211 from REPPO, 0.311503 from EXY->WETH->USDC, 0.018815 from LBM). Single-epoch net after funding/gas/bridge ~**$2.89**.
- Future epochs are variable organic access fees; historical capturable stream (zero external seedings) totalled $152.38 gross over 201 epochs (50 active epochs), last-50 $11.75; conservative projection net per epoch $0.163 -> expected cumulative net **$5.01 at epoch 214 (2027-01-25T13:26:01Z)**.

## Abort conditions (enforced)
1. chain id must be 8453; proxy code sizes (1033 B), REPPO clone 45 B, SwapRouter02 24,497 B, Aerodrome router 23,581 B, UniV2 router 17,891 B must match.
2. Before seed: `block.timestamp < epochEnd(currentEpoch)`; every target subnet seedingEnabled == true; every target subnet totalExternalREPPOContributions(currentEpoch,sid) == 0 (if any other seeder appeared, 1-wei share is diluted -> abort).
3. Before claim: `currentEpoch > targetEpoch` and `block.timestamp >= epochEnd(targetEpoch)`; caller contribution >0 on all 5 subnets; otherwise abort.
4. Broadcast requires `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX374_RISK`, non-empty `PRIVATE_KEY` env, explicit `RPC_URL`, and action `seed|claim`.
5. No key printed; default invocation never broadcasts.

## Private mempool / ordering (Base)
Base is an OP-Stack L2 with a single Coinbase sequencer and **no public pending-tx mempool**; Flashbots Protect and MEV Blocker are Ethereum-mainnet only. Submit via official Base sequencer RPC (`https://mainnet.base.org`) or a private/own Base RPC (e.g. `https://base.merkle.io` optional blur; rate-limited/unverified at pin) by setting `RPC_URL`; txs are ordered by the sequencer. **Copycat/dilution risk:** once one of your seed txs lands, any observer can seed slightly more REPPO (e.g. 1 REPPO = $0.016) on that subnet before epoch end and take almost all of the seeder share (share = yourSeedings / totalSeedings). Mitigation: run `seed` in the **final seconds/minute before epochEnd** (deadline 13:26:01Z), keep calldata private until submission, and avoid disclosing the wallet. Worst case if outbid: you lose only gas (~$0.008/epoch) and 1 wei/subnet; capital not locked.

## Cross-chain funding and repatriation (ETH treasury)
- **Ethereum -> Base:** Relay live quote at pin: 0.0002 ETH -> 0.000186944315257476 ETH on Base; relayer fee 0.0000130557 ETH=$0.0205; source Ethereum gas quote 0.000056925 ETH=$0.0894 (maxFee 1.755 gwei/32,433 gas; network base fee at pin 0.794 gwei); tx to Relay depository `0x4cd00e387622c35bddb9b4c962c136462338bc31` on Ethereum. Output covers Base gas + REPPO acquisition. Fallback: canonical Base bridge L1StandardBridge `0x3154Cf16ccdb4C6d922629664174b904d80F2C35` -> L2StandardBridge `0x4200000000000000000000000000000000000010` (~minutes, gas only).
- **Base -> Ethereum:** accumulate USDC on Base; Across quote at pin: 5.5 USDC -> 5.345996 USDC (fee 0.154004 USDC, min 0.614 USDC, 7 s); 12 USDC -> 11.85152 USDC (fee 0.14848 USDC); 15 USDC -> 14.851167 (fee 0.148833). Or swap USDC->ETH on Base (Uniswap V3 WETH/USDC fee 500 via SwapRouter02) and bridge ETH via Relay (0.0032 ETH -> 0.00315352 ETH, fee ~$0.073; 0.005 ETH -> 0.00494468 ETH). Canonical Base withdrawal: L2StandardBridge -> L1StandardBridge with 7-day challenge + L1 claim (~$0.1+ gas) — fallback only.
- **Gas token:** Base native ETH (deposit as ETH; wrap only the 0.000001 ETH used for REPPO acquisition).
- **Net repatriated at single epoch:** ~$3.45 Base assets - $0.155 Across fee - $0.404 initial outlay = **$2.89**; at projected maturity epoch 214: Base assets ~$5.57 - $0.155 - $0.404 = **$5.01 net**.

## Rollback / exit plan
- If a seed tx fails mid-way (some subnets seeded, some not): seeded subnets still earn their own seeder share; claim only those you seeded manually via `cast send` or rerun with a manual list; unseeded subnets yield nothing. If an external seeder appears, abort remaining seeds (gas only lost).
- If claim reverts on a subnet because earnings are zero or already withdrawn, your other seedings remain claimable individually; call `claimReppoEarnings/claimPrimaryTokenEarnings` for the funded subnets. No principal is locked in the protocol beyond the 5 wei REPPO seed; REPPO/EXY/LBM received are immediately swapped to USDC on Base.
- If sell swaps fail after claim: tokens remain in your wallet; retry swaps with appropriate slippage/router or hold; USDC can be bridged later via Across/Relay.
- If funding deposit succeeds but you decide not to continue: recover Base ETH/REPPO via Relay/Across or swap to USDC and bridge back; fees ~$0.05-0.15.
