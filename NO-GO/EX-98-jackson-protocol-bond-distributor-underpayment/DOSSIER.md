# Jackson Protocol — legacy JacksonBond sale accepts underpayment (inverted price check), free mint of Q4-2025 certificates

- **Target:** Jackson Protocol (`jackson-protocol`, queue rank 911), category Prediction Market, primary track `prediction-launchpad`.
- **Chain:** Sui mainnet (checkpoint 359101818 for PoC simulations; object state read at checkpoints 359096314–359101818, 2026-12-23).
- **Primary protocol code:** `0x0b5f83106d703ebf781f634e68256d15a0668aaa30249796500258ea5cfc2edb` (Vault/LiquidityPool/Recharge/Reserve).
- **Buggy lineage packages (same deployer 0x30c88cbebd32dffa59fef97abdbdc89e1c226d0e9752a192bed857fe4d32b2fc):**
  - `0xb54d7ab51ddc039aad8d603834543324a84f86e20e212de9d2c167986a864fd5` (published 2025-08-04; `jackson_bond` + `distributor`; **live active unsold inventory**)
  - `0xf548d98175bb5e0358b5b5149d9156fd861087d5d44e214c961c96889a68712b` (2025-08-07; `jackson_bond`; small remaining inventory)
  - `0x459b92154cc1018f810abc88acf207feffb869ff628e1d40da4c0592f0a137e0` (2025-08-08; `jackson_lp`; small remaining inventory)
  - `0x9000afa7def7b448c8f118c87b0d46ec6ab9dc205bc43fefb14c8a006b6f6cee` (2025-08-10 final JacksonLP 2.0; same flawed guard, **currently sold out**)
- **Vulnerable entry point:** `distributor::create_bond<Ty0>(&SystemState, &mut Distributor, Coin<Ty0>, &mut TxContext)` (legacy b54d/f548) and `distributor::create_lp<Ty0>(...)` (459b/9000).
- **Attacker:** any unprivileged Sui address; no cap, no allowlist, no signature; only needs to pass the shared `SystemState` and shared `Distributor` objects and a `Coin<Ty0>`.

## Bug

The sale distributors store the intended certificate price in `Distributor.coin_value`
(e.g., 300 SUI / 1000 USDC per JacksonLP Q4 2025 certificate per docs.jackson.io and
confirmed by all 150 `LpCreated` events on final package 0x9000, which all paid exactly
`coin_value`). `create_bond` / `create_lp` promise the buyer receives a minted
`JacksonBond` / `JacksonLPv2` certificate and the full `Coin<Ty0>` payment is forwarded to
`Distributor.recipient`.

The on-chain check is inverted. Decompiled Move bytecode (Sui module disassembly in
`work/jackson-protocol/sui/pkgs/{b54d,f548,459b,9000}_distributor.dis`, `create_bond`/
`create_lp` instructions 45–61):

```
45: coin::value<Ty0>(&coin)            // amount = coin.value()
48: copy amount
49: copy distributor.coin_value
52: Le                                 // amount <= coin_value
53: BrFalse(55)
54: Branch(61)                         // success path
55: abort code 2                       // EAmountExceedsCoinValue
61: increment counter, payload, mint certificate
```

The contract therefore requires `coin::value(&coin) <= Distributor.coin_value` (acts as a
maximum payment cap) rather than `>=`. Any payment from 0 up to `coin_value` succeeds.
There is no separate minimum-price or equality check anywhere else in the distributor.

Docs describe fixed-face-value certificates: Q4 2025 total supply 150 certificates
(50 USDC at 1,000 USDC each = 50,000 USDC; 100 SUI at 300 SUI each = 30,000 SUI). The final
package 0x9000 uses exactly `coin_value = 300,000,000,000 MIST` (300 SUI) and
`1,000,000,000` raw USDC (1,000 USDC). The same code exists in the legacy 0xb54d package,
which has live `Distributor`s with `is_active = true`, `counter = 0`, `max_create = 100` and
large `coin_value` (280 SUI / 1,000 USDC), and in f548/459b with remaining small inventory.

## Affected live objects (state at checkpoint 359096314–359101818)

