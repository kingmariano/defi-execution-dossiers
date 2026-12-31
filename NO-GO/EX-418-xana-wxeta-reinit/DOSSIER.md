# XANA — WXetaDiamond `initialize()` missing one-shot flag → unprivileged arbitrary WXETA mint (Ethereum)

- **Protocol / target:** Xana (slug `xana`, wave 66 agent 8, queue rank 3264, services-tools track, DefiLlama id 3143)
- **Chain / pinned block:** Ethereum mainnet (chain id 1), block **26745097** (fork PoC)
- **Confidence / verdict:** **EXTRACTABLE — LOW** (live critical latent bug proven on deployed code; current direct on-chain net is negative because the official WXETA DEX pool has only dust stablecoin; unbounded arbitrary mint if any liquidity/bridge/CEX venue returns)
- **Root cause:** `WXETA.initialize(uint256 max)` in facet `0x3802a712d24eabcfd825fc4dd508abc01e75753e` checks `require(!s.initialized, "WXETA: already initialized")` but **never sets `s.initialized = true`**. The flag stays false forever, so any address can call `initialize` repeatedly through `WXetaDiamond` `0xf9670d8720b8b2150c380452328a53D243A3cbf2`, becoming `WXETAStorage.owner`, setting `authorized[caller]=true`, and overwriting `_maxSupply` (e.g. `type(uint256).max`). It then calls `mint(attacker, amount)` and can also `burn(anyHolder, amount)`.

## Addresses (verified)

| Contract | Address | Evidence |
|---|---|---|
| WXetaDiamond (ERC-20 proxy, EIP-2535 diamond) | `0xf9670d8720b8b2150c380452328a53D243A3cbf2` | Etherscan V2 verified; creator `0xfc6e576c8dfd2086944cc22314a5c6cc32368e35`, tx `0xdd6129...`, block 19425078; owner (Ownable facet) `0xccfe064d2f51e83b99c666c33091abdbe81344d8`; facets `[self, 0x3802a712...]` |
| WXETA facet | `0x3802a712d24eabcfd825fc4dd508abc01e75753e` | Verified source, runtime code size 3904 B, hash `0xb7478e25b3facbd92bde4dada4c500e6f138a3d6607c2b2eddae9ee40baea8ec`; `initialize(uint256)` selector `0xfe4b84df` mapped in diamond; missing `s.initialized = true` |
| WXETA/USDT official Uniswap V2 pair | `0x36f650ce22c00308c0de01915a7d86e8eb2acfcf` | token0 USDT, token1 WXETA; blog 2024-05-15 “New XANA Token and Migrated Liquidity Pools”; `getReserves() = (35432 USDT raw = 0.035432 USDT, 282845800487836574098610623557445 WXETA raw)` but actual WXETA balance `37286211329561673435415000` (37,286,211.32956167 WXETA) — reserves stale |
| XanaBridgeDiamond / facet (same official bridge; initialized, not the bug) | `0x86108e466a7d5c2a678815a47862881f9370b181` / `0x15b3681a63085950798923eb233715e468c9c222` | `initialize` sets `initialized=true` (`already initialized` on re-call); `deposit` burns caller WXETA and emits Deposit; `release` onlyAuthorized; last on-chain activity Dec 2024 |
| BSC WXetaDiamond (same facet code, patched selector) | `0x05c2dD9cf547C6cCCF91245346E6E1BC9926cae7` | same runtime hash, facet `0x7c83dc9221cfd48ac760710b7f1cd7b76ff6fcc2`; diamond facets map lacks `0xfe4b84df`; `initialize(uint256)` reverts “DiamondBase: no facet found”; totalSupply 991,509,760.4211457 WXETA |
| Reference fix / historical exploit | BSC exploit tx `0x614da880bd46e98131accd9a83917abf3d56dac94caf13ae98eeff504eea3704` block 42284162 (2024-09-15), DeFiHackLabs `src/test/2024-09/WXETA_exp.sol`, ~$110k loss |

## Bug detail

`WXETA` facet source (`work/xana/evidence/source_wxe_facet_eth.txt`):

