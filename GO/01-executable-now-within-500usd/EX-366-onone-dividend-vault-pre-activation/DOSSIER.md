# OnOne — legacy DividendVault zero-balance pre-activation drains accumulated holder fees

- **Protocol:** OnOne (legacy Base launch router L5 and earlier DividendVault lane)
- **Category / track:** Launchpad — `prediction-launchpad`
- **Chain:** Base (`chainId 8453`)
- **Pinned block:** `76524117` (2026-12-28 fork; SPIKE vault state below was read at this block)
- **Status:** EXTRACTABLE (HIGH; deterministic deployed-code fork PoC, no victim ordering required)

## Addresses

| Role | Address / value |
|---|---|
| Legacy Base router L5 | `0xA20e3737227c6c707B1CF5Bec879723c984470Ee` |
| L5 hook | `0x502ce07B31f2C2c652D65153c8722ab1DD56cacC` |
| L5 fee escrow | `0xA254AA83FE36c35dBeE3B2f23b01d80128185b49` |
| SPIKE launch coin (B20 asset) | `0xB2000000000000000000009D0bC8193dFF54b4F1` |
| SPIKE DividendVault (vulnerable, deployed) | `0x7301AA3ED915BEBd446048bB775DeBE09aEE2f3B` |
| SPIKE CoinBurnSink (related permissionless harvest) | `0x6AddacB7BFb9c3d6bA8212ba48a145BA448cC373` |
| Uniswap v4 PoolManager on Base | `0x498581fF718922c3f8e6A244956aF099B2652b2B` |
| VAMP (L3) DividendVault — same bug, live credit | `0x09E9d7a60f537D9b6C378e10f2BC0B79190b3e24` |
| VAMP escrow (L3) | `0xfd4Bd9375e1A0e0CFfeEcAA17695d46B0F7c7A7D` |
| B1 (L5) DividendVault — same bug, live credit | `0x620D08c10dEFc45D0141CDd7b0C68effe9C584a8` |
| CLAWBOT (L2) DividendVault — same bug, live credit | `0x94985267F5688C1b35CE81c31747Eb0d2062759A` |
| CLAWBOT escrow (L2) | `0x1AF210eC8e5e6F6fC511085d6e15d12Be728b7EE` |

## Bug

The legacy `DividendVault` snapshots a holder's reward debt **only when `activate()` is called**, but computes the holder's claim using their **current token balance**:

```solidity
function activate() public {
    _harvest();                       // distributes ALL escrowed quote into accPerShare
    if (activated[msg.sender]) return;
    activated[msg.sender] = true;
    debt[msg.sender] = (IERC20Bal(token).balanceOf(msg.sender) * accPerShare) / 1e18;
}

function pending(address account) public view returns (uint256) {
    if (!activated[account]) return 0;
    uint256 accrued = (IERC20Bal(token).balanceOf(account) * accPerShare) / 1e18;
    if (accrued <= debt[account]) return 0;
    return accrued - debt[account];
}
```

Calling `activate()` with **zero token balance** harvests the entire pending fee pot into `accPerShare` and sets the attacker's `debt` to zero. The attacker then buys any amount of the launch coin *after* the harvest; because transfers never update `debt` or `indexOf`, the attacker's `pending()` becomes `newBalance * accPerShare / 1e18` — a claim on fees earned by earlier holders, before the attacker bought anything. Because the historical `circulating()` denominator is small, only a tiny purchase is needed to claim the whole pot.

This is not the intended one-hour streaming reward design used by current `HolderCoin`; it is live deployed code in the legacy Base routers that still hold escrowed fees for several old launches.

At Base block `76524117`:

- `escrow.credited(SPIKE_VAULT, native)` = `5,049,687,570,557,984 wei` = **0.005049687570557984 ETH**.
- `SPIKE_VAULT.circulating()` = `3,087,778,771,858,359,165,212 wei` = **3,087.778771858359165212 SPIKE** (all held by one creator address; total supply 1e27).
- `SPIKE_VAULT.accPerShare()` = `0`; nobody had harvested yet.
- The attacker can activate with zero SPIKE, causing `accPerShare` to become `~1.635378679515e12` (1e18-scaled), then buy ≥ 3,087.778 SPIKE for a few micro-ETH and call `claim()`.

## Exploit path

