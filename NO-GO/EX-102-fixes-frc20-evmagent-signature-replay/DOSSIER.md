# Fixes frc20 / Fixes World — EVMAgent public signature replay drains entrusted accounts

- **Target:** `fixes-frc20` (queue rank 918, category Services, services-tools track, wave 19 / agent 9)
- **Chain:** Flow mainnet
- **Pinned block:** fork height `175300000` (state reads at sealed height `175307534`)
- **Verdict:** EXTRACTABLE — confidence HIGH
- **PoC:** `research/campaigns/remaining-defi-categories/waves/wave_19/work/fixes-frc20/fuzz/poc_evm_replay_test.cdc`
- **Reproduce:** `cd research/campaigns/remaining-defi-categories/waves/wave_19/work/fixes-frc20/fuzz && /tmp/flowcli/flow-cli test poc_evm_replay_test.cdc --output inline`

## Protocol and addresses

Fixes World is a Flow Cadence protocol at mainnet account
`0xd2abb5dbf5e08666` (38 verified contracts; 102 child accounts managed through
`FRC20AccountsPool`/HybridCustody: 25 `$` token FT accounts, 26 markets, 1
staking pool, 11 EVM agencies, 37 EVM entrusted accounts, 2 game worlds).
DefiLlama `fixes-frc20` TVL calls `FixesTVL.getAllTreasuryFlowValue()`:
63,104.24455727 FLOW at sealed 175307534 (FRC20 treasury pools 59,202.36312758
FLOW + FLOW lottery jackpot ~683.38 + platform staking reward 3,218.50222969).

Finding contracts/accounts:

| Role | Address |
|---|---|
| Fixes main account (EVMAgent contract) | `0xd2abb5dbf5e08666` |
| Agency for the PoC entrusted account | `0xe06b3e160d04ca42` (Agency resource owned by this child account) |
| Entrusted account drained in PoC | `0xb863a5c15d583baa` |
| Its EVM address (derived from pubkey) | `0xee488214a27c7eeb952833f443b1b2ce0e16f3c4` |
| Public creation tx exposing signature | `613ff8f7b4dbcefd6580c456a0a52081e5fba611a5953880b1b37b8f24898eb1` (block `84394222`, 2024-08-12) |

## Bug

`EVMAgent.Agency.verifyAndBorrowEntrustedAccount(methodFingerprint, params,
hexPublicKey, hexSignature, timestamp)` builds the signed message

```
op=<methodFingerprint>,params=<params joined by '|'>,address=<evmAddress>,timestamp=<timestamp>
```

and verifies it with `ETHUtils.verifySignature` (ECDSA secp256k1 + KECCAK-256
over the Ethereum `\x19Ethereum Signed Message:\n<len>` prefix). If valid, it
returns the **unrestricted** `auth(Storage, Contracts, Keys, Inbox,
Capabilities) &Account` of the entrusted account after charging a 0.01 FLOW
agency fee. The message does **not** bind:
- a nonce or consumed signature (no replay protection),
- an expiry / freshness bound on `timestamp` (timestamp is not checked against block time),
- the account capability or the action the caller may perform with the returned account.

The creation entry point `createSocialEntrustedAccount` verifies exactly the
same message format:

```
op=create-entrusted-account-by-social(String|String),params=<platform>|<platformId>,address=<evmAddress>,timestamp=<timestamp>
```

Therefore the **creation signature of any entrusted account** (which is
permanently public in the creation transaction arguments on Flow) is a valid
signature for `verifyAndBorrowEntrustedAccount` with
`methodFingerprint = "create-entrusted-account-by-social(String|String)"` and
`params = [platform, platformId]`. For EVM-keyed accounts the creation message
is `op=create-entrusted-account(),params=,address=...,timestamp=...`, which
matches `methodFingerprint = "create-entrusted-account()"` and `params = []`.

In addition, every legitimate `verifyAndBorrowEntrustedAccount` call for a
narrower action (e.g. `op=fixes-ft-trade-token-buy(Address|UFix64),params=...`)
also exposes a signature that replays to the same unrestricted account
reference. There is no per-account signature replay guard in `EntrustedStatus`
or `Agency`.

## Path

1. Attacker reads public creation tx `613ff8f7...` (Flowscan/Flow history) and
   obtains `platform="Fixes"`, `platformId="72b3407c-9bef-4246-84d6-876bcf3062fc"`,
   `hexPublicKey=9e6be579...`, `hexSignature=0b2b5a2d...`, `timestamp=1723462999885`,
   and event `NewEntrustedAccountCreated` showing
   `entrustedAccount=0xb863a5c15d583baa`, `byAgency=0xe06b3e160d04ca42`,
   `evmAddress=0xee488214a27c7eeb952833f443b1b2ce0e16f3c4`.
