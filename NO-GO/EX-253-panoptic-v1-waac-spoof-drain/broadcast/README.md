# EX-253 broadcast package — Panoptic V1 WAAC spoof drain (Ethereum mainnet, chain id 1)

**Verdict:** **NO-GO** — category `no_go`. The deployed-code exploit is **real and fork-reproducible** at
block `26739804`, but the all-in economics are **far below the $5 floor**:
expected net now ≈ **$0.03** via Aave V3 WETH acquisition flash (or ≈ **-$0.00** via buy→exploit→sell),
and the maximum realizable net for a pre-existing 12-WAAC holder is ≈ **$0.42**.
Total tracked `s_poolAssets` across all 167 Ethereum V1 pools is only **$0.8196** at pin,
of which WAAC is **$0.6989** (2 WAAC); the rest is dust.

**Pinned state:** Ethereum block `26739804` (hash `0x9eb096dbe8488df1e011534ff4061478e732edeec35fc4127d453841de467aa2`,
timestamp `2026-12-30T01:20:59Z`, baseFee `50,746,152` wei). At the pin:
- `PanopticPool 0x0000000000007ee9...` implemented by `0x0000000000001B1A...` (codehash unchanged);
- CT0 `0x49d49dfa...` asset WAAC (0 decimals), `getPoolData().poolAssets = 2`, `totalAssets = 2`;
- PanopticPool actual WAAC balance = **4 WAAC** (2 tracked + 2 untracked, untracked unreachable);
- Uniswap V3 WAAC/WETH pool `0xebA623...` fee 10000 (1%), WAAC balance `472,449`, slot0 price ≈ `0.00022497 WETH/WAAC`.

## Why this package is NO-GO

- Exploit path: anyone can deposit 12 WAAC, mint a 3-leg short T1, then call the 4-arg
  `CollateralTracker.withdraw(14, attacker, attacker, spoofed130)`; the order-independent XOR
  fingerprint plus leg count accepts a spoofed 130-tokenId list, so the pool's 2 tracked WAAC can be
  withdrawn on top of the attacker's 12 deposited WAAC. Fork test passes at fresh block 26739804:
  `withdrawn_waac=14`, `waac_after=14`, pool WAAC 4→2, profit **+2 WAAC**.
- **Economics (live at pin, ETH $1539.58):** 2 WAAC = **$0.6989 gross** at spot.
  - Buy 12 WAAC → exploit → sell 14 WAAC cycle: buy costs `0.0027270369 WETH`, sell returns
    `0.0029247352 WETH`, gross **+0.0001976963 WETH = +$0.3044**; measured gas 3,917,958 at basefee
    50.746 gwei = $0.3061 → net **-$0.0017**.
  - Aave V3 acquisition-only WETH flash (5 bps, live WETH liquidity `405,861.73 aWETH`): borrow
    `0.0028 WETH`, buy 12 WAAC, exploit, sell 14 WAAC, repay `0.0028014 WETH`; net WETH profit
    `0.0001962963 WETH = $0.3022` before gas; measured gas 3,478,258 = $0.2717 → net **+$0.0305**.
  - Direct WAAC flash from the sole Uniswap V3 WAAC/WETH pool (`0xebA6...`, 12 WAAC, 1 WAAC fee)
    **reverts `LOK`** in the callback because `mintOptions` touches the same Uniswap pool while the
    flash lock is active (fork-proven; see `../evidence/fork_fresh_flashloan.log`). WAAC balances in
    Aave Pool, Balancer Vault, Morpho Blue and the WETH/USDC 0.05% pool are all **0** at pin.
    Therefore direct WAAC flash is impossible; acquisition-only WETH flash is feasible but net ~$0.03.
  - Pre-existing 12-WAAC holder incremental cash: selling 14 vs 12 WAAC returns
    `0.0029244506 - 0.0024745552 = 0.0004498954 WETH = $0.6927`; exploit gas 3,547,994 = $0.2772
    → max net ≈ **$0.4155**. Still <$5.
- Other 166 Ethereum pools have only dust `s_poolAssets`; total across all pools $0.8196 gross,
  gas exceeds every remaining pool's value. Untracked surplus on the main pool `0x305b...` is
  protected by the checked subtraction (`panic 0x11`, negative control reproduced).

