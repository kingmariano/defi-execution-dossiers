# KaiaFun — caller-supplied swapper return-value trust drains diamond WKLAY via free curve-token mint

**Campaign:** remaining-defi-categories · **Wave 48 / Agent 15** · **Queue rank 2378** · **Target:** `kaiafun` (KaiaFun, Launchpad, prediction-launchpad track)
**Verdict:** `EXTRACTABLE` · **Confidence:** HIGH (deterministic Foundry fork PoC on deployed Kaia mainnet state)
**Pin:** Kaia mainnet (chain ID 8217, DefiLlama labels it Klaytn) block **236,269,671** (`0xe153067`)
**PoC:** `research/campaigns/remaining-defi-categories/waves/wave_48/work/kaiafun/fuzz/test/KaiaFunExploit.t.sol`
**CI proof:** GitHub Actions run **52356358835** (job `poc`, success); log at `research/campaigns/remaining-defi-categories/waves/wave_48/work/kaiafun/ci-artifacts/run-52356358835/audit-ci-w48-kaiafun-poc/ci-run-poc.log`.

## 1. Summary

KaiaFun is a memecoin launchpad on Kaia mainnet. Its core is an EIP-2535 diamond proxy at `0x080F8b793FE69Fe9e65b5aE17b10F987c95530Bf`, owned by EOA `0x3321d87c0b42d75b40c93b60d6cdbdcc9d5604f5`, with 9 facets recorded in diamond loupe storage at the pinned block. The diamond holds the WKLAY (`0x19Aac5f612f524B754CA7e7c41cbFa2E981A4432`) trading reserve for its bonding curves.

The trading facet (`0x7bfdb9245b6016635cfbfcc87fd43a51ff5e1b1b`, selector `0x1e00f168`) contains a token-swap/buy helper that calls an **attacker-supplied `swapper` contract** with selector `0xd44107a4` and trusts the returned `uint256` as the amount of WKLAY received by the diamond, without checking `WKLAY.balanceOf(diamond)` before/after. The helper then credits that unverified amount to the curve buy and mints curve tokens to the caller. Because the diamond's real WKLAY was never transferred, the attacker obtains curve tokens for free and immediately sells them through the legitimate `sell` path (`0x0abd31a2`) for the diamond's actual WKLAY reserve.

At pinned block 236,269,671 the diamond held **1,533,647,943,202,215,857 wei WKLAY**. The PoC drains **1,533,647,943,202,215,277 wei WKLAY** (all but 580 wei of dust), leaving the diamond with **580 wei** and crediting the attacker with the difference.

## 2. Live addresses (Kaia mainnet, block 236,269,671)

| Role | Address | Code size at pin | Evidence |
|---|---|---:|---|
| Diamond proxy (core, EIP-2535) | `0x080F8b793FE69Fe9e65b5aE17b10F987c95530Bf` | 275 | `eth_getCode`; `owner()` = `0x3321...`; `facets()` returns 9 facets; nonce 511; WKLAY balance 1,533,647,943,202,215,857 wei at pin |
| Owner / deployer EOA | `0x3321d87c0b42d75b40c93b60d6cdbdcc9d5604f5` | 0 (EOA) | `owner()`; nonce 373 at probe block; 32 contract creations (diamond, facets, historical facets) |
| Trading facet (vulnerable `0x1e00f168`) | `0x7bfdb9245b6016635cfbfcc87fd43a51ff5e1b1b` | 13,935 | facet `facets()`; selectors `0x1e00f168`, `0x0abd31a2`, `0x2e6155c7`, `0x95a51669`, `0xa59ac6dd`, `0x62df9ea2`, `0x41976e09`, `0x99a5d747`, `0xaf578a24`, `0xe832adb8` |
| DiamondCut facet | `0xaf3c788aecb0d42ac947de101f641382f059cdd1` | 7,402 | selector `0x1f931c1c` |
| Loupe facet | `0x1df1365fcd76ba162826268f82b0bbddac57e895` | 2,084 | selectors `0xcdffacc6`, `0x52ef6b2c`, `0xadfca15e`, `0x7a0ed627`, `0x01ffc9a7` |
| Ownership facet | `0x287d2c3a9ed411a462f45db95b4a029f2bdf6343` | 685 | selectors `0x8da5cb5b`, `0xf2fde38b` |
| Listing facet | `0xb79740f9fb9e035505570427624d21ae8ce5cb28` | 8,691 | selectors `0x27f31549`, `0x518d04b8` |
| Views/fee facet | `0x5f3f11c550578984c036188762571ef4bba3dad0` | 433 | selectors `0x0002eab7` (`getFeeInfo`), `0x06bfa938` (`getPoolInfo`) |
| Config/admin facet | `0xbdf3590acf16fba6bd7fc408439c44a3753d8780` | 10,982 | 14 selectors incl `0x5939bb4b`, `0x49437cfe` (owner-only migration) |
| Flashloan facet | `0x9d41a252b2172d1472af4429c6b79d2b98f1a056` | 4,612 | 5 selectors; whitelist array slot10 length 0 at pin so flashLoan unavailable |
| Listed extra facet | `0xff3e9bc005ad126cb9be5918f6c1c51205269e69` | 13,131 | facets() at pin with selector `0xd444bd26` |
| Quote token | `0x19Aac5f612f524B754CA7e7c41cbFa2E981A4432` | — | WKLAY; diamond storage slot 2 |

