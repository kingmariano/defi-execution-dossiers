# EX-80 — Hedgey (legacy ClaimCampaigns) — Polygon PoS

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-22T02:00:14Z / Polygon block 99465324 (chain id 137)
**Dossier:** `extractables/executable_now/EX-80-hedgey-legacy-claimcampaigns-allowance.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The dangling-allowance bug in legacy Hedgey `ClaimCampaigns` `0xBc452f...` is real and live on Polygon at fresh pin 99465324. The legacy contract still holds exactly **0.03 USDC + 0.1 WPOL + 0.02 USDT = $0.05552** of dust; draining all three via `createLockedCampaign` (caller-supplied `tokenLocker=attacker`) + `cancelCampaign` + `transferFrom` is fork-proven and deposit-returned. Gas at live 275 gwei (250 base + 25 priority) is **1,920,739 gas = 0.528203 POL = $0.02929**, giving single-chain **net now ≈$0.0262** (dossier only counted USDC+WPOL: $0.0179). That is ~190× below the $5 minimum. Repatriating to the Ethereum treasury is uneconomic: Across Polygon→Ethereum minimum is **0.500115 USDC** (> residual by ~9×; 0.055 USDC quote returns HTTP 400 "too low"), and 1 USDC costs 0.014645 USDC fee; canonical PoS bridge exit gas exceeds gross. **NO-GO decisively on economics / threshold and bridge minimum**, despite low capital ($0.0848) and no lock. The dossier is directionally right but omitted USDT from its passing PoC/economics and understated single-chain net; its "net ~$0.0179" becomes $0.0262 with all three assets (still tiny).

## 1. Dossier re-derivation against live state

- **Chain / pins:** Polygon PoS chain id 137. Dossier pin `99,458,377`. Live pin **99465324** (`0x05c183607fc7ef019f47ad486c654b4b096e4636283841012dd6a3ded19e61dd`, timestamp 1797903510 = 2026-12-22T01:38:30Z, basefee 250,000,000,000 wei = 250 gwei). Latest recheck block 99465829 showed identical code/balances; gas price at check 275 gwei, basefee 250 gwei (`evidence/latest_crosscheck.json`, `evidence/block_99465324.json`).
- **Code hash / source:** `0xBc452fdC8F851d7c5B72e1Fe74DFB63bb793D511` runtime 7,555 B, keccak `0x725bc4ce48b9a71a4fd491b1f7bdcf29c772d92f8ee7a5cd6c3264f570f70db4` (identical at dossier pin, live pin, latest; also identical on Ethereum, Arbitrum, Optimism, Avalanche, Base, BSC, Linea live checks; `evidence/multichain_live_scan.json`, `evidence/polygon_bsc_live_scan.json`). Verified source (Etherscan V2 chainid=137, solc v0.8.19, optimizer 1) in `evidence/ClaimCampaigns_legacy_verified.sol`.
- **Exact bug path in deployed source:**
  - `createLockedCampaign(bytes16 id, Campaign campaign, ClaimLockup claimLockup, Donation donation)` (nonReentrant) requires only `claimLockup.tokenLocker != address(0)` ("invalide locker") — no allowlist. It pulls `campaign.amount + donation.amount` of `campaign.token` from `msg.sender` via `TransferHelper.transferTokens` (pre/post balance check THL02), stores the campaign, then calls `SafeERC20.safeIncreaseAllowance(IERC20(campaign.token), claimLockup.tokenLocker, campaign.amount)`.
  - `cancelCampaign(bytes16 campaignId)` requires `campaign.manager == msg.sender`, deletes campaign/claimLockup, and calls `TransferHelper.withdrawTokens(campaign.token, msg.sender, campaign.amount)`. It **never decreases or resets** `allowance(address(this), claimLockup.tokenLocker)`.
  - Therefore after create+cancel, `allowance(legacy, attacker) == amount` remains; attacker as approved tokenLocker calls `token.transferFrom(legacy, attacker, amount)` to pull the legacy contract's pre-existing pooled residual of that token (up to amount). No admin/role/oracle/timing dependency; `usedIds` only requires a fresh bytes16 id; cancel has no same-block restriction.
  - Fixed siblings: ClaimCampaigns v2 `0x8A2725a6f04816A5274dDD9FEaDd3bd0C253C1A6` adds `require(tokenLockers[claimLockup.tokenLocker], 'invalid locker')` (live `tokenLockers(attacker)==false` on fork) and resets/checks allowance; DelegatedClaimCampaigns v1 `0x5Ae97e4770B7034c7cA99AB7eDC26a18A23cb412` similarly fixed. Both deployed on Polygon (runtime ~17,155 B and ~16,036 B; live `tokenLockers(attacker)==false` negative control passes).
- **Live state read at pin 99465324 (`evidence/polygon_bsc_live_scan.json`, `evidence/live_state_99465324.json`):**
  - Native balance: `0 wei` POL. Token holdings: USDC `30,000` raw (6 dec = **0.03 USDC**), WPOL `100,000,000,000,000,000` raw (18 dec = **0.1 WPOL**), USDT `20,000` raw (6 dec = **0.02 USDT**). All identical at latest block 99465829.
  - Enumeration: Etherscan V2 `tokentx` for Polygon returned 257 transactions and 37 unique incoming tokens; on-chain batch `balanceOf` at pin found 36 nonzero tokens. Besides USDC/WPOL/USDT, the other 33 are zero-decimal airdrop-bait spam symbols (e.g. "Visit steth.cc...", "ACCESS [PENDLE.ONE] TO CLAIM", "Acces blast2l.com...", "STEIN-CHESS.COM | AirDrop"). Batch on-chain QuickSwap V2 factory `getPair` against WETH and USDC found **zero pairs** for all 33 spam tokens (`evidence/polygon_spam_token_v2_pairs.json`); they are not counted as value. USDC/Tether/WPOL are the only real assets.
  - Code/state remains vulnerable: legacy unpaused (no pause function in source), no admin needed for create/cancel/transferFrom, `usedIds` test ids unused live.
- **What changed since dossier?** None material: codehash unchanged; balances exactly unchanged (30,000 USDC, 1e17 WPOL, 20,000 USDT). Dossier pin 99458377 → live pin 99465324 is 6,947 blocks (~3.9 h at 2 s) later; state identical. Ethereum/Arbitrum residual scans live-verified spam dust (Ethereum BIGCAT 10,354 + HDSF 34; Arbitrum TACO 100,061 + tiny Unishop.ai); other chains' token enumeration blocked (UNVERIFIED, see `evidence/UNVERIFIED.md`); native 0 on all 8 live-checked chains.
- **Difference table (dossier vs live):**

| Item | Dossier claim @99458377 | Live @99465324 | Difference |
|---|---:|---:|---|
| Legacy codehash/size | `0x725bc4ce...`, 7,555 B | identical | none |
| USDC / WPOL / USDT residual | 30,000 / 0.1 / 20,000 (USDT noted in text, not in passing PoC) | 30,000 / 1e17 / 20,000 | unchanged; live test drains all 3 |
| Gross residual value | $0.03563 (2 tokens only; notes +0.02 USDT ≈$0.02 separately) | **$0.055524** (3 tokens) | dossier passing PoC/economics omitted USDT; live includes it |
| Gas price / gas | 276 gwei; PoC 1,143,392 for 2 tokens; net $0.0179 | basefee 250 gwei, gas price **275 gwei**; 3-token exec 1,668,739 + 12×21k = **1,920,739** = 0.528203 POL = $0.02929 | live 3-token **net $0.02623**; 2-token path net $0.01609 |
| POL / token prices | POL $0.05632, USDC ~$1 | POL $0.055454, USDC $0.999769, USDT $0.999281 | ~−1.5% POL mark |
| Fork PoC | 2-token pass | 2-token and 3-token pass at fresh pin; negative controls pass | confirmed |
| Fixed v2 on Polygon | cited source/audit | live `0x8A27...` code exists, `tokenLockers(attacker)==false`; cancel-by-non-manager/allowance controls pass | confirmed |
| Cross-chain residual (ETH/ARB/Base/OP/AVAX/BSC/Linea) | ETH/ARB spam, Base NEGED 7,920 + USA 1, OP 4,000 SEAL, AVAX 0.2 STAAV, BSC unenumerated | ETH/ARB live-verified spam dust; native 0 + identical code on all 8; Base/OP/AVAX/BSC token balances not re-enumerated (free API blocker) | no material value added; BSC remains UNVERIFIED |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **Treasury chain = Ethereum mainnet; target chain = Polygon PoS (137).**
- **ETH → Polygon:** primary **Across V3** Ethereum SpokePool `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` → Polygon SpokePool `0x9295ee1d8C5b022Be115A2AD3c30C72E34e7F096` (`evidence/bridge_quotes_across.json`). Live quote: 0.01 ETH → output `0.009996205855123852` WETH on Polygon, total fee `0.000003794144876148 ETH` (~$0.0056), **fill ~2 s**, `minDeposit 337,714,617,639,509 wei = 0.0003377146 ETH (~$0.50)`. Gas token acquisition: Across delivers WETH `0x7ceB23...`; swap a small WETH slice → WPOL/WMATIC via QuickSwap router `0xa5E0829CaCEd8fFDD4De3c43696c57F7D7A678ff` (WETH→WPOL) and call `WPOL.withdraw()` to native POL, or CEX POL withdrawal. Fallbacks: Polygon PoS bridge (deposit ETH/USDC; slower ~30 min–3 h checkpoint), Stargate/LayerZero, CEX. Funding from Ethereum has a **$0.50 minimum bridge deposit** (most returned as WETH on Polygon, fee ~$0.006), so initial capital from ETH treasury is ≥~$0.51 vs $0.0848 if already on Polygon.
- **Polygon → Ethereum (profit repatriation):** primary **Across V3** Polygon SpokePool `0x9295...` → Ethereum SpokePool `0x5c7B...`. Live quotes: **0.055 USDC → HTTP 400 `Sent amount is too low relative to fees`**; **minDeposit = 500,115 raw = 0.500115 USDC (~$0.50)**. Quote at 1 USDC → fee `0.014645 USDC` (relay gas fee 0.014545 + capital fee 0.0001), `outputAmount 0.985355 USDC`, fill ~7 s. So residual USDC 0.03 is ~17× below minimum; all three residuals combined (~$0.0555) still require topping up to 0.50 USDC and pay ~$0.0146 fee, leaving ≤~$0.012 before swapping WPOL/USDT (extra DEX gas) and Polygon gas; 0.00005 WETH bridge also returns HTTP 400 too low. Fallbacks: canonical Polygon PoS bridge (checkpoint wait ~30 min–3 h + Ethereum claim gas >$0.5), swap to a larger asset and CEX withdraw (KYC/minimum), or simply hold/trade dust on Polygon. **No economical route to repatriate $0.055 to Ethereum.**
- **Net repatriated value after all costs:** single-chain Polygon **net $0.02623** (gross $0.055524 − gas $0.029291). Repatriated to ETH treasury: ~$0.012 best case after Across USDC fee/top-up, and **≤$0 or negative** after swapping USDT/WPOL to USDC and extra gas/bridge minimum. Either way, far below $5.
- **Minimum capital:** on Polygon, temporary deposit tokens $0.055524 + gas 0.528203 POL ($0.029291) = **$0.084815** (all below $500); from Ethereum via Across, ≥~$0.51 initial bridge deposit + $0.0056 fee (still <$500). Deposit is returned inside cancelCampaign; no lock.

## 3. Private mempool / front-running

- **Polygon PoS (EVM):** no keyless Flashbots Protect on Polygon. Private options: **bloXroute Polygon protected/private RPC** `https://polygon.blxrbdn.com` (authenticated; `Authorization` header env `BLXR_AUTH`, never in files; or bloXroute `private_tx` at `https://api.blxrbdn.com/`), or **Polygon Private Mempool** official endpoint (free tier from Polygon dashboard; set `RPC_URL="$PRIVATE_RPC_URL"`), or your own Bor node. Exact command pattern: `RPC_URL="$PRIVATE_RPC_URL" forge script script/EX80Hedgey.s.sol:EX80Hedgey --rpc-url "$RPC_URL" --broadcast --slow -vvvv`; with bloXroute auth add `--rpc-headers "Authorization: $BLXR_AUTH"` (env name only) to forge/cast. For cast signed tx: `cast rpc --rpc-url "$RPC_URL" --rpc-headers "Authorization: $BLXR_AUTH" eth_sendRawTransaction "$RAW_TX"`. If no private endpoint, use own node/batch; public mempool risk is copycat, see below.
- **Requirements/order:** 4 txs per token (approve → createLockedCampaign → cancelCampaign → transferFrom); 12 EOA txs total for USDC/WPOL/USDT. The sequence per token can be atomic only via a helper contract (create/cancel/transferFrom all from helper as manager/tokenLocker; needs deposit tokens inside), but deployment+execution gas > dust profit. EOA sequential is fine; after cancel the dangling allowance is only to attacker (nobody else can use it); deposit is returned.
- **Copycat / front-run analysis:** a searcher who sees `createLockedCampaign` with attacker-chosen `tokenLocker` learns legacy holds residual for that token and can replicate the same trick with their own fresh id and tiny deposit, racing to drain the residual before you. They cannot steal from your existing allowance (only your address is approved spender; only manager=you can cancel), but the opportunity is copyable. Profit $0.055 gross is tiny; private submission or immediate atomicity preferred. No sandwich risk on DEX because exploit does not swap; token liquidation/repatriation swap (if any) not part of path.

