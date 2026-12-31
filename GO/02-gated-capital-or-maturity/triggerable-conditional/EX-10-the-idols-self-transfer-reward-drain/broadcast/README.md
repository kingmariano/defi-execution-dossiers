# EX-10 — The Idols self-transfer reward drain — guarded broadcast package

**Chain:** Ethereum mainnet only (chain id **1**). **State:** NOT_READY at pinned block 26682250 (allocatedStethRewards 0.00025 stETH < rewardPerGod 0.0461411 stETH). Becomes executable atomically when the next daily Lido stETH oracle report rebases IdolMain's stETH balance (expected ~2026-12-22T12:22Z; exact time UNVERIFIED).

## What the single transaction does

`src/IdolsExploit.sol` is deployed with `msg.value == live listing price` (token 521 default: **0.18 ETH**). Its constructor executes all steps **atomically under construction** (EXTCODESIZE == 0 bypasses `IdolMain.onlyAllowedContracts(_to)` even though `allowAllContracts == false`):

1. `IdolMain.updateRewardPerGod()` — allocates accrued Lido stETH yield (permissionless).
2. `IdolMarketplace(0x0dD5...).buyGod{value: price}(tokenId)` — buys the listed Idol; IdolMain pays seller's pending stETH from allocated pool; helper becomes sole owner of 1 Idol with snapshot = new `rewardPerGod`.
3. Loops `IdolMain.transferFrom(helper, helper, tokenId)` while `allocatedStethRewards >= rewardPerGod` (3 main claims for token 521 under last day's delta).
4. Uses claim proceeds to send a small direct stETH top-up to IdolMain (~0.0399 stETH), calls `updateRewardPerGod()` again, and does one extra self-transfer (captures residual pool).
5. Transfers all stETH to owner and returns the Idol to owner. Contract holds no funds/NFT afterwards.

The owner must be a plain EOA holding **0 Idols** at deployment (the constructor checks `owner.code.length == 0` and `balanceOf(owner) == 0`); the NFT is returned to the owner after execution.

## Addresses

| Role | Address |
|---|---|
| IdolMain | `0x439cac149B935AE1D726569800972E1669d17094` (codehash `0x50e83ed5daa99f894289865080daed9b0361e1f994eb2916f017dbe036180b65` at block 26682250) |
| stETH | `0xae7ab96520DE3A18E5e111B5EaAb095312D7fE84` |
| Old IdolMarketplace (used, seller approved) | `0x0dD5A35fe4cd65FE7928c7b923902b43d6ea29E7` |
| New IdolMarketplace | `0x4CE4f4c4891876fFc0670BD9a25FCc4597db3bBF` |
| Default listed Idol | tokenId **521**, seller `0x05FC9D69A1c7076C7D6089D640B81134FD32204D`, price `180000000000000000` wei (0.18 ETH), seller balance 1, pending 0.0236844 stETH at pin |
| Curve stETH/ETH exit | pool `0xDC24316b9AE028F1497c275EB9192a3Ea0f67022` |
| WETH (if unwrapping) | `0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2` |

## Environment variables (names only; never commit/echo keys)

- `RPC_URL` — Ethereum mainnet RPC. For protected submission use a private RPC: **`REDACTED`** (Flashbots Protect) or **`https://rpc.mevblocker.io`** (MEV Blocker). Do **not** use a public mempool: daily bots already backrun the Lido report.
- `PRIVATE_KEY` — owner EOA private key, consumed by the Foundry script via `vm.envUint("PRIVATE_KEY")`; never passed on the command line or stored in a file.
- `CONFIRM=YES` — mandatory broadcast confirmation gate.
- Optional: `TOKEN_ID` (default `521`), `MARKET` (default old marketplace), `SIM_DELTA_WEI` for dry-run.

## Commands

```bash
cd execution-campaign/reports/EX-10-the-idols-self-transfer-reward-drain/broadcast

# 1) Dry-run (default): preflight + local fork simulation. No broadcast, no key needed.
RPC_URL="${RPC_URL}" ./run.sh dry-run

# 2) Watch until next Lido oracle report makes the state READY (no broadcast; Ctrl-C to stop)
RPC_URL="${RPC_URL}" ./run.sh watch

# 3) Broadcast (only after READY; guarded by CONFIRM=YES; private RPC recommended)
export CONFIRM=YES
export RPC_URL="REDACTED"     # or https://rpc.mevblocker.io / own node
export PRIVATE_KEY="${PRIVATE_KEY}"           # already exported in your shell; never echo
./run.sh submit
# equivalent wrapper: ./submit.sh
```

`forge script script/IdolsExploit.s.sol` reads `PRIVATE_KEY`, re-checks the live listing, `allocatedStethRewards`, `rewardPerGod`, seller pending and abort conditions, then signs and broadcasts via `vm.startBroadcast(pk)`.

## Expected output (dry-run / simulated next report at pin)

Preflight now:
```
preflight token=521 listed=True priceWei=180000000000000000 sellerMatchesOwner=True sellerApprovedOld=True
state rpg=46141132898289885 alloc=250000000000003 stethBal=2705366603660779708108 principal=2705366353660779708103 unallocated=2
NOT_READY (wait for next Lido stETH oracle report; expected daily ~12:22 UTC)
```
Local fork simulation with next-report delta 0.170378036155484750 stETH:
```
sim_delta: 170378036155484750
listed_price_wei: 180000000000000000
attacker_steth_gain: 146835623080343715   # 0.1468356 stETH (~$217.55 at $1481.57/stETH)
attacker_idols: 1
```
Broadcast success (after READY) produces one tx hash at Etherscan; helper constructor gas ≈1,011,720; expected stETH gain ≈0.1468 stETH before NFT resale, gas ≈$2.26 at 1.5 gwei, conservative net after NFT round-trip liquidation ≈$167.7.

## Abort conditions (preflight/script reverts before spending gas)

- `chain id != 1`; IdolMain codehash changed.
- Listing price 0 / seller no longer owner / `onlySellTo` reserves for another address / old-marketplace seller approval absent.
- `owner` is a contract or already holds any Idol.
- No positive unallocated stETH (oracle report not yet landed).
- `alloc1 <= sellerPending1 + rewardPerGod1` (not enough allocated after paying seller for even one self-claim).
- Simulation/forge script `--broadcast` fails simulation; tx reverts atomically and no NFT/funds move.

## Private mempool / MEV route (Ethereum mainnet)

- Primary: set `RPC_URL=REDACTED` (Flashbots Protect) or `https://rpc.mevblocker.io` and run `./run.sh submit`; raw tx is sent privately to builders, not public mempool.
- For backrun-bundle submission, build/sign the raw transaction locally (e.g. with `cast mktx`/`cast wallet sign` reading env, never putting `${PRIVATE_KEY}` in shell history/command line) and submit a Flashbots relay `eth_sendBundle` JSON-RPC call to `https://relay.flashbots.net` for the target block right after the Lido oracle report tx. Existing daily bots submit in the report block (e.g. report tx index 177 → exploit index 178 at block 26678725); competitive priority fee/builder tip is required and its exact winning level is UNVERIFIED.
- Never submit this tx to the public mempool.

## Explorer / exit / bridge

- Explorer: IdolMain `https://etherscan.io/address/0x439cac149B935AE1D726569800972E1669d17094`; old marketplace `https://etherscan.io/address/0x0dD5A35fe4cd65FE7928c7b923902b43d6ea29E7`; new tx/token on `https://etherscan.io/`.
- No bridge needed: Ethereum mainnet is the treasury chain; proceeds are stETH.
- Exit stETH → ETH: Curve stETH/ETH pool `0xDC24316b9AE028F1497c275EB9192a3Ea0f67022` `exchange(1,0,amount,min_dy)` (get_dy(1,0,0.2 stETH)=0.1997647 ETH at pin, ~0.12% impact/fee); alternatives Uniswap V3 stETH/WETH or hold stETH. Gas token is native ETH.
- Idol resale: list on new/old IdolMarketplace at a realistic floor (~0.16–0.18 ETH; 7.5% royalty); liquidity thin (245 live listings, 0 buyable now, 116 buyable after update).

## Rollback / failure plan

- The exploit is one atomic constructor transaction: any revert rolls back update, purchase, claims, top-up and NFT transfer; only gas is lost.
- If the report lands but the transaction loses the race to another bot, `allocatedStethRewards` drops below `rewardPerGod`; preflight aborts, do not broadcast. Wait for the next daily oracle report (~24h later).
- The Idol is returned to the owner in the same atomic tx; no stuck NFT.
