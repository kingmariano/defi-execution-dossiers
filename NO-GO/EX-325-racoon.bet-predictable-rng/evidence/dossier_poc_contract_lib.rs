use cosmwasm_std::{
    entry_point, to_binary, Binary, DepsMut, Env, MessageInfo, Reply, Response, StdError, StdResult,
    SubMsg, WasmMsg, QueryRequest, WasmQuery, Uint128,
};
use serde::{Deserialize, Serialize};

#[derive(Serialize, Deserialize, Clone, Debug, PartialEq)]
pub struct InstantiateMsg {
    pub router: String,
    pub game: String,
    pub specific: String,
}

#[derive(Serialize, Deserialize, Clone, Debug, PartialEq)]
pub struct Pending {
    pub game: String,
    pub block: u64,
}

#[derive(Serialize, Deserialize, Clone, Debug, PartialEq)]
#[serde(rename_all = "snake_case")]
enum GameQuery {
    GetJob { player: String, block: u64 },
}

#[derive(Serialize, Deserialize, Debug)]
struct JobResp {
    #[serde(default)]
    game_output: Option<CoinFlipWrap>,
}

#[derive(Serialize, Deserialize, Debug)]
struct CoinFlipWrap {
    coin_flip: CoinFlipOut,
}

#[derive(Serialize, Deserialize, Debug)]
struct CoinFlipOut {
    amount_won: Uint128,
}

#[entry_point]
pub fn instantiate(
    deps: DepsMut,
    env: Env,
    info: MessageInfo,
    msg: InstantiateMsg,
) -> StdResult<Response> {
    if info.funds.is_empty() {
        return Err(StdError::generic_err("need funds"));
    }
    deps.storage.set(
        b"pending",
        &to_binary(&Pending {
            game: msg.game.clone(),
            block: env.block.height,
        })?,
    );
    let play = format!(
        "{{\"play\":{{\"game\":\"coin_flip\",\"specific\":\"{}\"}}}}",
        msg.specific
    );
    let sub = SubMsg::reply_on_success(
        WasmMsg::Execute {
            contract_addr: msg.router,
            msg: Binary::from(play.as_bytes()),
            funds: info.funds,
        },
        1,
    );
    Ok(Response::new().add_submessage(sub))
}

#[entry_point]
pub fn reply(deps: DepsMut, env: Env, msg: Reply) -> StdResult<Response> {
    if msg.id != 1 {
        return Err(StdError::generic_err("bad reply id"));
    }
    let pending: Pending = cosmwasm_std::from_slice(
        &deps
            .storage
            .get(b"pending")
            .ok_or_else(|| StdError::generic_err("no pending"))?,
    )?;
    let q = to_binary(&GameQuery::GetJob {
        player: env.contract.address.into_string(),
        block: pending.block,
    })?;
    let raw: Binary = deps.querier.query(&QueryRequest::Wasm(WasmQuery::Smart {
        contract_addr: pending.game,
        msg: q,
    }))?;
    let resp: JobResp = cosmwasm_std::from_slice(&raw)?;
    let won = resp
        .game_output
        .map(|w| w.coin_flip.amount_won)
        .unwrap_or(Uint128::zero());
    if won.is_zero() {
        return Err(StdError::generic_err("LOSE_REVERT amount_won=0"));
    }
    Ok(Response::new().add_attribute("amount_won", won.to_string()))
}
