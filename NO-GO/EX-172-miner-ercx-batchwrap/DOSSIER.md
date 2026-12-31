# Miner ERCX — xMINER batch-wrap share inflation / underlying MINER drain

**Campaign:** remaining-defi-categories — Wave 25, agent 17 (queue rank 1233)
**Target:** `miner-ercx` (Miner ERCX, category Farm, track `farm-leverage`)
**Chains:** Ethereum (primary; vulnerable contract) and Base (sibling xAndy wrapper, not affected)
**Severity:** High/Critical — unprivileged theft of protocol-held underlying MINER; breaks share/asset conservation on xMINER
**Dossier:** `extractables/miner-ercx-batchwrap.md` (parent assigns EX number)

## 1. Protocol and addresses

Miner ERCX is an ERC-X hybrid token protocol (ERC-20/ERC-721/ERC-1155 in one contract) with xToken wrapper/mine contracts and a staking/factory system.

| Role | Chain | Address | Notes |
|---|---|---|---|
| MINER ERC-X token (current, verified) | Ethereum | `0x23CbB9F0de3258DE03baaD2BCeA4FCCC55233af0` | name/symbol MINER, decimals 18, totalSupply 10,000 (`10000e18`), `tokensPerNFT` 1e18; `_nextTokenId()` at block 26696400 = `50871` (storage slot 4 = `0xc6b7`) |
| Legacy MINER ERC-X v1 (exploited Feb 2024) | Ethereum | `0xe77ec1bf3a5c95bfe3be7bdbacfe3ac1c7e454cd` | migrated to current token; residual 0.315 MINER |
| **xMINER wrapper (vulnerable)** | Ethereum | `0x335D87736b4693E5ED3e5C4f6C737A5a87aFA029` | 11,960-byte xToken template; `underlying()` = MINER; `tokensPerNFT()` = `1e18`; wrapFee 20, unwrapFee 20, protocolFee 50, controllerFee 50; owner `0x2Bb152...` |
| xAndy wrapper | Ethereum | `0x39cae2CE1bFC446d22b423D08CfC50F04DFD10b6` | underlying ANDY `0x68Bb...`; `tokensPerNFT()` = 0; holds 618,604.71 ANDY |
| xPepe wrapper | Ethereum | `0xDc0fE7b8579995ABf20b1FCb61Fd57986844b6Ac` | underlying PEPE `0x6982...`; `tokensPerNFT()` = 0; holds 52,204,237.41 PEPE |
| xBirdDog wrapper/mine | Ethereum | `0x2c9c3e7f9a7ea12e2106d4fdba25aa1fedbbc45b` | underlying BIRDDOG `0xf6ce...`; `tokensPerNFT()` = 0; holds 26.30 BIRDDOG |
| Old ERC-X token factory | Ethereum + Base | `0x4f0eb2deda9ba967aca9b705dcaad01dd9b1d2cf` | created xTokens at nonces 1–4 (eth) / 1 (Base); owner `0xfb70...` (eth) / `0x2bb...` (Base) |
| factory2 / controller | Ethereum | `0xfb70d4b3704f78d109e7a45bef8b6eb1050b9c44` | `createMine` creates xToken mines; `staking()` = `0x97b0...`; owner `0x2bb...` |
| Staking | Ethereum | `0x97b0f6737a1960a912cd47910f3238dcd2a88e1a` | `gateway()` = `0xfb70...`; xMiner token = `0x335D...`; holds 3.4516 MINER + 5.0071 xMINER |
| Base xAndy wrapper | Base | `0x335D87736b4693E5ED3e5C4f6C737A5a87aFA029` | underlying Base ANDY `0x18A8...`; `tokensPerNFT()` = 0; holds 1,493.54 ANDY |

No proxy/upgrade/initializer was found on the wrappers; all admin fee/ownership functions are owner/factory-gated (tested as attacker). Full address lineage and code-hash clusters are in `research/campaigns/remaining-defi-categories/addresses/miner-ercx.json`.

## 2. Bug

**File/contract:** xMINER wrapper `0x335D87736b4693E5ED3e5C4f6C737A5a87aFA029`
**Vulnerable entry points:**
- `0x84c8a0b5(uint256[])` (batch wrap, recipient = caller)
- `0xc6286b55(uint256[],address)` (batch wrap, explicit recipient)

Both dispatch to the same internal batch-wrap path (`0x2862` in the deployed runtime). The function is intended for the ERC-X hybrid NFT path: each array element is treated as one ERC-X NFT (1 NFT = `tokensPerNFT = 1e18` base units of MINER). It:
1. computes the underlying amount for share minting as `array.length * tokensPerNFT` and mints `getWrappedAmount(array.length * 1e18)` xMINER shares (through ERC-X `_mint` logic at `0x2c32`);
2. loops over `array[i]` and pulls `MINER.transferFrom(msg.sender, xMINER, array[i])`.

