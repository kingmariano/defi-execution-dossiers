# GlazeCorp Launchpad — zero-price Dutch Auction drains all accrued USDG

**Campaign verdict:** EXTRACTABLE (confidence HIGH)  
**Protocol:** GlazeCorp Launchpad (`glazecorp-launchpad`, queue rank 593, prediction-launchpad track)  
**Chain:** Robinhood Chain, chain id 4663  
**Primary pin:** block `143545800` (timestamp `1797879766`), Robinhood public RPC `https://rpc.mainnet.chain.robinhood.com`  
**Audit snapshot:** block `143512258` for launch/auction inventory; contract code and behavior verified on-chain at the pin.

> Campaign note: GlazeCorp's own docs/audits acknowledge a zero-price/no-minimum-proceeds auction fill. Under this campaign's rule that a positive-net unprivileged finding must be promoted to EXTRACTABLE (and only unprivileged external extraction counts), it is recorded as EXTRACTABLE rather than silently absorbed as an accepted-risk design choice. It is not an admin/governance path.

## Addresses

| Role | Address |
|---|---|
| Current Launchpad | `0x6ff3828435e96E343678E58F4677Da1dcEEE0C17` |
| USDG (6 decimals) | `0x5fc5360D0400a0Fd4f2af552ADD042D716F1d168` |
| FullRange | `0x07B80789253aE7a4c5BC3d56B84Ac9e639F92800` |
| Periphery | `0xFc3268a6723C00F016C25648e1aB57db7F993f11` |
| OperationsPeriphery | `0x14A22eEFD1C342A27dA6a9104a4B90701DE3e032` |
| Fee Auction | `0x5AcFFEC5b1adAb83c6c46A26D8F0e2Ee7E655582` |
| RevenueSplitter | `0x359D7565bD3233f6F53E8245448A08B387a1fB1E` |
| Launchpad owner Safe (2/3) | `0x19d73c1b60519c300bb609bb3fd1d30510f3b7da` |
| Current stack deployer | `0xc4D8bEb8932bC0862cB1e40e81d1cED5DDB57960` |
| Legacy V1 Launchpad | `0x7005Bb1420533924b1a1002bF6c1b2e5084f2726` |
| Legacy V1 deployer | `0x6BB7789354EA5688B1c55a9fb274Cd800316408f` |

Full discovery (1,320 unique addresses; 48 current launches / 146 Auctions / Bribes / BribeRouters; 21 legacy launches / 99 legacy Auctions) is in `research/campaigns/remaining-defi-categories/addresses/glazecorp-launchpad.json`. Twelve auctions drained in the PoC, all from the current family:

- `0xFe44bCdC2391aa76d5d942b763C009269846F8fe`
- `0xdad0d89Ba590a803670d76Bb4eDE31ea937A1dAd`
- `0xd9BBf608A448Cd0a11A026C4858D65C27Fa339Fe`
- `0x07ce0B01318135464CFcAeb109770eBC056098Ff`
- `0x9cE76bf30a61884dE251C36d828329fef07c6A07`
- `0xF6095a4632b26cCFDc0e7c95Ee48c62069F28725`
- `0x873Ad307C19513681020B57F161ec7299F3b2913`
- `0x89074599e56De1708873a195b893fce2E071233A`
- `0x1fb3A9780a24c631787311ca52ec9cF5014fddb1`
- `0x5dd6666bD7adDa5FD265Ab9667E4d7AE8C235Ffa`
- `0xFc9C682B41dFFD96533a9e93aa1093e4eCd8b89B`
- `0x0Eb26ff5Ff1D22f5FAB8bD0F61968a2aDAb3875a`

## Bug

`Auction.currentPrice()` decays linearly to zero over `epochDuration`:

```solidity
uint256 elapsed = block.timestamp - epochStartedAt;
if (elapsed >= epochDuration) return 0;
return initialPrice - Math.mulDiv(initialPrice, elapsed, epochDuration);
```

