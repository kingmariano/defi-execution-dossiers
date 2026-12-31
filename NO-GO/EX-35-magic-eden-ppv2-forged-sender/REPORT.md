# EX-35 — Magic Eden / Limit Break Payment Processor V2 — Ethereum mainnet

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** MEDIUM · **State checked at:** 2026-12-22T00:24:59Z (Ethereum block 26682333; follow-up re-check block 26682799, 2026-12-22)
**Dossier:** `extractables/executable_now/EX-35-magic-eden-ppv2-forged-sender.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The PPv2 forged-sender bug is real and still live (fork-proven: drained live Gods Unchained token 101452356 and live dust WETH; all 9 follow-up tokens still owned/approved at block 26682799). However, current live extractable value cannot be verified above the $5 GO threshold after realistic exit costs. Live public marketplace checks show GoT's only recent sales average **0.000249 ETH** (~30% of its **0.0008399 ETH** floor ask; 6% on-chain royalty), XRC floor **0.0009444 ETH** with **$0 7d volume**, Merge has **no OpenSea floor** and **$0 7d volume** (the old 0.00025 ETH Mintify reference was a mint price, not a live floor), and Escher floor **0.0002 ETH** with **$0 7d volume** (0.5% royalty). Even using GoT's actual 30d average sale and full asking floors/reference for the other 8 tokens (no illiquidity haircut), net after fees/royalties and 9-tx gas is **$4.82 (< $5)**; applying a 50% illiquidity haircut to the zero-volume collections gives **expected net now $2.52**. No live public bids or exact-token sales could be verified (OpenSea offers/listings/search endpoints require a working API key; configured key invalid). **Revised verdict: NO-GO / no_go.** The guarded broadcast package remains complete.

## 1. Dossier re-derivation against live state

- Bug re-derived from deployed Etherscan-verified source: `PaymentProcessor.delegateCallReplaceDomainSeparator` copies `sub(calldatasize(),68)` bytes from `data.offset`; malformed offset word `0` gives `data.offset=36` while copying the full tail. `ModuleTrades.acceptOffer` sets `taker = _msgSender()` when `appendedDataLength == 20`; `_msgSender()` returns the last 20 bytes of module calldata = attacker-chosen victim bytes. `acceptOffer` verifies attacker-signed ItemOffer then `_dispenseERC721Token(seller=victim, beneficiary=attacker)`. `buyListing` mirrors at base 900 to forge buyer=victim and pull victim ERC20 allowance via `safeTransferFrom`.
- Pinned block 26682333, timestamp 1797899099 (`2026-12-22T00:24:59Z`); latest follow-up block 26682799; chain live. Header in `evidence/pinned_block.json`.
- Code unchanged: PPv2 `0x9A1D...6834` size 10,500 bytes hash `0x7f710d...1b45`; ModuleTrades size 20,175 hash `0xf58ab8...f836`; forwarder `0x5ebc...5642` size 44 hash `0xf24a4a...f5aa`; factory trusted true, signer `0x0`, owner `0xd2eDD...613B`; WETH default payment method true.
- Live fork controls (block 26682333, `evidence/fork_tests.log`, 9/9 pass): drained live GU token 101452356 (victim `0xb8ef...5bCa2`, approval true, tradable true) and token 101452355; GU token 146990017 non-tradable reverts `0xf40863ff`; dust WETH victim `0x6401...0456` (7.5e12 wei, max allowance) drained via `buyListing`; direct-call controls revert; Terraforms 5 live approved tokens (floor ~0.2237 ETH) **blocked** because Terraforms `fallback()` returns empty success data and PPv2 `royaltyInfo` ABI decode reverts.
- Follow-up at block 26682799 (`evidence/followup_ownership_and_royalties.json`): all 9 target tokens still owned by original victims and `isApprovedForAll(victim, PPv2)=true`: GoT 3281 (victim `0x0e9e...`), XRC 6304 (`0x98be...`) and 5235 (`0x4ddd...`), Merge 1804/1817/1818 (`0x133b...`), Escher 11849/11850/11851 (`0x38da...`). Royalties: GoT 6% (receiver `0x936a...`), Escher 0.5% (`0xE626...`), XRC/Merge `royaltyInfo` revert (no ERC2981 data).
- Difference table:

| Dossier claim | Live observation (pin 26682333; follow-up 26682799) | Difference / correction |
|---|---|---|
| Ethereum pin 26678900; event at block 26,787,765 | Pin 26682333; 26,787,765 is future (chain ~26,682,8xx) | Typo/impossible block; live activity verified in 26,680,130-26,681,874 (3,092 events/51 collections) |
| 21,344 PPv2 logs / 10,615 AcceptOfferERC721 in 110 txs ending 26,678,960 | 3,092 events in 3,092 txs in blocks 26,680,000-26,682,333; two buyer bots | Activity continues; copycat bots compete |
| Approvals remained live; any WETH/ERC20 allowance | WETH/USDC/DAI allowances drained/revoked; only 2 dust WETH hits (8.833e12 wei total = $0.013), 0 USDC; 30 blue-chip scans zero live transferable balances except Terraforms (blocked) and expired ENS | Current ERC20 surface dust only |
| Realized ~$3.4M Sep 2026; net_usd 0 PoC synthetic | Historical loss not current profit; live verified marketplace exit value <$5 net | Current economics fail GO threshold |
| Open forwarder trusted signer=0; immutable PPv2 | Confirmed; factory trusted true | Confirmed |
| Current 9-token floor value 0.0042388 ETH (~$6.30) from CoinMarketCap/Coin360/Mintify/OpenSea/nfinn | Live OpenSea: GoT floor 0.0008399 ETH, 30d 19 sales avg 0.000249 ETH, 7d $3.61 volume; XRC floor 0.0009444 ETH, 7d $0; Merge no live floor, 7d $0; Escher floor 0.0002 ETH, 7d $0; GoT royalty 6%, Escher 0.5%, Merge creator fee 10% | Previous $5.86 GO was based on stale/unverified floor quotes (GoT 0.001 vs live 0.0008399 and realized sales 0.000249; Merge Mintify 0.00025 not live floor), omitted royalties/fees and zero-volume illiquidity; best evidence-based net $4.82, conservative expected $2.52 → NO-GO |

## 2. Cross-chain funding and repatriation (ETH treasury)

- Ethereum mainnet is treasury and target chain; ETH → chain: none needed (native gas). Chain → ETH: profit NFTs must be sold on Ethereum marketplaces for ETH; no bridge. Starting capital = gas only.
- Exit liquidity is now the binding failure: GoT recent 30d sales average 0.00024894 ETH (19 sales / 0.00472991 ETH volume, OpenSea stats), 7d 8 sales avg 0.000295 ETH; live floor ask 0.0008399 ETH is not clearing. XRC/Merge/Escher have $0 7d volume on OpenSea and no verified public bids. Merge has no live OpenSea floor displayed (Mintify 0.00025 ETH was a mint reference). Escher OpenSea item pages even show stale/wrong owner `0x010101010101` vs live owner `0x38da...`, indicating stale marketplace indexing. Net repatriated value after fees/royalties/gas: conservative **$2.52**, best evidence-based (GoT at actual 30d avg + others at asking/reference floors, before illiquidity haircut) **$4.82**, both <$5. If no buyers materialize, immediate realizable value is ~$0 (only GoT has recent sale history, ~$0.34 net).
- Cross-chain sibling notes remain as before (same PPv2 source on Base 73553420 / Polygon 99463690 / Arbitrum 535519186, different codehashes, Polygon 10 recent events; ApeChain PPv3 unverified); not needed/counted.

## 3. Private mempool / front-running

- EVM private route: Flashbots Protect `REDACTED` or MEV Blocker `https://rpc.mevblocker.io`; exact command in `broadcast/README.md` (`./run.sh nft --broadcast` with `CONFIRM_BROADCAST=YES`). Single atomic EOA call; public mempool risks copycat sweeper bots (`0x844C...F013`, `0x9749...E7DE`) or victim revocation. Package remains guarded/dry-run default.