The diamond is also the token factory: diamond nonce 511 and its CREATE lineage show **469 ERC20 tokens** sharing identical runtime code hash `0x0def0c1d2278b7a750ce4d48fc568783bb7dbb4ba3f3e884cfaec337ad1c01d1` (3,920 bytes). The PoC uses one live token created by the diamond, `0x01827bdcF8010D25D69EF89A73242Ebd52E94D60` (name `kakaopay`, symbol `KPKRW`, 18 decimals, owner = diamond, active pool at pin).

## 3. Root cause

Selector `0x1e00f168` on the trading facet accepts seven arguments decoded from calldata as:

```solidity
(address tokenIn, uint256 amountIn, address swapper, address[] tokens, address[] pools, address curveToken, uint256 minTokens)
```

The function enforces only shape constraints (`tokens[tokens.length - 1] == WKLAY`, `pools.length == tokens.length - 1`) and then performs an arbitrary external call to the caller-supplied `swapper` (observed selector `0xd44107a4`, a 6-argument swap helper `swapExactTokensForTokens(...)` shape):

- it passes `tokenIn`/`amountIn` and the caller-supplied `tokens`/`pools` arrays to `swapper`;
- it assumes the `uint256` returned by `swapper` equals the WKLAY amount delivered to the diamond;
- it never measures `WKLAY.balanceOf(diamond)` before and after the call and never verifies that the diamond received the credited WKLAY;
- it then calls the curve buy logic with that trusted output amount and mints `curveToken` to the caller.

A fake token whose `transferFrom`/`approve`/`balanceOf` return `true`/fixed values plus a fake swapper whose fallback returns a chosen `uint256` therefore mints curve tokens for free. The subsequent `sell` path is legitimate curve math over the diamond's real WKLAY balance, converting the free curve tokens into real WKLAY.

Relevant selectors on the same trading facet:

- `0x1e00f168` — vulnerable swap/buy helper (caller-supplied swapper, unchecked return / no balance delta);
- `0x62df9ea2` — `estimateBuy(address,uint256)`;
- `0x2e6155c7` — `estimateSell(address,uint256)`;
- `0x0abd31a2` — `sell(address,uint256,uint256,bool)`;
- `0x95a51669` — `buyWithETH(address,uint256)`;
- `0xa59ac6dd` — `buy(address,uint256,uint256)`;
- `0x41976e09` — `getPrice(address)`.

The facet bytecode was verified live at the pinned block (`0x7bfdb9...`, 13,935 bytes) and the exploit path was executed against the deployed diamond/facet on a fork at block 236,269,671.

## 4. Exploit path (proven on fork)

PoC file: `research/campaigns/remaining-defi-categories/waves/wave_48/work/kaiafun/fuzz/test/KaiaFunExploit.t.sol`

1. Fork Kaia mainnet at block **236,269,671** (`https://public-en.node.kaia.io`).
2. Record `diamondBefore = WKLAY.balanceOf(DIAMOND) = 1,533,647,943,202,215,857`.
3. Deploy:
   - `BadToken`: `balanceOf` returns `1 ether`, `approve` and `transferFrom` return `true`;
   - `BadSwapper`: fallback returns `abi.encode(uint256(2 ether))` for any call.