## 4. Flashloan feasibility

- **Atomic flashloan of required asset (USDC/WPOL/USDT):** technically possible for a helper contract (Hedgey has no tx.origin gate): flashloan ~0.03 USDC from Aave V3 Polygon (premium 5 bps = 0.000015 USDC ≈ $0.000015) or Balancer V2 (0), call approve/create/cancel/transferFrom, end with 2×residual and repay 0.03+0.000015; helper keeps ~0.03 USDC minus gas. But **flashloan is unnecessary**: all-in capital is $0.0848 dust, and a helper contract's deployment + call gas likely exceeds the ~$0.026 net. `flashloan_feasible=false`, fee $0 (no flashloan used).
- **Acquisition-only flashloan:** same; residual-sized tokens cost $0.055; flashloan adds contract deployment/gas and cannot reduce the dominant Polygon gas; unnecessary.
- **LP/receipt token flashloan:** none relevant (no receipt token; exploit uses plain USDC/USDT/WPOL).
- **Collateralized loop:** no loop; one-shot drain of fixed residual; no lending/collateral market needed.
- **Non-atomic substitute:** acquire/hold 0.03 USDC + 0.1 WPOL + 0.02 USDT on Polygon plus ~0.001 POL gas; execute 4 EOA txs per token. **Verdict: feasible but unnecessary (capital dust); flashloan not used.**

