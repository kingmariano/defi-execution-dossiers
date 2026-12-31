# WeDeFin — stale `totalRankSum` makes `WEDXTreasury.depositRewardFee` over-mint WEDT and drain ETH backing

**Campaign verdict:** EXTRACTABLE (confidence MEDIUM)  
**Protocol:** WeDeFin (`wedefin`, queue rank 594, farm-leverage track)  
**Chains:** Base (primary pin block `73400320`), Ethereum, Arbitrum  
**Primary pin:** Base block `73400320`, chain id 8453; Ethereum/Arbitrum live state read for cross-chain backing context.

> Economics are intentionally recorded as MEDIUM: the stale-state over-mint is live and permissionless, but the redenomination is tiny at current state and the ETH treasury is almost empty. An already-ranked unprivileged account extracts positive net ETH; a fresh attacker's ranking setup gas exceeds the current gross profit at the pinned Base fee (details below).

## Addresses

### Base (primary)

| Role | Address |
|---|---|
| WEDXGroup | `0x7868cF31E125c671f11c1B5d68BCfB5973DD3886` |
| AssetManager (WEDXManager) | `0xd0cEFCeaa5743F8c5232A8BF03CdEfB72dA1310E` |
| DeployerPro (V1.5 factory) | `0xe68bf377f1F702c92e7104882d73Db7Ea94D9b45` |
| DeployerIndex (V1.5 factory) | `0x6aD28689C465892B10f2561161819D1D771d6770` |
| WEDXTreasury / WEDT (18 decimals) | `0x9b2AE23A9693475f0588E09e814d6977821c1492` |
| WEDXRanker | `0x0E36533C6ce1252F790d95e3EcA95Aa19518CaC9` |
| WEDXswap | `0xbCd9E6E3Cc00C31071DC5bA85C515Fe734B34D09` |
| WEDXlender | `0x317651702772f552747CB40dB7f50e8cc478e3B4` |
| Valuation | `0xd279cc7CfD19EAe1Fe5c2a3F6185330baf727768` |
| Top-ranked trader (PoC path) | `0xCe700A0D5D4D423fcC1e7BE8faDd9025edFE45e3` |
| USDC | `0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913` |
| WEDXGroup owner Safe (2/3) | `0x383Ea62B67FE18cF201e065DB93Cb830D2cD3677` |
| Pro V1.5 implementation | `0xcde11b58e1c194156389c444f371dfbac0ce0395` |
| Index V1.5 implementation | `0x8230dddb236ea56981bd4c68fb4827d568d91ef5` |

### Ethereum / Arbitrum current modules

- **Ethereum:** Group `0xB3ee13778a3Ed236507F8ec1f950Ffd2446E7419`, Manager `0xbd06b9c9dfb8b888631d5c23c02cc931e7b231e9`, DeployerPro `0xc62c7b84330e11a77df465feb9755afb764451fa`, DeployerIndex `0x2afa1bcbd72a880efc243fabd5bb75b8d9214ff1`, Treasury `/WEDT` `0x9CD8D94f69Ed3cA784231E162905745c436d22Bc`, Ranker `0x2e75D3bB795F6b36fC0eD5921043D8eBAc88c432`, Swap `0xD69AfFAba828Bb532EE7b6EB037DAf90C0dA9B26`, Lender `0x1894a338C13A068F0f00Bc576f7ED2a74dE8e8bB`, Valuation `0x95aFFC5f1C755F229f6670815fC271cae6aF1C45`.
- **Arbitrum:** Group `0x55C8e8D745A5284fc51ea5C6911853d981c1227e`, Manager `0x91C796Ae40De4c0401f291d1aF19b0627e5681E2`, DeployerPro `0xd6C2D4081d14641ebdD225f73f3480e2507887F1`, DeployerIndex `0x14871Cd0ffdcdF832c9C4FF22FB20300cd918fd4`, Treasury `/WEDT` `0x5F2D9c9619807182a9C3353FF67fd695b6d1b892`, Ranker `0x6C4fCF1Ffc7A66ffb59F900f82306595bb3Bf892`, Swap `0x0D6DB79FF4bED8cC3bde02De2CE68D7E3D63516f`, Lender `0xC25dEf7f1f2d66ac995d52d52FE95e607f597683`, Valuation `0x62945d0f7cf934ca969ab937cc4e419f31cbb549`.

