# EX-73 Phoenix Ergo — calculations (pinned Ergo height 1,943,443)

- Fresh pin: Ergo mainnet height **1,943,443**, block id
  `121fc6e20adb979b5116bd6f4d5e8de56791ac854dc5e06c3b6541838e14be9a`,
  block time **2026-12-22T01:38:46Z**. Recheck at 1,943,444 seconds later (chain live).
- Live bank box `9214b56aec284b3356e7901c8d8608b89d3122639bc8eef08f9d4c63f3558820`
  unspent, tokens `(singleton 0a9a…, 1)`, `(hodlCOMET10 2e59…, 20,675,038,144)`,
  `(COMET 0cd8…, 333,439,390)`, registers R4=21,000,000,000, R5=1, R6=1, R7=30, R8=100.
- Live shared hodlToken proxy address `Eusy...`: **0 unspent boxes**, balance 0, total
  historical proxy txs **392**, latest height **1,721,890** (2026-02-14). Therefore no
  pending victim mint/burn proxy box exists; live extractable value = **$0**.
- The signed fixture PoCs are exact-tree proofs (do not imply a live pending box):
  - Mint scenario X=10,000,000 COMET: attacker gain = `X - 1 = 9,999,999 COMET`
    + `1,000,000 nanoERG` change (0.001 ERG); victim gets 1 hodlCOMET10; bank takes 1 COMET.
  - Burn scenario X=10,900,000 hodlCOMET10: expected = `10,900,000 × 1 = 10,900,000 COMET`;
    totalFee = `ceil(10,900,000 × 130 / 1000) = 1,417,000`;
    devFee = `ceil(1,417,000 × 30 / 130) = 327,000`; bankFee = `1,090,000`;
    user = `10,900,000 − 1,417,000 = 9,483,000 COMET` (attacker takes real `9,483,000 COMET`,
    victim gets fake token id = bank input box id, amount 9,483,000; fee contract gets 327,000 COMET).

## Bank price from live state

- hodlCOMET10 emission/total = `21,000,000,000`; bank holds `H = 20,675,038,144`;
  circulating = `21,000,000,000 − 20,675,038,144 = 324,961,856`.
- COMET reserve `R = 333,439,390`; precision `R5 = 1`;
  protocol floor price = `floor(333,439,390 × 1 / 324,961,856) = 1` COMET unit per hodlCOMET10
  unit (exact ratio 1.02608778).

## Live market value (DefiLlama coins API, fetched 2026-12-22)

- COMET (`ergo:0cd8c9f4…`): **$0.0000001875407315** (`1.875407315e-7`, confidence 0.9,
  timestamp 1797903520 = 2026-12-22T01:38:40Z). This is **4.8× lower** than the dossier's
  lower quote `$0.0000009` and **42× lower** than its upper `$0.0000079`.
- ERG (`coingecko:ergo`): $0.15914 (for the 0.001 ERG change).
- Dossier per-victim range at old COMET quote vs live quote:
  | Scenario | Stolen COMET | Old dossier USD | Live COMET USD | +0.001 ERG | Live total |
  |---|---:|---:|---:|---:|---:|
  | Mint X=10,000,000 | 9,999,999 | $9.00–$79.00 | **$1.875407** | $0.000159 | **$1.875566** |
  | Burn X=10,900,000 hodl | 9,483,000 | $8.53–$74.92 | **$1.778449** | $0.000159 | **$1.778608** |
- To reach **$5 gross** at live COMET price (ignoring gas/exit), a pending box would
  need **≈26,660,875 COMET** deposited (mint) or **≈30,644,684 hodlCOMET10** burned
  (≈9.43% of the 324,961,856 circulating hodl supply). No pending proxy box exists now;
  the future victim deposit size is unknown/external.
- Bank COMET reserve total (not directly drainable): `333,439,390 × 1.875407e-7 = $62.53`.
- USD3 bank: reserve `60,724` raw (2 decimals = $607.24 nominal); R4/token emission
  `2,000,000,000,000,000` raw; bank holds `1,999,999,999,964,731`; circulating `35,269`
  raw; precision 100 → floor price `172` (1.72 per unit). Dossier printed supply
  `50,000,000,000,000,000`, which disagrees with live R4/emission `2e15`; circulating
  35,269 matches. USD base token (`6dc05438…`, name "USD", description "Biggest shitcoin
  of all") has **no DefiLlama quote**; treat its value as nominal/unverified.

## Net now

- **Expected net now: $0** (no unspent proxy box; trigger cannot be manufactured).
- **Max extractable now: $0** (same).
- Minimum attacker capital for signed PoC: **$0** (no attacker-owned input; victim proxy
  box funds buyer/operator/miner outputs and attacker receives 0.001 ERG change + stolen
  token). For a broadcast node/peer connection: own node/connectivity cost only.
- Flashloan: not needed / impossible for non-atomic victim gate; zero attacker principal.
- Loopability: false; each pending proxy box is a separate victim event; no live boxes;
  no repeatable loop exists.
- Maturity: 0 days; trigger is a victim action/mempool race, not a dated lock/epoch.
