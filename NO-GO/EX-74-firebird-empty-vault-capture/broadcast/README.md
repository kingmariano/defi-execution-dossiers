# EX-74 — Firebird empty-supply Vault first-depositor capture — guarded broadcast package (Polygon)

**Verdict context: NO-GO (`no_go`)** — the first-depositor flaw in Firebird Vault
`0x1d96B742F93CB0038ECb7Aa9643807CF2657Ce7e` is real and live-reproducible on a Polygon
fork at fresh block **99465144** (and dossier pin **99453000**): `totalSupply()==0`,
`balance()==952,142,695,782 CAT-LP` ($1.9057 gross at live prices), deposit 1 wei LP →
1 wei share → withdraw captures all CAT-LP → pair.burn gives `0.953346826605652818 DAI
+ 0.953086 USDT0`. But live net after gas/exit is only ~**$1.79–$1.84** and gross is
**$1.90571**, below the **$5** NO-GO threshold; it is one-shot and not loopable. See
`../REPORT.md`.

## Addresses / chains

| Role | Address |
|---|---|
| Chain | Polygon PoS mainnet, chain id **137** (fresh pin block **99465144**, hash `0xe328397d…`; dossier pin 99453000; head at collection 99465274) |
| Vulnerable Firebird Vault | `0x1d96B742F93CB0038ECb7Aa9643807CF2657Ce7e` |
| Vault token (CAT-LP DAI/USDT0 pair) | `0x8432E5C41C5c9Fd2A4c0c7deF017eFB4F89c1327` |
| token0 DAI (18 dec) | `0x8f3Cf7ad23Cd3CaDbD9735AFf958023239c6A063` |
| token1 USDT0 (dossier calls it USDT; 6 dec, live symbol `USDT0`) | `0xc2132D05D31c914a87C6611C10748AEb04B58e8F` |
| VaultController | `0x62c1B18902674AbEbB0B354dd4b3A511A73f97f0` |
| StrategyPolycatLp | `0xb6003FBAC426c331469Fd61Fa1D8E9bb52D8dD19` |
| Polycat MasterChef (`farmPool`, poolId 17) | `0x4ce9Ae2f5983e19AebF5b8Bae4460f2B9EcE811a` (dossier address `0x0895…0452` has **0 code length** live/at pin — wrong dead address; live strategy `farmPool()`=0x4ce9) |
| VaultMaster proxy / impl | `0x439392419b8bEEe085A3Fd913eF04e116cE99870` / `0x73e713F8e39F181D5fb5B60F178C82Ebb7d54649` |
| ReserveFund proxy / impl | `0x5d53C9f5017198333c625840306d7544516618e4` / `0xd01224268a0f2ff5659a14af96051701070a1211` |
| Governance / strategist EOAs (privileged, not used) | `0xa20ca7c6705fB88847Cbf50549D7A38f4e99d32c` / `0xc5584892F5B81C58D0547891641a91c245C26209` |

Explorer links: `https://polygonscan.com/address/<address>` and
`https://polygonscan.com/block/99465144`.

## Live state at fresh pin 99465144 (and dossier pin 99453000)

- Vault: `token()==CAT-LP`, `totalSupply()==0`, `balance()==952,142,695,782` LP wei,
  `depositPaused()==false`, `withdrawPaused()==false`, `earnBefore()==false`,
  `earnLowerlimit()==1`, `openHarvest()==true`, `pendingCompound()==0`,
  `totalPendingCompound()==952,142,695,782`, `startReleasingCompoundTime()=1684403442`,
  `endReleasingCompoundTime()=1684405242` (expired 2023), `acceptContractDepositor()==false`,
  `getPricePerFullShare()==1e18`, `depositLimit()==0`.
- Controller: `want()==CAT-LP`, `strategyLength()==1`, `strategies(0).strategy==0xb6003…`,
  `quota=max uint`, `percent=100`, `withdrawalFee()==0`, `investDisabled()==false`,
  `balanceOf()==952,142,695,782`.
- Strategy: `vault()==VAULT`, `farmPool()==0x4ce9…`, `poolId()==17`,
  `balanceOf()==952,142,695,782`, `balanceOfPool()==952,142,695,782`, `strategist()==0xc558…`.
- MasterChef `0x4ce9…`: `poolLength()==28`, `poolInfo(17)` lpToken `0x8432…` (CAT-LP),
  `userInfo(17, strategy)` amount `952,142,695,782`, rewardDebt `319,848,813,158,238,308,332,220,427`.
- CAT-LP pair: `token0=DAI`, `token1=USDT0`, `totalSupply()=1,517,449,090,285,365`,
  `getReserves()=[1,519,668,389,483,416,179,729 DAI wei, 1,520,844,354 USDT0 units]`,
  `balanceOf(vault)==0`, `balanceOf(controller)==0`, `balanceOf(strategy)==0`.
- VaultMaster: `withdrawalProtectionFee()==0`, `performanceFee()==450`, `gasFee()==0`,
  `reserveFund()==0x5d53…`; DAI/USDT0 token metadata: DAI 18 dec, USDT0 6 dec.
