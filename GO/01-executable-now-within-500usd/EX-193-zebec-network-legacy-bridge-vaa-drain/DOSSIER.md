# Zebec Network — legacy Wormhole bridge trusts public BSC Messenger sender bytes; unprivileged drain of legacy Zebec vault token accounts

- **Campaign:** remaining-defi-categories, wave 28, agent 24
- **Target:** Zebec Network (`zebec-network`, queue rank 1398, queue row `off-DefiLlama`, categories `Payments|Crypto Card Issuer`, primary track `payments-fintech`)
- **Verdict:** **EXTRACTABLE — confidence HIGH** (deterministic LiteSVM runtime PoC against deployed Solana program Data accounts; no mainnet broadcast)
- **Chains:** Solana mainnet (SVM) + BNB Smart Chain (chain 56; Wormhole emitter chain 4)
- **Snapshot:** Solana slot **485,302,333–485,302,941**, fetched 2026-12-24; BSC state/verified source same date
- **Bug classes:** U-03 public entry-point authorization, U-10 cross-chain message/signature/authority, PAY-07 cross-chain deposit/event authority, U-02 custody/solvency (legacy vault assets)
- **PoC:** `research/campaigns/remaining-defi-categories/waves/wave_28/work/zebec-network/litesvm/exploit_direct_drain.py`
- **Evidence:** `waves/wave_28/work/zebec-network/evidence/litesvm_direct_ajnd_f674_bnb.json` (success=true), `vault_scan_summary.json`, `program_lineage.json`

## Deployment / addresses

| Role | Address | Notes |
|---|---|---|
| Legacy Zebec stream/vault program | `zbcKGdAmXfthXY3rEPBzexVByT2cqRqCZb9NwWdGQ2T` | ProgramData `5WZptw8nX59K27Yir1N71dyzrYXVN3bjbmNZaz2eJGEm`; upgrade authority `5aUDpuNNbAvme6hPi4o2vBbzHMrF7h3xB4kfKNMk6V8h`; ELF sha256 `7fc64c7d1b701afb...`; public source `Zebec-protocol/zebec-anchor` (fork `aacsspkt/zebec-anchor`) |
| Legacy Solana bridge proxy (BNB/BSC route, **proof target**) | `AJnd5NHst6V8RJcWmH7BrZcnPtMDumi37pyL63cpoW9v` | ProgramData `AsM8X5EvuAHxuZRRsB8SwR4JpEksZov7Sx6TrMJN5W53`; upgrade authority `JCCXkX2Q9RcyAnog2wjdHhkEZodLDQwEfbp68hkzqZkZ`; ELF sha256 `b7ba923df1efbcdf...` |
| Legacy Solana bridge proxy (WSOL route) | `2w1QMXDTsWCmpdPHfjrL9SbkKeh3K37WMqJQUfnXHzRh` | ProgramData `G6AdF5Bc54XdjusQczereaJk5tPzzM2LQuUZ3cyvrdXB`; same authority `JCCXk...`; distinct Xstream ABI; holds related vaults but not the proven target |
| Solana bridge registered emitter account (AJnd) | `64ALnjAVDvKEQJXJD1MpBS3iS4omVWw94NWq9BsS1CjC` | `chain_id=4`; emitter bytes `000000000000000000000000f3cc99f17503f986dcc56667eb0ce1ee3d3e3365` |
| BSC Messenger emitter (AJnd) | `0xF3Cc99F17503f986dCC56667eb0ce1Ee3d3e3365` | BSC chain 56; verified source `Messenger.sol` (runtimeMatch `match`); public payable `process_instant_token_transfer(uint64,bytes,bytes,bytes)` selector `0x6b0724c7`; Wormhole core `0x98f3c9e6E3fAce36bAAd05FE09d375Ef1464288B`; `messageFee()=0`; `_arbiter_fee()=0.002 BNB`; no caller restriction |
| Solana Wormhole core bridge | `worm2ZoG2kUd4vFXhvjh93UUH596ayRfgQ2MgjNMTth` | Creates `PostedVAA` account at `PDA(["PostedVAA", keccak(serializedVAA)], core)` permissionlessly when a guardian-signed VAA is posted |
| Victim EVM sender bytes (example) | `000000000000000000000000f674a9f136b1381a38e27a25fa2e10b9c0dbbd70` | EVM address `0xf674...bbd70`, sender field stored in AJnd `data_store` accounts |
| Victim bridge proxy PDA `P_VIC` | `8QhCfuujyBoCYnya6v5h3W9ZANV3sgPjGgV2pvdxHgLu` | `PDA([victim32, 4u16.be], AJnd)`; signed by `execute_transaction` `invoke_signed` |
| Victim legacy vault PDA `V_VIC` | `BbGk558wH9QxsKzA1J3ohGLxEWL2E1DQL3CZXhLXj4m1` | `PDA([P_VIC], zbcK)`; size-0 vault account, lamports 890,880 |
| Victim vault token account | `5TGBvuf7JM48zsFiLSVgKMN8ngDn2rpvYuzwD3rHFhth` | ATA `(V_VIC, Tokenkeg, 9gP2kCy3wA1ctvYWQk75guqXuHfrEomqydHLtcTCqiLa)`; holds 0.0189 Portal BNB (1,890,000 raw, 8 dp) at snapshot |
| PoC attacker destination ATA (example placeholder) | `Ek2bGuJ3EBqm4QkjYQN1du7eangWZyTwkvq4jgePxUPv` | ATA of arbitrary attacker-owned wallet (`9WzDXw...` used as disabled-signature-verify placeholder in LiteSVM) |
| Token mint example | `9gP2kCy3wA1ctvYWQk75guqXuHfrEomqydHLtcTCqiLa` | Binance Coin (Portal), 8 decimals; Jupiter price $456.50 (2026-12-24) |
| Withdraw data PDA | `B9kY2XdmejoKxjoPjSnQsBum78tsS3PKRAZdWKURh7jZ` | `PDA(["withdraw_token", P_VIC, mint], zbcK)` |