## 5. Minimum capital and loopability

- **All-in minimum (3-token path, Polygon):** principal/deposit **$0.055524** (USDC $0.029993 + WPOL $0.005545 + USDT $0.019986; returned by cancel) + gas **1,920,739 × 275 gwei = 0.528203 POL = $0.029291** = **$0.084815** (fits $500). Plus token acquisition swap fee/slippage ~$0.0002 if buying them; negligible. No bridge cost if already on Polygon; from Ethereum add Across min deposit $0.50 (mostly returned) + fee $0.0056.
- **Loopability:** **no loop** — one-shot fixed residual; after each token drained its legacy balance is 0, no new deposits expected (legacy is obsolete/known exploited since April 2024). Binding constraint: fixed residual supply, not capital/gas. `loopable=false`, loops 0.
- **Sensitivity:** gas price break-even for 3 tokens = **521.3 gwei** (gross $0.055524 / (1.920739M gas × 1e-9 × $0.055454)); current 275 gwei yields net $0.0262. At 400 gwei guard net would be ~$0.013; above ~521 gwei net flips negative. Priority fee >246 gwei or basefee spike >~246 gwei (above 521 total) erases profit. Two-token path: gross $0.035538, gas 1,275,007 × 275 gwei = 0.350627 POL = $0.019444, net $0.01609. Adding USDT adds ~$0.0101 net.