## 4. Flashloan feasibility

- **Unnecessary** — capital is gas only; no principal/flashloan needed (fee $0). No Aave/Balancer/Uniswap/Morpho/Euler loan. Variants (acquisition-only, LP/receipt, collateralized loop, non-atomic) irrelevant because zero principal.

## 5. Minimum capital and loopability

- Minimum all-in capital: gas only; one AcceptOffer tx ~150-170k gas at pin 0.0572 gwei = **$0.013-0.015**; 9-token base 1.44M gas = **$0.12** (min_capital_usd reported $0.02 for one tx; fits $500). No token acquisition.
- Loopability: the transfer loop exists across live approved NFTs (9 verified-floor tokens at block 26682799, plus unvalued long-tail/GU upside), but **no economically viable loop** at verified marketplace exit: 9-token base is below $5 net and 3 of 4 collections have zero 7d volume. `loopable=false`, `loops=0` in verdict.json to reflect no profitable repeatable loop. Binding constraint: exit liquidity/bids, not approval or gas; stop when no live approved token has a verified buyer above gas/fees.

## 6. Maximum profit and siblings

- Optimized live-liquidity-capped profit after follow-up: **evidence-based net max $4.82** (GoT at actual 30d average sale 0.000249 ETH less 6% royalty + 2.5% fee = $0.339; XRC 2 at quoted 0.0009444 ETH floor ask less 2.5% fee = $2.738; Merge 3 at 0.00025 ETH reference less 10% creator fee = $1.004; Escher 3 at 0.0002 ETH floor ask less 0.5% royalty + 2.5% fee = $0.865; gross $4.946 − 9-tx gas $0.122 = $4.82). Conservative illiquidity case (50% haircut on zero-volume XRC/Merge/Escher) = **$2.52** net. No verified live bids; exact 9-token sales unavailable. Guaranteed immediate realizable without buyer = $0 (only historical GoT sales support $0.34 net).
- Arithmetic: GoT 0.00472991/19=0.00024894 ETH ×0.915=$0.00022778; XRC 2×0.0009444×0.975=0.00184158; Merge 3×0.00025×0.90=0.000675; Escher 3×0.0002×0.97=0.000582; sum 0.00332636 ETH ×$1,486.8244=$4.946 − $0.122 gas=$4.824. Conservative half of XRC/Merge/Escher: 0.00177707 ETH=$2.642 − $0.122=$2.520.
- Sibling table:

| Target | Chain | Address | TVL/liquidity | Est. extractable | Status | Evidence |
|---|---|---|---|---|---|---|
| PPv2 router + forwarder | Ethereum | 0x9A1D...6834 / 0x5ebc...5642 | Victim approvals; exits illiquid | Verified 9-token live floors below $5 net; GU/long-tail unvalued | LIVE drain, NO-GO economics | `evidence/fork_tests.log`, `evidence/marketplace_verification.md` |
| Gods Unchained Cards | Ethereum | 0x0E3A...Fe07 | 1,421 tradable on victim b8effe | UNVERIFIED; cheapest Immutable listing ~$0.0015/card below per-card gas | LIVE, fork-proven; upside unvalued | `evidence/raw_reads.json` |
| Terraforms | Ethereum | 0x4E1f...0e56 | 5 approved tokens, floor ~0.2237 ETH | $0 blocked | NOT EXTRACTABLE via PPv2 (fallback breaks royaltyInfo decode) | `test_liveTerraforms_blockedByFallback` |
| ENS | Ethereum | 0x57f1...e85 | 83 owners/286 names | $0 | Expired; ownerOf reverts | blue-chip scan |
| PPv2 same source | Base/Polygon/Arbitrum | 0x9A1D...6834 | Polygon 10 recent events | Not counted | Sibling live; victim enumeration incomplete | `evidence/source_and_code.json` |
| ApeChain PPv3 | ApeChain | 0x9a1D...5366 | Unverified | Not counted | UNVERIFIED | dossier |
| Duplicates | other EX reports | — | No overlap with same PPv2 bug | Distinct | — | `extractables/` scan |

## 7. Timing, locks and maturity

- No protocol gate/maturity; permissionless immediate execution; but economic exit requires a marketplace buyer, which is not guaranteed (XRC/Merge/Escher $0 7d volume). Victim approvals/ownership verified at block 26682799. Private submission needed to beat copycat bots, but private mempool cannot create exit liquidity. Calendar: T0 preflight/drain (single tx per token); T0+ indefinite marketplace listing/fill (no verified buyer); no bridge; no lock >24h (marketplace illiquidity is not a lock, it is absent exit).

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: non-tradable/fallback tokens revert; on-chain guard | M | M | Dry-run simulation; isTradable guard; tested collections only | Low-medium; Terraforms blocked |
| Market: NFT floors are asks not bids; XRC/Merge/Escher $0 7d volume; GoT realized sales ~30% of floor; marketplace index stale (Escher owner wrong) | H | H | Conservative exit haircut; use GoT actual recent avg; treat zero-volume floors as non-executable; abort/no-go | Realized value can be $0; expected $2.52, best case $4.82 <$5 |
| Execution: gas price spike, RPC/nonce | L | L | Gas preflight/private RPC; loss capped gas ~$0.12 | Gas-only loss |
| MEV/front-run: copycat sweeper bots; victim revoke | H | M | Private Flashbots/MEV Blocker; freshness checks | Copycats may take token; no exit value anyway |
| Bridge: none mainnet; cross-chain sibling delays | L | L | Ethereum-only | None |
| Regulatory/legal: unauthorized approval drain; legal/sanctions | M | H | Legal review before action; private tx not legal shield | Risk dominates if strict |
| Counterparty: victim revokes; PPv2 immutable/unpausable | L | M | Execute quickly; verified immutable | Victim can revoke |

