# EX-399 — ENS mainnet Graveyard stale ENSv1 resolver — Ethereum

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** MEDIUM · **State checked at:** 2026-12-30T04:37:11Z (Ethereum pin 26740779; later recheck 26741193 at 06:00:59Z)
**Dossier:** `extractables/conditional/EX-399-ens-graveyard-stale-resolver.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The immutable mainnet ENSv1 `Graveyard` `0xDa021A2C1C2F99574D861Ef8c6fA745851BEB7F6` still has the bug: `clear(bytes[] names)` returns early (`State.OWNED`) when the ENSv1 node owner is already the Graveyard, without calling `ENSRegistry.setResolver(node,0)`. At fresh pin 26740779 the deployed code is unchanged (Sourcify exact_match solc 0.8.25, runtime 5,173 bytes, codehash `0x297caf92...7c3b93`), Graveyard holds **0 ETH / 0 USDC / 0 WETH / 0 DAI**, and the canonical ENSv2 registry/resolver is not spoofed (vitalik.eth status RESERVED, v1 resolver stale after clear in fresh fork proof). Fresh fork proof PASSES at pin 26740779: holder sets attacker resolver + owner to Graveyard, `clear()` leaves resolver live; after warping past ENSv2 reservation expiry and real ETHRegistrar re-registration to a victim, UniversalResolver returns victim while ENSv1 resolution returns attacker; synthetic `LegacyPayer` pays attacker.

Economics: direct protocol extraction **$0** (no protocol/user funds in ENS contracts or Graveyard); the only value transfer is a third-party legacy ENSv1-resolving payer sending funds for a name re-registered by a victim, which cannot be forced and is not observable now. Realizable net now **$0.00**; max realizable **$0.00**. Gate for vitalik.eth is ENSv2 reservation expiry `2544318709` = **2050-08-17T03:11:49Z**, 23.6 years after pin (dossier mislabeled this as 2028-05-05). **NO-GO — `no_go`:** no protocol TVL, no forceable victim, realizable value $0 < $5, canonical resolution unaffected; the dossier's "+1 ETH victim payment" is a synthetic vm.deal test, not cash.

## 1. Dossier re-derivation against live state

### 1.1 Code, addresses and pins

| Item | Dossier (pin 26734811, 2026-12-29T08:34:59Z) | Fresh pin 26740779 (2026-12-30T04:37:11Z) | Status |
|---|---|---|---|
| Chain | Ethereum mainnet 1 | Ethereum mainnet 1 | ok |
| ENSv1 Graveyard | `0xDa021A2C1C2F99574D861Ef8c6fA745851BEB7F6` | same; runtime 5,173 bytes; keccak `0x297caf9299a47b9b18936a7770fe3152de15ee0eccf445ebc32e515e907c3b93`; sha256 `bfa9d9f5c50d9030e0d5134535d904e4f814e2a9dc9ca68f46e6bc8c6d5d2c09`; Sourcify exact_match solc 0.8.25, verifiedAt 2026-10-02 | unchanged/live; immutable (no proxy) |
| Graveyard funds | not stated | native 0; USDC 0; WETH 0; DAI 0 at pin | **direct TVL = $0** |
| ENSv1 Registry | `0x00000000000C2E074eC69A0dFb2997BA6C7d2e1e` | same; codehash `0xd6bfd5d6...6f529e4`; owner(eth)=BaseRegistrar; vitalik owner `0xd8dA6BF26964aF9D7eEd9e03E53415D37aA96045`, resolver `0x231b0Ee14048e9dCcD1d247744d114a4EB5E8E63` | unchanged |
| BaseRegistrar | `0x57f188...` (implied) | `0x57f1887a8BF19b14fC0dF6Fd9B2acc9Af147eA85`; nameExpires(vitalik) `2538961909` (2050-06-16); available false; controllers(Graveyard)=true | live |
| ENSv2 ETHRegistry | `0xf60aba43e1f7f3dab1186ff03b561401c9df85e2` | same; getStatus(vitalik)=1 RESERVED; getExpiry=`2544318709`; findOwner=0; getResolver=`0x394D8EB4...` | unchanged |
| ENSv2 ETHRegistrar | `0xd6d8369e55c94ae8afa714e6cf7ab5be54d5cc81` | same; MIN_COMMITMENT_AGE=60; GRACE_PERIOD=2419200; getRegisterPrice(vitalik now) reverts NameNotAvailable | unchanged |
| UniversalResolver proxy | `0xeEeEEEeE14D718C2B47D9923Deab1335E144EeEe` | same; codehash `0xf7ead24f...74c5`; proxy -> `0xcFFd2Ae...` -> `0x06Fdd07...` | unchanged |
| VerifiableFactory / PermissionedResolverImpl | `0x77510...` / `0x565b...` | `0x77510ba162dfeA3d8989E3f0928a691B345730D2` / `0x565b0F456a04Ac9b48758190e90030623Cff57C5` | live |
| GraveyardRepairer | not in official mainnet manifest at HEAD 567be9ef; operator inactive after 2026-11-19 | **not in manifest commit 567be9ef nor current main**; deployer `0xeb4200...b1c8a` latest tx `2026-11-19T11:09:35Z` block 26448734 hash `0xb70c8ab1...` | confirmed absent |
| Pins | 26734811 (`0x7bede6c3...5a292522`, 08:34:59Z) | 26740779 (`0xeecf9d44635437ea1328a62c2742b6119dbb501f67d607e935479a0cd6f66930`, 04:37:11Z, baseFee 73,704,479 wei); later 26741193 (`0xa9207a86...6ee83621`, 06:00:59Z) | fresh |

### 1.2 Bug path in deployed source

Deployed `deployed_Graveyard.sol` (Sourcify exact_match) contains:
```solidity
} else if (parentState == State.ETH) {
    address owner = _REGISTRY_V1.owner(node);
    if (owner == address(this)) {
        // resolver is cleared by migration
        return (node, State.OWNED);
    }
    ...
    if (_BASE_REGISTRAR.nameExpires(uint256(labelHash)) == 0) revert NameNotClearable();
    _BASE_REGISTRAR.register(uint256(labelHash), address(this), type(uint64).max - block.timestamp - _GRACE_PERIOD);
    if (_REGISTRY_V1.resolver(node) != address(0)) _REGISTRY_V1.setResolver(node, address(0));
    return (node, State.OWNED);
}
```
For a node already owned by the Graveyard, `clear()` returns `OWNED` without clearing `_REGISTRY_V1.resolver(node)`. Any ENSv1 node owner can call `ENSRegistry.setResolver(node, attackerResolver); ENSRegistry.setOwner(node, Graveyard);` (Graveyard is permissionless recipient), then anyone calls `Graveyard.clear([dnsName])`; the attacker resolver stays live on ENSv1 indefinitely. The fixed source at commit 567be9ef (PR #491) adds `_clearResolver(node)` in this branch, but the mainnet Graveyard is immutable; `GraveyardRepairer` exists in source (`evidence/GraveyardRepairer.sol`) but is not deployed/authorized in the official manifest, and the ENSv2 operator deployer's last transaction is 2026-11-19 (`evidence/manifest_check.json`).

### 1.3 Fresh fork proof and controls

`broadcast/test/Ex399Fork.t.sol` at pin 26740779 (Tenderly public mainnet RPC):
- `test_exploit_graveyard_stale_resolver_spoof_at_fresh_pin()` PASS (gas 1,501,278): precondition v1 owner `0xd8dA...`, v1 expiry `2538961909`, v2 status 1, v2 expiry `2544318709`; set attacker resolver + owner Graveyard; `Graveyard.clear([dns])` leaves resolver attacker (owner Graveyard); warp `2575854709` (=v2Expiry+365d, 2051-08-17); deploy real PermissionedResolver via VerifiableFactory, commit/register with real ETHRegistrar and USDC (`getRegisterPrice` = base 8,000,021 + premium 99,999,952,316,285 raw); ETHRegistry findOwner = VICTIM; UniversalResolver.resolve returns VICTIM; ENSv1 resolver returns ATTACKER; LegacyPayer sends 1 ETH synthetic to ATTACKER, victim unchanged.
- `test_attacker_setup_gas_and_stale_resolver()` PASS: logs gasDeployResolver 162,067, gasSetResolver 34,150, gasSetOwner 29,657, gasClear 34,925, gasSetupTotalApprox 260,799; staleResolver persists; Graveyard owns node.
- `testFuzz_deployedOraclePriceBounds` PASS 1,000 runs; oracle basePrice(vitalik,365d) `8000020944000`, getRegisterPrice(vitalik,available=0,365d,USDC) = base `8000021`, premium `99999952316285`.

### 1.4 Difference table (dossier vs live)

| Item | Dossier claim | Live observation | Difference |
|---|---|---|---|
| v2 reservation expiry date | warp `2544318709 + 365 days` labelled **(2028-05-05)** | `2544318709` = **2050-08-17T03:11:49Z**; warp `2575854709` = 2051-08-17 | **Dossier date wrong by ~22 years**; wait from 2026-12-30 is 23.6 years, not ~2.2 years. Value 2544318709 itself is correct (2050-08-17). |
| v1 expiry | 2538961909 (date not stated) | 2538961909 = **2050-06-16T03:11:49Z**; v2−v1 = 5,356,800s = 62 days | Confirms premigration +62d bonus; both expiries ~23.5y away. |
| Economics/profit | "PoC demonstrates 1 ETH victim loss ... attacker net ≈ +1 ETH minus ~0.005 ETH gas, positive" | Graveyard native/USDC/WETH/DAI all **0**; PoC LegacyPayer funded via `vm.deal`; no protocol funds; realizable value now **$0**; max $0 | **Dossier counted synthetic test payment as profit and omitted gas price/real victim**; live economics NO-GO. |
| Gas cost | "~250k gas attacker cost ... ~0.005 ETH gas at 20 gwei" | measured gasleft setup 260,799 + intrinsic/calldata ≈ 352,799 total gas; at pin gas price 0.0737 gwei cost **$0.0409**; at evidence 0.6848 gwei **$0.3796** | Gas is much cheaper than dossier's $10-ish (20 gwei assumed); but still no revenue. |
| Fork test gas | 1,454,546 at 26734811 | 1,501,278 at 26740779 (precondition/register same; minor variance) | minor; path identical |
| Code/state | Graveyard source exact_match 0.8.25 immutable; v1 owner/resolver/expiry/status as listed | identical at fresh pin 26740779; codehash unchanged; GraveyardRepairer absent manifest+deployer last tx 2026-11-19 confirmed | no change; bug live |
| Other findings | #97125/#97340/#95979/DNSSEC non-extractable; DAO gated | Not re-promoted; no protocol funds path found | consistent |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **Target chain is treasury chain:** Ethereum mainnet (chain id 1). **ETH -> target chain:** not applicable — fund gas with native ETH held in the executing EOA; no bridge/protocol contract, fee, minimum, or time. **Target chain -> ETH:** not applicable — any hypothetical profit would already be native ETH on Ethereum mainnet; there is no protocol/profit asset to bridge back. Realizable treasury value **$0**.
- **Gas-token acquisition:** native ETH on mainnet; no L2 gas token or bridge needed. No fallback bridge required. (If pursuing cross-chain variants, no Graveyard code at same address on Arbitrum/Base/Optimism checks; ENSv2 Graveyard is mainnet-only in manifest.)
- **Net repatriated value:** $0. No bridge fixed cost is incurred; no cross-chain discount applies. The only cost is local setup/clear gas (~$0.04 at pin / ~$0.38 at evidence gas) plus optional ENSv1 name acquisition if attacker does not already own one.

## 3. Private mempool / front-running

- **Ethereum private routes:** **MEV Blocker** `https://rpc.mevblocker.io` or **Flashbots Protect Fast** `REDACTED/fast` (also Merkle/Titan/bloXroute builders). Use `PRIVATE_RPC_URL` for broadcast; normal read RPC for preflight. Submission command: `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX399 PRIVATE_KEY="$PRIVATE_KEY" PRIVATE_RPC_URL="<MEV Blocker/Flashbots Protect>" NAME_LABEL="vitalik" RPC_URL="<mainnet read>" ./submit.sh --send` (STEP=setup then STEP=clear). Never submit through the public mempool.
- **Copycat/front-running analysis:** `setResolver`/`setOwner` require ENSv1 node owner signature; no searcher can impersonate. After handover, `clear()` is permissionless; a copycat calling it early produces the same result (resolver remains stale) and wastes their gas. There is no valuable pending payment in the attacker transactions; MEV theft risk is none, worst case gas wasted. The exploit's value would only arise later from a victim's legacy ENSv1-resolving payment; attacker cannot force or front-run a victim's payment contingent on actual victim behavior. `GraveyardRepairer` absent means no automated repair race at present; if deployed and called, stale resolver clears (blocker).

