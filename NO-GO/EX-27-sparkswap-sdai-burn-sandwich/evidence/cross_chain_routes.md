# EX-27 — ETH treasury ⇄ PulseChain routing (checked 2026-12-22)

No private keys, mnemonics or key-bearing RPC URLs are stored here. Public endpoints used:
`https://rpc.pulsechain.com`, `https://ethereum-rpc.publicnode.com` (read-only).

## ETH → PulseChain (funding + gas token)

- **Canonical route — Official PulseChain Bridge (OmniBridge + AMB, 5-of-8 validators):**
  - Ethereum token mediator (proxy): `0x1715a3E4A142d8b698131108995174F37aEBA10D` (live code present at Ethereum pin)
  - Ethereum PLS mediator (proxy): `0xe20E337DB2a00b1C37139c873B92a0AAd3F468bF`
  - PulseChain token mediator (proxy): `0x4fD0aaa7506f3d9cB8274bdB946Ec42A1b8751Ef`
  - PulseChain PLS mediator (proxy): `0x0e18d0d556b652794EF12Bf68B2dC857EF5f3996`
  - Assets: DAI (ETH `0x6B175474E89094C44Da98b954EedeAC495271d0F` → PulseChain DAI `0xefD766cCb38EaF1dfd701853BFCe31359239F305`), USDC (ETH USDC → PulseChain USDC), or ETH/WPLS via the PLS mediator (WPLS arrives as native PLS with "Receive PLS" default; otherwise as WPLS requiring PLS to unwrap).
  - Fee: **0% inbound** (published measurement 2026-10-17/19; see UNVERIFIED note below), Ethereum gas only.
  - Minimum: **0.018 token per crossing**; on-chain `minPerTx(address(0))` on the PulseChain mediator at pin returned `18000000000000000` (0.018 ETH). WPLS route minimum 50,000 WPLS (≈$0.24 at pin).
  - Time: 65 Ethereum blocks (~13 min) + validator confirmations/signatures; public 7-day measurement 13.7–18.9 min typical; long-tail delays during PulseChain gas spikes (up to ~8–9 h observed 2026-10-14).
  - Failure modes: validator/admin upgrade/key risk (OmniBridge proxies are upgradeable; 5-of-8 validators, mutable fees/limits), delayed relay during gas spike, wrong-chain/copycat bridge domains.
- **Gas token (PLS) acquisition:**
  - Bridge ≥0.018 ETH through the PLS mediator (min 0.018 ETH ≈ $26.70 at ETH $1,483.94) and receive native PLS; or
  - bridge DAI/USDC (min 0.018) then swap a small amount DAI/USDC → WPLS → unwrap to PLS on PulseX; or bridge ≥50,000 WPLS via the WPLS route.
  - At pinned gas price `701397285312496` wei/gas (≈0.000701 PLS/gas), the fork-measured 730,751 gas for the 3-call sandwich costs ~512.5 PLS ≈ **$0.0025** (PLA spot ~$4.77e-6). Gas is not the blocker.
- **Fallback:** LiFi (`https://li.quest/v1/chains`) and Relay (`https://api.relay.link/chains`) did **not** list PulseChain (369) when checked 2026-12-22; the official OmniBridge is the only verified route in this package. CEX/off-ramp fallback was not verified (UNVERIFIED).

## PulseChain → ETH (profit repatriation)

- Profit asset is SPARK. Route: SPARK → WPLS on SparkSwap pair `0x33208439e1B28B1d6fCfbB6334e9950027Ee3B52` (0.5% pair fee) → WPLS → DAI on PulseX V2 pair `0xE56043671df55dE5CDf8459710433C10324DE0aE` (`token0=WPLS`, `token1=DAI`, pin reserves 64,684,707,213.68 WPLS / 308,721.79 DAI; 0.25% fee assumed — UNVERIFIED), or WPLS → USDC on the deep PulseX WPLS/USDC pair.
- Send DAI (or USDC) to PulseChain token mediator `0x4fD0aaa7506f3d9cB8274bdB946Ec42A1b8751Ef`; bridge burns and returns to Ethereum token mediator; **0.30% outbound fee** (published measurement; UNVERIFIED live call), 65 PulseChain blocks (~11 min) + signatures (12–16 min typical), then a **separate Ethereum claim transaction** paying ETH gas is required. Minimum 0.018 DAI/USDC (or 50,000 WPLS), daily/per-tx limits are effectively huge.
- At dossier size the gross sandwich profit is 14,923.673504 SPARK. Fork/model exit through SPARK/WPLS → WPLS/DAI yields ~120,190.70 WPLS → **0.5722 DAI** (~$0.57 at DAI≈$1 / DexScreener SPARK $0.00004028 gives $0.60 gross). Theoretical free-inventory max exit is **3.11 DAI** (~$3.25 at DexScreener). Outbound bridge fee is ~$0.002–0.01, but inbound capital (~$80 SPARK) and round-trip Ethereum gas/approvals/claim consume a material fraction of $0.57–$3.11; more importantly both are **<$5** before any bridge cost.
- **Net repatriated value verdict:** **<$5 at every size** (max free-inventory gross $3.25 / DAI-route $3.11; realistic dossier size $0.57–0.60, and on-market SPARK acquisition is negative). Repatriation works mechanically but cannot rescue an uneconomic edge.
