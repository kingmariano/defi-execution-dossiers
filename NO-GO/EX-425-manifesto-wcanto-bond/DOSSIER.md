# Manifesto — stale WCANTO bond oracle mints discounted MNF, extractable into NOTE liquidity

**Campaign:** remaining-defi-categories · **Wave/agent:** 67 / 15 · **Queue/audit rank:** 3327 · **Track:** stablecoins (Reserve Currency)
**Verdict:** EXTRACTABLE · **Confidence:** HIGH · **ex_id:** (assigned by parent; no EX number assigned here)
**Chain:** Canto mainnet (chainId 7700) · **Pinned block:** 21975909 (last Canto block, timestamp 1786373424 / 2026-08-10; Canto is currently halted, state is readable and the fork PoC executes at the pinned block)

## Protocol / deployment

Manifesto is a 2022 Olympus DAO V1 fork on Canto (DefiLlama id `manifesto`, Reserve Currency). All 28 live protocol contracts are direct CREATE deployments from one deployer/owner EOA `0x071A82D1ae155F41fFe69f7c5bbc1E672BdE50A6` (nonce 250; 28 live creations after Canto RPC nonce enumeration 0..249; 20 distinct runtime code-hash clusters). No proxies, no factory deployments.

Core deployment:
- MNF token `0xfC65316f26949B268f82519256C159B23ACC938F` (9 decimals; totalSupply 20,552,951,138,248 raw = 20,552.951138248 MNF)
- Treasury `0x20636bd0E15be0e1faADE1b27f568e642f59814E` (totalReserves 72,022,719,821,921 raw, totalSupply()/totalDebt 0, excessReserves 51,469,768,683,673 raw)
- Staking `0xbE718E9431c4E25F4Af710F085a475074e24D7Cd`; sMNF `0x5F3a84ab43869f6dc552032c2804ceF5F062CaE6`; StakingWarmup `0xe8Cc716a2AA75417C43Be0CF7bDDAC1C8b23037F`; Distributor `0x524C9a3732daa82EE86A8cF151fc16d079eaFacA`
- WCANTO bond `0xb6FdEd38434BC74d281210F2D2E0BA8bDD833FDa` (principle WCANTO `0x826551890Dc65655aAceca109aB11AbDbD7a07B`, available() = true; terms `(control=5, minimumPrice=271740, controlVariable=1000, fee=10000, maxDebt=1e24, vestingTerm=259200)`; bondPrice 271,740; assetPrice() 73,599,700; bondPriceInUSD 19.999982478e18)
- 10 other BondDepository contracts (NOTE, LP, ETH, USDC, WCANTO variants), StandardBondingCalculator `0xA26Ec848333C93Eb0561f594C0EDd015e5f00A67`, StakingHelper `0x9B4A49260D74e630E0a7975B995292A11b349A89`, bond helper `0xcf30E3b6446dcA0cE6a055D4522f6C47F6C66963`, bond manager `0x15f44402f0192a3b4d102b77D876B9310AE95DF6`, two NotePool/swapback contracts `0x942EaAbdb5a46Da9AAd9B61C46C871266c4A4A0b` and `0x8Fc21c21B4b7F475Cc36D6A7b3320d376B04B83e`.

External market references at the pinned block:
- NOTE/WCANTO pair `0x23791848Af6AE25e1Bcd583a93812E918969753C`: reserves 1.003513798064756787 NOTE / 775.134296696749718849 WCANTO → 1 WCANTO = 0.00129487 NOTE ≈ $0.0012959.
- NOTE/MNF pair `0xF65af1E61D7aC87d73E347D17E369Dc2118E9517`: reserves 27.064185816156962593 NOTE / 5.666863499 MNF → 1 MNF ≈ 4.77587 NOTE ≈ $4.7804.
- NOTE/USDC pair `0x74f29Af6525839f18ff6f03280005664D869F547`: reserves 1,149.267426704960457958 NOTE / 1,150.361177 USDC → 1 NOTE ≈ $1.00095.
- Treasury holds zero MNF/WCANTO/ETH/USDC/LP/NOTE; `totalReserves` of 72,022.72 MNF is stale accounting.

## Bug

The WCANTO bond's price feed values WCANTO at **$0.735997** (`assetPrice() = 73,599,700`, 8 decimals), about **568×** its on-chain market price of **$0.0012959** (NOTE/WCANTO and WCANTO/USDC pools agree). The bond therefore pays MNF at an internal $20/MNF price while the same WCANTO costs $0.0013 on the market. The bond is permissionless (`available() == true`, no allowlist, no role).

