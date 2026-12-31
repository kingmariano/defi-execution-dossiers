# Jade — CompoundYield pays the 25,000-lamport caller fee from any funded stake reserve when zero yield is compounded

**Verdict:** EXTRACTABLE (HIGH)
**Queue:** wave 42 / agent 3 / queue rank 2053 / target `jade.json`
**Track:** nft-gaming (`Gamified Mining`, DefiLlama protocol `jade`)
**Chain:** Solana mainnet-beta (chain id not EVM; finalized slot at verification **486,993,119**)
**Dossier path:** `extractables/jade-compound-yield-reserve-drain.md`

---

## 1. Protocol and deployment discovery

Jade (`https://jade.supply`, X `@jadeprotocol`) is a Solana-native, fair-launch
mining/staking protocol forked from ORE. The queue row listed **no address set**.
Full discovery found three program IDs in the official site/SDK and on chain:

| Role | Program / account | Evidence |
|---|---|---|
| Production program (live) | `Bk5DGR9UcaBoYDNm5SZPCLGxoa6JhDayxivoAa36cgiJ` | `jade.supply/programs`, `llms.txt`, IDL; executable BPFLoaderUpgradeable account |
| Production ProgramData | `HmXf81DMmmog1nr6XXRts66awQs8XwtqPEBC6WrTbega` | deploy slot **459,323,002**; upgrade authority `6KrfLwFwtxNLctkhNYZPJjC7ibHY1BFbpvCrimrVpaYJ`; ELF **597,976 bytes**, SHA-256 `8cef193d2f703cb9985c0e748f25f3a85bdd9db3c9df9edc99fcebd1f536848a` |
| Entropy/VRF program | `EXC6DeNiuo7ao6o7Z6pCemBXar3pmXDmGqKHVwn5Te4t` | official site `programs`; ProgramData `3kLVJffs3FjDMEMAGWoRNCAS4F8YQBGK2urK6Z2EgjKn`, slot **412,957,407**, same upgrade authority, ELF 98,976 B SHA-256 `8aef4062...c9e004` |
| Dead dev program | `Co7jJDMMDHh7wrNR6F9xqJL8wwNvsg282oYNzcopehdA` | official SDK snippet; program account's ProgramData `2E55mk9cFkZvvPn4KZWrH1CzuMgVdMRVq77fKSndfuwu` is **missing** (no account) and it owns 0 accounts → dead, no value |

JADE mint: `Cvx1KNrtcSu7nxC26gH2MNNLNXpEqAXni5YEuSStfJfh` (9 decimals, supply
519,957.658075502 JADE at verification). ZORB mint:
`orebyr4mDiPDVgnfqvF5xiu5gKnh94Szuz8dqgNqdJn` (74,117.924841599 ZORB).
Core PDAs: config `DBygyJyL6XSaLMUnChc1QXXa683o9Euk279hjwg6YAP3`, treasury
`F4Uwd5sQT8go5r6iiejrVc2iurYSc2dA4RKvX3cLB8e3` (3,438,325,676 lamports at
verification),
treasury JADE ATA
`72w2juaNEEp9PWAUu1DB7tYVccbbP2rwFw3Ca2KBe8on`, board
`4g2Q28c61RG3sY12wcUe1BpFpqwbYmBn9VmL4zmRYbNh`, airdrop
`Dv57udg6f8W4DEJFFHbmA9ksqpvKM5XFeXcTEjwsb77r`, entropy var
`FBZ6bJ6bzRdkdqMybYpN8TkJgZCwrTzaxsmrb8ybE3Rj`. Full 514-account program
snapshot (214 miners, 153 stakes, 7 rounds, 4 guilds, 86 guild members, 2
automations, 44 airdrop claims, 1 airdrop) is saved at
`work/jade/evidence/jade_all_accounts.json`.

The official IDL/`llms.txt` document `CompoundYield (disc 22)` as:
"Re-stakes pending yield without paying out, paying
`COMPOUND_FEE_PER_TRANSACTION` (25,000 lamports) to the caller from the stake
account's compound reserve. Permissionless — bots run this for stakers who
funded the reserve." `Stake` layout contains `compound_fee_reserve: u64`.

## 2. Bug

`compound_yield` computes/pays the fixed `COMPOUND_FEE_PER_TRANSACTION =
25_000` lamports from `stake.compound_fee_reserve` to the caller **before
checking that any yield was actually compounded** (`pending yield == 0`). The
instruction prints `Compounding 0 JADE`, does zero token transfer/mint, and
still transfers 25,000 lamports out of the stake account to the caller. There is
no caller allowlist or requirement that a meaningful compound occurred; the
only guard observed is that a second call for the **same stake within the same
transaction/timestamp** fails with `program/src/compound_yield.rs:22:10
InvalidAccountData`. Batching distinct funded stakes bypasses that per-stake
per-transaction guard: 11 distinct stakes in one transaction pay 11 × 25,000 =
275,000 lamports to the caller and cost only one 5,000-lamport signature fee.