## 6. Maximum profit and siblings

- **Optimized live max at pin 99465324:** drain all three real holdings = **$0.055524 gross**, gas $0.029291, **single-chain net $0.02623**; repatriated net ≤$0.012. No larger token pool exists in the legacy contract among enumerated tokens (33 spam tokens have zero QuickSwap V2 pairs; USDC/WPOL/USDT are the only legitimate assets).
- **Sibling table (legacy `ClaimCampaigns` same address / code on 8 chains; live checks):**

| Chain | Address | Live codehash/size | Native | Token residual at latest | Est. extractable / status |
|---|---|---|---|---|---|
| Polygon (target) | `0xBc452f...3D511` | `725bc4ce...`, 7555 | 0 POL | USDC 0.03 + WPOL 0.1 + USDT 0.02 (+33 spam, zero V2 pairs) | gross $0.055524; net $0.02623; **LIVE fork-proven** |
| Ethereum | same | `725bc4ce...`, 7555 | 0 ETH | BIGCAT 10,354 + HDSF 34 (18 dec, spam); incoming tokens enumerated | $0; spam, no material DEX route; live-verified balances (`multichain_live_scan.json`) |
| Arbitrum | same | `725bc4ce...`, 7555 | 0 ETH | TACO 100,061 + Unishop.ai 0.000001; incoming tokens enumerated | $0; spam/dust live-verified |
| Optimism | same | `725bc4ce...`, 7555 | 0 ETH | dossier: 4,000 SEAL; live token balance UNVERIFIED (Etherscan free API blocked) | $0 expected spam; no DEX route verified |
| Avalanche | same | `725bc4ce...`, 7555 | 0 AVAX | dossier: 0.2 STAAV; live token UNVERIFIED | $0 expected; spam |
| Base | same | `725bc4ce...`, 7555 | 0 ETH | dossier: 7,920 NEGED + 1 USA (~$0.074); live token UNVERIFIED | ≤$0.08 dossier-mark, likely spam/no liquidity; cannot reach $5 |
| BSC | same | `725bc4ce...`, 7555 | 0 BNB | **UNVERIFIED** (free explorer blocked; dossier unenumerated) | unknown; native 0, identical code; no evidence of material value |
| Linea | same | `725bc4ce...`, 7555 | 0 ETH | Etherscan `tokentx`: no transactions found | $0 |
| Mode / Berachain / zkSync | legacy not listed on dossier legacy 8 | — | — | not scanned | UNVERIFIED / no legacy 0xbc452f claim |
| ClaimCampaigns v2 / Delegated v1 (fixed) | `0x8A27...C1A6` / `0x5Ae9...b412` | deployed on Polygon (34,313 / 32,075 hex chars) | — | `tokenLockers(attacker)==false`; invalid locker reverts | not vulnerable |