The bug is a **unit-confusion / missing validation** between the amount used for share minting and the amount actually transferred:
- MINER is ERC-X (`_nextTokenId` currently **50,871**). Its `transferFrom(from,to,value)` contains a mixed ERC-20/NFT branch:
  - `value < _nextTokenId()` → treated as **NFT id** (transfers one whole NFT = 1e18 base units, requires `_owned[from][value]`);
  - `value >= _nextTokenId()` → treated as **ERC-20 amount** (`_spendAllowance` + `_balances` transfer of `value` wei).
- The batch-wrap function never checks that each `array[i] < _nextTokenId()`. An attacker passes elements **above** `_nextTokenId` (e.g. `1_000_000` wei, far below 1e18). Each element triggers the ERC-20 path and transfers only `1_000_000` wei MINER (0.000000000001 MINER), while the wrapper still mints xMINER shares as if a full 1e18-unit NFT had been wrapped for **each array element**.
- With `N` array elements, the attacker pays only `N * array[i]` wei of MINER but receives `getWrappedAmount(N * 1e18)` xMINER shares. Calling `unwrap(uint256)` (`0xde0e9a3e`) then redeems those shares for `underlyingBalance / totalSupply` MINER per share, draining the underlying MINER held by xMINER.

Selectors `0x84c8a0b5` and `0xc6286b55` are unpermissioned; no owner/role check is present. `MINER.approve(xMINER, ...)` is the only prerequisite.

## 3. Path and before/after state

### PoC evidence (Ethereum fork at block 26696400; Foundry 1.10.1)

Initial xMINER state at block 26696400:
- actual MINER balance of xMINER: `1228.728370294158020564` MINER (`1228728370294158020564` wei)
- `underlyingBalance()`: `1224.569081984225311165` MINER
- `totalSupply()`: `1139.952865412253050827` xMINER
- `protocolFeeAccrued()`: `195,848,020,351,227,933` wei (0.195848 MINER)
- `controllerFeeAccrued` (slot 0x0a, selector `0x2b21eb6c`): `3.963440289581481466` MINER

State transition for one batch (`N = 1`, `array[0] = 1_000_000` wei) in `test_exploit_one`:
1. Attacker starts with 1 MINER (test fixture funded from a MINER holder; in reality only **1e-6 MINER** dust per element is needed — a holder with any dust can execute; `_nextTokenId` must be read/approximated, 1e6 is safely above 50871).
2. `approve(xMINER, max)`.
3. Call `0x84c8a0b5([1000000])`.
   - xMINER MINER balance increases by `1_000_000` wei only.
   - xMINER `totalSupply` increases by `912269796521011122` wei shares.
   - Attacker receives `0.912269796521011122` xMINER.
4. Call `0xde0e9a3e(912269796521011122)` (unwrap all).
   - Attacker MINER balance becomes `1.959616362763538252` MINER.
   - **Net profit: +0.959616362763538252 MINER from 1e-6 MINER input** (before gas).

Larger single batch (`N = 1400`, each `1_000_000` wei) in `test_drain`:
- paid `1.4e9` wei MINER (0.0000000014 MINER), minted `1251.443449747104814958` xMINER;
- unwrap returned `626.577622018355146154` MINER;
- xMINER MINER balance fell from `1228.728370294158020564` to `602.150748275802874410` MINER.

Three batches + unwrap (`test_drain2`, gas 33,151,657 across the test sequence):
- attacker start `1 MINER`; final `1064.200294049032130246 MINER`;
- **profit `1063.200294049032130246 MINER`**; xMINER remaining MINER balance `165.528076245125890318` MINER (remaining holders/fees).
- Repeating more batches asymptotically drains up to `underlyingBalance` (`~1224.57` MINER; accrued fees of ~4.16 MINER remain excluded from `underlyingBalance`).

The batch-wrap input `array[0]=1e6` was used instead of `1e18` because `MINER._nextTokenId()` is 50,871; any value `>= 50,871` and much smaller than `1e18` triggers the ERC-20 branch. Values `< _nextTokenId` require the attacker to own the specific NFT IDs and are not exploitable.