- **Code hashes unchanged at dossier pin, fresh pin, and head** (`evidence/code_hashes.json`):
  Vault 22,528 B `0x6cec1dd8…`; CAT-LP 8,635 B `0x6e5704e4…`; Controller 17,822 B
  `0x1d741430…`; Strategy 24,172 B `0x17246885…`; MasterChef 10,086 B `0x7ef42b23…`;
  VaultMaster proxy 2,393 B `0x9c6e5fc2…` / impl 8,968 B `0x79025439…`; old dossier
  MasterChef `0x0895…` 0 bytes `0xc5d24601…`.

## Files

| File | Purpose |
|---|---|
| `script/Deposit.s.sol` | Step 1 EOA flow: preflight, transfer tiny DAI/USDT0 to pair, `pair.mint`, approve vault, `vault.deposit(1,0)` → 1 wei share. `EX74_PREFLIGHT_ONLY=1` read-only mode (no key). |
| `script/Withdraw.s.sol` | Step 2 (must be later block): withdraw 1 share → 952,142,695,783 CAT-LP, transfer all LP to pair, `pair.burn(attacker)` → DAI/USDT0. `EX74_PREFLIGHT_ONLY=1` read-only mode. |
| `test/ForkProof.t.sol` | Foundry fork test: positive capture at pin + 3 negative controls (same-block withdraw reverts `REENTR MINT-BURN`, contract caller blocked `contract not support`, non-first depositor receives 0 shares). |
| `run.sh` | Guarded wrapper: default dry-run read-only preflight + optional forge simulation without `--broadcast`; `--fork-sim`; `--broadcast` requires confirmation + key + chain-id 137. |
| `submit.sh` | Broadcast entrypoint requiring `CONFIRM_BROADCAST=YES_EX74`. |
| `unsigned_tx.json` | Unsigned raw transaction/calldata template for the 8 EOA steps (chainId 137, no key/signature). |
| `src/FirebirdInterfaces.sol` | Minimal interfaces used by scripts/tests. |
| `foundry.toml` + vendored `lib/forge-std/` | Foundry config/test dependency (vendored lib not listed as authored file). |

No private key, mnemonic, or key-bearing RPC URL is stored in any file. Build caches
(`out/`, `cache/`) are not shipped.

## Environment variables (names only)

| Env | Purpose |
|---|---|
| `RPC_URL` | Required; Polygon mainnet RPC (chain id must be 137). Do not store key-bearing URLs in files. |
| `PRIVATE_KEY` | Required for `--broadcast`; optional for dry-run simulation (needs funded DAI/USDT0/gas). Never put it in a file. |
| `CONFIRM_BROADCAST` | Must equal `YES_EX74` with `--broadcast`. |
| `EX74_STAGE` | `deposit` (default) or `withdraw`. |
| `FORK_BLOCK` | Optional fork block for `--fork-sim` (default 99465144; use 99453000 for dossier pin). |
| `FORK_RPC_URL` | Optional archive RPC for fork test (default `RPC_URL` or `https://polygon.drpc.org`). |

## Exact commands (copy-pasteable)

```bash
cd execution-campaign/reports/EX-74-firebird-empty-vault-capture/broadcast

# 1) Read-only preflight / dry-run (no key; Polygon chain id check + live state)
export RPC_URL="https://polygon.drpc.org"
./run.sh --dry-run --stage deposit
# Optional withdraw-stage preflight (logs state; requires deposit stage for real withdraw)
./run.sh --dry-run --stage withdraw

# 2) Local fork simulation at fresh pin + negative controls (no key, no broadcast)
FORK_BLOCK=99465144 ./run.sh --fork-sim
# Dossier pin:
FORK_BLOCK=99453000 ./run.sh --fork-sim

# 3) Optional dry-run forge-script simulation with a funded local key (no --broadcast)
export PRIVATE_KEY="0x..."    # local shell only
./run.sh --dry-run --stage deposit

# 4) Guarded broadcast (only if you deliberately proceed; live NO-GO)
export PRIVATE_KEY="0x..."    # local shell only
export CONFIRM_BROADCAST="YES_EX74"
./submit.sh --stage deposit
# wait >=1 Polygon block (~2s) so block.number differs from deposit
./submit.sh --stage withdraw
```

## Expected output / preflight checks / abort conditions

- `./run.sh --dry-run --stage deposit` without `PRIVATE_KEY` prints:
  `EX74_PREFLIGHT: OK_NO_KEY_READ_ONLY`, `chainid=137`, `vault totalSupply=0`,
  `vault balance LP wei=952142695782`, pair reserves, exits 0. No tx signed/sent.
- `./run.sh --fork-sim` runs 4 tests: `test_latest_exploit_capture`,
  `test_negative_contract_caller_blocked`, `test_negative_nonfirst_depositor_gets_zero_shares`,
  `test_negative_same_block_withdraw_reverts` — all PASS at 99465144 and 99453000.
  Logs show preBalance 952142695782, minted LP 998736, shares 1, withdraw 952142695783,
  DAI out 953347826605652818, USDT0 out 954086, DAI profit 953346826605652818, USDT0
  profit 953086; second depositor shares 0; same-block withdraw reverts.