- **What caps total:** fixed dust residual on Polygon ($0.0555) and absence of material residual/liquidity on other readable chains; spam tokens worthless; bridge/repatriation minimum dominates. No duplicate in other EX reports (grep found only EX-80/dossier and unrelated Hedgey mention in EX-38 evidence; no other Hedgey EX).

## 7. Timing, locks and maturity

- **Gate:** none — permissionless at any block; no oracle/epoch/keeper/victim/role. Trigger is simply creating and cancelling a campaign with fresh `usedIds` and then pulling residual. Can execute immediately in 1–12 txs. Best window is low gas price (<400 gwei guard); current 275 gwei net $0.026.
- **Locks >24 h:** none; `cancelCampaign` immediately returns deposit; maturity 0 days, `maturity_date=""`. No way/need to shorten lock; no secondary market; deposit returned atomically per token sequence.
- **Dated calendar (UTC):**
  - `2026-12-22T01:38:30Z` (pin block 99465324): preflight live; residuals 30,000 USDC / 1e17 WPOL / 20,000 USDT; codehash matches.
  - `T0` (immediately, same UTC day): acquire residual-sized USDC/WPOL/USDT + POL gas ($0.0848 total); approve → createLockedCampaign → cancelCampaign → transferFrom per token (private RPC optional). ~seconds to minutes.
  - `T0 + 1 block`: residual drained to EOA; gross $0.0555 in USDC/WPOL/USDT; single-chain net $0.026 after gas.
  - `T0 + minutes/hours`: repatriation attempt hits Across 0.500115 USDC minimum / fee ~$0.0146; best held on Polygon or top-up loses edge. Maturity none; exit immediate on Polygon DEX (USDC/USDT/WPOL deep), bridge not economic.
  - `2026-12-22` onward: state remains one-shot (after drain legacy balance 0; no repeat).

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: legacy code changed/upgraded, paused, or residual already moved before tx | L | M | Preflight codehash `0x725b...`, dust caps, residual >0 checks, live latest crosscheck; no admin dependency | Low; abort/gas only |
| Smart contract: create/cancel/transferFrom revert (used id, allowance/transfer fee, USDT approve behavior) | L | M | Fresh ids, preflight `usedIds`; approve reset if nonzero; fork-proven 3 tokens at live state; if tx reverts gas only | Low; deposit returned by cancel |
| Market: token prices/POL move; gas price > break-even 521 gwei | M | M | Net tiny; guard gas price ≤400 gwei, basefee check; prices CoinGecko at check; worst at >521 gwei net negative | Medium; net can go to ~0/negative |
| Execution: 12 sequential txs, nonce/order/RPC/key error, partial sequence | M | L | Guarded run.sh/submit.sh, chain-id/codehash checks, dry-run default, no keys in files; each token independent; allowance only to sender | Low; gas ~$0.029, deposit recoverable |
| MEV/front-running: public mempool copycat drains same residual first | M (public) | M | Private bloXroute/Polygon Private Mempool or own node; not front-runnable from your allowance, only opportunity copyable; tiny value | Low with private; medium public |
| Bridge: ETH→Polygon min $0.50 deposit / fee $0.0056; Polygon→ETH min 0.500115 USDC / fee $0.0146 / 7 s; PoS bridge slow | H (repatriation of dust) | H | Do not bridge dust: residual too small; hold on Polygon or top-up destroys edge; fallback CEX/PoS bridge not economic | High to ETH treasury; net <$0.012 or negative |
| Regulatory/legal: exploit/MEV classification, sanctions, CEX KYC, jurisdiction | L | M | Self-custody EOA, no KYC on-chain, dust amount; user legal review; not legal advice | Low-medium |
| Counterparty: legacy deprecated/abandoned, token issuers USDC/USDT/USDT0 blacklist/deposit pause? | L | L | Standard bridged/native tokens; balances already in contract; no issuer cooperation needed; amount dust | Low; at risk only $0.0848 |
| Sibling/unverified: BSC/Base/Optimism/Avalanche token residuals not enumerated live; possibility of >$5 residual on unverified chain | L | M | Live code/native checks done on 8 chains; readable chains show spam only; BSC native 0 + identical runtime; dossier prior scan; monitor if explorer access obtained | Low residual; UNVERIFIED blocker stated |

