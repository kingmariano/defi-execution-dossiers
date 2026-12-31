# EX-307 — Foundation — Ethereum mainnet

**Verdict:** NO-GO · **Category:** `no_go`
**Confidence:** HIGH · **State checked at:** `2026-12-30T04:04:27Z` / Ethereum block **26739869** (`0x68e96dbd050ee5f019549b88bda4ca10ec45abfaca9db9671bee8ce4eb387ede`, 2026-12-30T01:34:11Z)
**Dossier:** `extractables/conditional/EX-307-foundation-h02-royalty-recipient.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR
- The H-02 bug is **live** at fresh Ethereum pin **26739869**: `MarketUtils.getTransactionBreakdown` moves `sellerRev` into `creatorRev` when any royalty recipient equals the seller. A fresh-pin fork test with a malicious ERC-721 returning `[attacker, seller]` / `[10000, 0]` confirms seller receives **0 wei**, attacker receives **0 net ETH delta** (full 1 ETH price returned as creator payout, protocol fee = 0), attacker receives the NFT; honest-royalty negative control pays seller 0.9 ETH (`evidence/fork_test_both.log`).
- **Decisive blocker: victim-action gate.** The exploit requires a victim who owns a token from an **attacker-controlled collection** to approve the market and call `setBuyPrice`, escrowing the NFT. That cannot be forced: `RoyaltyRegistry.overrideAllowed` is permissioned to collection owner/admin/registry owner, and the fork test confirms an arbitrary attacker's `setRoyaltyLookupAddress` reverts; 10,000 fuzz tests in the dossier also isolate the bug to attacker-controlled collection royalties. Buying one's own malicious collection produces **net ETH delta 0 minus gas** (circular, $0 profit).
- **Expected net now = $0; max realizable = $0.** Min capital if a victim listing existed is gas-only **$0.07** with a zero-fee Balancer V2 WETH flashloan (or **$0.84** with Aave V3 5 bps on 1 ETH). Gas measured at pin is tiny because base fee is 0.0394 gwei (deploy mock 918,975 + setBuyPrice 82,052 + buyV2 123,458 = 1,124,485 gas ≈ 0.0000444 ETH ≈ $0.069).
- **Verdict NO-GO (`no_go`)**: no victim listing exists; no permissionless path to manufacture one; own-collection path nets 0 minus gas; no existing-collection hijack. Base sibling has the same live bug at Base block 77063040 and the same victim gate.

## 1. Dossier re-derivation against live state
- **Chain / pin:** Ethereum mainnet chain id 1, fresh pin **26739869** (`0x198049d`), block hash `0x68e96dbd...87ede`, timestamp `1798594451` = 2026-12-30T01:34:11Z, baseFee **39,448,459 wei** (0.039448 gwei). Raw responses (`evidence/raw_rpc.json`), header (`evidence/block_header.json`), hashes (`evidence/code_hashes.json`).
- **Live deployed code at pin:**
  - NFTMarket proxy `0xcDA72070E455bb31C7690a170224Ce43623d0B6f`: 2,261 B, keccak `0x1cdbb871...bf4854e`; EIP-1967 impl slot = `0x60D0A9f06B4cd5ac1CC3824F7Dad156693dBD328` (20,565 B, `0xbd5d3d25...1abc94a`).
  - MarketUtils `0xB6D575c22872621F8C99ad5384E818Be22454af3`: 6,561 B, keccak **`0x563505dbb575ec5bc59fba803820ee039c0dea50e7249718c92bab222e75a332`**; live Etherscan verified source (53,527 chars, solc 0.8.28) is **byte-identical to the dossier's saved source** and contains the vulnerable loop at lines ~248–251: `if (creatorRecipients[i] == options.seller) { creatorRev += sellerRev; sellerRev = 0; }` inside `creatorRecipients.length > 1`.
  - FETH `0x49128CF8ABE9071ee24540a296b5DED3F9D50443`: proxy 2,141 B hash `0xfc1ea81d...f03986`, impl slot `0xcc446c3d...50250`; totalSupply = ETH balance = 268,524.840543240936706 ETH at pin.
  - Treasury `0x67Df244584b67E8C51B10aD610aAfFa9a402FdB6`; ProxyAdmin `0x72DE36c8ebEAcB6100C36249552e35fefF0EE099` owner Safe `0x63baDeb1...d84B1f`; RoyaltyRegistry proxy `0xaD2184FB5DBcfC05d8f056542fB25b04fa32A95D`, impl `0xd389340d95c851655dd99c5781be1c5e39d30b31` (5,046 B).
- **Exact bug path (live verified source + fresh fork):** `MarketUtils.getTransactionBreakdown(MarketTransactionOptions)`: (1) protocolFeeAmount = price * marketTakeRate/10000 (market implementation constructor sets `defaultProtocolFeeInBasisPoints=0` per verified `NFTMarket` source); (2) if seller is creator or creatorRecipients[0], primary sale; else `creatorRev = price/10`, `sellerRev = price - fee - creatorRev`; (3) for `creatorRecipients.length > 1`, loop moves any matching seller's `sellerRev` into `creatorRev` and sets `sellerRev=0`; (4) pays recipients by shares. Malicious collection returns 2 recipients `[attacker, seller]` with shares `[10000,0]`; recipient 1 gets `creatorRev*0/10000 = 0`, recipient 0 (attacker) gets full `creatorRev` = price − fee; seller gets 0; NFT transfers to buyer.
- **Fresh-pin fork results (`evidence/fork_test_both.log`, block 26739869):** `seller_delta_wei 0`, `attacker_delta_wei 0`, `attacker_owns_nft 1`, `registry_override_allowed_existing_false_0 0`, `attacker_set_override_success_0 0`; gas deploy 918,975 / setBuyPrice 82,052 / buyV2 123,458. Honest-royalty negative control: `neg_seller_delta_wei 900000000000000000`, `neg_creator_delta_wei 100000000000000000`. Both tests `[PASS]`.
- **Dossier codehash discrepancy (important but not behavior-changing):** dossier reports MarketUtils hash `0x313910320a...f1b5`. Live `eth_getCode` at **both** the dossier pin 26727560 (archive) and fresh pin 26739869 returns the same 6,561-byte code with keccak **`0x563505db...75a332`**. Dossier proxy hashes also differ from live (e.g., Market proxy dossier `0xb5fa17d2...` vs live `0x1cdbb871...`; FETH proxy dossier `0xf493237b...` vs live `0xfc1ea81d...`). Live code/source/impl slots were re-derived and fork-proven; the dossier's hash fields are erroneous, not the bug.

| Item | Dossier (block 26727560) | Live at block 26739869 | Difference / finding |
|---|---|---|---|
| Market impl slot | `0x60D0A9f0...dBD328` | identical | unchanged |
| MarketUtils codehash | `0x31391032...f1b5` | **`0x563505db...75a332`** | Dossier hash wrong; live verified source identical to dossier saved source and contains buggy loop |
| Market proxy codehash | `0xb5fa17d2...` | `0x1cdbb871...` | Dossier hash wrong; impl slot/getters match |
| FETH codehash / supply | `0xf493237b...`, 268,774.840543240936706 ETH | `0xfc1ea81d...`, 268,524.840543240936706 ETH | Proxy hash differs; FETH totalSupply==ETH balance still 1:1; supply −250 ETH vs dossier pin |
| Protocol fee | observed 0 in PoC | 0 (verified constructor arg 0; fork attacker gets full price) | unchanged |
| MarketUtils bug | H-02 seller-in-recipient loop | identical loop in live verified source + fork PASS | live |
| Victim gate | dossier notes conditional victim listing | no permissionless trigger; Registry overrideAllowed false; own-collection path $0 | verified decisive blocker |

## 2. Cross-chain funding and repatriation (ETH treasury)
- **ETH → target chain:** target is **Ethereum mainnet**, the treasury chain itself; no bridge required. Fund the executing EOA with native ETH for gas; measured critical path (deploy malicious collection + victim setBuyPrice + attacker buyV2) = 1,124,485 gas × 39,448,459 wei = **0.00004435 ETH = $0.0686** at ETH $1546.10. The victim pays their own list gas.
- **Gas-token acquisition:** native ETH on mainnet; acquire via exchange withdrawal/treasury or swap from another asset; no wrapped gas token needed. If deploying the malicious collection only, gas is ~0.0000363 ETH (~$0.056).
- **Target chain → ETH:** already Ethereum native ETH; all payouts are native ETH; no bridge/swap/repatriation. If a victim listing existed, attacker's price is recovered same tx as ETH creator payout; profit asset is the acquired NFT (value = external resale, unobserved now).
- **Fallback/failure modes:** none for gas; if funding from another chain, bridge to Ethereum via canonical rollup exits, Stargate/LI.FI/Relay, or CEX withdrawal. No bridge exposure in the current frontend path. Net repatriated value now = **$0**.

## 3. Private mempool / front-running
- **Ethereum mainnet private route:** **Flashbots Protect** `REDACTED` or **MEV Blocker** `https://rpc.mevblocker.io`; exact submission: `PRIVATE_RPC_URL=REDACTED CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX307_NO_GO ACTION=buy bash submit.sh` (submit.sh runs `forge script ... --broadcast --rpc-url "$PRIVATE_RPC_URL"`). Never submit the buy to the public mempool.
- **Copycat analysis:** if a victim listing exists, `buyV2` pays the attacker (creator recipient 0) as royalty. A copycat who sees the tx in public mempool could buy the listing first: the copycat pays price P to the market, attacker still receives P as creator payout (since recipient 0 attacker), copycat receives the NFT. Thus attacker is not drained in ETH but loses the NFT to the copycat; private submission avoids tipping the listing, and `buyV2` is atomic (price recovered in same tx). If attacker uses a flashloan helper, copying may fail due helper-specific collection/recipient config. With no victim listing, there is nothing to front-run.

