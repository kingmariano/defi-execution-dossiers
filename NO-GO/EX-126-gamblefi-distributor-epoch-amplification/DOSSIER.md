# GambleFi — stale 2023 Distributor epochs compound BETIFY rewards through Staking rebases, draining the BETIFY/DAI pool (Cronos)

- **Campaign target:** `gamblefi` (queue rank 1017, wave 21, agent 9, category `Reserve Currency`, primary track `stablecoins`)
- **Verdict:** **EXTRACTABLE** — confidence **MEDIUM** (deployed-code fork proof; net profit is thin versus gas/CRO price and requires splitting over multiple Cronos transactions)
- **Dossier path:** `extractables/gamblefi-distributor-epoch-amplification.md` (no EX number; parent assigns campaign-scoped EX id)
- **Chain:** Cronos only (`chainId` 25)
- **Pinned block:** `113640465` (timestamp `1798043833`, 2026-12-23 16:37:13 UTC)
- **PoC harness:** `research/campaigns/remaining-defi-categories/waves/wave_21/work/gamblefi/fuzz/test/GambleFi.t.sol`
- **Run logs:** `waves/wave_21/work/gamblefi/poc_output.txt`

## 1. Protocol, addresses and authority

GambleFi is a small Olympus-style rebasing DAO on Cronos (BETIFY reserve token, BETSLIP/sBETIFY staking share token, Treasury, Distributor and bond depositories). Full address discovery, deployer txlist scan and runtime code-hash clustering are in `addresses/gamblefi.json`.

| Role | Address | Pinned state / notes |
|---|---|---|
| BETIFY token | `0xD465b6B4937D768075414D413e981Af0b49349Cc` | 9 decimals; `totalSupply` 1,384,440.531754008 BETIFY; owner/manager deployer EOA; mint only vault (Treasury) |
| Betslip / sBETIFY | `0x661AeCc6B62497cEad3d06eB4218743d55C5FA10` | 9 decimals; rebasing share token; `totalSupply` 121,010,975.906438274 sBETIFY; staking holds seed `TOTAL_GONS`, circulating supply ~1.144M |
| Betify Staking | `0x335CAC92af7015BE7802170B62Ebc4C74900484d` | holds 1,144,508.059509635 BETIFY; `epoch.number=991`, `epoch.distribute=3,107.998200495`, `epoch.endTime=1673575200` |
| Distributor | `0x472B99F725A5000FF7d3CF22bc4F11c9Ec099E41` | `nextEpochTime=1673575200` (2023-01-12); `epochLength=28800`; recipient Staking, rate `2250 / 1e6` (0.225% per epoch) |
| Treasury | `0x596a6DFf0CF36fABf75EDeB6aA2992C950Ff14bA` | holds 2.0380620436 WCRO; stale `totalReserves=1.2299999987e21` raw, `excessReserves=1.2299986143e21` raw; Distributor is reward manager |
| DAI / BETIFY pair | `0x76f0ADfff61Fd9a542a36a98b96909Ec7D3a8C53` | reserves at pin: 24,032,573,952,136 BETIFY raw and 4,524,147,457,364,804,002 DAI raw (4.524147457 DAI) |
| MMF / BETIFY pair | `0xe2c5275d86D2fB860F19a2CbBED9967d39AA73e8` | reserves at pin: 46,255.5491931509 MMF and 14,212.807685162 BETIFY |
| Other core | StakingHelper `0x91377b0acbcf0914e5ab37f884591dd468224131`, Warmup `0x93c03E7A688328B02668A6a70aAd647B89C6Ce81`, BondCalculator `0x7b7ADb8d5a709fB9B6526BFe70aD2208F396b1ff`, wBetslip `0x3e7dfdd82965515e9b6398d91b991f5d4c830ef6`, wBetSlipStaking `0x40822C8E1389dE62980691bF0AFBd5B8D1D56cB7`, BoosterNFT `0x82Ff6f85AE583652c7A8A6919da6Df0950643cb7` | Full verified source for core contracts on Sourcify v2; see address set for four bonds and legacy periphery |

**Lineage:** single deployer/owner/manager EOA `0x2B462C08271B5AF84c4a6f55E2d540DdaB0B6C25` (nonce 930, 937 explorer txs, 52 contract-creation txs yielding 50 unique created addresses; 38 runtime code-hash clusters including two external pair contracts). All privileged roles are held by that EOA; no multisig/timelock. No factory or proxy family exists. Value-holding deployer contracts outside the core were checked: wBetSlipStaking holds 6,189.9708896 WCRO with an expired reward period and no past-reward capture for new stakers; Nfticket `0x3e06e89dfe593bd411c868e3d82fbaf11c1822c9` holds 600 USDC but has no withdrawal function; SportPassPool `0x4bcc4338e384ae4d3651562d57657ab478a0b9fe` holds 180.889 wBETSLIP under index/poolValue-bounded withdrawals; the two legacy bond depositories hold no user-extractable value.