- Worst-case loss including gas: gas only ~$0.02-$0.12 for base set; no principal at risk. Failed exit leaves illiquid NFTs in attacker wallet with zero/unknown cash value (opportunity cost gas). No bridge fees.

## 9. Execution package

- Guarded complete package remains: `broadcast/README.md`, `run.sh` (preflight, chain-id, dry-run default, `CONFIRM_BROADCAST=YES` gate), `script/MagicEdenDrain.s.sol` (nft/erc20 EIP-712 payload + forwardCall), `src/ReceiptNFT.sol`, `test/MagicEdenLiveFork.t.sol`, `unsigned_tx.json`, `foundry.toml`, vendored `lib/forge-std/`. Dry-run verified (`evidence/dry_run.log`); fork tests 9/9 pass; no keys/URLs in files. NO-GO does not require broadcasting this package; keep guarded as reference.
- If parent later obtains verified bids or valid marketplace API proof, re-run preflight/dry-run then `./run.sh nft --broadcast` with private RPC and `CONFIRM_BROADCAST=YES`. Rollback: single atomic tx; revert changes nothing; success leaves NFT in EOA to sell.

## 10. Verdict and reasoning

- **NO-GO — `no_go`.** Decisive numbers: live public marketplace evidence gives **best evidence-based net $4.82** after fees/royalties/9-tx gas (GoT actual 30d sale avg 0.000249 ETH vs 0.0008399 floor ask; XRC 0.0009444 floor ask with $0 7d volume; Merge no live floor/$0 7d volume; Escher 0.0002 floor ask/$0 7d volume), and **conservative expected net now $2.52** with 50% illiquidity haircut on zero-volume collections. Both are below $5; no live public bids or exact-token sales verified; OpenSea offers/listings/search require working API key (configured key invalid). Previous $5.86 GO used stale/unverified floors and 5% blanket haircut, omitted GoT 6% royalty and zero recent volume in 3/4 collections. All 9 tokens still owned/approved at block 26682799 and drain mechanism works, but profit <$5 threshold → NO-GO. What flips to GO: verified live bids/recent exact-token sales supporting >$5 net after all fees/royalties/gas (e.g., GoT sale at/near 0.00084 floor ask plus confirmed exits for XRC/Merge/Escher, or discovery of another live approved high-value transferable collection with verified bid), or a buyer commitment for any of the 9 tokens above ~$5.12 combined gross net of fees.
- Residual caveats: public bid depth not accessible without API key; notion that no bids exist is inferred from $0 7d volume and gated endpoints, not an exhaustive orderbook read. Confidence MEDIUM. If parent wants absolute $0 realizable, treat expected as $0 without a buyer; we report conservative $2.52 / best $4.82 both below $5.

## 11. Evidence index

- `evidence/pinned_block.json` — raw block 26682333 header.
- `evidence/chain_liveness.json` — latest block/gas/basefee.
- `evidence/raw_reads.json` — raw calls: codehashes, forwarder signer/trust, GU ownership/approval/tradability, Terraforms, WETH dust.
- `evidence/source_and_code.json` — verified source names/hashes, critical excerpts, cross-chain codehashes.
- `evidence/followup_ownership_and_royalties.json` — block 26682799 ownership/approval/royalty re-check for all 9 tokens.
- `evidence/opensea_got_stats.json` — raw public OpenSea GoT stats JSON (floor 0.0008399 ETH, 7d/30d sales data).
- `evidence/marketplace_verification.md` — live marketplace verification (floors, 7d volumes, recent sales, failed API/bid attempts, fee/royalty assumptions, revised math).
- `evidence/calculations.json` — revised calculations and exit-cost assumptions.
- `evidence/negative_controls_and_checks.md`, `evidence/liquidity_exit.md`, `evidence/unverified.md` — controls/caveats.
- `evidence/fork_tests.log`, `evidence/dry_run.log` — fork and dry-run logs.