- **Worst-case loss:** all-in capital $0.0848 (deposit tokens $0.0555 + gas $0.0293); if cancel/repatriation fails, tokens/deposit at risk at most $0.0555 + gas $0.0293 = **$0.085**; no principal lock and no flashloan. If funding from Ethereum via Across, initial bridge deposit min ~$0.50 is recoverable as WETH minus $0.006 fee; worst bridge/RPC loss ~$0.50 if bridge fails/contract risk. Still <$1, nowhere near $500.

## 9. Execution package

- **Files:** `broadcast/README.md`, `broadcast/run.sh`, `broadcast/submit.sh`, `broadcast/foundry.toml`, `broadcast/script/EX80Hedgey.s.sol`, `broadcast/test/EX80Fork.t.sol`, `broadcast/unsigned_txs.json`; vendored `broadcast/lib/forge-std/` (not listed in verdict `files`).
- **Exact commands (from `broadcast/`):**
  - read-only preflight: `export RPC_URL="https://polygon-bor-rpc.publicnode.com"; ./run.sh --dry-run`
  - fork proof + negative controls: `./run.sh --fork-sim` (or `FORK_BLOCK=99465324 ./run.sh --fork-sim`)
  - dry-run with key simulation (sender must already hold residual tokens): `export PRIVATE_KEY="0x..."; ./run.sh --dry-run`
  - broadcast: `export RPC_URL="$PRIVATE_RPC_URL" PRIVATE_KEY="0x..." CONFIRM_BROADCAST="YES_BROADCAST_EX80"; ./run.sh --broadcast`
  - direct forge: `forge script script/EX80Hedgey.s.sol:EX80Hedgey --rpc-url "$RPC_URL" --broadcast --slow -vvvv`
- **Env names:** `RPC_URL`, `PRIVATE_KEY`, `CONFIRM_BROADCAST`, `FORK_BLOCK`, `EX80_PREFLIGHT_ONLY`, optional `BLXR_AUTH` for bloXroute header (not included in any file).
- **Preflight checks / expected output / abort:** chain id 137; legacy codehash `0x725bc4ce...`; residual USDC>0 & ≤1 USDC, WPOL>0 & ≤1 WPOL, USDT>0 & ≤1 USDT; ids unused; gas price ≤400 gwei; sender token balances ≥ residuals and POL≥0.001 for broadcast; expected dry-run `EX80 preflight-only OK` with `USDC residual 30000`, `WPOL residual 100000000000000000`, `USDT residual 20000`; fork proof logs USDC/WPOL/USDT residuals, attacker deltas 2×residual, exec gas 587320/519687/561732, and controls.
- **Private-mempool submission:** bloXroute Polygon `https://polygon.blxrbdn.com` / auth header or Polygon Private Mempool endpoint (env `PRIVATE_RPC_URL`/`BLXR_AUTH`); see README. Public mempool allowed only with aware copycat risk.
- **Rollback/exit:** approve lands/create fails → tokens remain in sender; retry fresh id or stop. create lands/cancel fails → retry `cancelCampaign(id)` as manager; deposit recoverable, allowance only sender. cancel lands/transferFrom fails → retry `transferFrom(LEGACY,sender,residual)` (allowance remains). Partial across tokens → each independent; stop anytime; worst case gas + tiny deposit ($0.085).

