# UniDerp — attacker-controlled auction/factory `migrate` drains launcher deploy fees (EXTRACTABLE)

- **Protocol:** UniDerp (DefiLlama `uniderp`, id 6126; queue rank 2526; category Launchpad; primary track `prediction-launchpad`; wave 51 agent 14)
- **Chain:** Unichain (chainId 130), exploit block **64457530** (`0xffda769214e8423e427d362688fdf5f4ffdb11c805302af89afd00678852e252`, timestamp 1795205889); fork PoC pinned at block **64457529**
- **Severity:** High / critical value loss for protocol fee custody (unprivileged, permissionless, repeatable whenever launcher holds balance above deployFee+gas)
- **Verdict:** `EXTRACTABLE` (confidence `HIGH`)
- **Bug class:** launchpad migration/finalization trusts caller-supplied auction/factory and unvalidated external return values (`currencyRaised()` / `clearingPrice()`); launcher ETH balance spent as LP at attacker-influenced price (PRD-08/PRD-14 analog, `INV-PRD-06`/`INV-PRD-07`).

## Protocol and addresses

UniDerp is a Uniswap v4 launchpad on Unichain: launcher deploys a token/pool, creates a CCA/auction launch, and migrates proceeds/LP. Current target state verified at Unichain pin **67747622** and historical exploit block **64457530**:

| Contract | Address | Role / snapshot |
|---|---|---|
| Launcher proxy (ERC1967Proxy, UUPS) | `0xb42B41140d921b621246016eC0ecb8dbE3216948` | Code 855 bytes hash `0x0959a24...`; EIP-1967 impl slot `0x1b2bad098d6d54c58ac67be2b7ded59c87ffd260`; deployer `0xa1e657...` nonce 20 block 17674471 tx `0x721a9d...`; historical pre-exploit ETH balance **191,820,000,000,000,000 wei** -> post **901,111,808 wei**; current balance **901,111,808 wei**; deployFee **690,000,000,000,000 wei**; holds 30,000,000,000,000,000,000,000,000,000 raw `e7ca` and 29,999,999,999,999,999,999,551,777,773 raw `c36f` at latest |
| Launcher implementation | `0x1b2bad098d6d54c58ac67be2b7ded59c87ffd260` | UUPS implementation; 22,311 bytes hash `0xe3c704...`; deployer `0xa1e657...` nonce 27 block 35964929 tx `0xbaf0c5...`; unverified source, heimdall decompiled (`recon/heimdall_launcher`); contains launch/migrate selectors `0x87252692` / `0xce5494bb` |
| Current hook | `0x782d2a5624cfac246fd8f001ccd4d7582a0b8444` | `hooks()` of launcher at pin; 6,904 bytes hash `0xdf64e2...`; created via CREATE2 factory `0x13b0d85ccb8bf860b6b79af3029fca081ae9bef2` by `0xa1e657...` tx `0x288a35...` block 29088111; unverified source (`recon/heimdall_hook_new`); exploit tx uses PoolManager/hook swap path |
| Current liquidity locker | `0x8672321a7e36ca3d214d025752838c72a0b30e2a` | Verified `UniV4LiquidityLocker` (creator `0x296812aa...` block 19066941); external dependency, not on exploit path |
| PoolManager (Uniswap v4) | `0x1F98400000000000000000000000000000000004` | Paid attacker **187,983,600,000,000,000 wei** in Swap event during exploit |
| Attacker / helper / mocks | `0x04b078e3026bfe729f8920b38a821f60e5e7391f` (EOA), `0x0a1b8cfc4d4358845e0793405fafa81bd58bfda8` (helper), `0xa6a29bdadce7a423064ad8119ee3b3f8f20801f3` (mock factory), `0x0c4f9243ceE6295629eBb275cdf2Ab144BC969e1` (mock auction), `0xC36F9fB7bEefcf44F4cc6578F24367aDB3d53466` (exploit token), `0xE7CAc5Aa0eF1bFa66315Cb740db4Fd3F327eA338` (legit CCA token) | Historical tx `0x86bb7b321eb8677eb95fe469ac510eb663e4924659587adba5564c4c5f529654`; helper was exact contract created by tx from attacker nonce 0 with value 690,000,000,000,000 wei |
| Admin / owner | Safe `0xb27561ddf899fbb868418f8ac668925ba0befa83` (1/1 owner `0x2bec86c1671cc1ffa2fd7468585894e03329b28b`) | Role admin; not needed for exploit |

