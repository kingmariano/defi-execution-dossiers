# EX-408 — Namoshi Name Service — Citrea

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** MEDIUM · **State checked at:** 2026-12-30T05:15:56Z / Citrea block 17252598 (hash `0x90697b9e340b34c36821285cdb12197eada82403357f2430683fbbb42fafaa16`)
**Dossier:** `extractables/executable_now/EX-408-namoshi-name-service-cross-tld-reclaim.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

Namoshi's `BaseRegistrar` keys ERC-721 ownership by `keccak256(label)` for both `.btc` and `.citrea`, while `Registry.owner(node)` is per-TLD. At a fresh Citrea mainnet pin (block 17252598) the live name `unique.citrea` is still owned in the Registry by `NameWrapper` and wrapped for victim `0x0994...8ee5`; `.btc` has zero registered names and `available(keccak("unique"), true) == true`. A fresh fork reproduces the full takeover: register `unique.btc` (paying 0.000247601668339927 cBTC = **$12.00** at live oracle BTC/USD $48,464.94), unwrap `.btc` (selector `0x0222b979`), then call `BaseRegistrar.reclaim(..., false)` to make `Registry.owner(unique.citrea)` the attacker.

**But there is no observable exit for name control:** no DEX pair, no Namoshi/Citrea marketplace orderbook or bid, no resale price; the Goldsky subgraph shows 144 `.citrea` registrations, zero `.btc` registrations, 151 wrapped domains, and only mint/wrap transfers. Realizable value is **$0**. All-in attack cost is $12.00 (6-char fee; $50.00 for 3-char) + ~$0.08 gas + ~$1.00 modeled funding = **$13.08**. **Expected net now = $0.00** (if executed, −$12.08 net on-chain); maximum realizable = **$0.00**. **NO-GO (`no_go`)**.

## 1. Dossier re-derivation against live state

Evidence: `evidence/live_state_raw.json`, `evidence/namewrapper_resolver_raw.json`, `evidence/subgraph_snapshot.json`, `evidence/fork/citrea_fork_freshpin.log`, `evidence/unique_registration_txs.json`.

- **Chain / pin:** Citrea mainnet chain ID **4114**. Fresh pin **17252598** (`eth_getBlockByNumber`), hash `0x90697b9e340b34c36821285cdb12197eada82403357f2430683fbbb42fafaa16`, timestamp 1798607756 (2026-12-30T05:15:56Z), base fee 1,000,000 wei, l1FeeRate 1,875,000,000. Dossier pin was 17230783 (hash `0xb6208bbcf648dd1f4bb2255958def1bd7029741cfebf1f15555056717e1a29b2`). Code/state were read at both pins via `https://rpc.mainnet.citrea.xyz` (public, no key). Latest advanced to 17253051 during checks.
- **Deployed code unchanged (old pin == fresh pin):** Registry `0x9fA2e2370dF8014EE485172bF79d10D6756034A8` 2,033 B `keccak 0x061689d738b30813f1219bc79c58f85c768e7590ec8ca1dcc76e7fbb9f157c5d`; BaseRegistrar `0xDB814a8C706e040F6615F37509ae3a38721577e8` 9,183 B `0x05d099e8e46fe787210b76b59a8ff08741e2e0fb4ba5654d9bea4d8a9ceabd70`; Controller `0xa08728ca65b6b980059dB463AD2714dfffa848cf` 12,494 B `0x34bf9a7e183df2ecd838dd1907af36bb4fd086481a6f27561652ed61d286a354`; NameWrapper `0xd141a197c8A68D9175C201229ae3bf5a7972e8b1` 23,844 B `0xe034baeb84199e0fb7ecc7a97d140745ec2800aacfef111c82ea46d1be705688`; Resolver `0x716342C3231A50B55522F16f55ed76B5Bf29df76` 8,388 B `0x71a215796e1bf600272f9f0bf50bfeb181be24dce9e006dfa85fe5973079a69f`; PriceOracle `0x6eb37645602835CEAd80a34d17B00029369d7C0d` 3,481 B `0xd523a0ddffec6748b26d3490406edac79bd090b23747716bd3a1e6750b89b7a0`. No proxies/upgrades observed.
- **Bug path in deployed code:** BaseRegistrar exposes `nameExpires(uint256,bool)` (selector `0x196d1d8c`), `available(uint256,bool)` (`0x8699b04d`), `reclaim(uint256,address,bool)` (`0xaacbefce`), and ERC-721 `ownerOf(uint256)` (`0x6352211e`) keyed by labelhash only. Controller `register(string,address,uint256,bytes32,address,bytes[],bool,uint16,bool)` (selector `0xcf015853`) accepts `isBTC` and calls NameWrapper register/wrap; NameWrapper exposes selector `0x0222b979` with `(uint256,address,address,bool)` and BaseRegistrar `reclaim(...,isBTC)` sets `Registry.setSubnodeOwner(root[isBTC], labelhash, owner)` after only the shared ERC-721 approval check. Registering the same label on the opposite TLD re-mints/overwrites the shared ERC-721 to NameWrapper; unwrapping transfers it to the attacker; reclaim then rewrites the other TLD's Registry node.
- **Live state (fresh pin):**
  - `Registry.owner(namehash("unique.citrea")) = 0xd141a197c8A68D9175C201229ae3bf5a7972e8b1` (NameWrapper); `resolver = 0x716342C3231A50B55522F16f55ed76B5Bf29df76`; `owner(unique.btc) = 0x0`.
  - `BaseRegistrar.ownerOf(keccak("unique")) = NameWrapper`; `nameExpires(label,false) = 1810004269` (2027-05-11T02:57:49Z); `nameExpires(label,true) = 0`; `available(label,false)=false`; `available(label,true)=true`.
  - `NameWrapper.balanceOf(0x0994feA13A3d771b9Af0ce5D465EdfC5AAee8ee5, namehash(unique.citrea)) = 1`; `getData` returns owner `0x0994...8ee5`, fuses `196608` (`0x30000`, not locked), expiry `1817780269` (includes grace); `ownerOf(tokenId) = victim`; `Resolver.addr(unique.citrea) = 0x0994...8ee5`.
  - `minCommitmentAge = 10 s`; `maxCommitmentAge = 86400 s`; `MIN_REGISTRATION_DURATION = 2419200 s`; `prices() = 0x6eb376...`; USD oracle `0xc555c100db24df36d406243642c169cc5a937f09` `latestAnswer = 4,846,494,000,000` (8 dp ⇒ BTC/USD **$48,464.94** updated 1798606027); Coinbase spot cross-check $48,686.80.
  - `rentPrice("unique",365d,true) = 247,601,668,339,927 wei = 0.000247601668339927 cBTC = $12.00`; `xai` (3-char) `= 1,031,673,618,083,356 wei = $50.00`; `test` (4-char) `= 515,836,809,041,678 wei = $25.00`; 5+ chars `$12.00`.