```solidity
function initialize(uint256 max) public {
    WXETASTORAGE storage s = getWXETAStorage();
    require(!s.initialized, "WXETA: already initialized");
    s._maxSupply = max;
    s.owner = msg.sender;
    s.authorized[msg.sender] = true;
    s.name = "Wrapped Xeta";
    s.symbol = "WXETA";
    s.decimals = 18;
}
```

The struct `WXETASTORAGE` declares `bool initialized` after `owner`, but **no write to `s.initialized` exists**. `require(!s.initialized)` therefore always passes. Consequences:

1. **Arbitrary mint:** after `initialize(type(uint256).max)`, `s.authorized[msg.sender]=true`; `mint(receiver, amount)` only checks `authorized[msg.sender]` and `totalSupply + amount <= maxSupply`, so any amount up to `uint256 max` can be minted free.
2. **Authority takeover / replay:** each call resets `s.owner` and `s.maxSupply`; earlier authorized addresses are not cleared, so the authorization is permanently polluted and anyone can overwrite owner at any time.
3. **Arbitrary burn:** `burn(from, amount)` is `onlyAuthorized` and does not use allowance, so after re-init an attacker can burn any holder's WXETA (including the owner's 24.628B WXETA) — griefing/deflation vector.
4. **BSC comparison:** BSC WXetaDiamond `0x05c2...` uses the identical facet runtime code, but the BSC diamond does **not** map selector `0xfe4b84df`; `cast call ... initialize(uint256)` reverts “DiamondBase: no facet found for function signature”. BSC was patched after the 2024 exploit; Ethereum was not.

## Extraction path (proven on fork at block 26745097)