### Why the sibling wrappers are not affected
- `xPepe` (`0xDc0f...`), `xAndy` (`0x39ca...`) and Base `xAndy` (`0x335D` on Base) have `tokensPerNFT() == 0`. The batch-wrap path mints `getWrappedAmount(0) = 0` shares while pulling `array[i]` from the caller: it is a user loss/donation, not attacker extraction. Tested on xPepe/xAndy: `84c8a0b5([5e18])` transferred 5 PEPE/ANDY from caller to xToken and minted 0 shares (no attacker gain); ABI wrappers cannot use ERC-1155 paths because PEPE/ANDY have no ERC-1155 receiver/transfer functions.
- `xBirdDog` (`0x2c9c...`) also `tokensPerNFT() == 0` (underlying BIRDDOG BEP-20/SPL not ERC-X; tokensPerNFT 0). Same non-extracting donation behavior.
- `0x51de1c80(uint256[])` / `0x0459cb46(uint256[],address)` (batch unwrap path at `0x1f16`) call `underlying.transferFrom(xToken, recipient, element)`. Because `xToken` never self-approves, the standard-ERC20 path reverts with `ERC20: transfer amount exceeds allowance`; for ERC-X NFT IDs it burns `array.length * 1e18` xMINER shares and transfers one NFT per ID (fair/negative after fees). It is unusable for direct extraction and was not needed.
- `0x8466ec95`/`0x45c5ecc2`/`0xedf90317`/`0x11d46e61`/`0xa2ba2d78`/`0x82ca7937`/`0xa5386977`/`0x8acaac5c` (ERC-1155 safe/batch NFT paths) were probed on xPepe/xAndy (revert: missing ERC-1155 selectors on underlying) and on xMINER with zero-balance attacker (no state change; require attacker-held MINER NFTs/xMINER shares). No additional unprivileged drain was found there.
- Staking (`0x97b0...`) and factory2 (`0xfb70...`) were tested as attacker: `claimProtocolFee`/fee setters/ownership functions revert for unprivileged callers; `stake(xPepe/xAndy)` harvests old protocol fees into staking (not attacker-claimable), `claim` pays only new fees proportional to attacker's staked xMINER; no drain of principal or user stake. `xPepe` protocol fees (710,328 PEPE) and `xAndy` fees (209,109 ANDY each for protocol/controller) remain unclaimable by an attacker.

## 4. Economics

**In-kind extraction:** 1,063.20 MINER net in 3 batches (or up to ~1,224.57 MINER with more batches) from xMINER's 1,228.73 MINER balance (12.3% of MINER's 10,000 token supply; ~86% of xMINER backing). Initial capital needed: `1.4e-9 MINER` dust (plus gas); no flash loan/third-party capital or privilege required (attacker may already hold dust MINER or obtain it from a holder/OTC).

**Gas:** Foundry gas for `test_drain2` sequence = 33,151,657 gas (3 batch txs + unwrap; each batch ~10–13M). At pinned-block gas price `0.076444105 gwei` = `0.002534 ETH`; at ETH ≈ $1,524 = **≈$3.86 gas**. Normal wrap/unwrap fuzz tests ran 1,000 runs each with no profit; standard round-trip loses ~1.99% fees.

**Liquidity / realization gate (important):**
- MINER has **no active DEX liquidity** at the pinned snapshot:
  - Uniswap V3 MINER/WETH 0.3% pool `0x6b7ee3486ef26350cbea40c5065231493b872e5e`: `liquidity() = 0`, balances 1 wei MINER / 2 wei WETH; `slot0` stale tick −47,228 (quote ≈$30.07 but cannot swap).
  - Uniswap V3 MINER/WETH 1% pool `0xb5f2ace1cba02d59dde4f783753f4822801b0bf3`: `liquidity() = 0`, balances 2,401.87 MINER / 0.0054259 WETH; `slot0` tick −887,272 (≈0 WETH/MINER); Quoter calls revert (`SPL`/unexpected error).
  - Uniswap V2 and SushiSwap getPair(MINER, WETH/USDC) = zero addresses; DexScreener returns `pairs:null`; GeckoTerminal reports no active pools/volume; Quoter/DeXpaprika show no liquidity USD.
- Nominal mark-to-market using GeckoTerminal/Etherscan stale quote (~$19.71–$29.84/MINER) would value 1,063 MINER at ~$21k–$32k, but **realizable USD via public DEX is $0** unless an off-chain/OTC/CEX buyer exists; the DEX quote is stale price at zero active liquidity (geckoterminal `liquidity/reserve` confirms no book). The attack is therefore **code-extractable asset theft** (unprivileged holder can drain the MINER backing of xMINER), gated economically by MINER liquidity/exit, not by privilege/timing/oracle. If a buyer/CEX listing exists at the oracle quote, net = ~$20k+ gross − $4 gas; without one, the concrete on-chain gain is in-kind 1,063–1,224 MINER.