- **Fresh fork proof (`evidence/fork/citrea_fork_freshpin.log`, block 17252598):** `testRealNameTakeover` PASS (gas 646,219): before owner NameWrapper/resolver PublicResolver/victim ERC-1155 balance 1; attacker registers `unique.btc` OK, unwrap `unique.btc` OK, reclaim `unique.citrea` OK, Registry owner becomes attacker `0xA77aCC`, `setResolver` succeeds to `0xDEAD`, victim ERC-1155 balance remains 1. `testRandomReclaimAndUnwrappedVictim` PASS (gas 1,070,663): random reclaim fails, attacker reclaim before owning NFT fails, victim unwrap works, attacker `.btc` register overwrites BaseRegistrar owner to NameWrapper, attacker reclaim after register without owning NFT fails. Negative controls confirm the ERC-721 ownership check is enforced.

### Difference table (dossier vs live)

| Item | Dossier | Live at block 17252598 | Difference |
|---|---|---|---|
| Pin | 17230783 | 17252598 hash `0x90697b9e...` | +21,815 blocks; state unchanged |
| Code hashes | listed addresses | all six same runtime at both pins | none |
| `unique.citrea` ownership | Registry=NameWrapper, resolver=0x7163, BaseRegistrar owner=NameWrapper, expiry false=1810004269, true=0, victim ERC-1155=1 | identical | none |
| `.btc` namespace | zero names at old pin | subgraph at 17253276: 144 registrations all `.citrea`, 0 `.btc`; `available(unique,true)=true` | none |
| `unique` rentPrice | `249,023,793,825,819 wei` (~$12 at BTC $48,188.166342) | old pin reproduces `249,023,793,825,819`; fresh pin `247,601,668,339,927` = $12.00 at $48,464.94 | USD-pegged; BTC/USD moved |
| Unwrap selector | `0x0222b979 (bytes32 labelhash,address,address,bool)` | selector scan says first ABI type `uint256`; raw calldata identical (32-byte labelhash) | ABI type wording; behavior same |
| `reclaim` ABI | `(uint256,address,bool)` selector `0xaacbefce` | confirmed in bytecode; docs show outdated 2-arg `reclaim(uint256,address)` not present | docs outdated |
| Gain | "control of any existing name... can be transferred/sold" | no marketplace/DEX/bid; subgraph 144 regs/151 wrapped, no resale venue; $0 realizable | dossier omits exit; gain non-cash |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Citrea:** Ethereum ETH → swap to USDC/WBTC on Uniswap V3/CEX (fee/l1 gas) → Citrea **Bridge Hub** `https://mainnet.citrea.xyz/bridge` LayerZero route: USDC→USDC.e, WBTC→WBTC.e at 1:1, with optional **Refuel Gas** delivering native cBTC to the Citrea address (official docs: gas refuel only for same-asset LayerZero routes). Alternatives per official docs: **Squid Router** Ethereum↔Citrea (supports 4114 per docs app link), **Avail Citrea Fast Bridge**, **Stargate (LayerZero)** with destination gas drop, or Hyperlane+Swaps USDC/USDT→ctUSD (no refuel). Fallback for pure BTC route: CEX ETH→BTC, withdraw BTC, then **Symbiosis** (BTC→cBTC, small amounts) or **Atomiq** (Bitcoin on-chain ~2 conf/~20 min or Lightning instant); **Clementine** canonical bridge is fixed **10 BTC** per deposit, not economic for ~$12.
- **Gas-token acquisition:** cBTC delivered by LayerZero Bridge Hub gas refuel; or swap bridged USDC.e/WBTC.e→cBTC on Satsuma/JuiceSwap via Fibrous; fallback BTC→cBTC via Symbiosis/Atomiq. Minimum needed: 0.0002476 cBTC ($12.00) for the registration fee + ~0.000002 cBTC (~$0.08) gas = **~$12.08** on Citrea.
- **Citrea → ETH (repatriation):** there is no name sale market, so no proceeds exist. For any cBTC: swap cBTC→USDC.e/WBTC.e on Satsuma/JuiceSwap (Fibrous aggregator), then LayerZero Bridge Hub back to Ethereum USDC/WBTC and swap to ETH; or burn cBTC via Clementine to BTC (fixed 10 cBTC per withdrawal; optimistic payout ~12 h, 9.9999976 BTC per 10 cBTC; operator fallback 9.97 BTC after 12 h; Bitcoin dust UTXO ~0.0000033 BTC) then sell BTC for ETH via CEX; smaller amounts via Symbiosis/Atomiq. Failure modes: LayerZero message/bridge failure, refuel not available on some routes, shallow Citrea swap pools, CEX KYC/minimums. Fallbacks: CEX BTC sale, Rango/Fibrous route.
- **Exact Bridge Hub/Squid quote/minimum:** `UNVERIFIED` — no keyless public quote endpoint for Citrea found; docs-based route only. Modeled one-way funding overhead **$1.00** (Ethereum L1 gas + swap/bridge fee + Citrea swap). Even a pessimistic $5 overhead leaves all-in $17.08 < $500. **Net repatriated value = $0** (no exit for name control).