## 4. Flashloan feasibility

Final determination: **unnecessary and atomically impossible** — no borrowable exploit asset/profit token; required capital is gas dust (~$0.04 at pin / ~$0.38 current). Tested hypotheses (`evidence/flashloan_liquidity.json`):

1. **Atomic flashloan of required asset:** Required asset for extraction is **none** — attacker needs only ETH gas and ownership of an ENSv1 `.eth` name. Checked live mainnet lenders at pin:
   - Aave V3 Pool `0x87870Bca3F3fD6335C3F4ce8392D69350B4fA4E2`, `FLASHLOAN_PREMIUM_TOTAL()=5` bps; WETH aToken `0x4d5F47FA6A74757f35C14fD3a6Ef8E3C9BC514E8` holds **405,063.338808871761939224 WETH** available.
   - Balancer V2 Vault `0xBA12222222228d8Ba445958a75a0704d566BF2C8`: **1,214.758524205056705942 WETH**, **70,678.018437022788512487 DAI**, **243,511.540046 USDC**, flash fee **0** (`getFlashLoanFeePercentage()=0`).
   - Borrowing any of these could pay gas/acquire an ENS name but yields no protocol asset to repay with; fee on Aave WETH (5 bps) would be pure loss, and no atomic completion exists. `flashloan_feasible=false`.
