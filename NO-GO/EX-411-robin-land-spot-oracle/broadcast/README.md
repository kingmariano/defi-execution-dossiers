# EX-411 Robin / RobinLand — guarded audit-reproduction package (Robinhood Chain 4663)

**Verdict: NO-GO — `no_go`.** The spot-oracle manipulation is live and fork-reproducible, but the purported "profit" is a **non-cash list-price discount on illiquid ERC-721 plots**. Evidence: 24 `PlotBought` mints and 24 `Transfer` logs since deployment (blocks 58,682,722→149,578,176) with **0 non-mint transfers / 0 settled secondary sales**; no protocol buyback/redeem; Forest Seeds/ETH streams for existing plots **already ended** and owed to existing owners. Realizable profit now = **$0**. Even if you farm the new Forest stream funded by your own plot purchase, the maximum recoverable value is **$155.89 for 100% capture** (actual share ≈ $36.52 over 90 days with cheapest names costing ≈$99.86) versus acquisition cost **0.3613264798643478 ETH ≈ $567.94** (fresh pin). Min capital for the 20-plot attack is **$567.94 > $500** even with Uniswap v4 PoolManager flash accounting; gross 5 ETH = $7,859 without flash.

Everything is **dry-run by default**. Broadcast requires `--broadcast` **AND** `CONFIRM_BROADCAST=YES` **AND** `ACKNOWLEDGE_NEGATIVE_EV=YES` **AND** `PRIVATE_KEY` from env only. This path exists for auditability/reproduction; executing it loses money and locks you in illiquid NFTs.

## Live addresses / code hashes at pin 149,578,176 (2026-12-30T05:29:23Z)