## 3. Private mempool / front-running

- Citrea has a ZK-rollup sequencer with a Reth-based public mempool; **no Flashbots Protect, MEV Blocker, bloXroute, Merkle, Titan or builder private relay verified for Citrea**. Submit directly to the official sequencer RPC `https://rpc.mainnet.citrea.xyz` or your own full node with a modest priority fee; do not broadcast the commit preimage.
- Copycat/front-run analysis: commit tx leaks only `commitment` (hash of name, owner, secret, resolver, data, fuses, isBTC); after 10 s the register tx reveals the preimage but the commitment binds `owner=attacker`, and `register` cannot redirect owner. A copycat who copies `register` pays the protocol fee for the attacker's registration. After register, the shared ERC-721 sits at NameWrapper; the attacker's unwrap call (only ERC-1155 token owner can call) transfers it to attacker; `reclaim` requires ERC-721 owner/approval. Front-running the reveal requires guessing the secret/collision or paying for the attacker's registration; **ordering risk low**. Main residual race is a copycat hijacking the NameWrapper ERC-1155 mint at registration? No: `owner` is bound in the commitment and passed as the wrapped owner; cannot be changed. Worst-case loss if front-run/reverted = gas + fee only (no private key/principal risk).

## 4. Flashloan feasibility

Every hypothesis was tested with live state and exact arithmetic; required asset is **native cBTC** for registration fee + gas (~0.000249 cBTC ≈ **$12.08**).

