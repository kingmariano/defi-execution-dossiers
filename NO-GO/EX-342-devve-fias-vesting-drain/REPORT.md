# EX-342 — DevvE — Ethereum (Fias vesting proxies)

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-30T04:20:59Z / Ethereum block **26,740,698** (`0xab60d7b7a5b6f063a305b33304b736a80627a65d5c4089d0d2c1cff164d188bb`)
**Dossier:** `extractables/conditional/EX-342-devve-fias-vesting-drain.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- The deployed vesting code bug is **real and unchanged** at fresh block 26,740,698: `addInvestorDetails`/`addAirdrop` omit `amount` from the EIP-712 hash and write `Investors[_signer.userAddress]`, while `withdrawTokenfunction`/`withdrawAirdropfunction` never check `msg.sender == _signer.userAddress` and pay `msg.sender`. A fresh fork test at 26,740,698 re-drained `0x2e76...` from `223.169185050960000119` FIAS to `1` raw unit when impersonating historical investor ALICE.
- **Decisive blocker 1 (role):** the withdrawal pays `msg.sender` after reading `Investors[msg.sender]`; the add step writes `Investors[ALICE]`. A fresh helper EOA `BOB` alone cannot withdraw (`Investors[BOB]` is zero) — the fork negative control `test_freshEOBCannotWithdraw` PASSES. The attacker must control an **existing whitelisted investor address** (e.g. ALICE `0x83A7...`); we have no such key.
- **Decisive blocker 2 (economics):** the dossier said FIAS had zero DEX liquidity, but it missed a DODO DVM pool `0xde599d...` (0.042915 WETH + 10.823M FIAS reserve, zero 24h trades). Live `querySellQuote` for the entire stolen 1,256.079446 FIAS pays only **0.000004481824847168 WETH = $0.00689** at ETH $1537.45. All other checked pools have zero liquidity / no pair. Gas for the 6 calls is ~**0.000122 ETH = $0.19**; net if executed ≈ **-$0.18**. Realizable max net = **$0**.
- **Verdict: NO-GO (`no_go`)** — requires an existing-investor role we do not have, and even with it the all-in net is negative and far below $5.

## 1. Dossier re-derivation against live state

- **Chain / pin:** Ethereum mainnet chain id 1; fresh pin block **26,740,698**, timestamp **2026-12-30T04:20:59Z**, base fee **107,642,725 wei** (0.1076 gwei). Dossier pin was 26,729,567; fresh pin is 11,131 blocks later.
- **Deployed code / proxies (raw `eth_getStorageAt` at implementation slot `keccak256("org.smartdefi.implementation.address")` = `0x…`, proxies 1,247 B (DevvDrop 806 B); implementation sizes 11,507 / 10,127 B):**
  - FiasPrivateVestingProxy `0x2e76e0B3bb0A71EC913e12a99e5B8CC2F71207Fd` → impl `0xE53B5021D5d3864F811d6b2d982D5c099238056A`, impl codehash `0x0f8509915e627ea579fc07a51814ed4ee1f6c41b9d611ecaba37f9fa6ecaf4bc`.
  - FiasSAFTVestingProxy `0x7A9ECcc3ED80bd0f028044e1fdEA05ee5655A4C8` → impl `0x7c701512FFC8C912bE92A4f054d93cf5AD87e452`, codehash `0xa35c00edc16633f0e87b9bd110f4dc8cf0a9b1e9d7755638729633f1451998fc`.
  - FiasDevvDropVestingProxy `0xC2A0dB4d8dd48db343CFe4Ae151AC975F5A08a75` → impl `0xfd24629ebd30F82F8c4a1a6bC098fd2321b44BDb`, codehash `0xd0b38a16ddd2bd217092ece006bdf1d1db0e7a026935e8ee873489ff9410d9b9`.
  - Zero-balance family at fresh pin: FiasPublicVestingProxy `0xbd62...` (impl `0xf33f...`, 11,642 B) and old DevvDrop `0xCc43...` (impl `0xffBa...`) both hold 0 FIAS.
  - FIAS token `0x1d64231E179f074BAA3f22d44a6Ca3a2670b2709`: 18 decimals, totalSupply 200,000,000 FIAS, codehash `0x2b30a0b9ae48a390428cd03ee10ced0e5fc6b94fae4c8078095dd15e79918048`.
- **Live balances (raw, `balanceOf(FIAS)` at pin):**

| Proxy | Raw FIAS | FIAS |
|---|---:|---:|
| `0x2e76...` Private | 223,169,185,050,960,000,119 | 223.169185050960000119 |
| `0x7A9E...` SAFT | 1,025,586,049,883,640,000,357 | 1,025.586049883640000357 |
| `0xC2A0...` DevvDrop | 7,324,211,111,111,112,170 | 7.324211111111112170 |
| **Total** | **1,256,079,446,045,711,112,646** | **1,256.079446045711112646** |

- **Bug path (verified source, Etherscan verified v0.8.25):** EIP-712 type hash is `"Signer(address userAddress,address contractAddress,uint256 id,uint256 timestamp)"` (no `amount`, no function binding). `addInvestorDetails(uint amount, Signer _signer)` checks `!usedNonce[msg.sender][_signer.timestamp]`, `getSigner(_signer)==signer`, `!isUserAdded[msg.sender]`, then writes `Investors[_signer.userAddress] = investor` with arbitrary `amount`. `withdrawTokenfunction(Signer _signer)` has `require(isStart = true)` (assignment typo), checks `block.timestamp >= TGEStartDate`, `!usedNonce[msg.sender][ts]`, `getSigner==signer`, then reads `Investors[msg.sender]` and `safeTransfer(msg.sender, totaltokens)` — **no `msg.sender == _signer.userAddress`**. `amount + floor(amount*17/100)` at full vest means `amount = balance*100/117` sweeps the vault. `FiasDevvDropVesting` has the same `addAirdrop`/`withdrawAirdropfunction` structure.
- **Fresh fork proof at 26,740,698 (`evidence/fias_fresh_fork.log`):**
  - `test_existingInvestorDrainStillWorks` PASS: `private_before: 223169185050960000119` → `private_after: 1` using historical signatures + `vm.prank(ALICE)` for withdrawal after helper BOB adds with ALICE's signature.
  - `test_freshEOBCannotWithdraw` PASS: fresh BOB calls `addInvestorDetails(amount, sigAlicePrivate)` (succeeds; marks `isUserAdded[BOB]` and `Investors[ALICE]`), then BOB's own `withdrawTokenfunction(sigOtherPrivate)` reverts because `Investors[BOB]` is zero; changing the signer's `userAddress` to BOB also fails `getSigner` recovery. This is the decisive role blocker.
  - Historical signatures all recover signer `0xeee499c5691439cd88d0419EC216D1c4bAc942f7` at fresh pin; `usedNonce(ALICE, otherPrivateTs/otherSaftTs/otherDropTs) = 0`; helper nonce `usedNonce(freshHelper, aliceTs)=0` (raw in `evidence/state_eth_26740698.json`).
- **Timing/pause:** TGEStartDate `1718121428` (2024-06-11), vestingEndTime `1731686228` (2024-11-15), intermediaryPercentage 17, initialPercentage 0, signer `0xeee499...`, owner `0x9915b9...`; all expired long before pin, so no timing lock. No proxy upgrade/pause observed (implementation slots stable and codehashes match dossier).

**Dossier vs live reconciliation**

| Claim | Dossier said | Fresh live (block 26,740,698) | Difference / correction |
|---|---|---|---|
| Proxy balances | 223.169185 / 1025.58605 / 7.324211 FIAS | byte-identical raw balances | none |
| Impl code | unchanged since 2024 | codehashes match dossier family; fork positive PASS | none |
| FIAS exit | "no active DEX liquidity; Uni V3 pools 0; DexScreener no pairs; USD realization 0" | missed **DODO DVM pool `0xde599d...`** with 0.042915 WETH + 10.823M FIAS; `querySellQuote(1,256.079446 FIAS)=0.000004481824847168 WETH = $0.00689`; Uni V3 0.3%/1% liquidity=0; Uni V2/Sushi pairs absent; DexScreener pairs=null; zero 24h pool trades | **Dossier wrong that there is no exit**; actual gross is $0.0069, still far below gas and <$5 |
| Attacker role | "unprivileged existing-investor theft; any existing investor can drain; brand-new EOA cannot" | Withdrawal sends to `msg.sender` and reads `Investors[msg.sender]`; add writes `Investors[ALICE]`. Fresh EOA cannot withdraw; must control ALICE/another historical signer address | Headline "unprivileged" is misleading — requires existing-investor key (privileged role we do not have) |
| Gas | "few hundred thousand gas" | 3-proxy PoC sequences ≈1,002,833 gas + 6 tx intrinsic 126k ≈1.13M gas; at base fee 107.64M wei ≈0.000122 ETH | gas is ~$0.19, ~27× the $0.0069 gross exit |
| ETH/USD | $3,000 in dossier | Coinbase spot $1,537.45 at 2026-12-30T04:15Z | valuation uses $1537.45; does not change NO-GO |

## 2. Cross-chain funding and repatriation (ETH treasury)

- Ethereum mainnet is the treasury chain: **no bridge is needed** to reach the target or return ETH; gas is paid directly from ETH treasury.
- Profit asset FIAS cannot be economically repatriated because the target itself is Ethereum mainnet; its only observable exit is DODO DVM `0xde599d33...` (WETH/FIAS PMM) which quotes `0.000004481824847168 WETH` for the full 1,256.079446 FIAS (`$0.00689` at ETH $1537.45). No FIAS bridge pool was found; DexScreener returned `pairs: null` across indexed chains; DefiLlama `/protocol/devve` lists only Ethereum.
- Minimum funding: if an investor key existed, only Ethereum gas (~0.00013 ETH ≈ $0.20) is needed; no token acquisition, no bridge, no flashloan. Fits $500 trivially but economics are negative.

## 3. Private mempool / front-running

- **Ethereum mainnet:** use a private transaction route, not the public mempool: Flashbots Protect RPC `REDACTED` (or MEV Blocker `https://rpc.mevblocker.io`, bloXroute); submit raw signed txs via `eth_sendRawTransaction` to `$PRIVATE_RPC_URL` (env only; e.g. `cast send --rpc-url "$PRIVATE_RPC_URL"` or Foundry `forge script ... --rpc-url "$PRIVATE_RPC_URL" --broadcast`). Our `broadcast/submit.sh` respects `PRIVATE_RPC_URL`.
- Copycat analysis: if an investor key is used, the add tx writes `Investors[ALICE]`; a copycat could try to overwrite `Investors[ALICE]` with their own amount only if they also have a valid signature whose `userAddress=ALICE` (they don't need our key to call add, because add accepts any valid historical signature for ALICE, and `isUserAdded` is per-caller). Wait — a copycat could call `addInvestorDetails(amount, aliceSig)` from their own fresh helper after seeing our add? This writes `Investors[ALICE]` again (overwrites with same/higher amount) and marks their helper. Then our ALICE withdraw would still pay ALICE (us), so no theft; they cannot redirect to themselves. The only value is at ALICE; private relay is still preferred to avoid gas wars/overwrites. For a third party without ALICE key, the transactions are useless; worst case our two txs land and pay us (net negative), no theft of principal.

## 4. Flashloan feasibility

1. **Atomic flashloan of required asset:** **unnecessary** — the exploit requires **zero principal** (only gas ~1.13M gas ≈0.000122 ETH ≈ $0.19). There is no borrowed asset to repay; borrowing would add a fee with no benefit. Separately, no flashloan can supply the required **existing-investor signer/private key**; the blocker is authorization, not capital.
2. **Acquisition-only flashloan:** no token acquisition is required to call add/withdraw; the 1,256 FIAS is pulled from the vesting contracts by `withdrawTokenfunction`. Not applicable.
3. **LP/receipt/PT token flashloan:** no LP/receipt/PT token represents the vesting claim; `Investors`/`AirDrops` are internal mappings keyed by address. Not applicable.
4. **Flashloan + collateralized loop:** no lending market on Ethereum supplies the missing authorized investor identity; own capital needed is dust gas only. Not applicable.
5. **Cross-chain / non-atomic variant:** none; exploit is a single-chain, two-tx (per proxy pair) sequence on Ethereum. Best funding is ETH gas from treasury; non-atomic status does not help the role gate.
6. **Final determination:** **unnecessary** (capital is dust: ~$0.19 gas); `flashloan_feasible=false`, `flashloan_fee_usd=0`, provider note in `verdict.json`. Even so, gross exit $0.0069 < gas, and the role gate blocks execution.

## 5. Minimum capital and loopability

- **All-in minimum:** only Ethereum gas if the attacker already holds an existing investor key: ~1.13M gas × 107.64M wei = 0.000122 ETH ≈ **$0.19** (assuming base fee at pin; current base fee may vary). No principal, no flashloan fee, no bridge, no token acquisition. Fits $500 with enormous headroom.
- **Not loopable:** the bug drains each proxy's entire FIAS balance once; after the three funded proxies are drained (total 1,256.079446 FIAS) there is no recurring emission or time-accruing stream. Two other family proxies hold 0 FIAS and would only be drainable if re-funded. Loop count = 0 profitable loops.
- **Binding constraint:** role gate (existing investor key) and exit value ($0.0069 gross < $0.19 gas). Stop condition: never execute.

## 6. Maximum profit and siblings

- **Optimized size / max:** there is no size parameter; the maximum nominal drain is 1,256.079446 FIAS across the three proxies. Live exit quote (DODO DVM) for all of it is **0.000004481824847168 WETH = $0.00689**, below gas (~$0.19), so maximum **net** realizable = **$0** (gross nominal $0.0069 only).
- **Arithmetic:** `querySellQuote(1,256.079446045711112646e18) → (4,481,824,847,168 WETH wei, mtFee 99,596,107,714)`; 4.481824847168e-6 WETH × $1537.45 = $0.006891. Gas: PoC 3 tests sum 1,002,833 gas + 6×21k intrinsic ≈1.13M; ×107,642,725 wei = 0.0001216 ETH = $0.1870. Net = $0.0069 − $0.1870 = **-$0.1801**.
- **Sibling table:**

| Target | Chain | Address | TVL / liquidity | Estimated extractable | Status | Evidence |
|---|---|---|---|---|---|---|
| FiasPrivateVestingProxy | Ethereum | `0x2e76e0B3bb0A71EC913e12a99e5B8CC2F71207Fd` | 223.169185 FIAS | $0.0012 gross (796,367,341,317 WETH wei) | live bug; fresh-fork PASS with existing investor key; needs investor role | `state_eth_26740698.json`, `dodo_sellquote.json`, `fias_fresh_fork.log` |
| FiasSAFTVestingProxy | Ethereum | `0x7A9ECcc3ED80bd0f028044e1fdEA05ee5655A4C8` | 1,025.58605 FIAS | $0.0056 gross (3,659,477,855,716 WETH wei) | same family; same role gate | `state_eth_26740698.json`, `dodo_sellquote.json` |
| FiasDevvDropVestingProxy | Ethereum | `0xC2A0dB4d8dd48db343CFe4Ae151AC975F5A08a75` | 7.324211 FIAS | $0.00004 gross (26,136,578,163 WETH wei) | same family `addAirdrop` variant; same role gate | `state_eth_26740698.json`, `dodo_sellquote.json` |
| FiasPublicVestingProxy | Ethereum | `0xbd6202be3a7618f48b912b0f2f0e226005a81dc1` | 0 FIAS | $0 | live code same pattern; unfunded | `state_eth_26740698.json` |
| old FiasDevvDropVestingProxy | Ethereum | `0xCc439b2DdDA74591d8f0779e6AC4d8Fd033f4B3A` | 0 FIAS | $0 | unfunded | `state_eth_26740698.json` |
| Other chains (DevvE/FIAS) | — | DefiLlama `/protocol/devve` lists Ethereum only; DexScreener FIAS pairs null | none found | $0 | no cross-chain sibling | `state_eth_26740698.json` (external_apis), UNVERIFIED partial |
| DODO DVM pool (exit) | Ethereum | `0xde599d33b23231fcd144e53b87612d20ac6cca9e` | 0.042915 WETH / 10.823M FIAS; zero 24h trades | buyer-side exit; not an extraction target | live; quote verified | `dodo_sellquote.json`, `dodo_read.json` |

- **Caps:** token exit liquidity (DODO 0.043 WETH reserve, but our 1,256 FIAS is only 0.0116% of FIAS reserve and yields $0.0069), gas ($0.19), and role gate.
- **Duplicate/overlap check:** `pocs/INDEX.csv` (416 rows) has only EX-342 for DevvE/FIAS; grep across `execution-campaign/reports/` found no prior EX report touching DevvE/FIAS proxies (`0x2e76`, `0x7A9E`, `0xC2A0`, FIAS token). No duplicate GO; this is the only dossier.

## 7. Timing, locks and maturity

- **Best execution window:** none profitable. All gates already open: TGEStartDate 2024-06-11, vestingEndDate 2024-11-15, contract `isStart` bug assignment makes `withdrawTokenfunction` pass. Trigger is immediate if an authorized investor key exists; no oracle/epoch/victim gate.
- **Locks >24h:** none. The attacker's only "lock" is the requirement to control an existing investor address (not time-based). No maturity date.
- **Dated calendar:** T0 (any time) add via helper → withdraw immediately if investor key held → sell FIAS on DODO for $0.0069; net -$0.18; do not execute.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: proxy upgrade/fix/pause removes bug | L | H | Verified impl slots/codehashes at fresh pin; fresh fork positive PASS; `owner`/`signer` unchanged; abort if codehash/impl changes | Low |
| Role/authorization: fresh EOA cannot receive; requires existing investor key | H | H (blocks) | Negative control fork PASS; only execute if you genuinely control historical investor address; not available to this campaign | **Blocking; residual high** |
| Market: FIAS exit only DODO DVM with $66 WETH reserve and zero 24h trades; quote $0.0069; price could move/fail | H | H | Live `querySellQuote` exact; 1,256 FIAS is 0.0116% of FIAS reserve; treat unsellable as $0; never value at oracle/NAV | Realizable value ~$0.007 gross |
| Execution: gas/base-fee spike; 6-tx ordering (add from helper then withdraw from investor); key handling | M | L | Dry-run default, fork pin, env-only keys; Flashbots Protect/MEV Blocker; abort grep on nonce/balance | Gas ~$0.19 could rise; still negative |
| MEV/front-run: copycat overwrites `Investors[ALICE]` with same/higher amount; cannot redirect payout to themselves | M | L | Private relay; payout always to ALICE (msg.sender), so copycat cannot steal; no principal at risk | Gas race only |
| Bridge: none (Ethereum mainnet is treasury chain; no FIAS bridge) | L | L | No bridge needed; keep ETH on mainnet | None |
| Regulatory/legal: exploiting vesting custody / investor theft; sanctions/AML if CEX off-ramp | M | M | Do not execute; treat as disclosure-only; no signed tx or transfer | Legal/ToS risk dominates small value |
| Counterparty/admin: proxy owner can upgrade/remove users; signer backend private | M | M | Codehash check; fork test; abort if impl changes; no off-chain dependency for existing historical sigs | Owner could fix; state frozen |
| Token behavior: FIAS standard ERC-20, no transfer fee; but no DEX liquidity on Uni; DODO pool source verified | M | M | Exact balanceOf/transfer sim in fork; quote sell; cap at DODO reserve | Price impact/failed sale risk if pool drained |

- **Worst-case loss:** if broadcast is attempted with an investor key, gas ~$0.19 is lost plus no theft of principal; the FIAS received ($0.007 gross) is illiquid and may be unsellable; worst case net ≈ **-$0.19**. No borrowed funds, no collateral lock. Without an investor key, executing from a fresh EOA simply reverts and loses only gas for the add tx (~$0.01).

## 9. Execution package

- **Files:**
  - `broadcast/script/FiasVestDrain.s.sol` — dry-run fork drain by default; guarded broadcast branch requires explicit env gates, `PRIVATE_KEY` (fresh helper) + `INVESTOR_PRIVATE_KEY` (must equal ALICE), validates historical signatures/nonces/balances.
  - `broadcast/test/FiasFresh.t.sol` — fork test at 26,740,698: positive existing-investor drain + fresh-EOA negative control.
  - `broadcast/run.sh` — chain-id/codehash/balance preflight; dry-run only without keys.
  - `broadcast/submit.sh` — guarded broadcast wrapper; requires `CONFIRM_BROADCAST=YES`, `CONFIRM_INVESTOR_ROLE=YES`, `ACKNOWLEDGE_NEGATIVE_NET=YES`.
  - `broadcast/unsigned_tx.json` — unsigned calldata templates for the 6 calls (add/withdraw on the three funded proxies).
  - `broadcast/foundry.toml`.
- **Exact commands (no secrets in files):**
  ```bash
  cd execution-campaign/reports/EX-342-devve-fias-vesting-drain/broadcast
  export RPC_URL="https://ethereum-rpc.publicnode.com"
  ./run.sh --dry-run
  ETH_RPC="$RPC_URL" forge test -vv --match-contract FiasFreshTest
  # Guarded broadcast (NOT recommended; needs investor key):
  export PRIVATE_KEY=<helper-key>  # from env/secret manager; do not paste here
  export INVESTOR_PRIVATE_KEY=<historical-investor-key>
  export CONFIRM_BROADCAST=YES CONFIRM_INVESTOR_ROLE=YES ACKNOWLEDGE_NEGATIVE_NET=YES
  export PRIVATE_RPC_URL="REDACTED"
  ./submit.sh
  ```
- **Expected output:** dry-run logs before balances `223169185050960000119`, `1025586049883640000357`, `7324211111111112170`; after `1`, `1`, `0`; `alice_gain=1256079446045711112646` (nominal). Fork test PASS as in `evidence/fias_fresh_fork.log`.
- **Preflight/abort conditions:** chain id 1; impl codehashes `0x0f85...`, `0xa35c...`, `0xd0b3...` unchanged; all three proxy FIAS balances non-zero; for broadcast: helper `isUserAdded==false`, helper `usedNonce(helper,1718119182408)==false`, investor `usedNonce(ALICE,otherTs)==false`, `getSigner` returns `0xeee499...`, investor derived address == ALICE. Any mismatch reverts before sending.
- **Simulation/fork evidence:** `evidence/fias_fresh_fork.log`, `evidence/state_eth_26740698.json`.
- **Private-mempool submission:** `PRIVATE_RPC_URL=REDACTED` or `https://rpc.mevblocker.io`; pass to `forge script ... --rpc-url "$PRIVATE_RPC_URL" --broadcast`.
- **Rollback/exit plan:** txs irreversible; after add but before withdraw, no tokens move (Investors[ALICE] only); abort and optionally call withdraw later from ALICE. After withdraw, FIAS sits at ALICE; only DODO exit is ~$0.0069. No bridge/rollback; do not broadcast.

## 10. Verdict and reasoning

- **NO-GO — `no_go`.** Decisive verified blockers:
  1. **Role gate:** requires control of an existing whitelisted investor address (historical signatures bind `userAddress`, payout goes to `msg.sender` reading `Investors[msg.sender]`; fresh EOA cannot withdraw). Fork negative control PASS at fresh pin. We do not have such a key; campaign rule: privileged role we do not have = NO-GO.
  2. **Economics:** even with an investor key, total exit via the only live pool (DODO DVM) is 0.00000448 WETH = **$0.0069** gross; gas ≈ **$0.19**; net **≈-$0.18**, max realizable net **$0**, far below $5.
  3. **Liquidity/dossier correction:** dossier's "no DEX liquidity" is incomplete; DODO pool exists but has zero trades/24h and tiny $66 WETH reserve; 1,256 FIAS is only $0.0069. No Uni V2/Sushi pair; Uni V3 pools zero liquidity; no cross-chain route.
- **What would flip to GO:** (a) control of a historical whitelisted investor key (e.g. ALICE), AND (b) a liquid exit paying > gas + $5 for 1,256.079446 FIAS (i.e., > ~$5.3, ~770× current DODO price) or an OTC buyer for the stolen FIAS. Both are absent.
- **Residual caveats:** fresh fork re-ran the Private proxy drain only (SAft/DevvDrop state/code identical, dossier CI covered all 3); public archive RPC rate limits prevented re-running all three; no signed/broadcast tx was sent.

## 11. Evidence index

- `evidence/state_eth_26740698.json` — raw block header, code/codehash/size for proxies+impls, proxy storage slots, FIAS balances/supply, `getSigner`/`usedNonce`, investor state, DEX factory/pool reads, DexScreener/GeckoTerminal/DefiLlama responses, gasPrice.
- `evidence/dodo_sellquote.json` — live DODO DVM `querySellQuote` outputs for 1,256.079446 / 223.169185 / 1,025.58605 / 7.324211 FIAS, reserves, mid price.
- `evidence/dodo_read.json` — DODO pool raw state reads.
- `evidence/fias_fresh_fork.log` — forge test at block 26,740,698 (positive drain + fresh-EOA negative control).
- `evidence/proxy_params.json` — partial proxy getter reads at pin (owner/signer/TGE/vesting end/intermediary %).
- `evidence/calculations.json` — all-in arithmetic (gross, gas, net, min capital).
- `evidence/sources/*.sol` — verified deployed implementation sources (FiasPrivateVesting, FiasSAFTVesting, FiasDevvDropVesting).
- `evidence/UNVERIFIED.md` — remaining rate-limited/unindexed items.