## 2. Root cause

Two coupled state omissions make the public `Distributor.distribute()` reward path unboundedly repetitive:

1. **Stale epoch cursor.** `Distributor.nextEpochTime` is still `1673575200` (2023-01-12). `distribute()` only checks `nextEpochTime <= uint32(block.timestamp)`, increments `nextEpochTime += 28800`, and for every configured recipient mints `nextRewardAt(rate)` to Staking through `Treasury.mintRewards`. It has no owner gate, catch-up cap, or one-call-per-block guard. There are ~4,321 elapsed 8-hour epochs remaining at the pinned timestamp, and a caller can consume any number of them in a loop.
2. **Compounding mint base plus under-funded cap.** `nextRewardAt(rate)` is `BETIFY.totalSupply() * rate / 1e6`, so each call mints 0.225% of the **current** supply; repeatedly calling `distribute()` compounds the supply. `Treasury.mintRewards` is gated only by `isRewardManager[msg.sender]` and `amount <= excessReserves()`. `excessReserves()` is stale/understated relative to liabilities because `totalReserves` is `1.23e21` raw versus a `1.38e15` supply, so the cap does not bind. This mints BETIFY without backing.
3. **Public rebase realizes the pending reward for current stakers.** `Staking.rebase()` is public and applies the stored pending `epoch.distribute` to `Betslip.rebase(profit, epoch)`, increasing sBETIFY balances/index. After the loop, a staker needs two rebases: the first stores `contractBalance() - circulatingSupply` as pending `epoch.distribute`, and the second applies it. The attacker stakes before the loop and captures the amplified reward pro-rata.

## 3. Fork-executed path and before/after state

Attacker is an unprivileged EOA funded only with 1 DAI test capital; no role, signature, or admin action is used.

1. **Buy and stake.** Swap 0.2 DAI for BETIFY in the DAI pair; stake all BETIFY in Staking. The stake enters warmup (3 epochs). Three public `staking.rebase()` calls mature it; `claim(attacker)` returns 1,024.084048278 sBETIFY.
2. **Consume stale epochs.** Call `distributor.distribute()` 3,000 times. The DAI pair reserves at start are 4.524147457 DAI / 24,032.573952136 BETIFY; the 0.2 DAI buy raises the pair's DAI reserve to 4.724147457. Total BETIFY supply grows from **1,384,440.531754008** to **1,173,462,115.319720743** BETIFY.
3. **Rebase and unstake.** Two public `staking.rebase()` calls turn the ~1.173B minted BETIFY into pending profit and rebase sBETIFY. Attacker sBETIFY rises from **1,024.084048278** to **1,052,099.926328601**, which unstakes 1:1 for **1,052,099.926328601 BETIFY**.
4. **Dump.** Swap all BETIFY for DAI in the pair. The router returns **4,622.841315443174321 DAI**; attacker's DAI balance ends at **5.422841315443174321 DAI** from a 1 DAI start. The pair is left with ~0.1013 DAI and the dumped BETIFY.

Measured state deltas at block `113640465`:

| Quantity | Before | After |
|---|---:|---:|
| BETIFY `totalSupply` | 1,384,440.531754008 | 1,173,462,115.319720743 |
| Distributor `nextEpochTime` | 1,673,575,200 | 1,759,975,200 (+3,000 × 28,800) |
| Attacker sBETIFY | 1,024.084048278 | 1,052,099.926328601 |
| Attacker BETIFY (after unstake) | 0 | 1,052,099.926328601 |
| DAI pair reserve (start of attack / after buy) | 4.524147457 | 4.724147457 before dump |
| Attacker DAI | 1.000000000 | 5.422841315443174321 |
| Gross DAI profit | — | **+4.422841315443174321 DAI** |

`test_exploit_distributor_amplification` emitted `dai_out_of_pair=4622841315443174321`, `end_dai=5422841315443174321`, `dai_profit=4422841315443174321`.

## 4. Economics

**Primary DAI-only path (PoC):**

- Gross profit: **4.422841315443174321 DAI** (assuming DAI ≈ $1; router fees and pool slippage are already embedded in the measured swap output).
- Gas: `230,299,410` gas for the full test execution, of which `227,570,337` is the 3,000-call loop (~75,857 gas/call). At the pinned Cronos gas price `378.75 gwei` (base fee `375 gwei`) and CRO `$0.0322454843` (DefiLlama, 2026-12-23):
  - 87.2259 CRO = **$2.8126** gas.
  - **Net = +$1.6102** (≈ +1.61 DAI) before any extra transaction overhead.