1. **Atomic flashloan of required asset:** No native-cBTC flashloan provider verified on Citrea. Citrea lending is Aave-V3-architecture Zentra (ERC20 markets wcBTC/USDC/ctUSD; frontend showed ~$13k total supply) plus Morpho per Citrea blog; those lend ERC-20 only. Even if a wcBTC flashloan existed, the exploit output is **non-fungible name control (ERC-721/ERC-1155/Registry ownership)**, not cBTC; there is no same-tx cash inflow to repay the loan. So atomic flashloan is **not repayable/feasible**, independent of lender liquidity. Interface math: repay = borrowed + fee (e.g. Aave 0.05% = 0.0001238 cBTC ≈ $0.006) but output token balance increase = 0 cBTC; cannot repay without pre-existing cBTC.
2. **Acquisition-only flashloan:** Borrowing ~$12 wcBTC to pay the fee leaves a debt due in wcBTC at end of tx with no proceeds; no exit market to repay later. Not viable.
3. **LP/receipt/PT token flashloan:** Not applicable — Namoshi names are ERC-721 BaseRegistrar NFTs and ERC-1155 NameWrapper tokens, not LP/receipt/PT tokens; no lending or flashloan market for them.
4. **Flashloan + collateralized loop:** Not applicable — no yield-bearing receipt/collateral and no revenue stream; loop only adds debt with zero cash output. Exact net would be negative by fee plus cost.
5. **Cross-chain / non-atomic variant:** The path is naturally non-atomic (commit tx, wait >=10 s, then register/unwrap/reclaim). Best funding is self-funded ~$12.08 from existing BTC/cBTC or ETH→Citrea route; no atomic flashloan can span the 10 s wait. Self-funded capital is dust under the $500 budget.
6. **Final determination:** **unnecessary** (capital $12.08 is dust vs $500) **and impossible to self-repay atomically** because output is non-fungible; `flashloan_feasible=false`, `flashloan_provider="none (no native cBTC provider verified; unnecessary — $12.08 dust; non-fungible output cannot repay atomic flashloan)"`, fee $0.
   - Fork proof: fresh fork at 17252598 reproduced full exploit with `vm.deal(ATTACKER,100 ether)` (fork test); no flashloan used/needed. Negative controls revert. No feasible lender fork test possible/needed because amount is dust and repayment from output is impossible.

## 5. Minimum capital and loopability

- **All-in minimum (unique, 6-char):** registration fee 0.000247601668339927 cBTC = **$12.0000**; gas at pinned rates: commit 44,761 gas × 1,000,100 wei + 30 × 1.875e9 L1 = 101,015,476,100 wei ($0.0049); register 445,076 gas × 1,000,100 + 302 × 1.875e9 = 1,011,370,507,600 wei ($0.0490); post-register estimate 156,382 gas + 150 diff = 437,647,638,200 wei (~$0.0212) — total gas **1,550,033,621,900 wei = 0.000001550 cBTC ≈ $0.0751**; funding overhead modeled **$1.00**; total **$13.08** (all-in on-chain cost $12.075). 3-char `xai` total ≈ **$51.08** (fee $50.00 + $0.075 + $1.00).
- **Fits $500?** Yes, $13.08 << $500. `min_capital_usd = 13.08` (all-in, incl. modeled bridge/swap); on Citrea only ~$12.08.
- **Loopability:** Not a stream; each name is one-shot and registration fee is paid to the protocol. Attacker could repeat for other `.citrea` names (all 144 `.btc` labels free currently), but each costs $12–$50 and yields $0 observable exit, so cumulative net becomes increasingly negative: loop N ⇒ cumulative net = −N×$13.08 (6-char) at $0 exit; no break-even. Stop condition: do not start. Binding constraint: **no exit/buyer**. Not loopable (`loopable=false, loops=0`).

## 6. Maximum profit and siblings

