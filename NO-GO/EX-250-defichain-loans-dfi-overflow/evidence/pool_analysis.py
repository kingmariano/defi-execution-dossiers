#!/usr/bin/env python3
"""Analyze fresh DeFiChain pools + exit routes for EX-250; writes pool_analysis.json and calculations.json."""
import json, os, datetime
D = os.path.dirname(__file__)
live = json.load(open(os.path.join(D,"live_state_pinned.json")))
ext = json.load(open(os.path.join(D,"exit_routes_raw.json")))
prices = ext["coingecko_prices"]["body"]
pools = live["listpoolpairs"]
toks = live["listtokens"]
sym = {k: t["symbol"] for k, t in toks.items()}
PFI = prices["defichain"]["usd"]
PDUSD = prices["decentralized-usd"]["usd"]
def usdprice(symbol):
    m = {"DFI":PFI,"DUSD":PDUSD,"USDT":prices["tether"]["usd"],"USDC":prices["usd-coin"]["usd"],
         "ETH":prices["ethereum"]["usd"],"BTC":prices["bitcoin"]["usd"],"MATIC":prices["polygon-ecosystem-token"]["usd"],
         "DOGE":prices["dogecoin"]["usd"],"LTC":prices["litecoin"]["usd"],"SOL":prices["solana"]["usd"],
         "SUI":prices["sui"]["usd"],"BCH":500.0,"DOT":2.5}
    return m.get(symbol, 0.0)

active=[]; disabled_dfi=[]; other=[]
for k,p in pools.items():
    rec={"id":k,"symbol":p["symbol"],"reserveA":p.get("reserveA"),"reserveB":p.get("reserveB"),
         "tokenA":sym.get(str(p.get("idTokenA"))),"tokenB":sym.get(str(p.get("idTokenB"))),
         "status":p.get("status"),"tradeEnabled":p.get("tradeEnabled"),"commission":p.get("commission")}
    if p.get("status") and p.get("tradeEnabled"):
        active.append(rec)
    elif str(p.get("idTokenA"))=="0" or str(p.get("idTokenB"))=="0":
        other_sym = rec["tokenA"] if str(p.get("idTokenB"))=="0" else rec["tokenB"]
        other_res = p.get("reserveA") if str(p.get("idTokenB"))=="0" else p.get("reserveB")
        dfi_res = p.get("reserveB") if str(p.get("idTokenB"))=="0" else p.get("reserveA")
        rec["other_symbol"]=other_sym; rec["other_reserve"]=other_res; rec["dfi_reserve"]=dfi_res
        rec["other_spot_usd"]=round((other_res or 0)*usdprice(other_sym),2)
        disabled_dfi.append(rec)
    else:
        other.append(rec)
active_dfipool = pools.get("367")
dusd_reserve = active_dfipool["reserveA"]; dfi_reserve = active_dfipool["reserveB"]
implied_dusd_usd = (dfi_reserve/dusd_reserve)*PFI
total_active_dusd = 0.0
for p in active:
    if p["tokenA"]=="DUSD": total_active_dusd += p["reserveA"]
    elif p["tokenB"]=="DUSD": total_active_dusd += p["reserveB"]