Docs.wedefin.com still lists older V1 modules (e.g. Base Manager `0x95AFFc5f...`, old DeployerPro `0x20838a...`, old Swap `0xc62c7b...`); those addresses still have code and are recorded as legacy modules in `addresses/wedefin.json`. The current modules above were resolved from the on-chain `WEDXGroup` getters and the live `@wedefin/mcp` V1.5 network config. Full inventory: 30 current V1.5 account proxies, 70 legacy V1 vaults, and 17 WEDXlenderSingle wrappers across the three chains.

## Bug

`WEDXManager.totalRankSum()` is a stored aggregate intended to equal the sum of current scores over `getRankingList()`. At Base block `73400320` the state is inconsistent:

- `totalRankSum()` = **`1,358,715`**
- sum of `getTraderScore(rankingList[i])` over the 7 ranked addresses = **`6,048,142`** (`4.45×` the stored value)
- top-ranked score: `0xCe700A0D5D4D423fcC1e7BE8faDd9025edFE45e3` = **`4,255,742`** (`3.13×` the stored total)

`WEDXTreasury.depositRewardFee()` is payable and uses that stale `totalRankSum` as the denominator for minting WEDT to each ranked address. With score/T >> 1, the per-account mint is `0.9 × msg.value × score / totalRankSum` (top account), and the aggregate minted across the ranking list exceeds `msg.value` (`mintedAll = 51,386,312,242,197` wei for `12,514,224,619,679` wei paid in the pinned PoC). The treasury has no aggregate cap tied to `msg.value` or to backing, so WEDT is over-minted and can be redeemed 1:1 from the treasury's ETH balance:

1. `depositRewardFee()` mints `> msg.value` WEDT to ranked addresses (top-ranked gets `~2.82×` its ETH payment at the pinned state).
2. `redeem(amount)` burns the caller's WEDT and transfers ETH from the treasury; because the top-ranked caller receives more WEDT than the ETH it paid, it withdraws the excess from the treasury's pre-existing ETH backing.

The same defect structure exists on Ethereum and Arbitrum: the treasuries are already undercollateralized by WEDT supply (Base supply `21,634,924,467,196,605` wei vs ETH balance `35,997,082,312,440` wei at block 73400320; Ethereum supply ≈`5.57e15` wei vs ≈`3.83e13` wei ETH; Arbitrum supply ≈`4.22e16` wei vs ≈`9.08e12` wei ETH).

### Also reachable by a fresh unprivileged account

`createProPortfolio()` on the current Pro factory is permissionless (`minCapitalIndex = 0`; no approval or minimum capital size gate). A fresh attacker can create a Pro vault, make 10 small USDC deposits at distinct timestamps (`getNPoints() = 10`), and call `rankMe()` to enter the live ranking list. In the pinned fork test the fresh address `0xBEEF1234` used 1 USDC + nine 0.001 USDC deposits, obtained score `4,407,961 > totalRankSum 1,358,715`, and appeared in the 8-entry ranking list. It then extracted `21,705,385,145,767` wei gross through `depositRewardFee` + `redeem`.

## Path

### Fastest live path (already-ranked unprivileged account)

1. Any ranked account (the top account is `0xCe700A0D5D4D423fcC1e7BE8faDd9025edFE45e3`) calls `WEDXTreasury.depositRewardFee{value: X}()`.
2. Treasury mints WEDT pro-rata to `getRankingList()` using the stale `totalRankSum`. With `X = 12,514,224,619,679` wei, the top account receives `35,277,140,666,192` wei WEDT (`2.819× X`), and the total minted across ranked addresses is `51,386,312,242,197` wei.
3. The top account calls `redeem(minted)`; the treasury transfers `35,277,140,666,192` wei ETH to it. Net ETH delta for the caller = `35,277,140,666,192 − 12,514,224,619,679 = 22,762,916,046,513` wei, before gas.

### Fresh attacker path (permissionless rank entry)

1. Call `DeployerPro.createProPortfolio()` to deploy a V1.5 Pro account owned by the attacker.
2. Approve USDC to the vault; make an initial deposit then 9 additional tiny deposits at later timestamps (the PoC advances 10 seconds between deposits).
3. Call `vault.rankMe()`; attacker enters `getRankingList()` with a score above `totalRankSum`.
4. Call `depositRewardFee{value: X}()` and `redeem(minted)` as above. In the pinned PoC with `X = 11,306,114,170,845` wei, the fresh address minted `33,011,499,316,612` wei WEDT and earned `21,705,385,145,767` wei gross.

