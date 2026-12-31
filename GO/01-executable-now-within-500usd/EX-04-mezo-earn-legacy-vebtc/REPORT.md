# EX-04 — Mezo Earn legacy veBTC — Mezo mainnet

**Verdict:** **GO** · **Category:** `executable_within_budget`
**Confidence:** HIGH · **State checked at:** `2026-12-22T00:32:21Z` / Mezo block **14056563**
**Dossier:** `extractables/executable_now/EX-04-mezo-earn-legacy-vebtc.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR
The legacy veBTC proxy `0x7D807e9CE1ef73048FEe9A4214e75e894ea25914` (impl `0x3106675EDE4A64d70131247466FD8704A3d42123`) still holds **0.00096 BTC** (960,000,000,000,000 wei) backing three expired, unredeemed veNFTs (IDs 4, 7, 14), still trusts the permissionless `MezoForwarder` `0xE6F9...7085`, and still has the pre-fix external-library `_msgSender` calldata-suffix confusion.
An unprivileged attacker needs **zero principal/signature/role/victim action**: sign three EIP-712 `ForwardRequest`s that call `safeTransferFrom(victim, drainer, tokenId, abi.encode(victim))`, then `withdraw(tokenId)`. The package packs all three transfers, burns and BTC transfers into **one atomic constructor transaction** (deploy+drain). Live state and fork tests pass 6/6 at block 14056563; measured constructor gas 3,945,477. Gross 0.00096 BTC = **$43.10** at BTC $44,893; all-in costs (exploit gas, Mezo bridge approve/out gas, bridge flat fee 0.000027 tBTC, funding and exit swap/gas) ≈ **$1.76** → **expected net now ≈ $41.33**. Minimum all-in capital from ETH treasury ≈ **$4.56** (0.0001 tBTC bridge minimum + fees), far below the $500 wallet budget; no lock, maturity 0 days.

## 1. Dossier re-derivation against live state
- **Protocol:** Mezo Earn (veBTC / Governance Incentives), **Mezo mainnet chain id 31612**.
- **Addresses and code at live pin (Mezo block 14056563, 2026-12-22T00:32:21Z, hash `0xd375376928fbc0289945ee6c89054a196ecd3f5fe989466f305a4483bc427c74`):**
  - Legacy vulnerable veBTC proxy `0x7D807e9CE1ef73048FEe9A4214e75e894ea25914` → EIP-1967 impl `0x3106675EDE4A64d70131247466FD8704A3d42123`; runtime size 16,012 B; keccak256 `0xc9a6627aed090eca888d930de87817834bfe468129d98c4d9f8da6f199025e01`; dossier's sha256 prefix `9e50304ad2e8e649` matches the same deployed source.
  - `forwarder()` = **`0xE6F919e62c370Ef04EDF4cA5E2a901Ea1aa87085`** (MezoForwarder, permissionless `registerDomainSeparator`/`execute`); `token()` = BTC precompile `0x7b7C000000000000000000000000000000000000` (18 decimals); `voter()` = old Voter `0x3A4a6919F70e5b0aA32401747C471eCfe2322C1b`; `team()` = Safe `0x98D8899c3030741925BE630C710A98B57F397C7a`.
  - `supply()` = **960,000,000,000,000 wei**; `BTC.balanceOf(legacy)` = **960,000,000,000,000 wei** (exact; no reserve creation/drain). Three live expired NFTs:
    - ID 4: owner `0x23d8E5dF699CF9A6F88DAD42287163B74e72cdEb`, locked `10,000,000,000,000 wei`, end `1759363200` (2025-10-01), `voted=false`, `escrowType=0 NORMAL`.
    - ID 7: owner `0xd16F12b1C5B1CFbc14893b620578196021E97e68`, locked `949,000,000,000,000 wei`, end `1760572800` (2025-10-16), `voted=false`, `escrowType=0`.
    - ID 14: owner `0xE776A46359cB94a8C8e9f6b253292bA9fb1143a1`, locked `1,000,000,000,000 wei`, end `1762387200` (2025-11-05), `voted=false`, `escrowType=0`.
    - Sum = `960,000,000,000,000 wei` = supply = BTC balance. All expired well before pin timestamp 1797899541 (2026-12-22T00:32:21Z).
  - Current veBTC proxy `0x3D4b1b884A7a1E59fE8589a3296EC8f8cBB6f279` (impl `0x41d0d67648bEc455052e17264CE1FC2314B75aE3`): `forwarder()=0x0`, `supply()=783,462,687,520,812,756,552`, BTC balance `783,287,590,171,795,382,174`; fixed. Current veMEZO proxy `0xb90fdAd3DFD180458D62Cc6acedc983D78E20122` (impl `0x38fb7e0a3a7f1dd8610fa84c446e924e58d30d9c`): `forwarder()=0x0`, `supply()=288,468,205,026,923,879,246,986,208`.
  - Linked legacy libraries unchanged: NFT `0x08D7e8ce124921CAaFd7670502379Ced0065c832`, Escrow `0x083A517463457F115fC81306c4886798e2dbe249`, Balance `0xb23b28616Adefb4EEB6F662E9FeD99B8d0b3d256`, Delegation `0x43C9dB28A516331E575612fB3B860f12c39479d4`, Grant `0x53f26BfE896CC4267720cDAf64E9A0c8Fa8f13c2`, ManagedNFT `0x20888B20e2F5F405d44261dA96467a1b1acE15be`.
- **Bug path in deployed code:** `VotingEscrow.safeTransferFrom(address,address,uint256,bytes)` calls external library `NFT.safeTransferFrom` via delegatecall. `NFT.safeTransferFrom` computes `address sender = self._msgSender()`; legacy `VeERC2771Context._msgSender` checks `msg.sender == trustedForwarder` and then `sender := shr(96, calldataload(sub(calldatasize(), 20)))` on the **library frame calldata**. Because the library frame ends with the user-supplied dynamic `bytes _data`, passing `_data = abi.encode(victim)` makes its last 20 bytes equal `victim`; `_transferFrom` checks `_isApprovedOrOwner(sender, tokenId)` using that spoofed `victim`, which is the genuine owner, and transfers the NFT to the attacker. `VotingEscrow.withdraw(id)` (delegatecall to `Escrow.withdraw`) checks `_isApprovedOrOwner(attacker, id)`, `!voted`, `escrowType==NORMAL`, `block.timestamp >= locked.end`, burns NFT, subtracts supply and executes `IERC20(BTC).safeTransfer(sender,value)` to attacker. `MezoForwarder.execute` is callable by anyone and verifies ECDSA signature of `req.from`; `req.from` can be attacker EOA. The current veBTC `0x41d0...` fixed `_msgSender` to return `msg.sender` and zeroed `trustedForwarder`; the legacy proxy was never upgraded.
- **Live state vs dossier difference table:**

| Item | Dossier (Mezo block 14035454, 2026-12-21T01:19:40Z) | Live (Mezo block 14056563, 2026-12-22T00:32:21Z) | Difference |
|---|---:|---:|---:|
| Legacy veBTC impl / size / hash | `0x3106675E...`, 16,012 B, sha256 prefix `9e50304a...` | `0x3106675E...`, 16,012 B, keccak `0xc9a6627a...` | unchanged |
| Legacy forwarder / token | `0xE6F9...7085` / BTC precompile | same | unchanged |
| Legacy `supply()` | 960,000,000,000,000 wei | 960,000,000,000,000 wei | 0 (not drained) |
| Legacy BTC balance | 960,000,000,000,000 wei | 960,000,000,000,000 wei | 0 |
| NFT 4/7/14 owners | 0x23d8... / 0xd16F... / 0xE776... | same | unchanged; all expired |
| Current veBTC forwarder | 0 | 0 | unchanged |
| BTC price used | $45,901.39 (2026-12-21) | $44,893 (CoinGecko 2026-12-22T01:02Z); tBTC $44,972.50 | -2.2% USD |
| Gross 0.00096 BTC | ≈$44.07 | **$43.09728** | -$0.97 |
| Gas price/pin | 1,462,500 wei; PoC gas 4,125,559 | 1,462,500 wei; measured constructor 3,945,477 + tx overhead ~4.2M | similar (~$0.28) |
| Net after all costs | dossier ≈$43.8 (rough) | **$41.33** with exact bridge flat fee/funding/exit | -$2.5 (route costs now priced) |

  Dossier is correct on the bug, live balances, IDs, owners, forwarder and code path. Its net was optimistic only because it did not fully price the tBTC funding/exit route and used a slightly higher BTC price; vulnerability remains live and unclaimed at pin. No code/state change since dossier breaks the path.

## 2. Cross-chain funding and repatriation (ETH treasury)
- **ETH → Mezo (gas token acquisition + optional capital):**
  1. Swap ETH → WBTC on Ethereum Uniswap V3 WBTC/WETH 0.05% pool `0x4585fe77225b41b697c938b018e2ac67ac5a20c0`; then WBTC → tBTC on Curve 2BTC pool `0xB7ECB2AA52AA64a717180E030241bC75Cd946726` (coins [WBTC, tBTC], fee 1,000,000 = 0.04%). Alternative: buy tBTC via CEX/CoW/1inch; tBTC contract `0x18084fbA666a33d37592fA2633fD49a74DD93a88` (18 decimals).
  2. `tBTC.approve(MezoBridge, amount)` then `MezoBridge.bridgeTBTC(amount, recipientMezo)` on proxy `0xF6680EA3b480cA2b72D96ea13cCAF2cFd8e6908c` (impl `0x58d28da13cb18d1560d3eb0f992d58a1d773a625`). Live `minTBTCAmount() = 100,000,000,000,000 wei` = **0.0001 tBTC** (≈$4.49). `btcDepositInitializationDisabled()=true` disables only legacy native-BTC deposit init; `bridgeTBTC` remains open. Settles in minutes (docs); no fee observed beyond gas. Deposit arrives on Mezo as native BTC (18 decimals) and pays the exploit gas.
  3. Funding overhead: ~0.30% swap/slippage on $4.49 = $0.0135 + ~470k L1 gas at pin 84.8M wei/gas ≈ $0.059 = **$0.0725**; minimum upfront capital ≈ **$4.56**. Fallback: buy tBTC directly / use an existing Mezo BTC balance; native BTC bridge-in closed 2026-10-13.
- **Mezo → Ethereum → ETH (profit repatriation):**
  1. On Mezo, `BTC.approve(AssetsBridge precompile 0x7b7c...0012, amount)` then `bridgeOut(BTC, amount, 0, abi.encode(ethRecipient))`. Live `getMinBridgeOutAmount(BTC)=200,000,000,000,000 wei` (**0.0002 BTC**), `getOutflowCapacity(BTC)=3,974,104,000,000,000,000 wei` (3.974104 BTC), `getBridgeOutChains()=[0,1]` (Ethereum, Bitcoin). Bitcoin L1 minimum `getMinBridgeOutAmountForBitcoinChain()=9,027,000,000,000,000 wei` (~0.009027 BTC) is **too high** for 0.00096 BTC; use chain 0 Ethereum. Mezo approve+bridgeOut gas ~300k → 0.00000044 BTC ≈ $0.0197.
  2. 7-of-10 bridge validators attest (30–60 min docs); Ethereum `MezoBridge` releases **tBTC** to recipient minus flat fee `flatWithdrawalFees(tBTC)=27,000,000,000,000 wei` = **0.000027 tBTC ≈$1.212**; `withdrawalFee()=0 bps`. (Docs quote ~$3 flat for USD tokens; on-chain BTC flat fee is 0.000027 tBTC.)
  3. On Ethereum swap tBTC → WBTC via Curve 2BTC pool (pin quote 0.0009 tBTC → 0.0008973 WBTC, ratio 0.997 = ~0.3% including pool imbalance/fee), then WBTC → WETH on Uniswap V3 0.05% `0x4585...` (~$0.023 fee), unwrap WETH → ETH; L1 gas ~180k ≈$0.023. Total exit swap/discount+gas ≈$0.184. Fallback: Curve crvUSD/tBTC `0xf1F435...` then crvUSD→USDC→ETH; or hold tBTC if bridge/liquidity paused.
- **Cost stack (pin prices BTC $44,893 / ETH $1,480.62, Mezo gas 1,462,500 wei, ETH gas 84.8M wei; details `evidence/calculations.json`):**
  | Item | USD |
  |---|---:|
  | Gross drain 0.00096 BTC | 43.09728 |
  | Exploit gas ~4.2M @1,462,500 wei (measured constructor 3,945,477) | 0.27576 |
  | Bridge approve+bridgeOut Mezo gas ~300k | 0.01970 |
  | Bridge-out flat fee 0.000027 tBTC | 1.21211 |
  | Funding route swap 0.30% + L1 gas (~0.0001 tBTC deposit; principal recovered at exit) | 0.07249 |
  | Exit tBTC→WBTC discount/ratio 0.997 | 0.13824 |
  | Exit Uniswap 0.05% + L1 gas | 0.04557 |
  | **Total costs** | **1.76386** |
  | **Expected net now** | **41.33342** |
- **Net repatriated value:** starting ETH ~$4.56 → 0.0001 tBTC → Mezo BTC; after drain 0.00105386 BTC on Mezo (including leftover gas funding), bridge out leaves 0.00102642 tBTC on Ethereum → swap to about $45.895 → **net ≈ +$41.33**; no capital lock beyond ~30–60 min bridge attestation.

## 3. Private mempool / front-running
- **Mezo EVM:** Cosmos-SDK validator chain with a public CometBFT mempool; **no known Flashbots Protect / MEV Blocker / bloXroute private builder endpoint** for Mezo mainnet. The package's `submit.sh` and `run.sh` use direct RPC submission; for best protection use your own/trusted validator RPC (`PRIVATE_RPC_URL`) and submit with priority fee; no public private-relay command exists (unlike Ethereum). `forge script ... --rpc-url "$RPC" --broadcast --skip-simulation --gas-limit 6000000 -vvv` sends one constructor transaction.
- **Mitigation:** the exploit is a single constructor transaction (all three transfers, burns and BTC transfers execute atomically in one tx), so no searcher can interleave within the transaction or see intermediate NFT ownership. Copycat still possible if the signed tx is visible in the public mempool before inclusion: a watcher could reproduce the same three `safeTransferFrom` calls with their own request/signatures and higher gas. Mitigation: submit promptly via a trusted/own validator RPC with competitive priority fee; do not leak the signed raw tx; no intermediate state to race. There is no profit from sandwiching this transaction.
- **Copycat economics:** copying requires only gas (~$0.28) and yields the entire 0.00096 BTC; first-mover risk is real, which is why this must be broadcast promptly/privately; no capital barrier exists. The package's script signs locally at run time and does not pre-publish signed data in files.

## 4. Flashloan feasibility
- **Atomic flashloan of principal:** **unnecessary** — required principal is zero; only gas is needed, and the attack `withdraw` sends BTC to the contract then forwards to beneficiary in one tx. No flashloan can pay native gas token upfront unless borrowed in same tx (impossible for gas) and no capital is locked.
- **Acquisition-only flashloan:** not needed; no USDx/token acquisition; no flashloan fee. Native BTC gas is **not** flashloanable and is not required as principal; fund ~0.0001 tBTC via bridge or use existing balance. If someone wanted to borrow ~0.00096 BTC, no Mezo flashloan market is needed; gas + bridge minimum is dust.
- **LP/receipt/PT token flashloan / collateralized loop / non-atomic variants:** N/A — the exploit uses only `MezoForwarder.execute` + `withdraw` on expired NFTs; no collateral, LP token, receipt token, or flash provider required. **Verdict:** unnecessary (capital is dust; gas ~$0.28, all-in min ~$4.56 including tBTC bridge minimum). `flashloan_fee_usd = 0`, provider = none.

## 5. Minimum capital and loopability
- **All-in minimum from ETH treasury:** 0.0001 tBTC bridge minimum (~$4.4893) + funding swap/gas (~$0.0725) = **$4.5618**, plus optional buffer; the 0.0001 tBTC arrives as Mezo BTC and is recovered at exit, so economic cost is only fees/gas ($1.76 total across full lifecycle) — capital feasibility requires only ~$4.56 upfront. If the attacker already holds BTC on Mezo, minimum is just exploit gas ~0.0000062 BTC ≈ **$0.28**. Both are far below the **$500** budget; no shortfall.
- **Loopability:** **not loopable** — one-time legacy state; 3 expired NFTs exactly equal legacy supply/BTC balance; after one atomic constructor tx, legacy `supply=BTC balance=0`, no other expired veNFTs exist at legacy proxy, and current veBTC is fixed (`forwarder=0`). `loops=0` (single transaction, not a repeatable loop). Binding constraint: finite legacy BTC 0.00096 BTC and one-shot outdated proxy; stop after all three IDs burned/withdrawn. No decay curve; no need for repeated loops.

## 6. Maximum profit and siblings
- **Optimized size:** all 3 expired veNFTs must be drained together; amount fixed by locked balances: 10,000,000,000,000 + 949,000,000,000,000 + 1,000,000,000,000 = **960,000,000,000,000 wei = 0.00096 BTC** = entire legacy reserve. There is no larger size; any subset yields proportionally less (e.g., ID 7 alone 0.000949 BTC, ID 4 0.00001 BTC, ID 14 0.000001 BTC) but one tx captures all. Live max gross $43.0973; net **$41.3334** after all costs; below is the cap by actual balance/outflow:
  - Cap 1: legacy BTC balance = supply = 0.00096 BTC (verified at pin; no extra hidden balance; old ChainFeeSplitter separate contract 0.001304933 BTC stuck).
  - Cap 2: Mezo bridge-out min 0.0002 BTC met; outflow capacity 3.974104 BTC >> 0.00096; fixed flat fee 0.000027 tBTC.
  - Cap 3: Ethereum Curve/Uniswap exit liquidity is deep for the ~$45 amount (Curve 2BTC balances 4,402,097,569 sats = 44.02 WBTC and 89,553,078,601,804,500,064 wei = 89.55 tBTC); negligible price impact (pin quote ratio 0.997 includes tBTC discount and fee).
- **Sibling / duplicate table:**
  | Target | Chain | Address | Balance / TVL | Extractable | Status / evidence |
  |---|---|---|---:|---:|---|
  | Legacy veBTC (target) | Mezo | `0x7D807e9CE1ef73048FEe9A4214e75e894ea25914` | 0.00096 BTC ($43.10) | **$41.33 net** | **LIVE GO** — 3 expired NFTs, forwarder trusted; fork 6/6 pass |
  | Current veBTC | Mezo | `0x3D4b1b884A7a1E59fE8589a3296EC8f8cBB6f279` | 783.28759 BTC + managed rewards | $0 | FIXED: `forwarder()=0`, `_msgSender=msg.sender`; negative control rejects forged forwarder request |
  | Current veMEZO | Mezo | `0xb90fdAd3DFD180458D62Cc6acedc983D78E20122` | 288,468,205 MEZO supply | $0 | `forwarder()=0`; fixed impl; no exploit |
  | Legacy ChainFeeSplitter | Mezo | `0xcb79aE130b0777993263D0cdb7890e6D9baBE117` | 0.001304933139009848 BTC (~$58.66) | $0 stuck | `updatePeriod()` reverts arithmetic underflow 0x11 inside old RD `checkpointToken` because tokenLastBalance 0.0421108569 BTC > balance 0; no other withdraw path in source |
  | Legacy RewardsDistributor | Mezo | `0x535E01F948458E0b64F9dB2A01Da6F32E240140f` | 0 BTC; tokenLastBalance 0.0421108569 BTC stale | $0 | No balance; claim path also reverts/irrelevant |
  | Legacy Voter | Mezo | `0x3A4a6919F70e5b0aA32401747C471eCfe2322C1b` | 0 BTC / 0 MEZO, length 0 | $0 | empty/old, no funds |
  | Other deployer 0x123694... creations | Mezo | 300 creations / 271 code-hash clusters | audited core + legacy | $0 | no other unprivileged drain found; current core fixed |
  | Other chains | — | — | — | $0 | Mezo-only deployment; no cross-chain Mezo Earn siblings |
  | Duplicate/overlap | — | — | — | — | No other EX targets Mezo Earn; only EX-04 (`extractables/` grep); EX-35 is unrelated Magic Eden ERC-2771 |
- **Total cap:** 0.00096 BTC exactly; no sibling adds extractable value. All other legacy funds are stuck or zero; current core is fixed and large TVL not vulnerable.

## 7. Timing, locks and maturity
- **Best execution window:** immediately / any block — all three locks expired on 2025-10-01, 2025-10-16 and 2025-11-05; `voted=false`, `escrowType=NORMAL`, `isPermanent=false`; `withdraw` condition `block.timestamp >= locked.end` is satisfied by >1 year. No gate, no epoch/oracle/keeper; next blocks are live (Mezo head confirmed advancing; latest public block at capture 14056563 then later 14056974). Competition: permissionless first-mover; execute as soon as possible/privately.
- **Locks >24h / maturity:** none. Exploit is atomic one tx; bridge-out attestation ~30–60 min (docs); Ethereum swap/gas minutes; total same day; `maturity_days=0`, `maturity_date=""`. No way/need to shorten; nothing locked >24h. If bridge-out is paused, fallback hold BTC/tBTC and retry; not a protocol lock.
- **Dated execution calendar:** **T0 2026-12-22T00:32Z** (preflight pin) → acquire ≥0.0001 tBTC on Ethereum + approve/bridgeTBTC (~10–30 min) → funds arrive as Mezo BTC → **T+~5 min** exploit constructor tx (one tx, all 3 NFTs, gas ~4.2M) → **T+~30–60 min** approve BTC + `AssetsBridge.bridgeOut` to Ethereum → 7/10 attestation releases tBTC minus 0.000027 tBTC fee → **T+~1–2 h** swap tBTC→WBTC→WETH→ETH, repatriate ETH treasury. Fallbacks: CEX/aggregator tBTC purchase; retry bridge; curve crvUSD/tBTC.

## 8. Risk assessment
| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: legacy implementation upgrade/forwarder disable before tx | L | H | Preflight codehash/forwarder/supply; execute promptly; abort if changed | L |
| Smart contract: current veBTC re-enables forwarder (irrelevant to legacy) / unknown guard | L | L | Current forwarder=0 checked; target legacy path directly fork-proven | L |
| Market: BTC price moves between drain and exit (minutes/hours) | M | M | Exit quickly; 0.00096 BTC price risk ≈ ±$0.5 per 1% move; net still large | L/M |
| Execution: gas spike, RPC failure, wrong chain/nonce, constructor revert | L | M | Mezo gas price fixed ~1.46M wei; preflight chainid/codehash/state; 6M gas limit; one atomic tx | L |
| MEV/front-running/copycat seeing signed tx in CometBFT public mempool and copying first | M | H | Single atomic constructor tx; use trusted/own validator RPC/priority fee; do not pre-publish signed tx; no intra-tx interleave | M |
| Bridge: tBTC deposit/bridge-out paused, attestation delay, fee/fee change, wrapped tBTC depeg | L | H | Min 0.0002/max 4 BTC capacity checked; 7/10 validators; fallback hold tBTC/Curve crvUSD/TBTC; small amount | M |
| Regulatory/legal: sanctions/AML; BTC/tBTC treatment; validator/bridge KYC | L | M | Permissionless contract interaction, no KYC; use normal wallet; no sanction listed; small size; legal characterization low risk | L |
| Counterparty/admin: legacy proxy team/Safe could rescue/drain first; bridge validators or tBTC custody | M | H | First-mover race; execute promptly; confirm live balances/owners; bridge is 7/10 and tBTC collateralized; size dust | M |
| Worst-case loss | — | — | If tx reverts: gas ~$0.28 + funding swap/gas ~$0.07 = ~$0.35; if drained by copycat: same gas/funding loss (~$0.35, keep ~$4.5 gas funding recoverable minus bridge flat fee if bridged back ~$1.2 → max ~$1.6); if bridge-out stalls after drain: up to ~$47 BTC/tBTC locked until attestation/bridge resumes; no private key risk if env-only | ~$1.6 immediate worst / ~$47 bridge-liveness worst |

## 9. Execution package
- Files in `broadcast/`: `README.md`, `foundry.toml`, `run.sh`, `submit.sh`, `src/MezoLegacyAtomicDrain.sol` (atomic constructor drain), `script/MezoLegacyDrain.s.sol` (preflight+sign+broadcast), `test/MezoLegacyFork.t.sol` (6 fork tests), `unsigned_tx.json` (unsigned example constructor tx); vendored `lib/forge-std/`.
- Env names: `MEZO_RPC_URL` (or `RPC_URL`), `PRIVATE_KEY` (broadcast only; env only; dry-run generates ephemeral in-memory key if unset), `PIN_BLOCK=14056563`, `GAS_LIMIT=6000000`, `CONFIRM_BROADCAST=YES`, `CONFIRM_MEZO_MAINNET=YES`, optional `PRIVATE_RPC_URL`.
- Exact commands:
  - `cd execution-campaign/reports/EX-04-mezo-earn-legacy-vebtc/broadcast && export MEZO_RPC_URL="https://mainnet.mezo.public.validationcloud.io" && ./run.sh --dry-run` → preflight + 6/6 fork tests + script readiness (`expected_btc_total_wei: 960000000000000`); captured `evidence/dry_run.log`.
  - `export PRIVATE_KEY="<env-only key>"; CONFIRM_BROADCAST=YES CONFIRM_MEZO_MAINNET=YES ./run.sh --broadcast` or `PRIVATE_RPC_URL=... ... ./submit.sh`.
- Preflight abort conditions: wrong chain id (≠31612), stale head (>600s), codehash changed, forwarder/token not expected, supply or BTC balance ≠960,000,000,000,000, current veBTC forwarder !=0, any NFT owner/locked/voted/escrowType changed, bridge capacity < drain.
- Simulation/fork evidence: `evidence/fork_verify.log` (6 passed: atomic drain, live state, 4 negatives), `evidence/script_dryrun.log`, `evidence/raw_rpc.json`, `evidence/live_state.json`, `evidence/bridge_and_exit.json`, `evidence/calculations.json`.
- **Rollback/exit plan:** constructor is atomic — if any takeover/withdraw/transfer fails the whole deployment reverts and legacy NFTs remain untouched; only gas spent. If drain succeeds, legacy supply/balance =0 and attacker holds BTC; bridge out at least 0.0002 BTC to Ethereum (or hold BTC on Mezo); if bridge-out reverts due pause/capacity, hold BTC and retry, do not use Bitcoin L1 route (needs ~0.009027 BTC). If a copycat wins first, your tx reverts; recover unspent gas tBTC.

## 10. Verdict and reasoning
**GO (`executable_within_budget`).** Decisive live facts at Mezo block 14056563: legacy `supply()` = `BTC.balanceOf(legacy)` = **960,000,000,000,000 wei (0.00096 BTC ≈ $43.10)**; all three NFT owners/expired states confirmed; legacy forwarder `0xE6F9...7085` live; current veBTC `forwarder=0`; codehash unchanged; fork 6/6 pass (atomic constructor drain + negative controls); measured gas 3,945,477 (budget ~4.2M @1.4625M wei = $0.276). All-in minimum capital **≈$4.56** (0.0001 tBTC bridge minimum + ~$0.0725 swap/L1 gas) — easily within $500; if already funded on Mezo, ~$0.28 gas. Expected net now **$41.33** after all-in costs (gross $43.10 − $1.76 costs: exploit gas $0.276, Mezo bridge gas $0.020, bridge flat fee $1.212, funding $0.072, exit swap/discount/gas $0.184). Maturity **0 days**, no lock, no flashloan, single atomic tx; bridge-out 30–60 min, min 0.0002 BTC met, capacity 3.974 BTC. Residual caveats: Mezo BTC precompile not emulated by upstream revm (local fork/script stubs `transfer()`; on-chain broadcast uses real precompile, same call path); exact bridge attestation time/fee docs vs on-chain flat fee; no private mempool on Mezo (copycat risk mitigated by atomic single tx + prompt trusted submission). No blockers remain; GO.

## 11. Evidence index
- `evidence/block_headers.json` — pinned Mezo block 14056563 header/timestamp/hash and Ethereum exit block 26682367 header.
- `evidence/raw_rpc.json` — raw JSON-RPC `eth_chainId`, `eth_gasPrice`, `eth_getCode`, `eth_call` for legacy/current veBTC, siblings, bridge precompile, Ethereum MezoBridge, Curve quotes.
- `evidence/live_state.json` — parsed live legacy state, owners/locks, code hashes, siblings, bridge config, gas prices, Curve quote.
- `evidence/live_reads.txt` — human-readable reads and fork summary.
- `evidence/prices.json` — CoinGecko/DefiLlama snapshot (BTC $44,893, ETH $1,480.62, tBTC $44,972.50).
- `evidence/bridge_and_exit.json` — Mezo/Ethereum bridge parameters, fees/minimums/capacity, tBTC funding/exit routes and pool/documented facts.
- `evidence/fork_verify.log` / `evidence/fork_verify.sh` — 6-test fork verification at Mezo block 14056563 (atomic drain + 4 negative controls).
- `evidence/script_dryrun.log` / `evidence/dry_run.log` — script build/dry-run output and `run.sh --dry-run` preflight/test log.
- `evidence/calculations.json` — exact cost stack and net/cashflow arithmetic.
- **UNVERIFIED (`evidence/UNVERIFIED.md`):** actual Mezo custom BTC precompile execution inside constructor on upstream revm (stubbed locally; live RPC balance/supply exact and transfer calls asserted); exact deliverable bridge-out fee/time beyond on-chain flat fee/docs; exact future DEX slippage; Mezo public mempool ordering/copycat timing; no broadcast performed. None blocks GO because exploit contract path is verified and all critical state/fees are live-read/fork-proven; residual risk is execution/timing, not economic viability.