## Bug

### 1. Public BSC Messenger encodes attacker-chosen `sender` into a valid Wormhole VAA

Both legacy BSC Messenger contracts (`0xF3Cc...` for AJnd, `0x5DcD...` for 2w1Q) were verified against source (runtimeMatch `match`). `process_instant_token_transfer(uint64 amount, bytes sender, bytes withdrawer, bytes token_mint)` is `public payable` with no access control. It increments `nonce`, ABI-packs `[code=12][amount][toChain=1][sender][token_mint][withdrawer]`, requires `msg.value > wormholeFee` (fee is 0) and `arbiterFee <= amount` (`_arbiter_fee = 0.002 BNB`), deposits `msg.value - dust` into WETH for the Messenger (unrecoverable by caller), and calls `_wormhole.publishMessage(nonce, payload, consistency=1)`. Any account can therefore obtain a guardian-signed Wormhole VAA from the **registered** emitter `0xF3Cc...` whose payload claims an arbitrary 32-byte `sender` (e.g., the victim's EVM address).

### 2. Solana bridge `store_msg` stores the VAA's sender bytes as authority context

AJnd `store_msg(current_count, sender)` checks only:
- `core_bridge_vaa` equals `PDA(["PostedVAA", keccak(serialize_vaa(vaa))], worm2...)` and is owned by Wormhole core,
- `vaa.emitter_chain == 4` and `vaa.emitter_address == bytes(0xF3Cc...)` against the registered `EmitterAddrAccount`,
- payload `code` is a valid branch; for code 12 (`process_instant_transfer`) it writes `TransactionData{sender=payload[41..73], receiver=payload[105..137], token_mint=payload[73..105], amount=payload[1..9], from_chain_id=4}` at `PDA(["data_store", sender, current_count], AJnd)` and marks `txn_status` unexecuted. It never verifies who on BSC emitted the VAA (the BSC function lets any caller choose `sender`).

### 3. `create_transaction_sender_withdraw` validates only two account positions and never the instruction selector/account layout

`create_transaction_sender_withdraw(ctx, accs, data, sender, current_count)` builds a generic transaction stored in an attacker-created `Transaction` account (`program_id = zbcK`) and checks only:
- `!txn_status.executed`,
- `accs[7].pubkey == data_storage.token_mint`,
- `sender == data_storage.sender`,
- `accs[2].pubkey == find_program_address([sender, from_chain_id.to_be()], AJnd)`,
- `TokenAmount::try_from_slice(&data[8..]).amount == data_storage.amount` (8-byte u64).

It does **not** verify that `data[0..8]` is the `token_withdrawal` discriminator, nor that `accs` matches the `token_withdrawal` layout. Because VAA `token_mint` bytes are attacker-chosen via the BSC Messenger call, the attacker sets the VAA's `token_mint` field to the 32-byte SysvarRent pubkey so `accs[7] == RENT` passes. The attacker then supplies accounts for a completely different zbcK instruction, `instant_token_transfer(amount)`:
- `accs[0]` = `zebecVault` = `V_VIC` = `PDA([P_VIC], zbcK)`
- `accs[1]` = `destAccount` = attacker Solana wallet (unchecked by bridge)
- `accs[2]` = `sourceAccount` = `P_VIC` (required by bridge check; later signed by `execute_transaction` via `invoke_signed` seeds `[victim32, chain, bump]`)
- `accs[3]` = `withdrawData` = `PDA(["withdraw_token", P_VIC, mint], zbcK)`
- `accs[4..7]` = system, SPL Token, Associated Token, Rent
- `accs[8]` = actual SPL mint (`9gP2...`), never checked by bridge
- `accs[9]` = `pdaAccountTokenAccount` = ATA(`V_VIC`, mint) (victim vault)
- `accs[10]` = `destTokenAccount` = ATA(attacker wallet, mint)

`execute_transaction(eth_add=victim32, from_chain_id=4, current_count)` marks `pda_signer = P_VIC` as signer in `perform_cpi` and invokes zbcK `instant_token_transfer`. zbcK's `TokenInstantTransfer` constraints check `sourceAccount` is signer (passes via bridge PDA signature), `pdaAccountTokenAccount` is the associated token account of `zebecVault` (victim vault), and `destTokenAccount` is the associated token account of `destAccount` (attacker wallet), then calls SPL Token `Transfer` for the victim's full vault balance. The explicit action pays attacker's wallet, so this is a direct theft, not just stranded funds.

## Before / after state (victim `f674...`, mint `9gP2...`, snapshot slot 485,302,333)

| State | Before | After |
|---|---:|---:|
| Victim vault ATA `5TGB...` balance | `1,890,000` raw (0.0189 BNB) | `0` |
| Attacker ATA `Ek2b...` balance | `0` | `1,890,000` raw (0.0189 BNB) |
| Victim proxy `P_VIC` lamports | `16,897,360` (unchanged) | `16,897,360` |
| Victim vault `V_VIC` lamports | `890,880` | `890,880` |
| Bridge `current_count` for victim | existing count 29 → accepted `30` | `30`; `txn_status` burned; `Transaction.did_execute=true` |
| Attacker cost (not in simulation) | — | `0.002 BNB` arbiter fee + ~`0.01345 SOL` rent + base fees |

The PoC is a LiteSVM runtime simulation using the actual deployed ELF bytes for AJnd (`AsM8X5...` programdata) and zbcK (`5WZptw8...` programdata), cloned mainnet `emitter_acc`, `txn_count`, `P_VIC`, `V_VIC`, `vault_ata`, `withdrawData`, and mint accounts, and the exact synthetic `PostedVAA` account (`5xBKindNP7JV5oPfU5TdSk9yZRSrxaW9B65aNND8DPuj`, VAA hash `3470851c...`) that a real Wormhole VAA emitted by `F3Cc...` at sequence `987654321` would create at the core bridge PDA. It executes `store_msg → create_transaction_sender_withdraw → execute_transaction` and logs `Instruction: InstantTokenTransfer` + `Instruction: Transfer` with `success: true`, `vault_delta: -1890000`, `attacker_delta: +1890000`.

## Economics / gate

- **At-risk balances (all 13 bridge-derived zbcK vaults found from AJnd 63 + 2w1Q 51 `data_store` accounts at snapshot):** 0.11860001 Portal BNB = **$54.20** (at $457.07/BNB), 0.23911205 WSOL = **$14.24** (at $59.56/SOL), 199.90 old ZBC (unpriced/illiquid), 0.01 USDTbs (~$0.01), and ~0.0107 native SOL ($0.64); total ~**$69.09** at snapshot. These are only the bridge-derived vaults; normal user Zebec vaults (top 5 SOL accounts owned by zbcK) are not reachable through the bridge because their sourceAccount is not a bridge PDA.
- **Profitable proven AJnd subset (4 vaults with >0.002 BNB):** 0.05 + 0.01953334 + 0.0189 + 0.01 = **0.09843334 BNB = $44.99**.
- **Per-drain cost:** BSC Messenger requires `msg.value >= 0.002 BNB`; the 0.002 BNB is deposited as WETH to the Messenger contract and not returned = **$0.914**; Solana rent for per-VAA accounts (`Transaction` 9,465,600 + `processed_vaa` 1,002,240 + `data_storage` 2,032,320 + `txn_status` 953,520 lamports = 0.01345 SOL) = **$0.80**; BSC gas (~0.00001 BNB) + base fees ≈ $0.01. Total ≈ **$1.72 per vault/drain**. Four drains cost ≈ **$6.88**, net ≈ **+$38.11** before price drift; ZBC is ignored. The 0.001/0.0001 BNB dust vaults are below call cost and not worth draining.
- **Gate:** no privileged role, no capital lockup beyond the per-call fee/rent, no flash loan; only capital needed is the arbiter fee + rent (~$1.72 per drain). A drain needs one BSC message + one Solana transaction sequence per victim vault. Re-scan current balances before execution because balances can change and accounts/rent may change.
- **2w1Q (WSOL route):** holds 116.28 + 1.13 + 82.49 ZBC, 0.239 WSOL, 0.019 BNB across 2 vaults; its deployed program uses a newer `Xstream*` ABI and the old `create_transaction_sender_withdraw` selector returns `InstructionFallbackNotFound` in LiteSVM, so it is **not claimed as proven** here. The BSC Messenger emitter `0x5DcD...` has the same public source pattern.

## Why this is a true positive / controls

- Deployed AJnd ELF and deployed zbcK ELF are loaded directly from mainnet programData accounts; source zbcK matches `aacsspkt/zebec-anchor` logic (`process_instant_token_transfer` uses `zebec_vault` seeds `[source_account]`, `pda_account_token_account` ATA(zebec_vault), `dest_token_account` ATA(dest_account), and `create_transfer_token_signed` signed by `zebec_vault`).
- BSC Messenger source verified (`runtimeMatch: match`), live code on BSC RPC, `process_instant_token_transfer` selector present, `_wormhole.messageFee()=0`, `_arbiter_fee()=0.002 BNB`, no access control on the process function.
- Control: trying `create_transaction_instant_transfer` with destination token account owned by a different account fails with zbcK `ConstraintTokenOwner` (`dest_token_account` expected owner `Eh4kTS...` = `P_ATT`), confirming zbcK enforces its own authority constraints; the attacker path succeeds because it passes the attacker's own wallet as `destAccount` through the unchecked `create_transaction_sender_withdraw` entry. A no-VAA/invalid-VAA call cannot pass `store_msg` `VAAKeyMismatch`; a non-derived `accs[2]` fails `SenderDerivedKeyMismatch`; `accs[7] != data_storage.token_mint` fails `MintKeyMismatch`.

## Risks / limitations

- The snapshot victim `f674...` vault has only 0.0189 BNB; the largest AJnd vault is 0.05 BNB. Absolute value is modest (~$69 total across bridge-derived vaults) and depends on live balances; do not claim more than snapshot.
- Need to post the signed VAA permissionlessly to Solana Wormhole core before calling `store_msg`; in LiteSVM the exact `PostedVAA` account was materialized at the correct PDA/hash. In a real run, the VAA sequence equals the Messenger `nonce++` value; `store_msg` uses a fresh `current_count` for that sender (existing AJnd `txn_count` + 1; 30 for victim at snapshot). No transaction was broadcast from this audit.
- Anyone can race to drain the same vault once they compute the same `sender` from public `data_store` accounts; the exploit is still net positive but per-vault first-mover.
- 2w1Q's newer ABI must be reverse-engineered separately; the BSC emitter `0x5DcD...` is public and its vaults hold ~$15+ in WSOL/ZBC/BNB, so it is a potential follow-up, not part of the proven finding.

## Reproduction

```bash
cd [local-workspace]/research/campaigns/remaining-defi-categories/waves/wave_28/work/zebec-network
python3 litesvm/exploit_direct_drain.py ajnd-f674-bnb
# -> JSON with success:true, vault_delta:-1890000, attacker_delta:1890000
```

No private keys, no signatures verified (LiteSVM disables sigverify for read-only simulation), no mainnet broadcasts.