| Package | Distributor | coin_type | coin_value | max | counter | remaining | active | recipient |
|---|---|---:|---:|---:|---:|---:|---|---|
| `0xb54d…` | `0x6c0442fd62b015ee92d6afdefcf2657699beec0b2a1778a9d69156c2fe889f43` | SUI | 280,000,000,000 MIST (280 SUI) | 100 | 0 | **100** | true | `0x55c10550abd3cf571428a42435b024226d05b8d27aebb57b02094e0d5ebba52c` |
| `0xb54d…` | `0xea3cbf8ddecb7cd8f7ea2ee52b80d1a5a491e33edeac1e71441b3aca756e0293` | USDC | 1,000,000,000 raw (1,000 USDC) | 100 | 0 | **100** | true | `0x55c1…ba52c` |
| `0xb54d…` | `0xc136ccf7f6646cb226deb47721d6ed71ed5d8be38c3e4bbc85204908b78eedde` | USDC | 100,000 raw (0.1 USDC) | 100 | 2 | 98 | true | `0x30c88c…32b2fc` |
| `0xb54d…` | `0xdec06000e5196b1eac60bbef03006c3f8466f969e6ffba0b2dc907070d53cfba` | SUI | 280,000 MIST | 100 | 3 | 97 | true | `0x30c88c…32b2fc` |
| `0xf548…` | `0x5798ec5a793fef21ebfade14947e8225a00e92ad2cd8d0a3e9cfdf7b9f1a3419` | USDC | 100,000 raw | 100 | 2 | 98 | true | `0x55c1…ba52c` |
| `0xf548…` | `0xce91b6e1aaf7274c78640189703024872ad4ac80f56a3ff2fc45f0f90b4c8a0d` | SUI | 28,000,000 MIST | 100 | 1 | 99 | true | `0x55c1…ba52c` |
| `0x459b…` | `0x91f215285c831572ee91e02ea67eb9e4f005b5a508a6bed912981646ef3a7620` | SUI | 28,000,000 MIST | 100 | 1 | 99 | true | `0x55c1…ba52c` |
| `0x9000…` | `0x9be134e97a55ba1c83d9887493837f68d9723a18a2f05fed570bbff91b3752b0` | SUI | 300,000,000,000 MIST (300 SUI) | 100 | 100 | 0 | true | `0x8bfe4967794e31d8fbbf728fb6ea53b91dc1d7337dd1bb2e9c94d79f5cb3c413` |
| `0x9000…` | `0x9d7277bf6eb30db070413b799f8e2e7d8e610e2297f36436b0194d8cdbab4cac` | USDC | 1,000,000,000 raw (1,000 USDC) | 50 | 50 | 0 | true | `0x8bfe49…c413` |

Face value of **immediately mintable** unsold inventory on 0xb54d alone:
100 × 280 SUI + 100 × 1,000 USDC = **28,000 SUI + 100,000 USDC**
(≈ $121k at the vault's July-2026 oracle prices SUI $0.7294 / USDC $0.9999; ~$140k at
August 2025 SUI prices; the precise USD mark is secondary to the 100×/1000× underpayment).
The f548/459b legacy inventories add small face value (~0.028 SUI / 0.1 USDC units).

## Path (unprivileged, executable now against live b54d state)

1. Any address builds a Sui PTB containing `0xb54d…::distributor::create_bond<SUI>` with:
   - shared input `SystemState 0x8093842e5e27854915e5bf02140739c0d997cef1a130219f09a21e1c415ca1d8`,
   - shared input `Distributor 0x6c0442fd62b015ee92d6afdefcf2657699beec0b2a1778a9d69156c2fe889f43`,
   - `Coin<SUI>` produced by `0x2::coin::zero<SUI>()` (value **0 MIST**) or `splitCoins(tx.gas,[1])` (value **1 MIST**).
2. Checks pass: `check_version` (SystemState.version == 1), `is_active == true`,
   `coin_type == SUI`, `counter + 1 <= max_create` (1 <= 100), and the inverted
   `coin::value <= coin_value` (0 <= 280,000,000,000).
3. `counter` increments 0→1; the zero/1-MIST `Coin<SUI>` is transferred to recipient
   `0x55c1…ba52c`; a `JacksonBond` NFT (`nft_id`, owner = attacker) is created and
   transferred to the attacker; event `BondCreated {nft_id, minter=attacker,
   coin_type=SUI, amount:"0"}` is emitted.
4. Repeat in the same or subsequent PTBs up to `counter = max_create = 100`; each call costs
   only gas (~8.21M MIST = 0.0082 SUI per single-call simulation). `coin::zero<USDC>()`
   does the same on `0xea3c…` for up to 100 USDC certificates.