- **Optimized size / max extractable:** every target yields non-fungible name control; no liquid exit ⇒ realizable **$0**; maximum extractable net now = **$0** (best action is no execution; if executed net = −$12.08).
- **Sibling table:**

| Target | Chain | Address | TVL/liquidity | Est. extractable | Status | Evidence |
|---|---|---|---|---|---|---|
| Namoshi `.citrea` names (144 regs) | Citrea 4114 | BaseRegistrar `0xDB814a...` / NameWrapper `0xd141...` | 0 exit liquidity; no DEX/marketplace bid | $0 | Targetable (all `.btc` labels free) but NO-GO economic | `evidence/subgraph_snapshot.json`, `live_state_raw.json` |
| Namoshi `.btc` namespace | Citrea 4114 | same | 0 names, 0 exit | $0 | Empty; mirror works only after a `.btc` name exists | `live_state_raw.json`, subgraph |
| Namoshi other chains | none | none | 0 | $0 | Docs list Citrea mainnet only; wave-60 recon found 27 contracts all created by one EOA on Citrea; no other chain deployment | `docs.namoshi.xyz/contracts/overview`, wave results |
| Candidate labels (e.g. `xai` 3-char, `000`, `usa`, `dubai`, `upbit`, `vietnam`, `southkorea`, `apple`, `orangecat`) | Citrea 4114 | same | 0 observable bid | $0 | All cost $12–$50 to register; no buyer | `evidence/siblings.json` |

- **Arithmetic shown:** 6-char unique cost $12.00 + $0.075 gas + $1 funding = $13.08; 3-char cost $50.00 + $0.075 + $1 = $51.08. Need observable sale net > cost + $5 ⇒ >$18.08 (6-char) or >$56.08 (3-char). None exists. Caps: no exit market, no protocol-held funds (checked Registry/BaseRegistrar/NameWrapper/Resolver/Controller/Oracle balances: all 0 native; controller fee is paid out to protocol owner, not refundable), legal/regulatory risk of extortion/phishing.
- **Overlap check:** See `evidence/overlap_check.json`. `pocs/INDEX.csv` (416 rows), all existing `EX-*` reports, `extractables/` searched for Namoshi/Citrea/BaseRegistrar/NameWrapper/TLD. Only EX-408 matches. Non-duplicates: **EX-399 ENS Ethereum** (Graveyard stale resolver; different chain/contracts/mechanism) and **EX-397 Dusk Domains** (marketplace offer payout; different chain/contract). Also checked known Wave-3 overlap pairs EX-400/EX-401 vs EX-51 (fan.fun/HyperEVM) and EX-371 vs EX-150 (Poolz/BSC): neither intersects Namoshi/Citrea; no conflict. No duplicate GO conflict.

## 7. Timing, locks and maturity