## 4. Flashloan feasibility
All hypotheses tested with live reads (`evidence/flashloan_liquidity.json`):
1. **Atomic flashloan of required asset (ETH/WETH):** feasible *conditional on a victim listing*. On Ethereum mainnet at pin 26739869:
   - **Aave V3 Pool** `0x87870Bca3F3fD6335C3F4ce8392D69350B4fa4E2` (4,803 B code), aWETH `0x4d5F47FA6A74757f35C14fD3a6Ef8E3C9BC514E8` holds **405,054.599363901752549895 WETH**; `FLASHLOAN_PREMIUM_TOTAL()=5` bps, premium to protocol 10000 bps. For price P=1 ETH, fee = 0.0005 ETH = **$0.7731**; repay 1.0005 WETH.
   - **Balancer V2 Vault** `0xBA12222222228d8Ba445958a75a0704d566BF2C8` holds **1,215.463723539264200745 WETH**; ProtocolFeesCollector `0xce88686553686DA562CE7Cea497CE749DA109f9F` `getFlashLoanFeePercentage()=0` → **zero fee**; repay exact P WETH. Both paths: borrow WETH → `withdraw` to ETH → `Market.buyV2{value:P}` → receive ETH payout P as creator recipient 0 → `deposit` to WETH → approve/repay. Uniswap V3 WETH/USDC 0.05% pool `0x88e6A0c2dDD26FEEb64F039a2c41296FcB3f5640` liquidity 1,356,086,332,472,183,795 also available (0.05% fee).