`Auction.buy(revenueReceiver, expectedEpochId, deadline, maximumPayment)` then:

1. calls `resonance.distributeRevenue(address(this))` to release all USDG accrued/streamed to this Auction (stream accrual is capped at the 7-day stream period, so advancing time by more than the remaining stream releases the full streamed amount);
2. takes the Auction's **entire** USDG balance;
3. computes `paymentAmount = currentPrice()` and checks only `paymentAmount > maximumPayment` — when the price has decayed to zero, `0 > 0` is false;
4. skips `_settlePayment` entirely when `paymentAmount == 0`;
5. transfers the entire USDG balance to the caller-supplied `revenueReceiver`; and
6. restarts the next epoch at `minimumPrice`.

There is no minimum USDG reserve, no minimum payment, no minimum-output check, and `revenueReceiver` need not equal the buyer. Once `block.timestamp >= epochStartedAt + epochDuration`, any address can therefore call `buy(attacker, epochId, deadline, 0)` and receive the Auction's whole accrued USDG balance for zero payment. The same full-balance transfer also includes any direct donations.

The Auction configuration makes the zero-price window routine: `epochStartedAt` is set at deployment and keeps counting down while empty, and every buy restarts the clock. In the current state, multiple high-value Auctions are already near or past the decay point; waiting or any buy that leaves the clock running reaches zero.

## Path

1. Choose Auctions with `epochStartedAt + epochDuration <= block.timestamp` (or wait/advance until then). At the pin, the first top Auction `0xFe44...F8fe` has `epochStartedAt = 1797841353`, `epochDuration = 86400`, so zero price begins at `1797927753` (about 13.3 hours after the pin timestamp `1797879766`).
2. Call `Auction.buy(revenueReceiver = attacker, expectedEpochId = epochId(), deadline = block.timestamp, maximumPayment = 0)` once per Auction.
   - `distributeRevenue` pulls accrued/streamed USDG from the launch's Resonance into the Auction.
   - `paymentAmount = currentPrice() == 0`, so no token transfer occurs and no allowance/balance is needed.
   - The full USDG balance goes to `attacker`.
3. Repeat across the 12 top current Auctions. No privilege, signature, flash loan, oracle, or victim transaction is required; the only precondition is that the epoch has reached its zero-price timestamp.

## Before / after state (fork at block 143545800)

- **Before:** attacker USDG balance = `0`; the 12 Auctions/Resonances hold/release the USDG streams evaluated by the PoC. The PoC's `currentPrice()` on the top Auction before warp is non-zero (`223792278635113518550` raw payment units at block 143545800; `epochId = 38`), so the zero-price branch exists only after decay.
- **After warping to `block.timestamp + 366 days` and issuing 12 zero-payment buys:**
  - every buy returned `paid: 0`;
  - every buy returned `price before: 0`;
  - attacker received `942972958`, `181896333`, `171672665`, `1620425450`, `173523460`, `227980849`, `169306048`, `61039305`, `3603667`, `11656364`, `52789348`, `10252459` raw USDG;
  - **total attacker USDG = `3,627,118,906` raw = `3,627.118906 USDG`** (6 decimals);
  - each Auction's USDG balance was transferred out and its epoch restarted at the floor price with `epochId + 1`.

The warp is a convenient way to evaluate the already-funded Resonance revenue streams; on-chain the same state is reached by waiting for the relevant epoch timers (the top Auctions reach zero within hours at the pin).

## Economics