- **Abort conditions (enforced):** chain id ≠137; vault `token()!=CAT-LP`;
  `totalSupply()!=0` (deposit) / `totalSupply != attacker shares` (withdraw);
  `balance()==0` / not captured; deposit or withdraw paused; controller/protection fee
  nonzero; attacker DAI<1e12 or USDT0<1000; deposit does not mint exactly 1 share;
  same-block withdraw reverts `REENTR MINT-BURN` (run next block); pair tokens/reserves
  wrong; broadcast without `CONFIRM_BROADCAST=YES_EX74` or `PRIVATE_KEY`.
- **Exit/rollback:** if deposit succeeds but withdraw fails (e.g. same-block), wait one
  block and rerun withdraw; shares stay in your EOA. If a copycat deposits first, your
  deposit either mints 0 shares (abort due `shares==1` require) or `totalSupply()!=0`
  preflight abort; you lose only gas (and tiny LP dust if minted LP stays in wallet).
  If pair.burn fails, LP stays in your wallet and can be burned later. Worst-case loss
  with no bridge: 0.000001 DAI + 0.001 USDT0 + ~$0.02–$0.03 gas (~$0.025); with optional
  bridge/funding, add bridge fees (see below).

## Private mempool / MEV route

- **Polygon PoS has a public Bor/validator mempool; there is no canonical Ethereum-style
  Flashbots Protect / MEV Blocker private bundle auction.** Use a private/trusted RPC or
  your own Bor node/validator connection (set `RPC_URL` to it; never put key-bearing URLs
  in files) and submit the deposit/withdraw promptly. Because the exploit needs two blocks
  (`REENTR MINT-BURN` guard), the 1-wei deposit transaction is visible if submitted to a
  public mempool; a copycat searcher could submit their own 1-wei deposit before yours
  and capture the $1.9 stranded LP (paying ~$0.02 gas, still net ~$1.88). Private/own
  node orderflow reduces but does not eliminate this race; low value and thin profit make
  it unattractive to sophisticated searchers but a simple copycat is possible. Do not
  submit to a public mempool without understanding this risk.

## Cross-chain funding / repatriation (ETH treasury)

Live quotes (2026-12-22, `evidence/exit_liquidity_and_bridges.json`; LiFi API was rate
limited HTTP 429 at check, so Relay/Across raw quotes used):

- **ETH → Polygon (native gas POL):** Relay quote `0.005 ETH → 132.568525242253498901 POL`
  ($7.351592), fee total `$0.055332` (`0.000033729768087834 ETH` relayer + `0.0000036708 ETH`
  gas; ~2s), minimum/limits not lower-tested. Alternative Across WETH `0.005 ETH → WETH`:
  fee `0.000003298995209892 WETH` (~$0.0049), 2s, min deposit `0.000338375 ETH` (~$0.50);
  then swap WETH→POL on Polygon (~0.05% + ~$0.002 gas) — but needs POL for swap gas if
  starting empty, so Relay/Cex route is practical for native POL. **Capital:**
  0.005 ETH ($7.43) is mostly retained as POL; out-of-pocket fee ~$0.055; if already on
  Polygon, gas+principal ~$0.025–$0.03. Under $500 either way. Fallback: canonical
  Polygon PoS bridge (buy POL ERC20 on Ethereum, deposit to Polygon; ~5–30 min, L1 gas
  ~$0.01 at 71.8M wei/gas; exact bridge quote not fetched) or CEX (KYC, min unverified).
- **Token acquisition:** DAI and USDT0 on Polygon are deep bridged stablecoins (DAI
  totalSupply 449,613,449.13; USDT0 totalSupply 676,159,059.51 at fresh pin); swap tiny
  gas/POL or bridged USDC to 1e-6 DAI + 0.001 USDT0 on a Polygon DEX (principal ~$0.001;
  exact DEX quote not needed for dust; swap gas ~$0.002).
- **Polygon → ETH (repatriate proceeds):** exploit yields 0.9533468266 DAI + 0.953086
  USDT0 (~$1.90571 at live prices). Swap to ~1.9 USDC on Polygon (~0.05% fee + ~$0.002
  gas), then Across Polygon→Ethereum USDC quote: `1.9 USDC` output `1.886255 USDC`,
  fee `0.013745 USDC` (0.723%), ~7s. Alternative Across USDT0: `1.9 USDT0` output
  `1.888823 USDT0`, fee `0.011177` (0.588%), ~8s (DAI Across route not enabled). Then
  swap USDC/USDT0 to ETH on Ethereum (~0.05% + ~$0.013 gas at 71.77M wei/gas). Fallback:
  other bridge/CEX (KYC/min unverified). Net after Polygon gas + exit + live Relay
  funding fee ≈ **$1.79** (after Across-only funding ≈ $1.84); still <$5.
- **Net repatriated value:** gross $1.90571; net after Polygon gas ~$1.87852; after
  exit ~$1.84778; after live funding fee ~$1.79–$1.84. Not economically viable under
  the $5 threshold; no bridge risk taken if NO-GO.