Full lineage: `addresses/uniderp.json` and `waves/wave_51/work/uniderp/recon/lineage_uniderp.json` (deployers `0xa1e657...` 21 direct CREATE + 4 hook CREATE2 via factory, `0x4bbbc194...` 30 code-bearing creations, factory `0x13b0d85...`; 54 code-bearing creations, 38 runtime clusters; old launcher/referral/hook families all mapped). Base was checked: no live UniDerp code at known addresses or deployer-derived addresses (zero code; deployer nonces 2/4 all zero-code).

## Bug

Pre-exploit state at block 64457529:
- Launcher `0xb42B...` held **191,820,000,000,000,000 wei** (accumulated launch deploy fees; 277 standard launches in recon, each paying deployFee 690,000,000,000,000 wei).
- Attacker EOA `0x04b0...` had nonce 0 and balance 5,000,000,000,000,000 wei.

The exploit transaction `0x86bb7b...` was a contract creation from the attacker with input = `recon/exploit_creation.hex`, value 690,000,000,000,000 wei. Its constructor:
1. Created mock factory `0xa6a2...` and mock auction `0x0c4f...`, with mock auction `currencyRaised()` returning `msg.sender.balance`, `clearingPrice()` returning `2^128`, public `pullTokens(address)`, `setToken` factory-only, `strategy()` = mock factory.
2. Called launcher launch selector `0x87252692` (CCA launch path) with attacker-controlled auction/factory; launcher stored mapping entry for the attacker auction without any canonical allowlist.
3. Called public `migrate(address)` selector `0xce5494bb` on the launcher with `arg0 = 0x0c4f...`.

In `migrate`, the implementation (heimdall decompiled `recon/heimdall_launcher/decompiled.sol`) only checks that the mapped auction address has code (`code.length`) and then:
- calls `sweepCurrency()` and `sweepUnsoldTokens()` on `storage_map_a[arg0].field_0` (attacker-controlled auction),
- calls `checkpoint()` on an internal/vault address; if that path falls through, calls attacker auction `currencyRaised()` and `clearingPrice()` staticcalls without validating actual currency received, token, price, or factory;
- uses these values to initialize/fund the Uniswap v4 pool/LP through PositionManager/PoolManager using **the launcher's own ETH balance** (launcher sent 192,510,000,000,000,000 wei total including the fresh 690,000,000,000,000 wei deployFee).

Because `clearingPrice()` was attacker-supplied `2^128` and the token was attacker-minted via the mock factory, the created pool was mispriced; the helper then swapped a tiny amount of the attacker token through the Uniswap v4 PoolManager and received **187,983,600,000,000,000 wei** in `PoolManager.take`/Swap event `0x40e9cecb...`. The launcher lost **191,819,999,098,888,192 wei** (its pre-existing fee balance minus residual 901,111,808 wei; the new 690,000,000,000,000 wei deployFee was also consumed into LP, while attacker got 187,983,600,000,000,000 wei out).

Relevant decompiled external calls (`recon/heimdall_launcher/decompiled.sol` around lines 208–260):
- `migrate(address arg0)` requires `storage_map_a[arg0].field_0.code.length`, then `sweepCurrency()`, `sweepUnsoldTokens()`, `currencyRaised()` staticcall, `clearingPrice()` staticcall; no check that `arg0` is a canonical auction or that returned currency/token amount matches actual balance.

## Trigger path

1. Attacker creates helper with constructor args `(launcher 0xb42B..., attacker 0x04b0...)` and tx value 690,000,000,000,000 wei (deployFee); helper creates mock factory + mock auction and registers/calls launch selector `0x87252692`.
2. Attacker/helper calls public `migrate(mockAuction)`; no role check, no allowlist; migrate sweeps/reads attacker auction return values and spends launcher balance as LP at attacker-influenced price.
3. Helper swaps exploit token `0xc36f...` via Uniswap v4 PoolManager `0x1F984...0004`; PoolManager pays attacker `187,983,600,000,000,000 wei` (Swap event `0x40e9cecb...`).
4. Attacker receives net profit after tx value 690,000,000,000,000 wei, gas 20,485,253,787,257 wei and L1 fee 341,438,309,187 wei.

No privileged role is used: `migrate` is external/public; the only caller-controlled code is the attacker auction/factory; the real launcher proxy/impl and live hook are deployed target contracts.

## Before / after state (historical block 64457529 -> 64457530)