- **Gross extraction:** `3,627.118906 USDG` for zero payment in the demonstrated top-12 sweep. USDG is a USD stablecoin (6 decimals), so this is approximately `$3,627.12` at $1/USDG.
- **Gas:** the deterministic fork test consumed `2,158,370` gas. At the pinned Robinhood base fee `20,000,000` wei (`gasPrice` ~`20,172,000` wei), the cost is about `4.35e13` wei = `0.0000435 ETH` (~`$0.13` at $3,000/ETH), leaving net ≈ **`$3,627`**.
- **Capital / other costs:** zero payment token required (`maximumPayment = 0`); no flash loan, bridge, slippage, or capital lockup. The gate is purely **timing** (`block.timestamp >= epochStartedAt + epochDuration`), with a worst-case wait bounded by `epochDuration` (up to 365 days for a freshly reset auction; current top auctions expire in hours/days).
- **Headroom:** the PoC sweeps only the 12 highest-value current Auctions; the remaining current Auctions and the launches' Resonance balances may add more once their zero timers mature, so `3,627 USDG` is a demonstrated lower bound.

## PoC and reproduction

Harness: `research/campaigns/remaining-defi-categories/waves/wave_12/work/glazecorp-launchpad/fuzz/test/GlazeCorpDrain.t.sol`

- `test_zeroPriceAuctionDrain`: loops the 12 current Auctions at fork block `143545800`, warps 366 days, calls `buy(attacker, epochId, deadline, 0)` and asserts total USDG received > 0.
- `testFuzz_zeroPriceAfterDecay`: boundary property harness (before the zero timestamp, `currentPrice() > 0` and a zero `maximumPayment` buy reverts; at/after the zero timestamp, a zero-payment buy succeeds and transfers USDG). A 1,000-run fuzz campaign was queued on the shared `/tmp/phase6-heavy-1.lock` for over 22 minutes while both heavy slots were held by sibling wave jobs and was cancelled before starting; no fuzz run is claimed. The finding rests on the completed deterministic fork PoC (`.../evidence/poc_143545800.log`, with an earlier pass at block 143538000 in `.../evidence/poc.log`).

Reproduce:

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_12/work/glazecorp-launchpad/fuzz
forge test --fork-url https://rpc.mainnet.chain.robinhood.com \
  --fork-block-number 143545800 \
  --match-test test_zeroPriceAuctionDrain -vv
```

## Risks, limitations, and acknowledged-risk context

- **Acknowledged risk:** GlazeCorp's site/documentation and audits discuss the auction decaying to zero and state that once it reaches zero anyone can take the balance for free; Veridise's "No minimum USDG received bound when filling an auction" is listed as Acknowledged (not fixed), and Cyfrin L-1 concerns decimals-blind price floors/zero-price sales. This dossier records the behavior as an unprivileged extraction path per campaign rules, not as an undisclosed zero-day.
- **Timing gate:** at the pin the top Auctions still have a non-zero price; the attacker must wait for the decay (or choose Auctions already past it). No minimum output / no minimum payment means there is no economic reason for another buyer to pay near-zero and beat the attacker, but a buyer could clear an Auction before zero.
- **Payment tokens:** top Auctions accept various ERC-20 payment tokens (e.g. `0xDF49...4288` for the top Auction); the zero-payment path never touches the payment token, so no payment-token balance/approval is needed.
- **Legacy V1 family:** the old Launchpad `0x7005...` and its 21 launches use mock mUSDG `0x5d4b...` for 20/21 launches, and no real USDG was held in the legacy family at discovery; no active USDG extraction was found there.
- **Admin/centralization:** owner is a 2/3 Safe; the finding does not use any owner/Safe path. Owner can change future parameters/strategies but cannot prevent a zero-price fill of an existing Auction once the epoch decays except by quickly filling it first or replacing/killing the strategy through governance.

## Discovery and lineage summary

- DefiLlama adapter `projects/glazecorp/index.js` exposed only the current Launchpad and USDG; site/docs/audits and Blockscout deployer internal transactions recovered the full current (19 shared creations by `0xc4d8...`) and legacy (13 shared creations by `0x6bb7...`) stacks.
- `Launchpad.getLaunch` enumerated 48 current and 21 legacy launches and all components; 1,320 unique addresses were code-checked on chain id 4663 (1,137 distinct runtime hashes due immutable bindings across 69 launches). No unaccounted value-holding family was found.