2. **Acquisition-only flashloan:** not applicable — exploit needs no token acquisition; malicious collection is deployed by attacker; purchase price is returned in the same tx.
3. **LP/receipt/PT token flashloan:** not applicable; no LP/receipt/PT token is involved in the H-02 path.
4. **Flashloan + collateralized loop:** not applicable; no collateral/borrow loop needed; flashloan covers the purchase price for one tx and is repaid by the creator payout.
5. **Cross-chain / non-atomic variant:** Base sibling has same bug, but no victim listing; non-atomic victim listing waits; flashloan is only for price, not victim action. Best non-atomic funding is attacker's own ETH for gas (and price if not flashloaning).
- **Final determination:** **feasible only for the atomic purchase leg if a victim listing exists** (Balancer V2 zero-fee WETH; Aave 5 bps); **no live victim listing exists now**, so no executable profit. `flashloan_feasible=true` records mechanism feasibility; `flashloan_fee_usd=0` (Balancer zero-fee).

## 5. Minimum capital and loopability
- **All-in minimum (if victim listing existed at price P):** deploy malicious collection gas 918,975 units + attacker `buyV2` gas 123,458 units = 1,042,433 gas (victim pays setBuyPrice 82,052) × 39,448,459 wei = 0.0000411 ETH = **$0.0636**; plus flashloan fee 0 (Balancer) = **~$0.07** capital (using zero-fee flashloan; with Aave 5 bps on P=1 ETH, **$0.84**; if paying P from own capital, min capital P + gas). Fits **$500** for P up to ~$499 (or use Balancer flashloan for any P up to 1,215 WETH).
- **Loopability:** **not loopable.** Each exploit consumes one victim listing; it cannot be repeated permissionlessly because each repetition requires a new victim-owned token listing from an attacker-controlled collection. Attacker cannot force victims to list, cannot acquire existing valuable collections' royalty control (`overrideAllowed` false), and buying own collection yields net ETH delta 0 minus gas. No loop count >0.
- **Worst-case loss:** deploy-only ~$0.056 (gas); full attacker buy path ~$0.064 gas (Balancer fee 0) or ~$0.84 (Aave 1 ETH fee + gas) if tx reverts/never resold; if self-funding price P, worst case could lock P in an NFT of unknown resale value if no buyer exists (don't self-fund). No principal at risk with flashloan beyond gas/fee.

## 6. Maximum profit and siblings
- **Optimized size / max:** **$0 now.** Exploit profit is victim NFT value − gas − protocol fee; malicious own-collection NFT has self-created value (no external market/buyer) and circular zero net ETH. No victim listing exists; IV not relevant. Max realizable = **$0**.
- **Sibling table:**

| Target | Chain | Address | TVL / liquidity | Estimated extractable | Status | Evidence |
|---|---|---|---:|---:|---|---|
| Foundation NFTMarket (primary) | Ethereum | Market `0xcDA7...0B6f`, MarketUtils `0xB6D575c22872621F8C99ad5384E818Be22454af3` | market ETH 0.2385; FETH 268,524.84 ETH; no victim listing | **$0 now** (victim-gated) | LIVE bug at 26739869; fork PASS; victim action required | `evidence/live_state.json`, `fork_test_both.log` |
| Foundation NFTMarket (Base sibling) | Base | Market `0x7b503e206dB34148aD77e00afE214034EDF9E3fF`, MarketUtils `0x564a7Fa4C159713CeCFF35C366ce6766422c22Ee` | live Base block 77063040; MarketUtils 6,561 B hash `0x95ae2a72...`; verified source contains same seller-recipient loop | $0 now (same victim gate) | LIVE sibling; same exploit mechanics; no victim | `evidence/siblings_base.json` |
| Other Foundation chains | all | `addresses/foundation.json` | only Ethereum + Base discovered | $0 | no other deployments | `addresses/foundation.json` |
| Duplicate/overlap scan | all | `pocs/INDEX.csv` (416) + EX-01..EX-223 | only EX-307 references Foundation; EX-400/401 are Keys contract, EX-371 is EX-150 sibling, neither Foundation | $0 | no duplicate/overlap | `pocs/INDEX.csv` line 308 |

- **Cap:** victim willingness/listing is the binding cap; no protocol TVL can be drained directly; FETH/market custody unaffected.

## 7. Timing, locks and maturity
- **Best execution window / gate:** no on-chain gate can be manufactured; the gate is a **victim listing** on an attacker-controlled collection (`setBuyPrice`). Once listed, attacker can buy in the next block atomically; no scheduled/epoch/oracle/keeper trigger. If victim lists, attacker should buy immediately (before victim cancels or another buyer acts).
- **Locks >24h:** none in attacker path (price recovered same tx). Victim listing can remain until bought/cancelled; no lock. `maturity_days=0`, `maturity_date=""`.
- **Dated calendar (conditional on victim existing, not currently true):** T0 deploy malicious collection + mint to victim (gas $0.056) → victim approves market and lists (no fixed date; cannot force) → same block/next block attacker private `buyV2` via Balancer flashloan (gas $0.007 + fee $0) → attacker receives NFT, seller gets 0 → resale of NFT to external buyer (unobserved) → ETH already on Ethereum treasury. No current victim means no execution calendar.

## 8. Risk assessment
| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: MarketUtils/market upgraded or bug fixed via ProxyAdmin | L | H | Preflight code size/impl slot/getters in run.sh/submit.sh; ProxyAdmin 1-of-2 Safe; no upgrade at pin | Admin could patch after victim listing |
| Smart contract: collection fails ERC-165/royalty lookup or revert | M | M | Fork test with deployed ERC-721 + ERC-165 supportsInterface; preflight `getRoyalties` shape | Victim uses different collection or calls revert |
| Market: victim never lists / cancels before buy | **H** | **H** | Cannot force victim; only victim action creates the path; monitor listing if a victim is induced socially/off-chain | Decisive blocker: no victim listing now |
| Market: NFT resale value/exit for stolen NFT | H | H | For attacker's own malicious collection there is no external market (circular); for existing valuable collection attacker cannot control royalties | No realizable profit without external buyer |
| Market: protocol fee nonzero / price not fully recovered | L | M | Verified constructor fee 0 + fork attacker delta 0; preflight can call getTransactionBreakdown/getFees if fee changes | Fee change would reduce recovery |
| Execution: gas spike, RPC failure, nonce/order, tx revert | M | L | Base fee checked at execution; private RPC; dry-run; gas cap; worst-case loss gas only ($0.07) | Small gas loss |
| MEV/front-running: copycat buys victim listing first | M | M | Flashbots Protect / MEV Blocker private submission; atomic buy; copycat still pays attacker royalty P, but takes NFT | NFT goes to copycat if tipped |
| Bridge: not applicable (Ethereum native) | L | L | No bridge; ETH is gas/treasury | None |
| Regulatory/legal: NFT theft/fraud, sanctions, tax | M | M | Path requires inducing victim to list; potential legal characterization as theft/fraud; contract permissionless; small size; user bears legal risk | Victim/legal complaint risk |
| Counterparty/admin: Safe/ProxyAdmin/owner upgrade, RoyaltyRegistry owner | L | H | No admin key needed; registry override permissioned; preflight impl/code checks | Admin could pause/upgrade/registry change |
| Token behavior: victim collection ERC-721 behavior/approval | M | M | Malicious collection fully attacker-controlled; victim must approve market; standard `safeTransferFrom` used | Standard ERC-721 revert/approval issues |

- **Worst-case loss:** dust only with Balancer flashloan: deploy+buy gas ~**$0.07** (or ~$0.84 with Aave 1 ETH fee, or if a failed/reverted tx consumes gas); if self-funding price P and no resale buyer, loss can be up to P (avoid self-funding). No funds locked in protocol; no bridge loss.

## 9. Execution package
- **Files:** `broadcast/README.md`, `broadcast/run.sh` (preflight + optional fork tests + script dry-run; guarded `--broadcast`), `broadcast/submit.sh` (env gate + Flashbots/MEV Blocker default), `broadcast/script/FoundationH02Demo.s.sol` (preflight + guarded `deploy`/`buy` reproduction with `MaliciousCollection`), `broadcast/test/FoundationFresh.t.sol` (fresh-pin H-02 + negative control + registry gate), `broadcast/foundry.toml`, `broadcast/unsigned_txs.json`.
- **Exact commands:** `cd execution-campaign/reports/EX-307-foundation-h02-royalty-recipient/broadcast && RPC_URL=<eth-rpc> bash run.sh` for dry-run preflight/script; optional fork proof `ETH_FORK_RPC=<archive-rpc> forge test --match-path test/FoundationFresh.t.sol -vv`; guarded reproduction broadcast `PRIVATE_KEY=<env> PRIVATE_RPC_URL=REDACTED CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX307_NO_GO ACTION=deploy VICTIM=<victim> bash submit.sh`; after victim listing `ACTION=buy NFT_ADDRESS=<collection> TOKEN_ID=1 PRICE_WEI=<P> ... bash submit.sh`. Env names only.
- **Expected output:** dry-run prints `Preflight OK: chain=1 Market/Utils/FETH code+impl OK; RoyaltyRegistry.overrideAllowed(existing)=false`, `DRY_RUN: preflight OK. VERDICT NO-GO...`; fork tests log seller_delta 0, attacker_delta 0, attacker_owns_nft 1, negative control 0.9/0.1 ETH and `[PASS]`.
- **Simulation/fork evidence:** `evidence/fork_test_h02.log` (single test PASS), `evidence/fork_test_both.log` (2/2 PASS), `evidence/broadcast_dryrun.log` (dry-run PASS).
- **Private-mempool submission:** Flashbots Protect or MEV Blocker via `PRIVATE_RPC_URL`; `submit.sh` requires chain 1 + MarketUtils code check and refuses without confirm.
- **Rollback/exit plan:** deploy-only leaves an attacker-owned empty ERC-721; loss gas ~$0.056, abandon. If buy succeeds, attacker holds NFT; resale is external and may be impossible; loser is victim seller (0 proceeds). No protocol principal locked. Never self-fund a large price without a verified resale exit.

## 10. Verdict and reasoning
- **NO-GO (`no_go`)**. Decisive verified blockers:
  1. **Victim-action gate cannot be manufactured:** victim must own a token of an attacker-controlled collection and voluntarily approve + `setBuyPrice`. No attacker-callable function forces this. Attacker's own collection listing/buy path gives net ETH delta **0** minus gas (fork: seller_delta 0, attacker_delta 0, attacker owns NFT) — circular, no profit.
  2. **Existing collections cannot be hijacked:** `RoyaltyRegistry.overrideAllowed` is permissioned; fork test confirms attacker `setRoyaltyLookupAddress` on FNDNFT721 fails (`attacker_set_override_success_0 0`); Foundation NFTCollection royalties are creator/owner controlled, not attacker-settable.
  3. **No victim listing or external buyer observed:** expected profit now **$0**; max realizable **$0**; Base sibling has identical live bug and same gate.
- **What would change the verdict:** a victim actively listing a valuable NFT from a collection whose royalty recipients attacker controls (e.g., compromised creator or purpose-built collection with an external willing buyer for the token) at a price where the acquired NFT has observable resale value; or a permissionless royalty-override vulnerability in the registry (none at pin). Without victim action, it is not extractable.
- **Residual caveats:** no exhaustive scan of all Foundation listings; decisive point is attacker cannot force listing or hijack an existing collection's royalties. Base fork not separately run (live code + verified source identical; Ethereum fork executed). Dossier codehash fields wrong; live state re-derived.

## 11. Evidence index
- `evidence/block_header.json` — Ethereum block 26739869 header (hash `0x68e96d...`, timestamp 1798594451, baseFee 39,448,459 wei).
- `evidence/raw_rpc.json` — 25 raw JSON-RPC calls at pinned block (header, code, storage slots, eth_call getters/registry/balances).
- `evidence/code_hashes.json` — sizes + keccak for market proxy/impl/utils, FETH, treasury, ProxyAdmin, registry.
- `evidence/live_state.json` — decoded market/registry/fork state.
- `evidence/source_verification.json` — Etherscan verified source metadata, buggy loop lines, dossier hash discrepancy table.
- `evidence/royalty_gate.json` — registry permission checks + victim/own-collection analysis.
- `evidence/flashloan_liquidity.json` — Aave/Balancer/Uniswap liquidity, fees, repayment math, final determination.
- `evidence/calculations.json` — gas cost $0.0686, min capital $0.07, worst-case loss, hypothetical victim case.
- `evidence/bridge_quotes.json` — Ethereum native funding/repatriation (no bridge).
- `evidence/siblings.json`, `evidence/siblings_base.json` — Base live sibling verification, duplicate scan.
- `evidence/fork_test_h02.log`, `evidence/fork_test_both.log` — fresh-pin fork tests PASS (H-02 + negative control).
- `evidence/broadcast_dryrun.log` — `run.sh --dry-run` preflight + script simulation PASS.
- `evidence/prices.json` — DefiLlama ETH price snapshot used for USD conversions.
- `evidence/UNVERIFIED.md` — external listing scan limitation, Base fork not re-run, protocol fee/upgrade caveat.