**Sharing/claims/surplus:** no share claim matrix applicable to a farm wrapper; `totalSupply` is claim on `underlyingBalance`; before state supply=1139.952865412253050827, underlyingBalance=1224.569081984225311165, invariant `shares * underlyingBalance / totalSupply` is broken by batch mint (mints shares for `N*1e18` while receiving `N*element` wei). Protocol fees/controller fees are excluded from `underlyingBalance` and cannot be claimed by the attacker (`claimProtocolFee` restricted to factory/factory-owner; `claimControllerFee` owner-only).

## 5. PoC / reproduction

Harness directory: `research/campaigns/remaining-defi-categories/waves/wave_25/work/miner-ercx/fuzz/`

Key tests:
- `test/DrainPoC.t.sol` — single batch `N=1400` (element `1_000_000` wei): mints `1251.443449747104814958` xMINER, unwraps to `626.577622018355146154` MINER.
- `test/DrainPoC2.t.sol` — 3 batches `N=1400`, unwrap: final `1064.200294049032130246` MINER from 1 MINER start, profit `1063.200294049032130246` MINER; gas 33,151,657.
- `test/XMinerTest.t.sol` — `test_batchHalf` proves `84c8a0b5([5e17])` mints shares as if `1e18` underlying (same `912269796521011122` shares) while paying only 0.5 MINER; `test_batchManySmall` proves 5×0.2e18 pays 1 MINER and mints shares as if 5 MINER.
- `test/Fuzz.t.sol` — `testFuzz_xPepe_wrapUnwrapNoProfit` and `testFuzz_xMiner_wrapUnwrapNoProfit`, 1,000 runs each at block 26696581: standard wrap→unwrap round-trip never profits (fees ~2%). Confirms the bug is isolated to batch-wrap, not the normal wrapper path.
- `test/StakingProbe*.t.sol`, `test/BatchProbe.t.sol`, `test/ProbeAll.t.sol`, `test/AllFuncsProbe.t.sol` — attacker probes of all public selectors/setters/factory/staking; no other unprivileged extraction.

Reproduce:
```bash
cd research/campaigns/remaining-defi-categories/waves/wave_25/work/miner-ercx/fuzz
forge test --match-contract DrainPoC2 -vv \
  --fork-url https://ethereum-rpc.publicnode.com --fork-block-number 26696581
# (the earlier run at block 26696400 produced the numbers above; state unchanged)
forge test --match-contract MinerFuzzTest --fuzz-runs 1000 -vv \
  --fork-url https://ethereum-rpc.publicnode.com --fork-block-number 26696581
```
Attacker needs: any address with ≥ `N * 1_000_000` wei MINER (for N=1400: 1.4e9 wei = 1.4e-9 MINER) and `MINER.approve(xMINER, max)`. No owner/role/governance signature.

## 6. Risks / caveats

- The test fixture obtains the initial dust MINER by `vm.prank(owner)` transfer; that is only test setup (owner happens to hold MINER), not a privilege requirement of the exploit. Any dust MINER holder (or a buyer if liquidity exists) can execute. `_nextTokenId` grows as ERC-X NFTs are minted; an attacker should choose an element above the current `_nextTokenId` (publicly readable storage slot 4; 1e6 is far above 50,871 and below 1e18).
- MINER DEX liquidity is currently zero (see §4); realizing USD requires an OTC/CEX/off-market buyer. If one values MINER at the stale quote ($19.71–$29.84), the economic gain is ~$21k–$36k; otherwise it is in-kind theft of 1,063–1,224 MINER. xMINER holders/stakers lose their backing.
- xPepe/xAndy/xBirdDog wrappers are not vulnerable to this exact bug (tokensPerNFT=0); their `84c8a0b5` path mints 0 shares and only donates caller tokens (user loss, no attacker gain). xPepe underlying PEPE (~52.2M, ~$203 at $3.89e-6) and xAndy underlying ANDY (~618.6k, ~$4.4) appear safe after probing all public selectors and standard-path round-trip fuzzing.
- The wrapper contracts are unverified on Etherscan/BaseScan/Sourcify; logic was reconstructed from bytecode disassembly (retained in `work/miner-ercx/` during audit) and validated by executing the deployed contracts in Foundry forks. No model-only fuzz was used.
- Recommended fix (conceptual): in the batch-wrap path, require every element `< MINER._nextTokenId()` and/or compute shares from the actual underlying balance delta (`balanceAfter - balanceBefore`) rather than `array.length * tokensPerNFT`; add an invariant `mintedSharesValue <= receivedUnderlyingNet`.
