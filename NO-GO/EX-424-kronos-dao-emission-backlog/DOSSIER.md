# Kronos DAO — stale emission backlog capture (permissionless reward sniping)

- **Protocol:** Kronos DAO (Olympus-style reserve currency fork; DefiLlama `kronos-dao`, id 909, chain Klaytn/Kaia, queue rank 3323)
- **Chain:** Kaia (Klaytn), chain id 8217
- **Pinned block:** `236453139` (ts `1798662480`; archive RPC `https://archive-en.node.kaia.io`)
- **Category / track:** Reserve Currency / `stablecoins`
- **Verdict:** `EXTRACTABLE` (confidence HIGH); no EX number assigned

## Addresses
- KRNO token: `0xD676e57Ca65b827fEb112AD81Ff738E7B6c1048d` (Sourcify verified, 9 decimals)
- sKRNO: `0x6555F93f608980526B5cA79b3bE2d4EdadB5C562` (Sourcify verified, 9 decimals)
- Staking: `0x39281362641Da798De3801B23BFBA19155B57f13`
- Distributor: `0x9DeA4aCBD3DAa3807BfAF27d75E1D91f0CABad70` (DISTRIBUTOR, policy EOA `0xa88e...`? manager/deployer controlled; `info(0) = (rate 2430, recipient Staking)`)
- Treasury: `0x03c812eE50e244909efE72e8c729976ACc5C16bb` (manager deployer EOA; holds reserves / excessReserves funding)
- StakingWarmup: `0x7C3574B25c6e444813157929eca282a02dcDA217`; StakingHelper: `0x2584e96113feb43469b9a84f3249f316f684e6b6` (warmupPeriod = 0 at pin)
- BondCalculator: `0x1f6B7Bde22d1618724519d135839FdC5D2Ffd35A`; wsKRNO: `0xe944134903694ebdbb56aadcfbdf400fb52ea487`
- Exit DEX: KlaySwap UniversalRouter `0xe0fbB27D0E7F3a397A67a9d4864D4f4DD7cF8cB9`; WKLAY `0x19Aac5f612f524B754CA7e7c41cbFa2E981A4432`; KLAY-KRNO pair/LP `0x193ce4066aebe1911feb03425d4312a7b6514081` (at pin reserves ~33.15514878550724 KLAY / 4,787.465933444 KRNO)
- PoC attacker contract address is test-deployed; no privileged role on any protocol contract.

## Bug
Kronos DAO is dormant (DefiLlama TVL effectively dead since 2022) but its permissionless Olympus-v1 emission pipeline remains live. `Treasury.excessReserves()` is ~6,732,215.88 KRNO-equivalent and `Distributor.distribute()` mints a tranche to the `Staking` contract each time it is called (rate 2430, recipient Staking), while `Staking.rebase()` also triggers `Distributor.distribute()` and applies the newly minted KRNO pro-rata to current sKRNO holders via the sKRNO index. The protocol has no checkpoint/penalty preventing a new staker from receiving the entire multi-year pending emission backlog. An unprivileged attacker buys a small KRNO stake immediately before calling `distribute()` many times and `rebase()` twice, captures ~6.696M KRNO of historical emissions pro-rata, claims/unstakes, and sells the KRNO into the thin KlaySwap pool. This is permissionless reward sniping / stale-backlog capture: the attacker contributes only 3,500 KRNO of stake but receives 4,267.794 KRNO of newly minted emission value before exiting.

## Exploit path (single PoC contract / can be split into txs)
1. Fund an attacker contract (or EOA) with ~90.4 KLAY on Kaia.
2. `UniversalRouter.swapExactETHForTokens` with path `[WKLAY, KRNO]`, pool `[address(0)]` buys exactly **3,500 KRNO** for `90.404098716575360972 KLAY` (router `getAmountsIn(3500e9)` at pin).
3. Approve KRNO to Staking and call `Staking.stake(3,500e9, attacker)`. WarmupPeriod is 0; sKRNO credited to attacker.
4. Loop **307** calls to `Distributor.distribute()` (each mints the next emission tranche to Staking).
5. Call `Staking.rebase()` twice (each calls `distribute()` again, then applies profit to the sKRNO index; together with the stake mint this reaches the 310-mint backlog cap).
6. Call `Staking.claim(attacker)` then approve sKRNO and `Staking.unstake(sKRNO_balance, false)` → **7,767.794078414 KRNO**.
7. Approve KRNO to UniversalRouter and `swapExactTokensForETH` path `[KRNO, WKLAY]` → **105.830140837881798578 KLAY**.

Exact deployed-code artifacts/selectors used: UniversalRouter `0x058f0b67`/`0xbb8dabb5` style swap struct `(address to,address[] path,address[] pool,uint256 deadline)`; Staking `stake(uint256,address)`, `rebase()`, `claim(address)`, `unstake(uint256,bool)`; Distributor `distribute()`.