Two code-level quirks make the payout formula and transfer sequence concrete:
1. `deposit(amount, max, recipient)` calls `WCANTO.transferFrom(attacker, bond, amount)` twice, pulling **2× amount** WCANTO (test confirms the attacker's 400 WCANTO balance goes to zero when depositing 200 WCANTO).
2. The deposit mints two equal MNF amounts: `amountOut = 7,359,976,448` raw MNF (≈7.359976448 MNF) is credited to the bond as the depositor's vesting payout, and a **DAO fee of the same size** (`7,359,976,448` raw MNF) is minted to owner `0x071A82D1...`; `MNF.totalSupply` rises by exactly `14,719,952,896` raw (2 × 7.359976448 MNF). After the 259,200-second vest, `redeem(recipient, false)` pays the full 7,359,976,448 raw MNF to the attacker.

The stale valuation + 100% fee still leaves the attacker paying **54.348 WCANTO per MNF** (because of the double `transferFrom`), i.e. ≈$0.0704 per MNF at the market WCANTO price, for MNF worth $4.78 on the NOTE/MNF pair. The fee is paid by newly minted MNF (devaluing holders) rather than by the attacker.

## Path

1. Attacker obtains 400 WCANTO by wrapping 400 CANTO (market cost ≈0.51785 NOTE ≈$0.5183; the PoC uses `vm.deal(400 ether)` to model the CANTO input).
2. `WCANTO.approve(WCANTO_BOND, max)`.
3. `WCBond.deposit(200 ether, type(uint256).max, attacker)`:
   - pulls 400 WCANTO (double `transferFrom(200 ether)`),
   - computes payout 7,359,976,448 raw MNF,
   - mints 7,359,976,448 raw MNF to the bond as vesting payout and 7,359,976,448 raw MNF to owner as fee.
4. Warp 259,201 seconds (3-day vesting term + 1).
5. `WCBond.redeem(attacker, false)` → attacker receives 7,359,976,448 raw MNF (7.359976448 MNF).
6. Attacker transfers MNF to NOTE/MNF pair and swaps for NOTE; receives **15,270,885,015,257,069,259 raw NOTE = 15.270885015257069259 NOTE**.
7. Net of the 400 WCANTO market cost (0.517852868769322080 NOTE): **14,753,032,146,487,747,179 raw NOTE ≈14.753032 NOTE ≈$14.767**. Canto gas at 53.125 gwei and measured 623,146 gas is 0.0331 CANTO ≈$0.000043 (negligible vs profit; test PoC gas measured 623,146).

## Before / after state at pinned block 21975909

| Item | Before | After (test execution) |
|---|---:|---:|
| Attacker WCANTO | 400e18 after wrap | 0 (double pull consumed 400e18 on 200e18 deposit) |
| Attacker CANTO | 400e18 (funded via `vm.deal`) | 0 (plus negligible gas in real tx) |
| MNF totalSupply | 20,552,951,138,248 raw | +14,719,952,896 raw = 20,567,671,091,144 raw |
| Owner fee MNF (0x071A...) | baseline | +7,359,976,448 raw |
| Bond MNF balance | 2,634,363,059 raw | 2,634,363,059 raw after redeem (was +7,359,976,448 between deposit and redeem) |
| Attacker MNF after redeem | 0 | 7,359,976,448 raw → sold to pair |
| NOTE/MNF pair NOTE reserve | 27,064,185,816,156,962,593 | 11,793,300,800,899,893,334 after selling 7.359976448 MNF (approx; pool invariant) |
| Attacker NOTE gross from swap | 0 | 15,270,885,015,257,069,259 raw |
| Attacker NOTE net after 400 WCANTO cost | 0 | +14,753,032,146,487,747,179 raw (~$14.767 net USD) |

`Treasury.excessReserves` before was 51,469,768,683,673 raw MNF; minting 14,719,952,896 raw leaves 51,455,048,730,777 raw, still far above the deposit, so the bond has ample reward-manager allowance to repeat. The pool's 27.064 NOTE depth bounds total realised extraction from this path at roughly ~27 NOTE (minus the CANTO/WCANTO cost needed to mint enough MNF to drain it); the demonstrated single deposit already captures ~56% of the pool's NOTE.

## Economics

- Attacker capital: 400 CANTO ≈ 400 WCANTO ≈ 0.517852868769322080 NOTE ≈ $0.5183 (plus gas).
- Gross NOTE proceeds from selling 7.359976448 MNF into NOTE/MNF: 15.270885015257069259 NOTE.
- Gross profit before CANTO cost: 15.270885 NOTE; net of CANTO acquisition: **14.753032 NOTE ≈ $14.767**.
- Gas: 623,146 test-context gas at 53.125 gwei = 0.033105... CANTO ≈ $0.000043; 4 EOA transactions add ~84k intrinsic gas, still negligible.
- Profit multiple: ~28.5× on the ~0.518 NOTE input cost; effective MNF cost $0.0704 vs market $4.7804 (~68× discount) after the double `transferFrom`; before that quirk it would be ~$0.0352/MNF.
- Capital lockup: 3-day bond vesting (`vestingTerm=259200`) after the deposit; no flash loan required.
- Bound: NOTE/MNF pool holds 27.064185816156962593 NOTE and 5.666863499 MNF; draining nearly all NOTE requires ~268 MNF (more than the 5.67 MNF in the pool), and the bond's `maxPayout` is 205,529,511,382 raw (205.529511382 MNF) per deposit with `maxDebt=1e24`; excessReserves 51,469.77 MNF does not bind. Total drain is bounded by DEX depth (~27 NOTE) plus the tiny MNF/WCANTO pair. The protocol's own treasury holds no tokens; the value comes from newly minted MNF (supply inflation) plus existing MNF liquidity.

## Secondary confirmed finding (JIT staking rebase)

The same pinned state confirms a second unprivileged extraction path in staking:
- Staking `0xbE718E...` holds 632,306,529,675 raw MNF while sMNF circulating supply is 535,616,632,398 raw; `warmupPeriod=2`, `available()=true`, epoch number 14 with 29,019,961,036 raw MNF distribution queued and overdue (next epoch time 1,686,192,029, while block timestamp is 1,786,373,424). `stake()` triggers the overdue epoch rebase, distributing 29.019961036 MNF to pre-existing sMNF holders; an attacker who stakes immediately afterward captures a share of that distribution and of subsequent permissionless `rebase()` calls.
- PoC `test_jit_rebase_extract` flash-borrows 5 MNF (9 decimals) from the NOTE/MNF pair, stakes, calls `rebase()` twice to distribute the remaining ~67.67 MNF across the existing and attacker-staked circulating supply, claims after warmup, unstakes, repays 5.005015 MNF, and sells residual MNF: **profit 578,929,487 raw MNF (0.578929487 MNF) + 2,495,765,703,821,262,558 raw NOTE (≈2.4958 NOTE ≈$2.50)**; gas 1,477,669. A larger flash borrow near the pair's MNF depth (~5.6 MNF) yields ~2.76 NOTE. This is independent of the WCANTO bond and also permissionless; no privileged role or victim interaction.

## PoC / reproduction

- Harness: `research/campaigns/remaining-defi-categories/waves/wave_67/work/manifesto/fuzz/`
  - `foundry.toml`, `test/Vm.sol`, `test/ManifestoFork.t.sol`
- RPC/pin: `vm.createSelectFork("https://evm.canto.mainnet.dteam.tech:443", 21975909)`
- Run (local, under 2 seconds):
  `cd .../wave_67/work/manifesto/fuzz && forge test --match-test "test_wcanto_bond_mint_and_sell|test_jit_rebase_extract|test_read_state" -vv`
- Result (saved at `waves/wave_67/work/manifesto/evidence/forge_poc_final.log`):
  - `test_wcanto_bond_mint_and_sell` PASS (gas 623,146): `payoutReturn=7359976448`, `mnfOut=7359976448`, `noteProfit=15270885015257069259`, owner fee 7,359,976,448, bond mint 7,359,976,448, supply mint 14,719,952,896, WCANTO left 0 after deposit.
  - `test_jit_rebase_extract` PASS (gas 1,477,669): `profitMNF=578929487`, `profitNOTE=2495765703821262558`.
  - `test_read_state` PASS: asserts Staking MNF 632,306,529,675, sMNF circulating 535,616,632,398, staking available true.
- CI attempted with `bash ci/ci_heavy.sh --wave 67 --slug manifesto --job poc --timeout 30 --command '...'`; GitHub Actions run `52838117894` concluded `startup_failure` with no artifacts. Local deployed-code fork run was executed at pinned block 21975909 as documented above.

## Risks / caveats

- **Canto chain liveness:** Canto has been halted since 2026-08-10 (last block 21975909, timestamp 1786373424). State is readable and the fork PoC executes deterministically; live extraction requires the chain to resume with this state. This is an external liveness caveat, not a gap in the on-chain proof.
- **MNF DEX depth:** profit is capped by the NOTE/MNF pool (~27.06 NOTE) and to a lesser extent the MNF/WCANTO pair; the demonstrated 200 WCANTO deposit already consumes ~56% of NOTE depth (15.27 NOTE) and further large sales incur severe price impact. Exact net depends on execution slippage and CANTO/WCANTO acquisition cost; both are far below proceeds at pinned state.
- **Fee/oracle persistence:** if owner changes the WCANTO bond terms (`setBondTerms`), pauses it, or calls `setAdjustment` / `setStaking`, the bond path can be disabled; the JIT staking rebase path also depends on the overdue epoch backlog at this block. Both are currently live in deployed bytecode at pinned block 21975909.
- **Official site/docs:** Manifesto's historical adapter/treasury addresses were recovered from DefiLlama's archived `projects/manifesto/index.js`; no live docs or GitHub repository were available. All addresses are verified by Canto RPC `eth_getCode` and code-hash clustering, not trusted from the adapter alone.
- No EX number assigned by this agent (parent assigns campaign-scoped IDs).

## Skills used

`nemesis-auditor`, `state-inconsistency-auditor`, `feynman-auditor` (recorded in result JSON; used to couple mint↔reserve/excessReserves, bond price↔oracle↔market, rebase index↔circulating supply and to test all public entry paths).