- **Gate:** no time/oracle/keeper gate on the exploit itself beyond controller commit-reveal: `commit` then wait `minCommitmentAge = 10 s` then `register` (as long as name is available on the chosen TLD), then `unwrap`/`reclaim` immediately. Fully permissionless and can be done in any block after the 10 s wait; no capital lock beyond the paid registration fee. Not a time-accruing stream; no maturity gate.
- **Victim expiry:** `unique.citrea` expires 1810004269 = **2027-05-11T02:57:49Z** (131.9 days after fresh pin), grace until 2027-08-09T02:57:49Z. Attacker's new `.btc` registration would be 365 days from execution (~2027-12-30). Even if a buyer appeared later, the victim can contest/recover only by racing the same bug; no lock-based maturity.
- **Dated calendar (if one ignored NO-GO):** T0 2026-12-30 05:xx UTC commit tx → T0+≥10 s register `unique.btc` (pay ~$12) → same block/next tx unwrap `.btc` → next tx reclaim `.citrea` → T0+~1 min attacker Registry owner; exit: **no venue/buyer exists**, so no dated exit; value $0. If targeting 3-char `xai`, fee $50. No way to shorten or bypass the cost; discount system requires referral/NFT/whitelist not held (unverified whether any discount would reduce fee below $12; even zero fee leaves $0 exit).

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: owner/upgrade/pause of Namoshi contracts changes state or adds check | L | H | Re-read code hashes/owner/state at fresh pin; contracts immutable/non-proxy in observed code; execute promptly if ever GO | State can change via admin/owner upgrades of unverified source; monitor |
| Smart contract: selector/ABI mismatch (NameWrapper `0x0222b979`, reclaim `0xaacbefce`) | L | H | Fresh fork + `run.sh` dry-run reproduce exact raw selectors; code hashes pinned; preflight checks | Unverified source (`is_verified=false`); behavior proven on fork |
| Market/liquidity: **no observable exit for name control** | H | H | Count only observable DEX/marketplace bid; none exists ⇒ $0; NO-GO | Private OTC buyer could exist but unverified/not counted |
| Market: registration fee is USD-pegged; BTC/USD move changes wei amount | M | L | Live `rentPrice` preflight; fee $12–$50; quote updates | Fee could rise with BTC; still small vs $500 |
| Execution: commit-reveal timing (<10s) or RPC failure | M | L | Two-phase script waits 15s; preflight checks `minCommitmentAge`; abort on revert | Re-send with fresh secret/label if commit expires (max 86400s) |
| MEV/front-run: public mempool copycat | L | L | Commit hides preimage; commitment binds owner; direct official sequencer RPC/own node; priority fee | Copycat can't change owner; can only waste own fee or race after reveal if secret leaked |
| Bridge/funding: LayerZero Bridge Hub/Squid quote/delay/refuel failure | M | M | Modeled $1; fallbacks Squid/Rango/Stargate/Atomiq/Symbiosis/CEX; exact quote UNVERIFIED | Bridge contract/delay risk; small amount $12–$50 |
| Regulatory/legal: hijacking a third-party name/resolver, extortion/ransom/phishing | H | H | Do not broadcast; NO-GO; if ever GO use legal counsel and only lawful buyer/assignment | High: unauthorized takeover can be unlawful in many jurisdictions |
| Counterparty: Namoshi deployer/controller owner can pause/withdraw or fix | M | M | Live preflight code/state; monitor; act atomically | Deployer EOA `0x4f0B...` owns contracts, can change controller/oracle |
| Token behavior: cBTC is native gas token; BaseRegistrar ERC-721 / NameWrapper ERC-1155 quirks (fuses) | L | M | Fork-tested with fuses/owner checks; deal native cBTC only in simulation; no ERC20 transfer needed | Fuses on target v1 `0x30000` not blocking; source unverified |
| Oracle: BTC/USD oracle manipulation/change | L | L | Fee quoted live; only affects cost ~$0.1, not $5 threshold | Stale oracle could change fee slightly |

- **Worst-case loss:** if executed and no buyer, loss = registration fee + gas + funding = **$13.08** for 6-char ($51.08 for 3-char); no locked funds beyond the non-refundable registration fee; if tx reverts only gas (~$0.08) + bridge funding ~$1.00. Cannot lose more than ~$13–$51 unless paying more names (each adds negative net). No principal/loan exposure.

## 9. Execution package

Files and purpose are in `broadcast/README.md`. Quick reference:

- `broadcast/src/NamoshiCrossTld.s.sol` — guarded Foundry script (dry-run default via `PHASE=dryrun`, `CONFIRM_BROADCAST` gate, `PRIVATE_KEY` env only, commit/execute phases).
- `broadcast/test/NamoshiCrossTld_fresh.t.sol` — fresh-pin fork exploit+controls (pin 17252598).
- `broadcast/run.sh` — preflight + dry-run default; `broadcast/submit.sh` — explicit broadcast wrapper.
- `broadcast/unsigned_txs.json`, `broadcast/build_unsigned_txs.py` — unsigned 4-step tx template/regenerator.
- Commands:
  ```bash
  cd execution-campaign/reports/EX-408-namoshi-name-service-cross-tld-reclaim/broadcast
  RPC_URL="<Citrea mainnet RPC>" ./run.sh --dry-run
  # broadcast only if verdict flips (NO-GO): set PRIVATE_KEY, SECRET_HASH,
  # CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX408, ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_EX408_NO_MARKET
  ```
- Preflight/abort conditions: chain 4114; all 6 code hashes; victim state/availability; dry-run must end with `target_registry_owner_after == attacker`; abort on missing consent/env.
- Simulation/fork evidence: `evidence/fork/citrea_fork_freshpin.log` (both tests PASS) and `evidence/run_dryrun.log` (full `run.sh --dry-run` preflight+simulation).
- Private-mempool route: official Citrea sequencer RPC `https://rpc.mainnet.citrea.xyz` / own node, priority fee; no relay verified.
- Rollback/exit plan: no on-chain rollback; if executed attacker controls Registry node; can set resolver/owner back to NameWrapper voluntarily; no cash exit. If any tx reverts only gas lost.