2. **Acquisition-only flashloan:** ENSv1 names are ERC721/registry records, not fungible tokens with a flashloan market in checked lenders; even if bought, no same-tx exit/repayment source exists (victim payment optional/years later). Not applicable/feasible.
3. **LP/receipt/PT token flashloan:** Not applicable — no LP/receipt/PT token exists for ENSv1 names or Graveyard claim; ENS name NFTs not flashloanable in Aave/Balancer/Euler checked.
4. **Flashloan + collateralized loop:** Not applicable — no collateral/debt market, oracle/NAV extraction, or recurring yield; one-shot registry spoof.
5. **Cross-chain / non-atomic variant:** Atomic impossible: requires (a) ENSv1 node ownership at setup, (b) ENSv2 reservation lapse years later (vitalik.eth `2544318709` = 2050-08-17, 23.6 years), (c) victim to re-register lapsed name on ENSv2, (d) a separate legacy ENSv1-resolving payer to send value. No transaction/bridge can span this. Best funding is ETH gas on mainnet already in treasury; no bridge.
6. **Final:** unnecessary (gas dust) / impossible atomically; no lender can improve economics.

## 5. Minimum capital and loopability

- **All-in minimum:** setup/clear gas only. Measured EVM gasleft at pin: deploy resolver 162,067 + setResolver 34,150 + setOwner 29,657 + clear 34,925 = 260,799; with 4×21,000 intrinsic + ~8,000 calldata ≈ **352,799 total gas** (if attacker already has a resolver, 3 tx ≈ 166,732 gas). At pinned baseFee 73,704,479 wei (0.0737 gwei): `352,799 × 73,704,479 = 26,002,866,486,721` wei = 0.00002601 ETH × $1571.03 = **$0.0409**. At evidence gas price 684,791,467 wei (0.6848 gwei): 0.0002415 ETH = **$0.3796**. Optional ENSv1 name acquisition if attacker does not already own a name adds unspecified registration/secondary cost but still far below $500. Fits **$500** easily (no shortfall).
- **Loopability: not loopable (`loops=0`).** Binding constraint: no protocol income stream; each poisoned name yields at most an opportunistic victim payment from legacy ENSv1 consumers after that name lapses and is re-registered; one name = one stale resolver; cannot force victim actions. Decay/stop: zero after name re-registered/legacy clients migrate to ENSv2 UniversalResolver or GraveyardRepairer deployed/called; no scheduled frequency. Cumulative value now $0; no permissionless repeatable stream.