| Role | Address | Runtime | Codehash |
|---|---|---|---|
| `RobinLand` (ERC-721 plots & sale) | `0xC492196998a04F716Fad2427cfCb58DD798f7385` | 15,995 B | `0x8229435f321e93306060018160dc71243f167a26e01d31794bf9748f866600f9` |
| `RobinForest` (Seeds/ETH streams) | `0x61011787860C7d06bBDb82F48261c2dcB28bb9EC` | 15,657 B | `0x1961a5104a0c2760de6b38c5b63dcd49f06f0cee85fd1c9c88367a3d3035ddac` |
| `ROBIN` (fixed 1B supply) | `0x627869916E7a9DB463679cAb838A614D8F09cad1` | 3,248 B | `0xa888deb78c106c13e02b64235089532348bfd6a2c732bd92662263a846034423` |
| Uniswap v4 `PoolManager` (holds all pools' ETH) | `0x8366a39CC670B4001A1121B8F6A443A643e40951` | 24,009 B | `0xbd3881180b547f5fe817545743cfb4343e96b1bc6640dcd70c106b0066e95626` |
| Uniswap v4 `StateView` | `0x0284Cb0bcbaa8B87A8AA409D0e41afA7a76355F2` | 3,748 B | `0xe2ba10a56ee1…` |
| ETH/USD Chainlink feed (8 dec) | `0x78F3556b67E17Df817D51Ef5a990cDaF09E8d3A9` | 9,571 B | `0xbd6f524cdc42…` |
| `PonsV2MemeHook` | `0xE5e702641Ea86F4ae6cC3cDaeD2B886f976Be044` | 15,167 B | `0xc21b1e6c1b45…` |
| ETH/ROBIN v4 poolId | `0xeacaf4b5c3744dd99cf3dcde50051e0b7f9b3d3489cdf1dab9c347949808f34d` | — | `currency0=ETH,currency1=ROBIN,fee=0,tickSpacing=200,hooks=0xE5e7…` |

Owner of Land/Forest: Safe `0xD0d82499Bfbbc5D92d31BDc46d31d1Fd3eA50a71`. `opensAt=1789014118` (open), `reservedCount=0`, `released=[150,60,30,10]`, `sold=[16,1,2,5]` (24 sold; **226 remaining purchase capacity**), prices `[6600,10200,20800,55000]` cents; `totalWeight=173,500` (Forest). Explorer: `https://robinhoodchain.blockscout.com/address/0xC492196998a04F716Fad2427cfCb58DD798f7385` · `…/0x61011787860C7d06bBDb82F48261c2dcB28bb9EC`.

## What the script does

- `simulate` (default, dry-run): forks at block 149,578,176, deploys `RobinLandBuyer`, buys 20 available plots with a 5 ETH spot-push in one Uniswap v4 `unlock`, unwinds remaining ROBIN, logs numbers:
  - `sim_net_eth_cost_wei: 361326479864347800` (0.3613264798643478 ETH ≈ $567.94)
  - `sim_plots_bought: 20`
  - `sim_quote_482_before: 202438717109954679094540097`, `sim_quote_482_after: 158843282425536627505949735` (ROBIN per $550)
  - **Not profit:** list-price discount = 4.059501411482669049 ETH oracle value ($6,390 list at $1,574.08) minus cost = 3.698174931618321249 ETH (~$5,821) in **unsellable plot list value**. Realizable exit = $0.
- `attack` (broadcast, NO-GO): requires explicit `ACKNOWLEDGE_NEGATIVE_EV=YES`, deploys `RobinLandBuyer` and calls `attack{value: 5 ether}(20)`. It acquires 20 plots for the contract; owner can later `sweepEth`/`rescuePlots` (both in contract) but there is no cash exit.

## Commands (copy-pasteable; env names only)

```bash
cd execution-campaign/reports/EX-411-robin-land-spot-oracle/broadcast
chmod +x run.sh submit.sh

# DRY-RUN (default; no key): fork simulation at pinned block 149578176
RPC_URL="https://robinhood.drpc.org" ./run.sh
# expected: sim_net_eth_cost_wei 361326479864347800, sim_plots_bought 20, NO-GO warning

# DO NOT BROADCAST: NO-GO / negative EV. For audit reproduction only:
# export RPC_URL="https://rpc.mainnet.chain.robinhood.com"
# export PRIVATE_KEY="<0x key with >=5.001 ETH plus bridge gas>"
# export CONFIRM_BROADCAST="YES"
# export ACKNOWLEDGE_NEGATIVE_EV="YES"
# OP=attack ./run.sh --broadcast
```

`submit.sh` sends `unsigned_txs.json` entries (`INDEX=0` deploy buyer; `INDEX=1` attack with 5 ETH — replace `<deployed buyer address>`; `INDEX=2` optional sweep ETH). It requires both confirmations and `PRIVATE_KEY`; dry-run is default.

## Bridges / gas funding (ETH treasury; live quotes in `../evidence/bridge_quotes.json`)

- **Ethereum → Robinhood Chain (ETH is gas token):** LI.FI → LayerSwap: 0.5 ETH → 0.49872958 ETH (fee 0.25% + LayerSwap, L1 gas ≈$0.09–0.11, ~11 s); 2 ETH → 1.99491972 ETH; 5 ETH → 4.98730003 ETH (~0.254% loss, source tx to LI.FI Diamond `0x1231DEB6f5749EF6cE6943a275A1D3E7486F4EaE`, destination LayerSwap contract `0xB477751B76CF82d00a686A1232f5fCD772414Af3` on chain 4663). Fallback: **canonical Arbitrum bridge** for Robinhood Chain — Delayed Inbox `0x1A07cc4BD17E0118BdB54D70990D2158AbAD7a2D` `depositEth(address)` selector `0x439370b1` (~10 min, L1 gas only; bridge `0xDf8755334ce7A73cCF6b581C02eA649AE3E864b3`, Outbox `0xf0ce991ea4A0d2400A4AB49b20ae333f6Dce3DE9`, L2 Gateway Router `0x1E324B9316138CA9a73F960213621AD1aaf01B89`; docs `https://docs.robinhood.com/chain/bridging`). Also documented: Relay, Across, Stargate OFT, Chainlink CCIP.
- **Robinhood Chain → Ethereum:** LI.FI → LayerSwap: 1 ETH → 0.99722834 ETH (0.277% incl. fee + gas, ~21 s); 4.6338 ETH → 4.62104624 ETH. Fallback: canonical withdrawal from L2 to L1 (~**7-day challenge** then claim via Outbox; needs Ethereum gas) or Relay/Across intents. For this NO-GO there is no profit to repatriate.

## Preflight / abort conditions (enforced by run.sh + script)

- Chain id must be 4663; no key-bearing RPC URLs.
- Code hashes of RobinLand, RobinForest and PoolManager must equal pin values above.
- ETH/USD feed must be positive and fresher than 36 h (fresh at pin: answer 157,408,493,120 = $1,574.0849312, updatedAt 1798608148, age 415 s).
- `quote(482)` must return `usdCents == 55000` and `robinAmount > 0`.
- Broadcast requires `OP=attack`, `CONFIRM_BROADCAST=YES`, `ACKNOWLEDGE_NEGATIVE_EV=YES`, and signer balance ≥ 5.001 ETH. There is no profitable abort/exit; `rescuePlots` only transfers illiquid NFTs.

## Private mempool / ordering

No documented Flashbots/MEV Blocker/bloXroute private relay exists for Robinhood Chain. It is an Arbitrum Orbit L2 with a single sequencer (block miner `0xa4b000000000000000000073657175656e636572` = ASCII "sequencer"); transactions are submitted directly to the sequencer RPC (`https://rpc.mainnet.chain.robinhood.com`, or your own/dedicated node via `PRIVATE_RPC_URL`). There is no public P2P mempool; still, the single atomic `unlock` tx is visible to the sequencer and can be censored/reordered. Mitigation if this were ever viable: single atomic transaction, direct/private RPC, randomized timing, minimal slippage. Not material today because execution has no cash exit.

## Rollback / exit plan

- No on-chain rollback. If you ignore the NO-GO and broadcast: you spend a net **0.3613264798643478 ETH** (≈$568) + gas (~$0.21 at 20.03 mgwei, 6.695M gas; L1 data fee small) to hold 20 illiquid ERC-721 plots. `sweepEth(owner)` returns the ~4.6387 ETH unwound portion from the buyer contract; the net cost is sunk.
- `rescuePlots(to)` transfers the 20 plots to your EOA (each transfer triggers Forest settlement; plots retain species/growth but yield 0 unless you register names at $5+/name and fund a new stream; total stream value << cost).
- Worst-case loss: ~$568 (20-plot attack) + gas ~$0.21; if you additionally register 20 5+ letter names ($99.86) and water/farm, loss grows to ~$668+. Stop/avoid.