## Before / after state (pinned fork, exact)
| Item | Before | After |
|---|---|---|
| KRNO totalSupply (9 dec) | `5995190403436826` = 5,995,190.403436826 KRNO | `12722139823372238` = 12,722,139.823372238 KRNO |
| Minted during attack | — | +`6726949419935412` = +6,726,949.419935412 KRNO (310 mints) |
| Staking KRNO balance | `5487951328945135` = 5,487,951.328945135 | `12210632954802133` = 12,210,632.954802133 |
| sKRNO totalSupply (9 dec) | `1386093920663508798` | `3084422958893774229` |
| Treasury excessReserves | `6732215881159710` = 6,732,215.881159710 | `5266461224298` = 5,266.461224298 |
| Attacker KRNO | 0 | bought 3,500 → after claim/unstake 7,767.794078414 → sold all for KLAY |
| Attacker KLAY | spends `90404098716575360972` wei | receives `105830140837881798578` wei |

## Economics (exact at pin; KLAY price from DefiLlama `coingecko:klay-token` = $0.0240143, KAIA = $0.0239993; use conservative KAIA/KLAY ≈ **$0.0240**)
- Sale proceeds: `105.830140837881798578 KLAY`
- Cost to buy 3,500 KRNO: `90.404098716575360972 KLAY`
- Net before gas: `15.426042121306437606 KLAY` (≈ $0.3702 at $0.0240)
- Attack gas: `5,125,817` gas × `27.5 gwei` = `0.1409599675 KLAY` (≈ $0.00338)
- **Net after gas (single tx): `15.285082153806437606 KLAY` ≈ $0.36683**
- If split into separate txs (~313 tx base 21,000 gas each = 6,573,000 extra gas = 0.1807575 KLAY ≈ $0.00434): net ≈ 15.1043246538 KLAY ≈ **$0.36249**
- Funding/bridge allowance $0.12: **conservative net ≈ $0.2425** (even a $0.25 funding cost leaves ≈ $0.1125 positive; sourcing KLAY directly on Kaia via CEX withdrawal fee ~1 KLAY ≈ $0.024 leaves ≈ $0.338). Capital required ≈ 90.4 KLAY ≈ $2.17; one-shot ROI ≈ 11% on gross after gas.
- Fuzz validation: 1,000 random `spendKlay` values in [1 KLAY, 120 KLAY] all profitable after 27.5 gwei gas (`testFuzz_emissionBacklogPumpProfitable`).
- Thin liquidity caveat: KLAY-KRNO pool at pin has only ~33.155 KLAY and 4,787.466 KRNO; trade size is bounded by pool depth, so profit in USD is tiny (~$0.24 net) but strictly positive and permissionless. Post-attack excessReserves is drained to 5,266.46 KRNO, so repeatability is limited (one-time backlog).

## PoC / reproduction
- Harness: `research/campaigns/remaining-defi-categories/waves/wave_67/work/kronos-dao/fuzz/test/KronosPoC.t.sol`
- Config: `.../fuzz/foundry.toml` (via_ir true, solc 0.8.25; `[fuzz] runs=100`)
- Run: `cd .../work/kronos-dao/fuzz && forge test --fuzz-runs 1000 -vv`
- Evidence log: `.../work/kronos-dao/evidence/kronos-poc-fuzz.log` (exact `test_emissionBacklogPump` + 1,000 fuzz runs PASS; 2 tests, 36.4s, CPU 35.1s).
- CI attempt: `bash ci/ci_heavy.sh --wave 67 --slug kronos-dao --job poc` run `52838458710` returned `startup_failure` before steps (GitHub Actions repo-wide startup failure; 100+ consecutive runs observed); local fallback on Prized executed and logged above.

## Risks / limitations
- Run is read-only fork simulation; no mainnet broadcast/private keys used.
- LP reserves as of pin only; actual execution can face slippage, front-running, or pool state changes; profit is small ($0.24 net conservative) and depends on funding KLAY on Kaia; bridge/L1 gas on Ethereum could exceed profit if using an L1 bridge, so use a Kaia CEX withdrawal or low-fee route (still positive with ≤$0.25 funding).
- Kaia archive RPC pin state may have changed after block 236453139; exploit is only live if backlog remains unclaimed.
- Core unverified contracts were decompiled/source-matched against Olympus v1; `Distributor`/`Staking` behavior confirmed on actual deployed bytecode via fork PoC.
- Skills: `nemesis-auditor` (coupling of Distributor/Treasury/Staking emission + rebase), `state-inconsistency-auditor` (stale pending reward checkpoint vs new staker), `feynman-auditor` (challenged whether no prior stake/keeper rule blocks capture; pinned fork confirms).
