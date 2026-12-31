# EX-291 — ETH treasury ⇄ PulseChain routing (checked 2026-12-30)

No private keys or key-bearing RPC URLs are stored here. Public read-only endpoints used:
`https://rpc.pulsechain.com`, `https://ethereum-rpc.publicnode.com`. Ethereum pin block
26740347 (gas 57,397,269 wei, ETH $1,540.06), PulseChain pin block 28435298 (gas
625,004,044,121,128 wei = 0.000625 PLS/gas, PLS ≈ $4.90e-6).

## ETH → PulseChain (funding + gas token + WATT working capital)

- **Official PulseChain Bridge (OmniBridge + AMB, 5-of-8 validators).** Contracts verified with
  code present at live pins on both chains (1,222 bytes each):
  - Ethereum token mediator (proxy): `0x1715a3E4A142d8b698131108995174F37aEBA10D`
  - Ethereum PLS mediator (proxy): `0xe20E337DB2a00b1C37139c873B92a0AAd3F468bF`
  - PulseChain token mediator (proxy): `0x4fD0aaa7506f3d9cB8274bdB946Ec42A1b8751Ef`
  - PulseChain PLS mediator (proxy): `0x0e18d0d556b652794EF12Bf68B2dC857EF5f3996`
- **Recommended route (cheapest onboarding):** send **DAI** (Ethereum DAI → PulseChain DAI
  `0xefD766cCb38EaF1dfd701853BFCe31359239F305`) through the Ethereum token mediator. Published
  measurement: **0% inbound fee**, minimum **0.018 token** per crossing (0.018 DAI ≈ $0.018),
  Ethereum gas (~$0.02 at live gas) + attestation time ~**14–19 min** typical (public measurement;
  long-tail delays during PulseChain gas spikes up to hours seen historically; UNVERIFIED live
  bridge fee call). Bridge ~$14 DAI: swap ~$0.05 DAI to PLS/WPLS for gas, swap ~$11.6 DAI to WATT
  for the flash fee, keep dust.
- **PLS gas token route:** bridge ≥0.018 ETH through the PLS mediator (minimum 0.018 ETH ≈
  $27.72) to receive native PLS; or (preferred) bridge DAI then swap DAI→WPLS→unwrap PLS on
  PulseX (WPLS/DAI pair `0xE56043671df55dE5CDf8459710433C10324DE0aE`, live reserves 63.74B WPLS /
  316,442.90 DAI; deep ~$631k total). Fallback: CEX withdrawal of PLS/WPLS (not verified), no
  LiFi/Relay support for chain 369 found on 2026-12-22 in EX-27 evidence.
- **WATT fee working capital:** buy WATT on the PulseX WATT/WPLS pair `0x956f097E557...`
  (`0x956f097E055Fa16Aad35c339E17ACcbF42782DE6`), live reserves 899,277,213.97 WPLS /
  252,510,083.75 WATT, ~$8.8k total liquidity; 90% borrow fee is 660,968.126 WATT ≈ **$11.60**
  (max-borrow fee 734,335.59 WATT ≈ $12.89). Buying $11.6 WATT moves the pool <0.3% (slippage
  <$0.04). The broadcast script transfers fee WATT from the sender EOA to the deployed attacker
  contract before `attack()`.
- **Failure modes:** mediator validator/admin upgrade, relay delay, wrong chain/domain, min
  amount below 0.018; bridged DAI is canonical (not wrapped) on PulseChain.

## PulseChain → ETH (profit repatriation)

- Profit assets from `collect()`: PLSX, PXDC, HEX, HEXDC (current); historical also WPLS/USDL/
  LOAN/EARN/FLEX. Exit routes on-chain (pins, reserve reads in `evidence/exit_pools_onchain.json`):
  - PLSX → WPLS: deepest pool `0x1b45b9148791d3a104184Cd5DFE5CE57193a3ee9` (PLSX/WPLS, 139.84B
    PLSX / 91.55B WPLS, ~$1.35M liquidity) — 0.25–0.29% swap fee.
  - PXDC → PLSX: `0xabb36512813194b12A82A319783dBB455652440A` (221.20M PLSX / 645.75 PXDC,
    ~$1.4k liquidity; current attacker PXDC reward ~$0.10 negligible slippage; a future $70
    PXDC payout would incur material slippage, cap size) or 9mm PXDC/DAI `0xD43Ab322...`
    (~$3.8k; concentrated liquidity, getReserves reverted — route UNVERIFIED).
  - HEXDC → HEX: `0x9756F095DfA27D4c2EAE0937a7b8a6603D99Affb` (578.94k HEXDC / 54.18B HEX? raw
    8d: 578,940.591688 HEXDC / 5.418e15 raw? liquidity ~$12.6k; 0.25–0.29% fee).
  - HEX → WPLS: `0x19BB45a7270177e303DEe6eAA6F5Ad700812bA98` (195.55M HEX / 45.70B WPLS,
    ~$451k).
  - WPLS → DAI: `0xE56043671df55dE5CDf8459710433C10324DE0aE` (PulseX V2, 0.29% fee).
- **Bridge back:** send DAI to PulseChain token mediator `0x4fD0aaa7506f3d9cB8274bdB946Ec42A1b8751Ef`
  → unlocked on Ethereum via token mediator `0x1715a3E4A142d8b698131108995174F37aEBA10D`; published
  outbound fee **0.30%** (UNVERIFIED live), min **0.018 DAI**, ~**12–16 min** + separate Ethereum
  claim tx (~$0.02 at live gas). Fallback: swap to WPLS and use WPLS mediator route, or CEX.
- **Net repatriated value:** current attack is negative before bridging (rewards $0.64 - fee
  $11.60 = -$10.96). At a future profitable event (pending ≥$439.57 for net ≥$5 at 90%+ borrow),
  reward share ~$18 gross; exit swap fees ~$0.05–0.10, bridge fee 0.30% ~$0.05, Ethereum claim
  gas ~$0.02 → net still >$5. Cap: PXDC/PLSX pool depth $1.4k means large PXDC share needs
  staged/9mm exit; all-4 active pools otherwise deep enough for current and ~$500 event sizes.
