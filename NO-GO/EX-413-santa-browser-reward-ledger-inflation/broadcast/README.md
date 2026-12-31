# EX-413 Santa Browser Aptos reward-ledger inflation — guarded broadcast package

**Verdict: NO-GO** (points/cash ledger can be inflated permissionlessly, but every coin-moving path is admin-signer gated; protocol has 0 USDT/USDC and only 0.3160718 APT ≈ $0.105 total; off-chain BFF settlement is UNVERIFIED; realizable value $0).

This package is for audit/reproduction only. **Do not broadcast** unless you explicitly understand it moves zero coins.

## Addresses (Aptos mainnet, chain id 1)

- Package `rewards_system`: `0xa9bb3bd182a7b4d632c24299cbd0435450aca66a2180c1617ee823a66ec37266` (32 modules, upgrade_number 6, source_digest `1F919A7E8D1FEFF8A4B6D3B2EE2F9BA5BA61208AE92EB71D58519A448001E628`)
- Primary admin / treasury: same address
- Fresh pin: ledger version `8707924571`, block height `1288987122`, 2026-12-30T05:02:27Z

## Entry functions exercised (unprivileged)

1. `0xa9bb...::account_setup::santa_register(user: &signer, display_name: String)` — self-registers `RewardAccount`/`AccountData`.
2. `0xa9bb...::event_store::santa_points(user: &signer, points: vector<u64>, event_ids: vector<String>, event_types: vector<u8>, interaction_types: vector<u8>, metadata: vector<String>, timestamps: vector<u64>, batch_id: String)` — credits attacker-chosen points (`points * tier_multiplier / 100`).
3. Alternative public setters: `reward_account::set_points_balance`, `set_cash_balance`, `account_common::add_points`, `add_cash`, `reward_management::award_verification_bonus` (repeatable, +1000 each). None move coins.

Admin-gated paths (attacker cannot call): `reward_account::claim_rewards<CoinType>` (requires `PERMISSION_REWARDS` admin; primary admin must hold `RewardManagement`), `reward_tracking::convert`, `direct_admin_transfer_coins`, `reward_management::transfer_coins`.

## Env vars (names only; never commit values)

- `APTOS_REST_URL` — default `https://fullnode.mainnet.aptoslabs.com/v1`
- `APTOS_ACCOUNT_ADDRESS` — attacker address (must exist/funded with APT for gas)
- `APTOS_PRIVATE_KEY` — Ed25519 private key hex (broadcast only; read from env, never printed)
- `CONFIRM_BROADCAST` — must be `YES` for submit.sh
- `I_UNDERSTAND_NO_PAYOUT` — must also be `YES` for submit.sh (double guard)
- `SIMULATE` — optional `YES` to invoke `aptos move simulate` (requires aptos CLI profile)

## Exact commands (from `broadcast/`)

Read-only preflight (no key needed):

```bash
export APTOS_REST_URL="https://fullnode.mainnet.aptoslabs.com/v1"
./run.sh
python3 preflight.py
```

Optional CLI simulation (read-only; needs an Aptos CLI profile with a funded sender):

```bash
export APTOS_ACCOUNT_ADDRESS="<funded-aptos-address>"
SIMULATE=YES ./run.sh
```

Broadcast (explicit double confirmation; **NO-GO, moves 0 coins**):

```bash
export APTOS_REST_URL="https://fullnode.mainnet.aptoslabs.com/v1"
export APTOS_ACCOUNT_ADDRESS="<funded-aptos-address>"
export APTOS_PRIVATE_KEY="<ed25519-key>"
export CONFIRM_BROADCAST=YES
export I_UNDERSTAND_NO_PAYOUT=YES
./submit.sh
```

## Expected output / evidence

- Preflight prints `supported_coins=[]`, `total_coins_distributed=0`, `transfer_processed_events=0`, `admin_registry.total_admins=10`, then asserts these values; if any changed, it aborts for re-audit.
- Local Move tests: `evidence/aptos_move_test.log` — **6/6 PASS** (arbitrary santa_points, public setters, repeatable bonus, randomized batches, and control `claim_rewards` aborts `permission_denied(1)=0x50001`).
- Live balances (fresh): primary admin 29,707,180 octas APT (0.2970718 APT); 10 delegates total 1,900,000 octas (0.019 APT); 0 USDT; 0 USDC; total 0.3160718 APT ≈ **$0.1046**; still < $5 even if admin cooperated.

## Abort conditions

1. `source_digest` or package `upgrade_number` differs from audited (6, `1F919A...`) → abort, re-audit.
2. `ConversionConfig.supported_coins != []` → abort (coin conversion may have been enabled).
3. `RewardManagement.total_coins_distributed != 0` or `transfer_processed_events != 0` → abort, state changed.
4. Do not proceed expecting profit: `claim_rewards`/`convert`/transfer all require admin signer; attacker balance stays 0 coins.

## Private mempool / ordering

Aptos has **no public pending-transaction mempool or MEV relay**: it is a leader-based BFT chain where transactions are submitted via REST to a fullnode and forwarded to the validator mempool. There is no Flashbots/MEV Blocker style private endpoint. Mitigation: submit through your own fullnode/direct validator REST, single transaction, use nonce replay protection, verify expected failure/success via simulation; copycats observing forged points gain nothing because coin movement is admin-gated.

## Rollback / exit plan

There is nothing to roll back: the transactions only write `RewardAccount`/`AccountData` numbers. To exit, stop; no token position, no LP, no collateral, no lock. If the account was newly funded, residual APT stays in the account (no bridge back economically at ~$0.01–$0.10 scale).

## Explorer links

- Package account: https://explorer.aptoslabs.com/account/0xa9bb3bd182a7b4d632c24299cbd0435450aca66a2180c1617ee823a66ec37266?network=mainnet
- Package modules: https://explorer.aptoslabs.com/account/0xa9bb3bd182a7b4d632c24299cbd0435450aca66a2180c1617ee823a66ec37266/modules?network=mainnet