| | Before (block 64457529) | After (block 64457530) |
|---|---:|---:|
| Launcher proxy ETH | **191,820,000,000,000,000 wei** | **901,111,808 wei** |
| Launcher ETH loss | — | **191,819,999,098,888,192 wei** |
| Attacker EOA ETH | **5,000,000,000,000,000 wei** | **192,272,773,307,903,556 wei** |
| Attacker net delta | — | **+187,272,773,307,903,556 wei** |
| Tx value (deployFee) | 0 | 690,000,000,000,000 wei |
| PoolManager Swap payout | — | 187,983,600,000,000,000 wei |
| Gas / L1 cost | — | 20,485,253,787,257 + 341,438,309,187 wei |
| Exploit token `0xc36f...` at launcher | 0 (token not created yet) | 29,999,999,999,999,999,999,551,777,773 raw at latest (~30B) |
| Legit CCA token `0xe7ca...` at launcher | 30,000,000,000,000,000,000,000,000,000 | unchanged |

CI fork replay at block 64457529 reproduced:
- helper address exactly `0x0a1b8cfc4d4358845e0793405fafa81bd58bfda8` (exact historical nonce-0 attacker context via `CreateRunner` etched at attacker + `receive()`),
- mock auction `0x0c4f...` and token `0xc36f...` exact historical addresses,
- launcher loss exact **191,819,999,098,888,192 wei** (asserted post balance 901,111,808),
- attacker gross delta `187,983,600,000,000,000 wei` (net after charging the same 690,000,000,000,000 wei value outlay `187,293,600,000,000,000 wei`).

## Economics

- Realized exploit: **0.187272773307903556 ETH** net after 0.00069 ETH tx value, gas and L1 fee; USD at DefiLlama ETH price $1573.386 (2026-12-28) ≈ **$294.65**; max drained from historical launcher **0.191819999098888192 ETH** ≈ **$301.81**.
- Attacker also received ~70B of its own newly-created exploit token `0xc36f...` (worthless; not counted in USD); launcher retains ~30B c36f and 30B legit `e7ca` (unpriced in this dataset; not part of ETH profit).
- Gate: open; attacker only pays deployFee via tx value; current residual launcher ETH (901,111,808 wei) is far below deployFee, so an immediate ETH-only repeat is negative until accumulated fees rise above ~0.000017 ETH (historical swap returned ~97.6% of launcher spend). Every new launch adds 690,000,000,000,000 wei deployFee to launcher, restoring profitable drain threshold; bug remains live in current impl `0x1b2bad...` and hook `0x782d...`, and the token residual gives additional repeat surface.
- No flash loan/bridging/oracle needed; single atomic contract-creation transaction.

## PoC and reproduction

- Harness: `research/campaigns/remaining-defi-categories/waves/wave_51/work/uniderp/fuzz/test/UniDerpExploit.t.sol` (+ `fuzz/foundry.toml`, `fuzz/exploit_creation.hex` copied from `recon/exploit_creation.hex`).
- GitHub Actions CI run **52411080997** (`waves/wave_51/work/uniderp/ci-artifacts/run-52411080997/`) passed 2/2 tests in 7.58s:
  - `test_exploit_replay`: forks Unichain block 64457529, etches `CreateRunner` at historical attacker `0x04b0...` (nonce 0), deploys exact creation bytecode with 690,000,000,000,000 wei, asserts helper `0x0a1b...`, launcher post balance 901,111,808, attacker gross proceeds 187,983,600,000,000,000 wei, exploit token balance >0, legit token unchanged.
  - `test_attacker_zero_value_launch_cannot_succeed`: zero-value helper fails/leaves launcher unchanged (discriminating control).
- Re-run: `bash ci/ci_heavy.sh --wave 51 --slug uniderp --job poc2 --timeout 30 --command 'cd fuzz && forge test -vv'` (or local `forge test --match-test test_exploit_replay -vv`).
- No mainnet transaction was broadcast; all evidence is historical tx receipt/logs and local/CI fork.

## Risks / notes

- Source for current launcher impl `0x1b2bad...` and hook `0x782d...` is unverified; decompilation and historical trace are primary evidence. Current implementation is UUPS upgradeable; admin Safe can upgrade/fix, but no upgrade is scheduled/known at pin and historical exploit is conclusive.
- DefiLlama adapter still references legacy hook `0xcc2efb...` (old verified hook 6,261 bytes); current launcher `hooks()` is `0x782d...`. Old launcher/referral/hook families were enumerated; no other chain has live code (Base zero-code).
- Secondary/historical: the launcher's residual ETH is tiny now, but the bug is permissionless and repeatable whenever fees accumulate; report as EXTRACTABLE.
