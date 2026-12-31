# EX-118 source evidence excerpts

Source verified through GitHub `calculated-finance/calc` commit `a526f4c6fe73cf84f391124a2ff70367ec3244d4` and matching the live Osmosis code hashes (`code_575` sha256 `5857213f...a2f9b`, `code_884` sha256 `4e8ab7aa...0fba4`). Copies of the key functions were fetched to `/tmp/calc_src` and `/tmp/calc_repo` during this audit; the relevant logic:

`packages/shared/src/cw20.rs`:
```rust
pub fn from_cw20_receive_msg(
    deps: &Deps,
    info: MessageInfo,
    receive_msg: Cw20ReceiveMsg,
) -> StdResult<MessageInfo> {
    Ok(MessageInfo {
        sender: deps.api.addr_validate(receive_msg.sender.as_ref())?,
        funds: vec![Coin {
            amount: receive_msg.amount,
            denom: deps.api.addr_validate(info.sender.as_ref())?.to_string(),
        }],
    })
}
```
No check that `info.sender` is a trusted CW20 contract; `amount` is attacker-controlled (0 works), `denom` becomes caller address.

`contracts/dca/src/contract.rs`:
```rust
ExecuteMsg::Receive(receive_msg) => {
    let info = from_cw20_receive_msg(&deps.as_ref(), info, receive_msg.clone())?;
    let msg = from_json(receive_msg.msg)?;
    match msg {
        ExecuteMsg::Receive(_) => Err(ContractError::Std(... "nested receive not allowed")),
        _ => execute(deps, env, info, msg),
    }
}
```
Only recursion is blocked; UpdateConfig/UpdateVault/DisburseEscrow are dispatches with forged sender.

`contracts/dca/src/handlers/update_config.rs`: calls `assert_sender_is_admin(deps.storage, info.sender)?;` only — spoofing `receive_msg.sender=admin` passes and lets attacker set `executors`, `fee_collectors`, and `exchange_contract_address`.

`contracts/dca/src/handlers/update_vault.rs` lines ~42-50: `asset_sender_is_vault_owner(vault.owner.clone(), info.sender)?; assert_vault_is_not_cancelled(&vault)?;` — spoofing any non-cancelled vault owner can set `destinations=[attacker]`.

`contracts/dca/src/handlers/disburse_escrow.rs`: `assert_sender_is_executor(deps.storage, &env, &info.sender)?;`; loads vault; checks no due date (production code never calls `save_disburse_escrow_task`; grep confirms only tests call it, and raw task queries are empty); queries `get_twap_to_now(&deps.querier, config.exchange_contract_address, vault.get_swap_denom(), vault.target_denom, config.twap_period, vault.route)`; `let performance_fee = get_performance_fee(&vault, current_price)?; let amount_to_disburse = subtract(&vault.escrowed_amount, &performance_fee)?;`; sets escrow to zero; adds `get_disbursement_messages` (into_bank_msg to destinations) and `get_fee_messages` (to fee_collectors).

`contracts/dca/src/helpers/price.rs` queries the configured exchange with `QueryMsg::GetTwapToNow { swap_denom, target_denom, period, route }` and expects `Decimal`. We verified the live genuine exchange at code 884 returns `Decimal` for all 24 target vault pairs (raw `escrow_twap_checks.json`), so no custom exchange contract is needed. `perform_fee_rate()` for CompareToStandardDca is 20% (`contracts/dca/src/types/performance_assessment_strategy.rs` line 28); fee + disbursement always sum to escrow and both go to attacker-controlled addresses.

Live code-upload restriction: `/cosmwasm/wasm/v1/codes/params` at pin shows `code_upload_access.permission = AnyOfAddresses` with 20 addresses; admin is whitelisted but an unprivileged attacker is not, explaining why the live path must use the genuine exchange contract (and why the active-vault stored-route failure cannot be bypassed by deploying a new exchange contract).

Deployed-wasm harness evidence (separate `research/.../calc/fuzz/evidence/poc_output.log`, copied as `evidence/deployed_wasm_poc_output.log`) executed the actual `code_575.wasm` with a mocked attacker exchange and proved the forged Receive → UpdateConfig/UpdateVault/DisburseEscrow path sends the full escrow to the attacker. The live read-only chain simulation (`evidence/simulate_request.json` / `simulate_response.json`) proves the same path using the genuine exchange without any attacker contract.