The reserve is funded by stakers via `deposit(... compound_fee)` or
`toggle_compound(amount>0)` specifically to pay bots for real auto-compounding.
Any unprivileged account can be the bot, including when there is nothing to
compound.

## 3. Call path and proof

### PoC script
`work/jade/poc/compound_yield_drain_poc.py` (read-only `simulateTransaction`;
no key, no broadcast). Evidence output:
`work/jade/evidence/poc_output.txt`.

Instruction account list (verified against the official IDL and on-chain
transactions): `[signer (mut,sig), mint, stake (mut), stake_tokens (mut),
treasury (mut), treasury_tokens (mut), system_program, token_program]`,
discriminator single byte `22` (`0x16`), no args.

Current finalized-slot simulation (slot **486,993,119**; victim stake
`6WjQujRh93UJMXfNp3wSAQZMwiBXSQjaodUNFmbh1Btp`, authority
`bFo2Zr8WnRGJ8RH1bdszMnGPVJXRvrnTgFFN1K3PFgp`, balance 0 JADE, reserve
1,105,350,000 lamports):

| Simulation | Result |
|---|---|
| `compound_yield` once on victim | **success**; logs `Compounding 0 JADE`; stake lamports 1,107,298,800 → 1,107,273,800 (**−25,000**); attacker/signer 1,995,000 → 2,015,000 (**net +20,000 after 5,000 fee**) |
| same stake a second time in same tx | fails `InstructionError [2, InvalidAccountData]`, `program/src/compound_yield.rs:22:10` |
| 11 distinct funded stakes in one tx | **success**; 275,000 lamports total reserve debited, signer net **+270,000 lamports** after 5,000 fee; logs `Compounding 0 JADE` |
| `toggle_compound(0)` from arbitrary attacker | fails `program/src/toggle_compound.rs:20:10 InvalidAccountData` (owner-only authority check) |
| `toggle_compound(0)` from victim authority | succeeds, drains reserve `Drained compound reserve of 1.10535 SOL` (confirms reserve is real) |

### Already exploited on-chain (live drain)

Two finalized mainnet transactions show the exact same path already being used
by third-party bots, draining this same victim stake:

- `57W3p3knDUH8Dv2nTgXQe824TKs9YFf8HRuSm75pGoATdP9PqGSRrU3HzrRerZ5CYhGsuk6uLSgBjotvFDTiCeQQ`
  (`slot 486,134,560`, blockTime 1798274626, signer
  `CFgvti31DyU3x5vncr5VxcRmwoZkLhkDrLeSbjJoDh3F`): 11 `compound_yield`
  instructions, **all 11 log `Compounding 0 JADE`**; victim stake lamports
  `1,107,323,800 → 1,107,298,800` (−25,000); signer lamports
  `500,101,000 → 500,371,000` (+270,000 after 5,000 fee).
- `5m6oQWQwb3JcBLo7t8HH3wigijaCWemg8GAfp4L6RjBQs8A59DHr32z4mVPwaPeEyRBkWeEcpjSTF1asrh9TcvJg`
  (`slot 485,469,042`, signer `EtScdZdQrFhipvJe1jMDzvPeBcfU6yQQcZ1M1mqCgzg4`):
  11 `compound_yield` instructions, 3 zero-compound logs on this and other
  stakes; victim stake lamports `1,107,348,800 → 1,107,323,800` (−25,000);
  signer lamports `442,351 → 712,351` (+270,000 after fee). No private keys
  were used or required for verification; these are historical chain facts.

## 4. Before / after state

At the frozen stake snapshot (`work/jade/evidence/jade_stakes_pinned.json`, slot
~486,945,930; victim rechecked at 486,993,119 with identical balances):

- 153 stake accounts; **35** have non-zero `compound_fee_reserve`.
- Total `compound_fee_reserve` = **1,267,675,000 lamports = 1.267675 SOL**, in
  addition to rent.
- Victim stake `6WjQuj...`: **1,105,350,000 lamports reserve** (1.10535 SOL) +
  1,948,800 rent, 0 JADE balance; top-10 reserves total ~1.23 SOL.
- Other 34 funded stakes: 162,325,000 lamports (0.162325 SOL).
- 50,707 successful calls at 25,000 lamports each drain all 35 reserves.
- Because the same-stake same-timestamp second call fails, the large victim
  stake alone is rate-limited to at most one 25,000-lamport fee per unix second
  for that stake (~44,214 seconds = 12.3 hours) while the 34 small stakes can be
  drained in ~6,493 batched calls.