## Before / after state (Base block 73400320)

**Before:**

- `totalRankSum = 1,358,715`; ranking list length 7; sum of current scores = `6,048,142`; top score = `4,255,742` at `0xCe70...45e3`.
- Treasury ETH balance = `35,997,082,312,440` wei (`0.00003599708231244 ETH`).
- WEDT total supply = `21,634,924,467,196,605` wei (`0.021634924467196605 WEDT` at 18 decimals).
- Top account WEDT balance = `0`.

**After top-account call + redeem (the PoC):**

- Top account WEDT minted and burned: `+35,277,140,666,192` then `−35,277,140,666,192`; treasury ETH paid out: `35,277,140,666,192` wei.
- Total WEDT supply (`totalSupply`) increases by `51,386,312,242,197` wei (the other ranked addresses receive the rest).
- Top account ETH delta: `+22,762,916,046,513` wei before gas (`~0.0000227629 ETH`).
- Remaining treasury ETH: `35,997,082,312,440 − 35,277,140,666,192 = 719,941,646,248` wei.

**Fresh-attacker test (separate deterministic run from the same pin):**

- `freshScore = 4,407,961`; `totalRankSum = 1,358,715`; attacker enters the ranking list.
- `X = 11,306,114,170,845`; `minted = 33,011,499,316,612`; gross profit = `21,705,385,145,767` wei.
- Fresh entry setup gas in the harness = `18,964,191` gas (creation + 10 deposits + rankMe), separate from the `~321,137` gas for the deposit/redeem round-trip.

## Economics

- **Gross extraction (top-ranked existing account):** `22,762,916,046,513` wei ETH = `0.0000227629 ETH` at pin. At `$3,000/ETH` ≈ `$0.068`. Gas for `depositRewardFee + redeem` in the test: `321,137` gas; at pinned Base `gasPrice` ~`6,000,000` wei (`baseFee` `5,000,000` wei) gas cost ≈ `1.93e12` wei, net ≈ **`20.84e12` wei (`~$0.063`)**. This is positive net after gas for an already-ranked unprivileged account.
- **Fresh attacker path:** gross ≈ `21.71e12` wei; setup gas `18,964,191 × 6,000,000 = 1.138e14` wei (`~0.0001138 ETH`) exceeds gross, so **fresh entry is net negative at the pinned Base gas price** unless gas falls/batching lowers setup cost or the attacker already controls a ranked account.
- **Capital lockup:** none beyond the ETH `X` sent in the same transaction; `X` is returned plus profit in the same call sequence, so it is atomic (no flash loan needed; the top-account test funds `X` with `vm.deal`). The ranking-list cap is not exhausted by the top account: other ranked addresses also receive over-minted WEDT.
- **Maximum extractable:** bounded by the treasury's ETH balance (`35.997e12` wei at pin) minus the ETH `X` the attacker must pay into the same treasury/round-trip; the demonstrated gross is `~63%` of treasury ETH. Across Ethereum and Arbitrum the same structure exists but each treasury holds only `~3.8e13` / `~9.1e12` wei; total demonstrated value is small (cents to ~$0.20 at $3k ETH).
- **Gate:** the root cause is live and permissionless; the economic gate is the tiny ETH treasury and (for a brand-new account) the ~19M-gas ranking setup at current Base fees. Confidence is therefore MEDIUM rather than HIGH.

## PoC and reproduction

Harness: `research/campaigns/remaining-defi-categories/waves/wave_12/work/wedefin/fuzz/test/WeDeFinExploit.t.sol` (canonical consolidated harness).

Tests in the harness:

- `test_state`: logs Base block 73400320 state (`totalRankSum`, sum of scores, top ranked address/score, treasury ETH, WEDT supply).
- `test_topRankDepositRewardFeeOverMint`: top-ranked `0xCe70...45e3` pays `X`, asserts WEDT minted to it and total minted both exceed `X`, redeems and asserts positive ETH profit.
- `test_freshAttackerRanksAndExtracts`: fresh address creates a Pro account, deposits 1 USDC + nine tiny deposits with time warps, ranks with score `4,407,961 > 1,358,715`, then performs the over-mint + redeem extraction.
- `testFuzz_topRankedProfit(uint96 rawX)`: fuzzes `X ∈ [1e6, treasuryBal*T/bestScore]` across `1,000` runs; every run passes (minted > X and net ETH profit after redeem).
- `test_knownPositiveControl`: fixed 1:1 mock treasury yields no profit; live treasury with same detector mints `2,818,963,358` wei WEDT for `1e9` wei ETH paid (control fires).

Evidence logs:

- `.../evidence/poc_deterministic.log` — deterministic tests at Base block 73400320.
- `.../evidence/fuzz_1000.log` — `testFuzz_topRankedProfit` 1,000-run pass (`μ 303,056 gas`).
- `.../evidence/config_code_clusters.json`, `.../evidence/factory_portfolios.json`, `.../evidence/addresses_onchain_bytes.json` — address/state evidence.

Reproduce:

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_12/work/wedefin/fuzz
forge test --fork-url https://base-rpc.publicnode.com \
  --fork-block-number 73400320 \
  --match-path test/WeDeFinExploit.t.sol \
  --match-test 'test_state|test_topRankDepositRewardFeeOverMint|test_freshAttackerRanksAndExtracts|test_knownPositiveControl' -vv
forge test --fork-url https://base-rpc.publicnode.com \
  --fork-block-number 73400320 \
  --match-path test/WeDeFinExploit.t.sol \
  --match-test testFuzz_topRankedProfit --fuzz-runs 1000
```

## Risks, limitations, and controls

- **Tiny economic value at pin:** treasury ETH balance at pin is `0.00003599708231244 ETH`; WEDT total supply is already ~`600×` the ETH backing on Base (and far more on Ethereum/Arbitrum). The PoC's ETH profit is `~0.0000228 ETH` at pin. This is an accounting/over-mint bug with real but tiny current extraction; it is not a large-value drain at current TVL.
- **Fresh-attacker gas gate:** the fresh path took `18,964,191` gas; at the pinned `6,000,000` wei gas price it costs more than the gross profit. The already-ranked path is positive after gas (`~321k` gas) and any permissionless ranker who has already paid the ranking setup cost (or a ranking account obtained before the setup cost rose) can extract. The trigger for a brand-new attacker is gas/setup cost falling below the gross treasury-backed over-mint, or acquiring/holding a ranked portfolio; `minCapitalIndex=0` and 10 tiny deposits are enough to enter.
- **No privileged path required:** `depositRewardFee` and `redeem` are public; `rankMe` is permissionless; `createProPortfolio` is public. Group owner Safe `0x383e...` (2/3, owners `0x94E3...`, `0xFd3a...`, `0x443F...`) governs parameters but is not used.
- **Treasury solvency on other chains:** same WEDT contract code/over-mint structure on Ethereum and Arbitrum; current docs addresses for old modules remain legacy. The core finding is pinned on Base because that is where the top-ranked account state and fresh-entry PoC were fully reproduced.
- **Source status:** current V1.5 Implementation/AssetManager/Treasury/Swap/Factory contracts are not verified on Etherscan/Blockscout/Sourcify. Behavior above is from heimdall 0.9.2 decompilation + the V1.5 ABI shipped in `@wedefin/mcp@1.1.0` + direct fork calls to deployed bytecode; no model-only fuzz is used for the finding.

## Discovery and lineage summary

- No prefetch address set existed. `WEDXGroup.get*` getters on Ethereum/Base/Arbitrum resolved the current AssetManager, DeployerPro, DeployerIndex, Ranker, Swap, Treasury and lender modules; docs.wedefin.com (stale) supplied the legacy V1 addresses, all confirmed to still have code.
- Current factories `getPortfolios()` enumerate 30 V1.5 proxies; app `users_portfolios.json` plus runtime code clustering accounts for 70 legacy V1 vaults and 17 WEDXlenderSingle wrappers (117 portfolio addresses total), plus current implementations, legacy modules, and the 2/3 owner Safe.
- Deployer/factory lineage, creation counts and codehash clusters are recorded in `addresses/wedefin.json` (`lineage` block) and `work/wedefin/evidence/config_code_clusters.json`.