## 10. Verdict and reasoning

**NO-GO (`no_go`, confidence MEDIUM).** Decisive verified facts: (1) the vulnerability is real and live at block 17252598 (code hashes unchanged, victim `unique.citrea` still wrapped, .btc label available, fresh fork PASS with negative controls); (2) **realizable value is $0** — no DEX pair, no marketplace orderbook/bid, no resale activity; subgraph shows 144 `.citrea` regs, 0 `.btc`, all transfer activity mint/wrap only; (3) executing costs **$13.08** all-in for 6-char (`unique`) and **$51.08** for 3-char (`xai`) — fee $12/$50 + gas $0.075 + modeled funding $1; (4) cash requires an off-chain buyer/ransom/future victim payments (victim action, not current on-chain value) and carries high legal risk. Expected net now = **$0**; maximum realizable = **$0**; if executed net on-chain = **−$12.08** (6-char). 

**What would flip the verdict:** an observable, independently verifiable buyer/marketplace bid or DEX/orderbook exit paying **> $18.08 net** for `unique.citrea` (or >$56.08 for 3-char `xai`, >$31.08 for 4-char), or protocol-held/refundable funds or another cash flow > cost + $5 tied to Registry ownership, or a zero/near-zero registration fee plus a cash exit. No such exit exists now. Residual caveats for parent: bridge quote unverified (model $1), source unverified on Blockscout (behavior proven on deployed bytecode/fork), exact unwrap function name unknown though selector and calldata verified, off-chain private buyers not observable and not counted.

## 11. Evidence index

- `evidence/live_state_raw.json` — raw JSON-RPC calls/responses at old pin 17230783 and fresh pin 17252598: chain id, blocks/hashes/timestamps, code for all 6 contracts, balances, registry owner/resolver, BaseRegistrar ownerOf/nameExpires/available, NameWrapper balance, controller min/max commitment age, prices, rentPrice quotes for `unique`/`abc`/`xyz`/`test`, oracle price getters, USD oracle round data.
- `evidence/namewrapper_resolver_raw.json` — raw calls: NameWrapper `getData(unique.citrea)` (owner victim, fuses 0x30000, expiry 1817780269), `ownerOf`, Registry owner, resolver `addr`, BaseRegistrar owner/expiries.
- `evidence/subgraph_snapshot.json` — Goldsky Namoshi subgraph snapshot (meta block 17253276): 295 domains, 144 registrations all `.citrea`, 0 `.btc`, 151 wrapped domains; registration list.
- `evidence/unique_registration_txs.json` — live unique registration commit/register txs (gas 44,761/445,076; L1 diff 30/302; l1_fee_rate 2.8125 gwei) used for gas/L1 analog; not broadcasts by us.
- `evidence/economics.json` — all-in cost arithmetic, fees, gas, exit value $0, flashloan analysis, min capital $13.08.
- `evidence/dossier_reconciliation.json` — detailed dossier-vs-live differences and wrong claims.
- `evidence/overlap_check.json`, `evidence/siblings.json` — sibling/duplicate search across 416 dossiers and reports; 144 target labels; no other chain deployment.
- `evidence/citrea_bridge_docs_excerpt.md` — official Citrea bridge route excerpts (fetched 2026-12-30).
- `evidence/fork/citrea_fork_freshpin.log` — fresh fork tests PASS at 17252598 (2/2).
- `evidence/run_dryrun.log` — `run.sh --dry-run` preflight+full simulation output.
- `broadcast/` — guarded package (`README.md`, `run.sh`, `submit.sh`, `foundry.toml`, `src/NamoshiCrossTld.s.sol`, `test/NamoshiCrossTld_fresh.t.sol`, `unsigned_txs.json`, `build_unsigned_txs.py`).
- **UNVERIFIED:** exact LayerZero Bridge Hub/Squid quote/minimum/fee for ETH→Citrea; exact unwrap function name (selector `0x0222b979` behavior verified; Blockscout source unverified); exact L1 diff size for unwrap/reclaim; any off-chain buyer/bid for Namoshi names. None changes NO-GO.