1. Attacker contract `A` holds zero SPIKE and calls `SPIKE_VAULT.activate()`. `_harvest()` pulls the full `0.005049687570557984 ETH` from escrow into the vault and sets `accPerShare = 0.005049687570557984e18 * 1e18 / 3,087.778771858359165212e18`; `debt[A] = 0 * accPerShare = 0`.
2. `A` buys SPIKE on the L5 launch pool via `ROUTER.buy{value: 0.00001 ether}(SPIKE, 0.00001 ether, 0, address(0), block.timestamp)`. It receives `6,340.752888938913903040 SPIKE` for `0.00001 ETH` (the token price is in the low nano-ETH range).
3. `A` transfers the excess above `circulating()` (`3,252.974117080554737828 SPIKE`) to a burn/secondary address, leaving exactly `3,087.778771858359165212 SPIKE`. `pending(A)` is now `5,049,687,570,556,171 wei` (rounding dust aside).
4. `A` calls `SPIKE_VAULT.claim()`. `claim()` calls `_harvest()` (which also picks up the small creator fee from step 2), then sends `A` `5,049,712,132,536,347 wei` native ETH.
5. `A` keeps the native ETH profit and may sell the retained SPIKE for a further few cents (not needed for positivity).

No victim transaction or ordering race is required: `activate()`, `harvest`, `claim` and `buy` are all permissionless and executed atomically by the attacker. The "victim" is the fee pot already accumulated in the escrow/vault for existing holders.

## Before / after (pinned block 76524117)

Deployed-code Foundry fork result (`work/onone/poc/`, CI run `52400213606`, 3/3 tests PASS including `testFuzz_spike_preactivate_profit` 1,000 runs):