4. Call the diamond with selector `0x1e00f168`:
   - `tokenIn = BadToken`, `amountIn = 1`;
   - `swapper = BadSwapper`;
   - `tokens = [BadToken, WKLAY]`;
   - `pools = [0xdead]`;
   - `curveToken = target token 0x01827...`;
   - `minTokens = 0`.
   The diamond calls `BadSwapper` with selector `0xd44107a4`; the fallback returns `2e18`; the diamond credits that as WKLAY received without any WKLAY transfer. **Diamond WKLAY balance remains 1,533,647,943,202,215,857** while the attacker is minted **98,040,090,605,492,181,338,373** units of the target curve token.
5. Binary-search the largest sell amount `x <= minted` whose `estimateSell(x)` (selector `0x2e6155c7`) is `<= diamondBefore`; result: **76,702,465,345,754,193,625,024** token units.
6. Advance one block (`vm.roll(block.number + 1)`) and call `sell(target, sellAmount, 0, false)` through selector `0x0abd31a2`.
7. Result:
   - Attacker WKLAY profit: **1,533,647,943,202,215,277 wei WKLAY** (= 1.533647943202215277 WKLAY);
   - Diamond WKLAY after sell: **580 wei**;
   - Before/after diamond delta: `1,533,647,943,202,215,857 - 580 = 1,533,647,943,202,215,277` wei (exact reconciliation).
8. `forge test` assertion `attackerAfter - attackerBefore > 1.5 ether` passes; CI log records `[PASS] testExploit() (gas: 3020872)`.

## 5. Reproduction

Local (short test, <10s after compile; or use CI):

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_48/work/kaiafun/fuzz
forge test --match-test testExploit -vvv
```

CI command:

```bash
bash ci/ci_heavy.sh --wave 48 --slug kaiafun --job poc --timeout 30 \
  --command 'cd fuzz && forge test --match-test testExploit -vvv'
```

Observed CI log: `work/kaiafun/ci-artifacts/run-52356358835/audit-ci-w48-kaiafun-poc/ci-run-poc.log`.

## 6. Economics and risks

- **Max extractable at pin:** 1.533647943202215277 WKLAY (entire diamond WKLAY reserve minus 580 wei dust) — the diamond's native KAIA balance is 0 and its WKLAY balance is the only quote reserve the curve sell path pays from.
- **Cost:** one deployment of tiny helper contracts + 3,020,872 gas for the exploit path (plus helper deployment gas, few hundred thousand). With Kaia's normal gas price (order 25 gwei; profitable as long as effective gas price < ~500 gwei), gas cost is far below 1.53 WKLAY; no capital lockup, flash loan, or oracle/timing prerequisite. Net positive in WKLAY at the pin.
- **Trigger:** immediate; any unprivileged EOA can call `0x1e00f168` after deploying a fake swapper/token. No owner/admin role required. The attacker needs a live curve token (e.g. `0x01827...`) active on the diamond at the pin; pool active flag = 1.
- **Race/front-run risk:** once the calldata is public, any searcher can copy the pattern and drain the reserve first; the exploit is permissionless and one-shot per WKLAY balance (after draining to dust the remaining reserve cannot cover another sell). The profit is modest in USD terms (~1.53 WKLAY) but is real, unprivileged extraction of all quote liquidity.
- **Residual/related surface:** the same facet also exposes swap helper `0xe832adb8` (not required for this finding and not fully exploited in this dossier), and admin migration selectors `0x5939bb4b`/`0x49437cfe` are onlyOwner. Flashloan whitelist is empty at pin.

## 7. Files

- PoC: `research/campaigns/remaining-defi-categories/waves/wave_48/work/kaiafun/fuzz/test/KaiaFunExploit.t.sol`
- Harness config: `research/campaigns/remaining-defi-categories/waves/wave_48/work/kaiafun/fuzz/foundry.toml`
- Discovery/state evidence: `research/campaigns/remaining-defi-categories/waves/wave_48/work/kaiafun/evidence/kaia_pin_check.json`, `work/kaiafun/evidence/kaia_facets_fixed.json` (and `addresses/kaiafun.json`)
- CI artifacts: `research/campaigns/remaining-defi-categories/waves/wave_48/work/kaiafun/ci-artifacts/run-52356358835/`