2. Attacker calls `EVMAgent.borrowAgency(0xe06b3e160d04ca42)` and then
   `agency.verifyAndBorrowEntrustedAccount("create-entrusted-account-by-social(String|String)",
   ["Fixes", "72b3407c-9bef-4246-84d6-876bcf3062fc"], hexPublicKey, hexSignature, 1723462999885)`.
   The signature verifies, 0.01 FLOW fee is charged to the entrusted account,
   and the unrestricted account reference is returned.
3. Attacker borrows `auth(FungibleToken.Withdraw) &FlowToken.Vault` from
   `/storage/flowTokenVault` of the returned account and withdraws its entire
   balance to their own receiver.

No private key, governance role, or special privilege is needed beyond the
public creation signature.

## Before / after state (fork at height 175300000)

Fork logs from `poc_evm_replay_test.cdc` (PASS):

| Metric | Before | After |
|---|---:|---:|
| Entrusted account `0xb863a5c15d583baa` FLOW | 40.00000000 | 0.00000000 |
| Attacker `0xA11CE` FLOW | 0.00100000 | 39.99100000 |
| Agency fee paid | 0 | 0.01000000 |
| Tx status | — | succeeded |

Across all 37 `EVMEntrustedAccount` child accounts at sealed 175307534:
50.77020056 FLOW total + 8,000 `fixes` FRC20 tokens (2 accounts with 4,000
each; benchmark 0.00020408 FLOW/token ≈ 1.63264 FLOW). EVM COA native balances
were 0 at the read; COA resources exist in the entrusted accounts and are
accessible through the same returned auth account.

## Economics

FLOW price at snapshot (DefiLlama coins API, 2026-12-23): **$0.01158/FLOW**.

- PoC single-account drain: `39.991 FLOW * $0.01158 = $0.4631` gross; only cost is Flow transaction fee (fractions of a cent) and the 0.01 FLOW agency fee already deducted from the victim balance.
- Total 37 entrusted accounts: `50.77020056 FLOW * $0.01158 = $0.5879` plus 8,000 fixes FRC20 (~`1.63264 FLOW = $0.0189`), total ≈ **$0.6068**.
- Gate: none beyond needing the public creation signature (available on-chain) and a Flow account/transaction. No capital lockup, no oracle, no flash loan, no governance threshold.

## Secondary unprivileged FRC20 finding (same protocol)

`FRC20Converter.SystemBurner.burnAndSend(ins, recipient)` is public via
`FRC20Converter.borrowSystemBurner()` and calls the account-gated
`FRC20Indexer.burnFromTreasury(ins)` without checking `tokenMeta.burnable`
(`burnFromTreasury` checks only `op=burn`, tick/amount, and holder balance).
Any non-`flows`/non-`fixes` tick can therefore be burned even when the token
was deployed with `burnable=false`. Separately, `FRC20Indexer.mint` does not
price `amt` against the inscription value; the minimum inscription cost is
~0.2156 FLOW per inscription (capped index term). Combining cheap minting with
the burnable bypass lets a fresh account mint and burn tokens to capture a
pro-rata share of the token treasury pool. At sealed 175307534 the best net
across open-supply tokens is ~0.796 FLOW (tick `ordinals`), with ~18.8 FLOW
total positive net across 113 tokens (~$0.22); this is real but small relative
to the EVMAgent replay finding. The `flows` and `fixes` ticks are excluded by
SystemBurner; `flows` is non-burnable and `fixes` is max-supplied.

## Risks / limitations

- The replay depends on the creation transaction remaining public (it is
  permanently in Flow history) and on the agency not adding nonce/expiry or
  signature-consumption tracking in a future contract update.
- `verifyAndBorrowEntrustedAccount` charges 0.01 FLOW from the entrusted
  account; if an account has < 0.01 FLOW the fee withdrawal reverts. The 40
  FLOW PoC account and other funded entrusted accounts satisfy this.
- EVM COA native balances were zero at the read; ERC-20/COA assets inside the
  entrusted accounts were not enumerated, so total loss may be higher.
- This is a protocol-contract finding at the Fixes main account; the Fixes
  `fixes-frc20` DefiLlama TVL only counts the treasury pools, but the
  entrusted accounts are protocol-managed child accounts in the same account
  tree and hold protocol-custodied value.

## Evidence / files

- `research/campaigns/remaining-defi-categories/waves/wave_19/work/fixes-frc20/fuzz/poc_evm_replay_test.cdc`
- `research/campaigns/remaining-defi-categories/waves/wave_19/work/fixes-frc20/fuzz/tx/replay_entrusted.cdc`
- `research/campaigns/remaining-defi-categories/waves/wave_19/work/fixes-frc20/flow/creation_tx_613ff8f7.json`
- `research/campaigns/remaining-defi-categories/waves/wave_19/work/fixes-frc20/flow/evmagent_replay_evidence.json`
- `research/campaigns/remaining-defi-categories/waves/wave_19/work/fixes-frc20/flow/entrusted_accounts.json`
- `research/campaigns/remaining-defi-categories/addresses/fixes-frc20.json`
- `research/campaigns/remaining-defi-categories/waves/wave_19/results/fixes-frc20.json`