- **Block gas limit:** Cronos `gasLimit` is 60,000,000, so the 230.3M-gas loop cannot fit in one transaction. Split into at least five transactions (e.g., 5 × 600 calls ≈ 45.6M gas each); four extra transaction base costs add only ~84k gas (~$0.001), so net remains ~$1.61. The five transactions can be submitted back-to-back; no state depends on them being atomic.
- **Break-even gas price:** ~**595.6 gwei** for the DAI-only path at CRO $0.032245. At 378.75 gwei there is ~57% gas-price headroom; a spike above ~596 gwei erases the DAI-only edge.

**Secondary dual-pool variant (tested in `test_exploit_dual_pool`):**

After unstaking, split the 1,052,099.926 BETIFY between the DAI pair and the MMF pair. Measured at the same pin: **+4.325788839702300197 DAI** plus **45,036.677045027356 MMF**. Marking MMF at the DefiLlama prices `$0.0000565472958` gives $2.5467 of MMF value, gross **$6.8725**; gas is `230,404,128` = **$2.8139**; **net ≈ +$4.0586**. This variant assumes the MMF output can be realized at the oracle price; MMF is thin, so the DAI-only result is the conservative headline. Its break-even gas price is ~925 gwei.

**Capital / timing gate:** no role or signature is needed; only ~1 DAI working capital and 3 public rebase epochs of warmup. The attacker must stake before consuming epochs; an existing staker with BETIFY already staked could execute the loop and rebases with zero new protocol permission. The stale cursor is live at the pinned block; anyone (including the owner) can consume epochs permissionlessly, so execution assumes the attacker gets its stake in before another actor advances the 3,000 epochs. There is no cooldown/exit lock after warmup (`unstake` is immediate). Gas/CRO price and pool reserve depth are the principal economic boundaries.

## 5. Reproduction

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_21/work/gamblefi/fuzz
# deployed-code fork; setUp pins https://cronos.drpc.org at block 113640465
forge test --match-contract GambleFiTest --match-test test_state -vv
forge test --match-contract GambleFiTest --match-test test_exploit_distributor_amplification -vv
forge test --match-contract GambleFiTest --match-test test_exploit_dual_pool -vv
forge test --match-contract GambleFiTest --match-test testFuzz_distributorMintsExact --fuzz-runs 1000 -vv
```

All tests pass (`work/gamblefi/poc_output.txt`). The harness executes the deployed Cronos runtime at the pinned block; BETIFY/Betslip/Staking/Treasury/Distributor sources match verified Sourcify v2 deployments. `testFuzz_distributorMintsExact` checks the exact 0.225%-of-current-supply mint formula and `nextEpochTime += 28800` over 1,000 randomized runs. A 50,000-call invariant campaign was not run because the extraction is a deterministic public-entry sequence proven directly on deployed bytecode; the fuzz test covers the arithmetic/epoch bound.

## 6. Risks, caveats and exclusions

- **Thin net edge:** DAI-only net is ~$1.61 at the pinned gas price; gas above ~596 gwei, a lower CRO price, or higher actual gas due to five-tx overhead can reduce or erase it. The dual-pool route falls back to ~$4.06 if the MMF proceeds are realizable.
- **Liquidity cap:** the DAI pair holds only 4.524 DAI before the attack (4.724 after the attacker's buy), so gross DAI extraction is bounded near $4.42 regardless of loop size. MMF exodus is ~45k MMF (~$2.55 marked). Loop size 3,000 is enough to drain nearly all DAI; more calls add gas with little additional DAI capacity.
- **Ordering/front-run:** any public caller can advance `nextEpochTime`. If someone consumes the 3,000+ epochs before the attacker stakes (or before the post-loop rebases), the captured value is lost to existing stakers; the test bundles stake before the loop. The owner EOA also can call distribute but has no documented pause that would stop the public path.
- **Centralization:** owner EOA `0x2B46...` owns/manages BETIFY, Staking, Treasury and all bonds; it is not needed for the exploit, but could change roles/parameters if it acts. No proxy/initializer path exists.
- **Excluded value-holding contracts:** wBetSlipStaking (6,189.97 WCRO) has an expired period and pays new stakers no retroactive reward; Nfticket (600 USDC) has no withdrawal; SportPassPool (180.889 wBETSLIP) pays only per index/poolValue; PreSalePool holds 2.58 BETIFY and no DAI. These were audited and do not produce an unprivileged drain.