After a single `compound_yield` zero-yield call:
- stake lamports `-25,000`; `compound_fee_reserve` `-25,000`;
- caller lamports `+25,000` (less 5,000 tx fee if caller pays it);
- no JADE is minted/transferred; pending yield and staked balance unchanged.

## 5. Economics

Using SOL/USD $58.54 (DefiLlama coins API, timestamp 1798459807; 2026-12-28):

| Metric | Value |
|---|---:|
| Gross extractable reserves | 1,267,675,000 lamports = **1.267675 SOL ≈ $74.21** |
| Largest single stake reserve | 1,105,350,000 lamports = **1.10535 SOL ≈ $64.71** |
| Other 34 stake reserves | 162,325,000 lamports = 0.162325 SOL ≈ $9.50 |
| Observed batched tx (11 calls/tx, 5,000 fee) net per call | 24,545.45 lamports; total net ≈ **1,244,625,000 lamports ≈ 1.2446 SOL ≈ $72.86** |
| Conservative 1-call-per-tx net | 20,000 lamports/call → ≈ 1.01414 SOL ≈ $59.37 |
| Break-even | Any single funded stake ≥25,000 lamports at one call pays >0 net (−5,000 fee); batching amortizes fee further. No capital required beyond tx fee. |

The historical bot already netted +270,000 lamports per 11-stake transaction
(5,000 fee), proving live positive economics. No flash loan or capital lockup
is required.

## 6. Risks / limits and why EXTRACTABLE (HIGH)

- **Unprivileged external actor:** any Solana account can submit the instruction
  (simulation from fresh/third-party signer succeeds).
- **Value at risk:** real SOL already set aside in on-chain stake accounts;
  35 funded reserves (1.267675 SOL gross at snapshot), confirmed live drain.
- **Limit:** one successful call per stake per transaction/timestamp (same-stake
  duplicate in same tx returns `InvalidAccountData` at
  `compound_yield.rs:22:10`); drain is therefore rate-limited per stake, but
  batching distinct stakes and waiting one second/block still drains all
  currently funded reserves. Top stake takes ~12.3 hours at 1 fee/sec, so
  continued operation by other bots (already observed twice on chain) is a
  competition/timing risk, not a blocker. Also if the owner/authority toggles
  or withdraws reserves first (`toggle_compound(0)` is authority-only), the
  unclaimed balance can be removed — this is the main race condition.
- **Admin path not counted:** `toggle_compound` from victim authority can
  legitimately withdraw the reserve; that path is owner-only and is not the
  finding. The finding is the permissionless `compound_yield` payout for zero
  work.

## 7. Reproduction

Read-only, no private keys, no transactions broadcast:

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_42/work/jade/poc
python3 compound_yield_drain_poc.py
```

Outputs:
- `../evidence/poc_output.txt` — `simulateTransaction` results at current slot.
- `../evidence/jade_historical_txs.json` — parsed full historical drain txs.
- `../evidence/jade_state_summary.json` — snapshot totals, reserves, mint supplies.
- `../evidence/jade_program_meta.json` — program/ProgramData/ELF hashes, authority.
- `../evidence/jade_stakes_pinned.json` — all 153 stake accounts' reserve/balance.
- `../evidence/jade_all_accounts.json` — complete 514-account program snapshot.

Key reproduction check:
```
compound_yield on 6WjQuj... from any signer:
  err null; log "Compounding 0 JADE"
  stake lamports −25,000; signer lamports +25,000 (net +20,000 after 5,000 fee)
```
`jade_sim.py` (`poc/jade_sim_original.py`) contains the minimal
`simulateTransaction` helper used during discovery; `compound_yield_drain_poc.py`
is the cleaned deterministic PoC.

## 8. Address-discovery completeness

Full pass located the production program via official `jade.supply` pages
(`/programs`, `/about`, `/llms.txt`) and SDK; verified code on Solana mainnet
RPC (`getAccountInfo` executed BPFLoaderUpgradeable, ProgramData ELF hash).
ProgramData upgrade authority `6Krf...` is a single EOA; no multisig/timelock
observed. The program owns 514 accounts (all decoded in the snapshot) covering
all documented instruction families (automation, config, miner, treasury,
board, stake, round, guild, guild_member, airdrop, airdrop_claim); no other
value-holding program or deployment was found. Entropy program is a second
program (same authority, separate ProgramData); dev program is dead with missing
ProgramData. DefiLlama `jade` maps to the same Solana protocol and site.