1. `WXetaDiamond(0xf9670d...).initialize(type(uint256).max)` from unprivileged `0xA11CE` — succeeds (`test_exploit_reinitialize_mint_and_drain_usdt`).
2. `authorized(0xA11CE)` returns true; `mint(0xA11CE, 1_000_000_000_000e18)` returns true; attacker WXETA balance = `1e30` wei.
3. `WXETA/USDT pair 0x36f650...` has stale reserves `(35432, 282845800487836574098610623557445)` while actual WXETA balance is `37286211329561673435415000`; attacker calls `pair.sync()` to set reserve1 to actual balance, transfers `1e30` WXETA to pair, then `pair.swap(amount0Out=35,430, amount1Out=0, to=attacker, data="")` (token0=USDT, token1=WXETA).
4. Attacker receives **35,430 raw USDT = 0.035432 USDT** (all but 2 raw of the pair's 35,432 raw USDT reserve).

### Before / after state at pinned block 26745097

| Field | Before | After |
|---|---:|---:|
| WXETA totalSupply | 24,678,961,927.661346107663821659 WXETA (`24678961927661346107663821659` wei) | `1000024678961927461076638216599` wei (PoC minted `1e30` wei) |
| WXETA maxSupply | `24678961927661346107663821659` | `type(uint256).max` |
| `WXETAStorage.owner` | deployer/untracked (diamond Ownable owner `0xccfe...`) | `0xA11CE` (attacker) |
| `authorized[0xA11CE]` | false | true |
| Pair reserves `(USDT, WXETA)` | `(35432, 282845800487836574098610623557445)` (stale) | synced then `(2, ~1e30 + 37.286M WXETA)` |
| Attacker USDT | 0 | 35,430 raw = 0.035432 USDT |
| Test gas | — | 383,975 gas (fork test) |

## Economics

- **Gross direct extraction:** max stablecoin side of official Uniswap V2 pair at pinned block = 35,432 raw USDT (0.035432 USDT); PoC captures 35,430 raw = **$0.035432**.
- **Gas:** pinned ETH gas price `197,555,527 wei` (0.197555527 gwei); test gas 383,975 → `7.585638e-5 ETH`; at CoinGecko ETH/USD **$1556.61** → **$0.11812**. Deployment of an attack contract adds more gas.
- **Net at pinned liquidity:** `$0.035432 - $0.11812 = -$0.08269` → **net negative now**; max direct on-chain profit is dust. BSC pair has only 0.076517 BUSD and initialize selector is removed.
- **Why this is still a live critical finding:** the code path is an **unbounded unprivileged mint** live on Ethereum; any return of liquidity (new WXETA pair, market maker, CEX deposit using the official WXETA contract) or any active bridge relayer/deposit redemption makes the same call arbitrary-profit. Owner `0xccfe...` holds 24,628,745,323.624535 WXETA (99.8% of supply) and can be burned by attacker; total WXETA supply/backing invariant is permanently broken. Historical BSC exploit of the same missing-flag bug on 2024-09-15 drained ~$110k; public DeFiHackLabs reproduction exists (`WXETA_exp.sol`).
- **Gate / trigger:** `gate = liquidity/timing`: current net negative due drained pools + dormant bridge (last bridge release/deposit Dec 2024; XANAChain discontinued 2026-04-08); trigger = any WXETA liquidity/CEX/bridge redemption above ~0.000076 ETH gas-equivalent, or WXETA.initialized flag fixed by facet removal.

## Risks / caveats

- `initialize` is permissionless and repeatable; any third party can front-run/reinitialize. The PoC executes initialize+mint+swap atomically in one fork test; an EOA sequence could be front-run on owner/maxSupply, but once anyone authorizes themselves, `authorized[attacker]` persists even if owner is overwritten (initialize does not clear mapping). Any caller can self-authorize.
- Official xana.net currently links ETH Uniswap pair with WXETA output and BSC PancakeSwap pair with WXETA output; CoinGecko lists legacy Anyswap XETA contracts (`0x967fb...` Ethereum, `0xbc737...` BSC) plus Avalanche XETA `0x31c9...`; the May 2024 XANA blog announced new XETA contracts `0xf9670d...` / `0x05c2...` (WXETA). Thus WXETA is official XANA-operated bridge infrastructure, not a random third-party token.
- Other Xana value clusters were checked: BridgeLock 663,246,694.71941514 XETA (admin Safe `0x7f149c...`, release/emergencyWithdraw onlyAdmin, max 100M/call; 2 releases 100.009M XETA total); Safe `0xBa4b...` 1,010,996,916 XETA (3/4); Safe `0x23D1...` 6,237,660 XETA; SHO contracts 17,336,580 XETA (Avalaunch whitelist/feeCollector); anyXETA wrapper 6,852,678.26 XETA backed; XetaVesting `0x214585...` holds 4,875,000,000 old XETA `0x248040...` with onlyOwner release; 30 other vestings owner-only; external Trader Joe/Uniswap v4 pools. No additional unprivileged path found.
- XANAChain (old chain) excluded as dead chain per policy: `explorer.xana.net`/`rpc.xana.net` DNS NXDOMAIN; `8888.snowtrace.io` HTTP 403; `xanachain.xana.net` HTTP 521; AvaCloud explorer generic page only; blog confirms discontinuation and migration/airdrop April 2026, TVL 0.

## Reproduction

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_66/work/xana/fuzz
forge test --match-contract WXetaExploitTest -vv
# log: ../evidence/forge_wxeta_exploit.log
```

Result: `3 passed; 0 failed; 0 skipped`. Tests:
- `test_exploit_reinitialize_mint_and_drain_usdt` — initialize → mint 1e30 WXETA → sync → transfer → swap; logs `WXETA minted: 1000000000000000000000000000000`, `USDT drained (6 decimals raw): 35430`.
- `test_pinned_state_and_uninitialized_gate` — pinned totalSupply/maxSupply, owner 0xccfe, attacker not authorized, stale reserves.
- `test_known_positive_control_unprotected_init` — local mock with same missing flag is taken over/minted by unprivileged caller.

Evidence files: `waves/wave_66/work/xana/evidence/{forge_wxeta_exploit.log,source_wxe_facet_eth.txt,WXETA_exp.sol,key_codehashes.json,vesting_state.json}`, `waves/wave_66/work/xana/fuzz/test/WXetaExploit.t.sol`, `addresses/xana.json`, `results/xana.json`.