5. The final JacksonLP 2.0 package (`0x9000…`) contains the same inverted guard, but its two
   distributors are at `counter == max_create` and currently abort with code 5
   (`SoldOut`) for any sender; it becomes mintable again for free if HandlerCap ever raises
   `max_create`.

## Proof of concept (executed on live Sui mainnet state)

- Script: `research/campaigns/remaining-defi-categories/waves/wave_19/work/jackson-protocol/fuzz/jackson_exploit_poc.mjs`
  (uses `@mysten/sui` `SuiGraphQLClient.simulateTransaction` with `checksEnabled: true`).
- Output: `work/jackson-protocol/fuzz/jackson_exploit_poc.json`.
- Results at checkpoint **359101818**:
  - `b54d_SUI_6c04_zero_payment` → **success**; `BondCreated{minter=0x…0b54d1, coin_type=SUI, amount:"0"}`; attacker gas delta only.
  - `b54d_USDC_ea3c_zero_payment` → **success**; `BondCreated{minter=0x…0b54d1, coin_type=USDC, amount:"0"}`; attacker gas delta only.
  - `b54d_SUI_6c04_one_mist_payment` → **success**; `BondCreated{amount:"1"}`.
  - `final_0x9000_SUI_9be_sold_out` → MoveAbort code 5 at `create_lp` (sold out).
  - `final_0x9000_USDC_9d72_sold_out` → MoveAbort code 5 at `create_lp` (sold out).
- Earlier probe (`work/jackson-protocol/fuzz/probe_b54d.mjs` / `probe_create.mjs`) also
  showed 0-value `Coin<SUI>`/`Coin<USDC>` recipients and `JacksonBond` object owned by the
  sender, and that `coin_value + 1` aborts code 2 (confirming the predicate direction).

## Economics / net gain

- Attacker cost: gas only (~0.0082 SUI per single call; batching many calls in one PTB
  amortizes gas). Asset payment: 0 (or 1 MIST / 1 micro-USDC).
- Attacker receives: up to 100 `0xb54d…::jackson_bond::JacksonBond` SUI certificates
  and 100 USDC certificates whose documented/primary price is 280 SUI and 1,000 USDC each.
  These are transferable Sui objects carrying `bond_name="JacksonLP 2025 Q4"`,
  `number`, and `features{coin_type, amount}`; the final 0x9000 package sells the successor
  `JacksonLPv2` certificates at 300 SUI / 1,000 USDC.
- Protocol/seller loss: the recipient receives 0 instead of 28,000 SUI + 100,000 USDC for
  the remaining 0xb54d inventory (plus f548/459b small inventories). Attacker can resell
  certificates to secondary buyers or present them for any holder benefit the issuer
  grants.

## Risks / realization gate (why confidence is MEDIUM, not HIGH)

- The 0xb54d package is an earlier pre-launch generation (`JacksonBond`, published
  2025-08-04) that the team left active; its `is_redeem_open` is currently `false`.
  On-chain `redeem_bond` only checks `is_redeem_open`/distributor id, emits a
  `BondRedeemed`/`LpRedeem` event and destroys the NFT — there is **no on-chain token
  payout** in the redemption path; profit-share settlement is off-chain. Off-chain
  redemption/indexing may ignore 0xb54d-issued bonds or reject `amount=0` certificates;
  an attacker should send 1 raw unit (1 MIST / 1 micro-USDC) to keep `features.amount > 0`
  if only non-zero amounts count. Even if off-chain redemption ignores the legacy
  package, the on-chain primary sale is still bypassed (free issuance of the exact
  product the protocol was offering at fixed price), and certificates can be resold to
  unsuspecting buyers unless the issuer disavows them.
- The final 0x9000 package is sold out; no zero-cost mint is currently possible there.
  The exploit is live specifically on the legacy packages found by the required lineage
  sweep, not on the DefiLlama-adapter-covered Vault (`0x488d…`) alone.

## Reproduction

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_19/work/jackson-protocol/fuzz
npm install
node jackson_exploit_poc.mjs
# outputs checkpoint, event amount:"0", success on b54d 6c04 (SUI) and ea3c (USDC),
# abort code 5 on final 0x9000 distributors
```

Or via the harness `node jackson_fuzz.mjs 140` (`jackson_fuzz_results.json`): 174
deployed-code simulations at checkpoint 359101818, 0 positive attacker balance deltas on
unprivileged/admin paths except the intentional zero-payment bond mint demonstrated above.
