# EX-431 dossier reconciliation — WagmiDAO redeem ratio arbitrage, Harmony One

Primary source: `extractables/executable_now/EX-431-wagmidao-redeem-ratio-arbitrage.md`.
Fresh (and final) pin: **block 93624315**, hash
`0xfe561c86435707025a2652675585da26382eef247b97aafdc9452c4e78c67c90`, timestamp
`1789051303` = **2026-09-10T14:41:43Z** (`fresh_state.json`, `multi_rpc_probe.json`).
Dossier pin is identical (93624315). Three independent public RPCs
(`api.harmony.one`, `harmony-0.drpc.org`, `1rpc.io/one`) all return the same latest block
and hash on 2026-12-31 (`multi_rpc_probe.json`): Harmony has produced no block for ~3.7
months. No transaction can be mined.

## Live-verified state vs dossier

| Item | Dossier | Live at 93624315 | Match? |
|---|---|---|---|
| chainId | Harmony One 1666600000 | 1666600000 | match |
| redeem target | 0x0D4db79a…6c3a, 4321 B | same, sha256 `c616452d1f38b1a231eb1cc3ba01b133144c480fd589b02e327d1d714d8346d6` | match |
| redeem.usdc() / wagmi() / ratio() | 1USDC / GMI / 45,454,545,454,545 | exact same | match |
| redeem 1USDC balance | 692,000 raw (0.692) | 692,000 raw | match |
| redeem GMI balance | 14e18 raw | 14,000,000,000,000,000,000 | match |
| GMI totalSupply | 57,456,506.767707… | 57,456,506.767707342893456420 | match |
| 1USDC totalSupply | 22,260,389.512035 | 22,260,389.512035 | match |
| GMI/1USDC pair | 0x7391…, reserves 7,693,082.757854939273112028 GMI / 276.207297 1USDC | exact same | match |
| 1USDC/WONE pair | 0x14e5…, reserves 1.106485 1USDC / 6.105841487496187575 WONE | exact same | match |
| sibling redeem A/B 1USDC | 0 / 0 | 0 / 0 (GMI 11,588,977.112456… / 252 GMI) | match |
| owner-only sweep 0xb148f4ce on A | owner-only | eth_call from 0x…BEEF reverts `Ownable: caller is not the owner`; owner 0xe10e… | match |
| gasPrice | 100 gwei | 100 gwei | match |
| Harmony chain status | halted after final block 93624315 | halted; 3 RPCs agree latest = 93624315 | match |

## Dossier errors / material corrections

1. **WONE price is stale by ~200x.** Dossier uses `WONE ≈ $0.1812174459926464` (and
   `1USDC ≈ $1`) to value the 0.692 1USDC extraction at $0.692 and net $0.67939 after gas.
   Live DefiLlama (`harmony:0xcF66…A27a`) and CoinGecko (`harmony`) on 2026-12-31 both
   return **WONE ≈ $0.00088–$0.00089** (`prices.json`). At live prices:
   - 0.692 1USDC par value = $0.692 (if it redeemed at $1 — there is no live 1USDC market
     or bridge), still below the $5 GO floor.
   - actual on-chain exit via the only pairs: direct 1USDC→WONE yields **2.34499 WONE =
     $0.002065**; the better two-hop 1USDC→GMI→WONE yields **3.79221 WONE = $0.003339**
     (`economics_calc.json`). There is no DefiLlama price entry for 1USDC or GMI.
   - Dossier's WONE value would make the same 3.79221 WONE exit worth $0.6872 (still <$5).
   - Total WONE liquidity across both WONE pairs is 6.1058 + 364.719 = 370.825 WONE, worth
     only ~$0.33 at live WONE price. Even draining all 1USDC sinks (≤~19 USDC) cannot
     realize >$5 at live prices.

2. **Harmony is halted, so expected value now is $0.** Dossier acknowledged the halt in
   caveats but still classified EXTRACTABLE; for execution-campaign purposes, no mainnet
   transaction can be mined and no bridge/exit exists. This is a decisive blocker in
   addition to the <$5 gross.

3. **Dossier's path/arithmetic are otherwise correct.** Fork test at block 93624315
   reproduces exactly: 0.02 ONE → 11,089,718,972,889,347 wei WONE → 2,000 raw 1USDC →
   55,537,621,358,156,083,571 GMI → redeem 31,454,545,454,545,140,000 GMI → 692,000 raw
   1USDC, leaving 24,083,075,903,610,943,571 GMI and 8,910,281,027,110,653 wei WONE;
   gas 584,771 (PoC log; dossier 584,865 gas due to minor test differences). Profit in
   raw 1USDC-value = 689,990 ($0.68999). All of this is <$5 and unrealizable while halted.

4. **Dossier's note on 11.59M GMI locked in sibling A.** Verified live that sweep selector
   0xb148f4ce reverts from a non-owner with `Ownable: caller is not the owner`; owner is
   0xe10e… (an EOA). So not publicly extractable. (Even if it were, the GMI/WONE pair holds
   only 364.7 WONE.)

## Verdict impact

Both hard blockers are independently decisive: (a) chain halted at final block 93,624,315
(no tx possible), (b) maximum gross 0.692 1USDC < $5 even before gas/exit/fees; live
realizable DEX exit only ~$0.0033. One-shot residual drained to 0 ⇒ loops=0, no cumulative
stream. NO-GO.