## 6. Maximum profit and siblings

- **Live-state max extractable:** **$0.00**. Graveyard holds 0 ETH/USDC/WETH/DAI; ENS contracts hold no funds payable to attacker; `clear` only rewrites registry records. Dossier's illustrative 1 ETH victim payment is synthetic (`vm.deal` to test LegacyPayer), not an observable exit; counting it would violate "no observable exit → realizable value $0". Max profit capped by realizable victim-dependent legacy payments, currently unobservable/none: `max_profit_usd=0`. Arithmetic in `evidence/calculations.json`/`.md`.
- **Sibling table** (`evidence/siblings_scan.json`):

| Target | Chain | Address | TVL / live liquidity | Est. extractable | Status / evidence |
|---|---|---|---|---|---|
| ENSv1 Graveyard (target) | Ethereum | `0xDa021A2C...EB7F6` | 0 ETH/USDC/WETH/DAI | **$0** | Bug live; fork PASS at 26740779 |
| GraveyardRepairer (mitigation) | Ethereum | absent manifest commit 567be9ef & main; deployer last tx 2026-11-19 block 26448734 | n/a | $0 | Not deployed; would clear stale resolvers if deployed+authorized+repair called |
| ENSv1 Registry / BaseRegistrar / NameWrapper | Ethereum | `0x000...d2e1e` / `0x57f188...` / `0xD4416b...` | user-held ENSv1 records; no protocol funds | $0 | Registry/NFT state only; no unprivileged sweep |
| ENSv2 ETHRegistry/RootRegistry/ETHRegistrar/UniversalResolver | Ethereum | `0xf60aba...`, `0xd6d836...`, `0xee...`, impls | transient registration fees; no attacker payout | $0 | Canonical ENSv2 resolution unaffected; registration payments go to protocol |
| Same Graveyard address on L2s | Arbitrum/Base/Optimism | `0xDa021A2C...EB7F6` | code size 0 at checks | $0 | No Graveyard code at same address (spot checks); mainnet-only manifest |
| Other ENS residuals (#97125 griefing, #97340 latent reentrancy, #95979 HCA domain, DNSSEC GHSA) | Ethereum | various | none/unprivileged/mitigated per dossier | $0 | No profit/unprivileged exploit; not promoted |
| ENS DAO Timelock/Safes/Endowment | Ethereum | Timelock `0xFe89cc...` (~497.895 ETH + treasury) | large but gated | $0 | Multi-sig/timelock/roles; no unprivileged path |

- **Duplicate/overlap check:** `pocs/INDEX.csv` (416 rows) has only `EX-399` for ENS/Graveyard `0xda021a2c...`; earlier grep returned only EX-399 (plus unrelated "enso" protocol names). No prior EX-01..EX-223 execution report for ENS Graveyard; no overlapping GO/duplicate.

## 7. Timing, locks and maturity

- **Gate:** For a name the attacker controls on ENSv1, poisoning (`setResolver` + `setOwner` + `clear`) is permissionless-now (no admin/victim needed for setup). The **value realization gate** is victim-dependent: the name's ENSv2 premigration reservation must lapse (v2 expiry = v1 expiry + 62-day bonus; verified v1 2538961909, v2 2544318709, difference 62 days), a victim must re-register the name on ENSv2 via commit-reveal (60s MIN_COMMITMENT_AGE), and a separate legacy ENSv1-resolving consumer/payer must pay for that name. None can be manufactured permissionlessly.
- **Exact maturity from live state (vitalik.eth):** v2 expiry = `2544318709` = **2050-08-17T03:11:49Z**; from pin 2026-12-30 = **8,630.94 days ≈ 23.6 years**. Dossier's `2028-05-05` date is wrong. Other names may expire sooner, but each still needs victim re-registration + legacy payment; attacker cannot choose/force victim. Ways to shorten/bypass reservation: none (any holder could target an already-lapsed name, but still needs victim to register/pay; attacker cannot bypass ENSv2 canonical resolver). Repairer if ever deployed/authorized clears stale resolver before re-registration.
- **Dated calendar (UTC):** T0 2026-12-30T04:37Z fresh pin/setup possible now (gas ~$0.04) -> no value at T0; victim re-registration gate for vitalik.eth not before 2050-08-17T03:11:49Z (23.6y) + commit 60s/reveal -> legacy payer later unknown -> no dated profit. For NO-GO, this is not `maturity_gated` because there is no profitable forceable mature stream (realizable value $0).

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: Graveyard immutable/no proxy; repairer deployment or source fix changes state | L | M | Preflight checks Graveyard codehash `0x297caf...` and manifest/deployer; abort on change; bug present on fresh fork | Low (immutable, but repairer could be deployed) |
| Smart contract: ENSv1 name wrapped/locked path reverts NameNotClearable/NameRequiresPreimage | M | L | Use an unwrapped `.eth` 2LD / choose name preflight; `clear` only acts on owner==Graveyard branch for unwrapped node; test fork pattern | Low; no funds at risk |
| Market/exit: no observable victim payment flow or legacy ENSv1 consumers | H | H | Decisive NO-GO: value $0; do not count synthetic 1 ETH; monitor actual legacy demand only if real | High (no exit) |
| Timing/victim: reservation expiry 23.6y for vitalik; victim re-registration/payment cannot be forced | H | H | Target nearer-expiry name only if real victim path identified; cannot manufacture; no capital lock but no profit; NO-GO | High |
| Execution: gas spike/RPC failure/nonce/wrong owner/ENS name prep | M | L | Dry-run fork test; preflight chain/code/owner; gas at pin $0.04 or evidence $0.38; use private relay | Low; gas only |
| MEV/front-run: permissionless clear called by copycat; poisoning race | L | L | Setup calls need node-owner key; copycat clear only preserves stale resolver; private relay submission; no valuable pending payment | Low |
| Bridge/repatriation: none needed (Ethereum mainnet treasury) | L | L | Native ETH funding/repatriation; no bridge; $0 value | Low |
| Regulatory/legal: resolution spoofing/fraud, sanctions, victim harm | M | H | Do not execute deception/theft; lawful jurisdiction; finding is disclosure-only; not legal advice | High (abuse of spoofing could be unlawful) |
| Counterparty/admin: ENS DAO/timelock/security council could deploy GraveyardRepairer/authorize controller; legacy consumers migrate | M | M | Preflight manifest/operator; repairer absence verified; migration reduces victim chance | Medium |
| Token behavior: ENSv1 NFT expiry/renewal/wrapper fuses; ENSv2 reservation bonus | M | L | Use unwrapped active node held by attacker; verify expiry/status live; no borrow/leverage | Low |
| Worst-case loss (no gain) | M | L | Cap spend at gas ~$0.04 pin / $0.38 current + optional cheap ENSv1 name; do not fund more; worst-case loss ~$0.38 gas (plus name cost if bought but name held as asset) | Low |

## 9. Execution package

- **Files:** `broadcast/script/Ens.s.sol` (guarded setup/clear Foundry script), `broadcast/run.sh`, `broadcast/submit.sh`, `broadcast/unsigned_txs.json`, `broadcast/test/Ex399Fork.t.sol` (fork spoof/gas/oracle tests at pin 26740779), `broadcast/foundry.toml`, vendored `broadcast/lib/forge-std/` (unlisted), `broadcast/README.md`.
- **Commands:** dry-run (no key/signing/broadcast) `cd broadcast && RPC_URL=<Ethereum read RPC> NAME_LABEL=vitalik ./run.sh`; broadcast (NO-GO/reproduction only) set `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX399`, `PRIVATE_KEY` from env, `PRIVATE_RPC_URL` (MEV Blocker/Flashbots Protect), `NAME_LABEL`, then `STEP=setup ./submit.sh --send`; if target name is attacker-owned, then `STEP=clear ./submit.sh --send`.
- **Env vars (names only):** `RPC_URL`, `NAME_LABEL`, `STEP`, `ATTACKER_RESOLVER` (optional), `PRIVATE_KEY`, `PRIVATE_RPC_URL`, `CONFIRM_BROADCAST`. Never store keys/key-bearing URLs in files; script reads keys only from env and never prints.
- **Preflight:** chain 1; Graveyard/ENS/Base codehashes; `NAME_LABEL` node owner/resolver/expiry/status; Graveyard balance; sender = ENSv1 owner for setup; sender ETH cushions 0.03 setup / 0.005 clear; private RPC chain 1.
- **Expected output:** dry-run 3/3 tests PASS with logs in `evidence/dryrun.log`/`fork_tests.log`; broadcast setup emits resolver set + owner transfer to Graveyard; clear leaves resolver non-zero (bug); no funds transfer.
- **Abort conditions:** wrong chain/codehash; name owner not sender; resolver zero or owner not Graveyard for clear; insufficient ETH; empty label; manifest changes. See README.
- **Private mempool:** set `PRIVATE_RPC_URL` to MEV Blocker `https://rpc.mevblocker.io` or Flashbots Protect Fast `REDACTED/fast`; submission command above; never public mempool.
- **Rollback/exit plan:** if setup partially lands, complete missing setResolver/setOwner; after setOwner Graveyard owns node no rollback via attacker (repairer optional future); clear failure reverts/no state; no funds at risk; no accepted victim payment. No signing/broadcast performed by this work.

## 10. Verdict and reasoning

**NO-GO — `no_go`.** Decisive verified facts: (1) Graveyard and ENS contracts hold no extractable funds — native 0, USDC 0, WETH 0, DAI 0 — direct protocol extraction **$0**; (2) realizable value requires a third-party victim to re-register a lapsed ENSv2 name and a separate legacy ENSv1-resolving payer to send value; no such live victim flow is observable, and it cannot be forced; (3) for the dossier's pathological target vitalik.eth, v2 reservation expiry is `2544318709` = **2050-08-17T03:11:49Z** (23.6 years, not 2028-05-05), and canonical ENSv2 resolution remains correct; (4) PoC's 1 ETH payment is a `vm.deal`-funded synthetic LegacyPayer, not cash; expected net now **$0** and max **$0** (< $5); (5) no loopable stream. What would change verdict: an observable live flow of legacy ENSv1-resolving payments to a specific lapsed/re-registerable name that can be quantified as ≥$5, or Graveyard holding value; neither exists at pin. Residual caveats for parent: dossier's date and positive-profit claims wrong; `GraveyardRepairer` absent but unlisted ad-hoc deployment not fully excludable; the bug is a real unpatched resolution-spoofing primitive but not extractable value now.

## 11. Evidence index

- `evidence/pins.json` — dossier/fresh/later Ethereum headers (26734811, 26740779, 26741193) with hashes/timestamps/baseFee.
- `evidence/raw_rpc_reads.json` — 44 raw JSON-RPC code/eth_call/eth_getBalance/gas responses at pin 26740779 + dossier-pin comparisons + lender liquidity calls.
- `evidence/bytecode.json` — code hashes/sizes for Graveyard/ENS/Base/ETHRegistry/ETHRegistrar/UniversalResolver/Factory/ResolverImpl/Oracle.
- `evidence/live_state.json` — decoded ENSv1/ENSv2/Graveyard state.
- `evidence/nodes.json` — namehash/name label hashes/DNS encoding.
- `evidence/deployed_Graveyard.sol` — Sourcify exact_match deployed source; `evidence/GraveyardRepairer.sol` — PR #491 repairer source; `evidence/source_excerpts.txt` — deployed-vs-fixed branch + live state excerpt.
- `evidence/original_mainnet_manifest_excerpt.md`, `evidence/manifest_check.json` — official ENS contracts-v2 manifest at 567be9ef/current main showing no GraveyardRepairer; operator deployer txlist last tx 2026-11-19.
- `evidence/calculations.json`, `evidence/calculations.md` — gas/date/timing/extraction arithmetic and dossier error corrections.
- `evidence/flashloan_liquidity.json` — Aave/Balancer lender balances/fees and all flashloan hypotheses.
- `evidence/gas_and_bridge.json` — Ethereum treasury route (no bridge), gas prices and minimum capital.
- `evidence/siblings_scan.json` — sibling/other ENS findings/DAO targets + duplicate check over 416 INDEX.csv and prior reports.
- `evidence/fork_tests.log`, `evidence/dryrun.log` — fresh fork proof at 26740779 (1,501,278 gas), gas measurement, 1,000-run oracle fuzz, run.sh preflight 26741104.
- `evidence/negative_controls.txt` — zero balances, code/source/fix/manifest controls, setup gas.
- `evidence/token_prices.json` — DefiLlama ETH price snapshot 2026-12-30T05:43:46Z.
- `evidence/unverified.json` — victim payment flow unobservable (not needed for NO-GO), hypothetical unlisted repairer deployment excludable only via known manifest/operator; name acquisition cost unspecified.