## Files

- `src/PanopticWAACExploit.s.sol` — guarded Foundry broadcast script. Reads `PRIVATE_KEY`, `RPC_URL`,
  `CONFIRM_NO_GO_OVERRIDE`, optional `BUY_WAAC`, `WRAP_ETH`, `UNWRAP_ETH` from env only.
  Preflight verifies chain id, CT0/CT1 assets, Uniswap pool, `s_poolAssets == 2`, pool WAAC >= 4,
  exit liquidity, sender open legs == 0 and funding. Default requires `CONFIRM_NO_GO_OVERRIDE=YES`
  and aborts if state changed.
- `test/PanopticFork.t.sol` — fork verification (buy 12 WAAC, exploit, withdraw 14, sell 14) at
  pinned block; used by `run.sh --dry-run`.
- `run.sh` — default `--dry-run` preflight + fork test; `--broadcast` requires `PRIVATE_KEY`,
  `CONFIRM_BROADCAST=YES`, `CONFIRM_NO_GO_OVERRIDE=YES` + interactive `BROADCAST`, submits via
  `PRIVATE_RPC_URL` (default Flashbots Protect).
- `submit.sh` — private-mempool wrapper (Flashbots Protect default).
- `unsigned_tx.json` — unsigned example calldata sequence with placeholder EOA `0x...a11c`; no keys.
- `../evidence/` — raw live reads, all-pool scan, fork logs, valuation and negative controls.

## Addresses (Ethereum mainnet, chain id 1)

| Role | Address |
|---|---|
| PanopticPool (WAAC/WETH clone) | `0x0000000000007ee9f95090e9Dc21E3D61B6997b2` |
| PanopticPool implementation | `0x0000000000001B1A7fe31692d107cAA42fb06862` |
| CollateralTracker impl | `0x000000000001931ac40ff8b16F08E47D2A7CD650` |
| CT0 (WAAC, 0 decimals) | `0x49d49dfaE00984a54B02f2EC54C83866bF3DB55C` |
| CT1 (WETH, 18 decimals) | `0xdFdecC4948F19a3062Ef260d76F9EfE3d21aa7E4` |
| WAAC | `0x30aE41D5f9988D359c733232C6c693c0e645C77E` |
| WETH | `0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2` |
| Uniswap V3 WAAC/WETH 1% pool | `0xebA623e4F5c7735427a9EF491ecEE082DD4bF6CE` |
| Uniswap V3 SwapRouter | `0xE592427A0AEce92De3Edee1F18E0157C05861564` |
| Aave V3 Pool (WETH flash) | `0x87870Bca3F3fD6335C3F4ce8392D69350B4fA4E2` |

Explorer links: https://etherscan.io/address/0x0000000000007ee9f95090e9Dc21E3D61B6997b2 ,
https://etherscan.io/address/0x30aE41D5f9988D359c733232C6c693c0e645C77E ,
https://etherscan.io/address/0xebA623e4F5c7735427a9EF491ecEE082DD4bF6CE

## Env variables (names only; never write values into files)

| Name | Required | Purpose |
|---|---|---|
| `RPC_URL` | yes | Ethereum mainnet read RPC (archive for pinned dry-run) |
| `PRIVATE_KEY` | broadcast only | Sender key; read from env by script (`vm.envUint`) |
| `CONFIRM_BROADCAST` | broadcast only | Must equal `YES` |
| `CONFIRM_NO_GO_OVERRIDE` | broadcast only | Must equal `YES` (script also enforces) |
| `PRIVATE_RPC_URL` | recommended | Private route; default `REDACTED` |
| `BUY_WAAC` | optional | `1` (default) wrap ETH & buy 12 WAAC; `0` requires >=12 WAAC |
| `WRAP_ETH` | optional | ETH wrapped when buying, default `0.003 ether` |
| `UNWRAP_ETH` | optional | `1` (default) unwrap final WETH to ETH |
| `PIN_BLOCK` | optional | Fork pin for dry-run, default `26739804`; set `live` to omit |

## Exact commands