- **Before:** attacker balance `10.000000000000000000 ETH` (test funding); SPIKE vault escrow credit `0.005049687570557984 ETH`; vault `accPerShare = 0`; vault `circulating = 3,087,778,771,858,359,165,212 wei SPIKE`; attacker SPIKE balance `0`.
- **After attacker sequence:**
  - `activate()` harvested `0.005049687570557984 ETH` into the vault, attacker `debt = 0`.
  - Buy spend: `0.00001 ETH` for `6,340,752,888,938,913,903,040 wei SPIKE`.
  - Kept: `3,087,778,771,858,359,165,212 wei SPIKE`; exact `circulating()` size.
  - `pending(attacker)` before claim: `5,049,687,570,556,171 wei`.
  - Claim transfer received: `5,049,712,132,536,347 wei` (includes the small fee generated by the attacker's own buy, also reclaimed).
  - **Net ETH profit:** `5,039,712,132,536,347 wei` = **0.005039712132536347 ETH** (`ethAfter - ethBefore` in the test).
  - Remaining vault dust: a few thousand wei; retained tokens are additional unclaimed value.

## Economics

- ETH/USD at the pin time (DefiLlama `coingecko:ethereum`, timestamp 1798496231): **$1,555.58/ETH**.
- Gross ETH pot at pin: `0.005049687570557984 ETH` ≈ **$7.86**.
- PoC buy cost: `0.00001 ETH` ≈ **$0.016**.
- **Realized net profit:** `0.005039712132536347 ETH` ≈ **$7.84** per call at the pinned state.
- Gas on Base is negligible relative to $7.84 (BASE gas price in the low-gwei/sub-cent range; the PoC transaction emits well under 1.5M gas even in the verbose harness).
- No flash loan or attacker capital beyond dust ETH is needed; the profit is paid from previously accrued protocol/creator fees already in the escrow.
- The exit is fully permissionless, so any searcher/MEV bot can capture the same pot once it sees the live `credited` balance; first claimant takes up to `pot` and leaves later holders' claims insolvent up to the missing amount.
- **Gate:** none beyond the live accumulated escrow credit. The exploit does not depend on a user action, admin action, oracle, or mempool ordering.

## Related live instances at the same Base pin

The same deployed vault family has additional unclaimed credits and is vulnerable identically:

- **VAMP (L3 vault `0x09E9d7a...`, quote BASECAT):** credited `1,585,869,822,310,526,140,718 wei BASECAT` = **1,585.87 BASECAT** (~$5.81 at BASECAT $0.0036623); `circulating = 40,262,293.373816991860581831` tokens; `accPerShare = 0`. Same zero-balance pre-activate + buy/claim sequence; full-pot capture needs buying `circulating` tokens from the pool (larger capital), so cost/impact is higher, but the same `debt=0` entitlement applies to any post-harvest balance.
- **B1 (L5 vault `0x620D08c...`, quote BASECAT):** credited **5.1275 BASECAT**; `circulating = 97,199.93` tokens; `accPerShare = 0`.
- **CLAWBOT (L2 vault `0x9498526...`, quote USDC, dividend token NVDA):** credited **0.062568 USDC**; `accPerShare = 0`. Its `harvest()` swaps USDC→NVDA via a v4 pool, so it also has a separate caller-controlled slippage/sandwich surface.
- **SPIKE CoinBurnSink (`0x6AddacB7...`):** credited **0.005049687570558 ETH**; `harvest(uint256 minOut)` is permissionless and takes caller-supplied `minOut` (0 is accepted), so the caller can atomically buy SPIKE first, call `harvest(0)` to spend the sink's ETH at a worsened price, then sell. The harness's `test_spike_coinburn_sink_harvest()` confirms `harvest(0)` burns `3,191,683,380,681,806,483,047,797 wei SPIKE` and is callable by anyone. This is a secondary, separate value path; the dossier's primary PoC is the vault fee theft because it needs no price-impact assumption beyond the dust buy.

## PoC / reproduction

- Harness: `research/campaigns/remaining-defi-categories/waves/wave_49/work/onone/poc/`
  - `test/OnOneSpikeVaultExploit.t.sol` — `test_spike_vault_preactivate_claim()` and `test_spike_coinburn_sink_harvest()`.
  - `run_poc.sh` — `BASE_RPC=${BASE_RPC:-https://mainnet.base.org} forge test --match-test "test_spike" -vv`.
  - `foundry.toml` — solc 0.8.26.
- Local result log: `work/onone/evidence/poc_local.log` (2/2 tests PASS at block 76524117).
- CI result (deployed-code fork + 1,000-run fuzz, GitHub Actions): run id **52400213606**, conclusion **success**; artifact directory:
  `research/campaigns/remaining-defi-categories/waves/wave_49/work/onone/ci-artifacts/run-52400213606/audit-ci-w49-onone-poc-fuzz/`
  (`ci-run-poc-fuzz.log` / `ci-output/poc-fuzz.log`). Earlier deterministic run `52397528264` also passed 2/2. Logs show `testFuzz_spike_preactivate_profit (runs: 1000)` PASS, exact numbers above, and `net_eth_profit: 5039712132536347`.
- **B20 note (important for reproduction):** Base-native B20 assets at `0xB200...` addresses return runtime code `0xef` and are dispatched by Base's chain-specific B20 precompile logic, which local revm/forge 1.10/1.11 does not implement (`OpcodeNotFound` when the deployed vault calls `totalSupply()`/`balanceOf()`). The harness therefore uses `vm.etch` to place a standard ERC-20 at the exact SPIKE address with the exact on-chain `totalSupply` (`1e27`) and balances (`PoolManager = 999,996,912,221,228,141,640,834,788`, creator = `3,087,778,771,858,359,165,212`). The deployed **DividendVault, router, hook, escrow, and Uniswap v4 PoolManager are all the real on-chain bytecode**; only the B20 ERC-20 opcode provider is substituted because of the local EVM tooling gap. No mainnet transactions were broadcast.
- Independent on-chain reproduction of state: at Base block 76524117, `eth_call` to escrow `credited(0x7301..., 0x0)` = `5049687570557984`; vault `circulating()` = `3087778771858359165212`; `accPerShare()` = `0`. The math in `pending()` follows directly from deployed code.

## Risks / caveats

- The exploit is first-come-first-served against the existing escrow/vault balance: once any holder calls `harvest`/`claim` first, the pot may be reduced; at the pinned block no harvest/activation existed (`accPerShare = 0`, `activated[creator] = false`), so the full `0.005049... ETH` is capturable by the first attacker.
- Value is small in absolute terms at the current Base state (~$7.84 from SPIKE, ~$5.81 from VAMP, ~$0.02 from B1, ~$0.06 from CLAWBOT), because these are old/low-volume launches. It is still positive-net, permissionless and atomic, and the same bug drains any future accumulated fees on these legacy vaults.
- The PoC mocks the B20 token's ERC-20 execution as described above; the vulnerable contract logic and all fee-escrow/accounting state are the deployed code. A production attacker on Base mainnet executes against the native B20 precompile with identical ERC-20 semantics.