## 10. Verdict and reasoning

- **NO-GO — category `no_go`.** Vulnerability is real, live, and fork-proven at fresh Polygon pin 99465324 (latest 99465829 unchanged): legacy holds 0.03 USDC + 0.1 WPOL + 0.02 USDT; create+cancel leaves dangling allowance; transferFrom drains all three. Single-chain gross $0.055524, gas $0.029291, **expected net now $0.02623** (max verified $0.02623); two-token dossier path net $0.01609. Minimum capital $0.0848 (fits $500), no lock, no flashloan, one-shot/not loopable. Repatriation to Ethereum fails Across min 0.500115 USDC (residual 9× too low; 0.055 USDC quote HTTP 400); 1 USDC quote fee $0.0146/7 s; treasury-repatriated net ≤$0.012 or negative.
- **Decisive blocker:** economics — expected net $0.026 << $5 minimum threshold (and $0.0555 gross < bridge minimum $0.50). Dossier itself was sub-$1; live re-derivation only adds USDT (~$0.010 net) and still far below threshold. BSC/other unverified residuals are the only conceivable unknown, but code/native checks and dossier scan show no material value; blocked by free-explorer limitation.
- **What would flip NO-GO → GO (`executable_within_budget`):** a verified new residual ≥~$5.03 gross on Polygon (need ~90× current balance) or on another chain with economical bridge, or token price/gas changes making net >$5 (impossible for these stables/POL at $0.055 gross), or campaign threshold lowered below $0.026; or discovery of a material unenumerated BSC/Base/OP/AVAX residual (requires paid explorer/archive scan; no evidence). None holds at live state.
- **Residual caveats parent must know:** dossier passing PoC/economics omitted USDT; we tested and included it. BSC and Base/Optimism/Avalanche token balances are UNVERIFIED due Etherscan V2 free-tier chain restriction/Cloudflare (native balances 0 and identical code verified live on all 8 chains); Polygon spam tokens have zero QuickSwap V2 pairs; V3 spam pools not exhaustively queried. Private mempool endpoint on Polygon needs auth/own node; not exercised (read-only). Bridge quotes are live at query time and can move; 0.055 USDC quote already below Across minimum.

## 11. Evidence index

- `evidence/block_99465324.json` — Polygon pin block header (hash/timestamp/basefee).
- `evidence/live_state_99465324.json` — code hash/size/native/holdings/prices/gas.
- `evidence/polygon_bsc_live_scan.json` — Polygon 37 incoming tokens + nonzero balances; BSC live code/native (token enumeration blocked).
- `evidence/multichain_live_scan.json` — Ethereum/Arbitrum/Optimism/Avalanche/Base/BSC/Linea live code hashes/sizes/native balances; ETH/ARB nonzero incoming tokens.
- `evidence/polygon_spam_token_v2_pairs.json` — QuickSwap V2 `getPair` checks showing zero pairs for all 33 spam tokens.
- `evidence/ClaimCampaigns_legacy_verified.sol`, `evidence/source_verification.json` — verified source/compiler/size/hash.
- `evidence/fork_polygon_poc_99465324.log` — original dossier PoC 2-token pass at fresh pin (USDC 30000 + WPOL 1e17).
- `evidence/fork_polygon_live_all3_controls_99465324.log` — all-3 drain test + negative controls (no-allowance transferFrom fail, v2 tokenLockers false, non-manager cancel fail); gas breakdown.
- `evidence/bridge_quotes_across.json` — live Across ETH→Polygon and Polygon→ETH quotes (min/too-low/fee/output/fill).
- `evidence/calculations.json` — exact residual/gross/gas/net/min-cap/break-even arithmetic.
- `evidence/latest_crosscheck.json` — latest Polygon block 99465829 balances/codehash unchanged; Ethereum block 26682761.
- `evidence/UNVERIFIED.md` — BSC/Optimism/Avalanche/Base token enumeration blockers, spam V3 caveat, private-mempool/fee caveats.