```bash
cd execution-campaign/reports/EX-253-panoptic-v1-waac-spoof-drain/broadcast
export RPC_URL="<Ethereum archive/standard RPC>"

# Dry-run (default; read-only preflight + fork reproduction; no broadcast)
./run.sh --dry-run
# expected: chain_id=1, impl codehashes OK, CT0.s_poolAssets=2, pool_waac_balance=4,
# fork test PASS with withdraw 14 / profit 2 WAAC; final lines say DRY-RUN COMPLETE / NO-GO.

# NO-GO: do NOT broadcast unless reproducing deliberately.
export PRIVATE_KEY="<your EOA key, env only>"
CONFIRM_BROADCAST=YES CONFIRM_NO_GO_OVERRIDE=YES ./run.sh --broadcast
```

## Preflight / abort conditions

- chain id == 1; PanopticPool impl codehash == `0x21a294...ab1078`; CollateralTracker impl codehash
  == `0xfbbb75...cb4550`.
- `CT0.asset() == WAAC`, `CT1.asset() == WETH`, `pool.univ3pool() == 0xebA6...`, `s_poolAssets == 2`,
  pool WAAC balance >= 4, Uniswap pool WAAC >= 400,000, sender `numberOfLegs == 0`.
- Script abort if `CONFIRM_NO_GO_OVERRIDE != YES`; if sender lacks ETH/WAAC; if `withdraw` yields
  `a0 <= 12` (no tracked surplus left); if state/contract changed.
- Script aborts if calling `mintOptions` fails or withdrawal list validation fails; note normal
  3-arg `withdraw` reverts when legs are open.

## Private mempool / ordering

- **Primary route:** Flashbots Protect `REDACTED` (default in `run.sh --broadcast`
  via `PRIVATE_RPC_URL`), fallback MEV Blocker `https://rpc.mevblocker.io/fullprivacy`,
  bloXroute Protect `https://eth-protect.rpc.blxrbdn.com`. Submit with `./submit.sh` or
  `forge script src/PanopticWAACExploit.s.sol:PanopticWAACExploit --rpc-url "$PRIVATE_RPC_URL" --broadcast -vvvv`.
- **Front-running/copycat:** the sequence spans several txs (buy, deposit, mint, spoofed withdraw,
  sell). A public-mempool searcher can see the `mintOptions`/`withdraw` and copy the spoofed list
  to drain the same 2 WAAC first. But the total prize is $0.70 gross / ~$0.03 net, so economic
  incentive is negligible; still use private routing or bundle atomically if reproduced.
- **Atomicity:** direct EOA sequence is not atomic; if a later step fails after depositing, the
  sender's 12 WAAC are held as CT0 shares/open position. Rollback requires closing/burning position
  or holding shares; see rollback below.

## Funding / repatriation (ETH treasury)

- Target chain is Ethereum mainnet, the treasury chain: **no bridge required**. Gas token is ETH.
- Token acquisition: Uniswap V3 WAAC/WETH 1% pool `0xebA6...`; live quote for 12 WAAC output
  `0.0027270369 WETH`; live exit quote for 14 WAAC `0.0029244506 WETH` (pool depth 471,952 WAAC /
  74.39 WETH). All on mainnet; no L1 data fee (L1).
- Repatriation: WETH unwraps 1:1 to ETH in tx; no bridge/CEX needed. Net repatriated value at pin
  ≈ $0.30 gross before gas, ≈ $0.03 net (Aave flash route).

## Rollback / exit plan

- If `CT0.deposit` lands but `mintOptions` fails: shares are in CT0 with no open legs; `CT0.withdraw`
  (3-arg) or redeem at `convertToAssets` returns deposited 12 WAAC minus share rounding.
- If `mintOptions` lands and spoofed `withdraw` fails: the sender has open short legs and CT0 shares;
  `burnOptions`/close position with valid `[T1]` list is required before withdrawing; principal ~12
  WAAC (~$4.20) is at risk vs gas (~$0.28). Worst-case loss = 12 WAAC if position cannot be closed
  profitably + gas.
- If sell swap fails after withdraw: hold 14 WAAC (worth ~$4.52 at spot, can sell later/private).
- No funds are locked long-term; expiry/maturity = none (0 days).