active_non_dusd = [p for p in active if p["tokenA"]!="DUSD" and p["tokenB"]!="DUSD"]
out = {
 "collected_at_utc": datetime.datetime.now(datetime.timezone.utc).isoformat().replace("+00:00","Z"),
 "pin": {"height": live["pin"]["height"], "hash": live["pin"]["bestblockhash"], "time": live["pin"]["header"]["time"],
         "subversion": live["getnetworkinfo"]["subversion"]},
 "prices_usd": prices,
 "pool_status": {
   "total_pools": len(pools),
   "active_status_true_and_tradeEnabled": len(active),
   "disabled_DFI_pools_count": len(disabled_dfi),
   "disabled_DFI_pools_tokens": [{"symbol":x["symbol"],"token":x["other_symbol"],"reserve":x["other_reserve"],
                                  "spot_usd":x["other_spot_usd"],"status":x["status"],"tradeEnabled":x["tradeEnabled"]} for x in sorted(disabled_dfi,key=lambda z:-z["other_spot_usd"])],
   "disabled_DFI_pools_spot_usd_sum": round(sum(x["other_spot_usd"] for x in disabled_dfi),2),
   "active_non_DUSD_pools": [p["symbol"] for p in active_non_dusd],
   "active_DUSD_total_reserve": round(total_active_dusd,4),
   "active_DUSD_total_at_coingecko_usd": round(total_active_dusd*PDUSD,2),
   "DUSD_DFI_pool": {"pool_id":"367","reserve_DUSD":dusd_reserve,"reserve_DFI":dfi_reserve,
                     "DUSD_implied_usd_from_pool": implied_dusd_usd,
                     "DUSD_side_valued_coingecko_usd": round(dusd_reserve*PDUSD,2),
                     "DFI_side_valued_usd": round(dfi_reserve*PFI,2)}
 },
 "loan_module": live["getloaninfo"],
 "oracle_state": {"total_prices": len(live["listprices"]),
                  "invalid_count": len([x for x in live["listprices"] if x.get("ok") == "no live oracles for specified request"]),
                  "states": sorted(set(str(x.get("ok")) for x in live["listprices"]))},
 "code_bug_source": {
   "repo":"https://github.com/DeFiCh/ain", "tag":"v4.2.5", "commit":"46064d06f61e4216a09cda5ce97ac80775a284d6",
   "balances_h_SumAllTransfers": "src/dfi/balances.h:265-271 loops sum.AddBalances(kv.second.balances) and discards returned Res",
   "accounts_cpp_AccountToAccount": "src/dfi/consensus/accounts.cpp:73-84 SubBalanceDelShares(from, SumAllTransfers(obj.to)); AddBalancesSetShares(obj.to)",
   "amount_h_SafeAdd": "src/amount.h:96-112 returns Res::Err('overflow') on int64 overflow",
   "poolpairs_cpp_Swap_status_check": "src/dfi/poolpairs.cpp:464 if (!status) return Res::Err('Pool trading is turned off!')",
   "consensus_poolpairs_UpdatePoolPair_auth": "src/dfi/consensus/poolpairs.cpp:104-156 HasGovOrFoundationAuth required to change status"
 },
 "exit_routes": {
   "metachain_rpc_dead": ext["metachain_endpoints"],
   "quantum_bridge_ethereum": ext["quantum_bridge_ethereum"],
   "cdfi_polygon_pool_reserve_usd": ext["cdfi_polygon_pool"]["body"].get("data",{}).get("attributes",{}).get("reserve_in_usd") if isinstance(ext["cdfi_polygon_pool"].get("body"),dict) else None,
   "coingecko_defichain_tickers_count": len(ext["coingecko_defichain_tickers"]["body"].get("tickers",[])),
   "coingecko_defichain_ticker_markets": [t["market"]["name"] for t in ext["coingecko_defichain_tickers"]["body"].get("tickers",[])],
   "note": "Only 3 DEX tickers for ERC-20/BEP-20 DFI (Uniswap V2 Ethereum, PancakeSwap BSC); no CEX ticker. Native DeFiChain DFI has no verified permissionless route to those tokens or to an exchange after MetaChain RPC failure and zero-balance Quantum bridge contracts."
 },
 "realizable_value_usd": 0.0,
 "nominal_upper_bound_if_DFI_had_exit_usd": round(dfi_reserve*PFI,2)
}
json.dump(out, open(os.path.join(D,"pool_analysis.json"),"w"), indent=1)
calc = {
 "ex_id":"EX-250","pin_height":live["pin"]["height"],"pin_hash":live["pin"]["bestblockhash"],
 "exploit_mint_per_tx_DFI": 92233720368.54775807,
 "token_symbols": {"DFI":"0","ETH":"1","BTC":"2","USDT":"3","USDC":"13","DUSD":"290"},
 "active_pools": len(active),
 "active_DUSD_reserve_total": round(total_active_dusd,4),
 "active_DUSD_value_at_coingecko_usd": round(total_active_dusd*PDUSD,2),
 "active_DUSD_DFI_pool": {"DUSD":dusd_reserve,"DFI":dfi_reserve,"DUSD_implied_usd":implied_dusd_usd,
                          "DFI_side_usd":round(dfi_reserve*PFI,2)},
 "disabled_DFI_pools_spot_usd_sum": round(sum(x["other_spot_usd"] for x in disabled_dfi),2),
 "realizable_usd": 0.0,
 "max_profit_usd": 0.0,
 "min_capital_usd_if_seeded_with_DFI": 0.00001,
 "min_capital_usd_from_eth_route": "UNVERIFIED/blocked: no permissionless ETH->native DFI route; MetaChain RPC dead, Quantum bridge zero balances, CoinGecko no CEX tickers",
 "seed_requirement": "1 sat DFI in sender account + small DFI UTXO for fee (approx 0.00001 DFI tx fee); payload debit 1 sat",
 "go_threshold_usd": 5.0
}
json.dump(calc, open(os.path.join(D,"calculations.json"),"w"), indent=1)
print(json.dumps(calc, indent=1))
print("disabled top", out["pool_status"]["disabled_DFI_pools_tokens"][:5])
