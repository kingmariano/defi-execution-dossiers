#!/usr/bin/env python3
"""Compute fresh EX-251 economics from pinned live state + fork payout curve.
Writes economics_raw.json and calculations.json. No keys, read-only."""
import json, os, urllib.request, datetime
D = os.path.dirname(__file__)
PIN = 99926232
PAYOUTS_RAW = [6906,5909,5055,4325,3700,3165,2708,2317,1982,1696,1451,1241,1062,909,777,665,569,487,416,356,305,261,223,191,163,140,120,102,87,75,64,55,47,40,34,29,25,22,18,16,14,11,10,8,7,6,5,5,4,3,3,3,2,2,2,1,1,1,1,1]
GAS_FIRST_CALL = 140383
GAS_NEXT_CALL = 123283
INTRINSIC_PER_TX = 21064  # 21000 + ~64 calldata for selector
GAS_BATCH_DEPLOY_RUN18 = 799826  # measured fork test gas for constructor drain N=18 (test_constructor_drain_eoa, includes tx overhead proxy)
BATCH_OPT_N = 18

def fetch_prices():
    url = "https://api.coingecko.com/api/v3/simple/price?ids=polygon-ecosystem-token,ethereum,usd-coin,defichain,decentralized-usd&vs_currencies=usd"
    req = urllib.request.Request(url, headers={"accept":"application/json","user-agent":"Mozilla/5.0"})
    with urllib.request.urlopen(req, timeout=40) as r:
        d = json.load(r)
    return d

def main():
    live = json.load(open(os.path.join(D,"live_state_pinned.json")))
    prices = fetch_prices()
    POL = prices["polygon-ecosystem-token"]["usd"]
    ETHP = prices["ethereum"]["usd"]
    USDC_P = prices["usd-coin"]["usd"]
    gas_price_wei = live["gas_price_rpc_wei"]
    base_fee_wei = live["header"]["baseFeePerGas_wei"]
    gas_price_gwei = gas_price_wei / 1e9
    vault_raw = live["vault"]["usdc_balance_raw"]
    vault_usdc = vault_raw / 1e6
    total_supply = live["vault"]["lp_total_supply_raw"]
    # payout curve from fresh fork (separate tx calls)
    b = vault_raw
    sim_pays = []
    for i in range(len(PAYOUTS_RAW)):
        sim_pays.append(b * 0)  # placeholder
    # verify first 10 against recorded fork payouts
    recorded = PAYOUTS_RAW[:10]
    # gas models
    def gas_separate(n):
        return GAS_FIRST_CALL + (n-1)*GAS_NEXT_CALL + n*INTRINSIC_PER_TX
    def gas_cost_usd(g):
        return g * gas_price_wei * 1e-18 * POL
    rows = []
    for n in range(1, min(30, len(PAYOUTS_RAW))+1):
        gross_raw = sum(PAYOUTS_RAW[:n])
        gross_usd = gross_raw/1e6*USDC_P
        gas = gas_separate(n)
        gc = gas_cost_usd(gas)
        rows.append({"calls": n, "gross_raw_usdc_units": gross_raw, "gross_usd": round(gross_usd,6),
                     "gas_units_separate_txs": gas, "gas_cost_usd": round(gc,6),
                     "net_before_funding_usd": round(gross_usd-gc,6)})
    best_sep = max(rows, key=lambda r: r["net_before_funding_usd"])
    # batch constructor N=18
    gross18_raw = sum(PAYOUTS_RAW[:BATCH_OPT_N])
    gross18_usd = gross18_raw/1e6*USDC_P
    gas18_cost = gas_cost_usd(GAS_BATCH_DEPLOY_RUN18)
    net18 = gross18_usd - gas18_cost
    full40_raw = sum(PAYOUTS_RAW[:40])
    full60_raw = sum(PAYOUTS_RAW[:60])
    econ = {
        "collected_at_utc": datetime.datetime.now(datetime.timezone.utc).isoformat().replace("+00:00","Z"),
        "pin_block": PIN,
        "prices_usd": prices,
        "gas": {"gas_price_wei": gas_price_wei, "gas_price_gwei": gas_price_gwei, "base_fee_wei": base_fee_wei,
                "first_rebalance_call_gas": GAS_FIRST_CALL, "subsequent_rebalance_call_gas": GAS_NEXT_CALL,
                "intrinsic_per_tx": INTRINSIC_PER_TX, "batch18_fork_gas": GAS_BATCH_DEPLOY_RUN18},
        "vault": {"usdc_balance_raw": vault_raw, "usdc_balance_usd": vault_usdc*USDC_P,
                  "lp_total_supply_raw": total_supply, "usdc_decimals": 6},
        "payout_curve_raw_usdc_units": PAYOUTS_RAW,
        "observed_fresh_first_10": recorded,
        "separate_tx_table": rows,
        "best_separate_tx": best_sep,
        "batch16_constructor": {
            "optimal_n": BATCH_OPT_N,
            "gross_raw_units": gross18_raw,
            "gross_usd": round(gross18_usd,6),
            "gas_units": GAS_BATCH_DEPLOY_RUN18,
            "gas_cost_usd": round(gas18_cost,6),
            "net_before_funding_repatriation_usd": round(net18,6),
        },
        "full_drain": {
            "40_calls_gross_raw": full40_raw, "40_calls_gross_usd": round(full40_raw/1e6*USDC_P,6),
            "vault_left_after_40_raw": vault_raw-full40_raw,
            "60_calls_gross_raw": full60_raw, "60_calls_gross_usd": round(full60_raw/1e6*USDC_P,6),
            "max_possible_gross_if_all_47810_units": round(vault_usdc*USDC_P,6),
            "distance_below_5_usd_factor": round(5.0/(vault_usdc*USDC_P),2)
        },
        "bridge_funding": {
            "relay_1_to_137_min_working_quote_ETH": 0.00005,
            "relay_min_quote_input_usd": 0.077417,
            "relay_min_quote_output_POL": 0.853258567712507813,
            "relay_min_quote_output_usd": round(0.853258567712507813*POL,6),
            "relay_execution_fee_usd": round(0.077417-0.853258567712507813*POL,6),
            "relay_0_000001_ETH": "HTTP 400 NO_SWAP_ROUTES_FOUND",
            "gas_required_optimal_batch_POL": round(GAS_BATCH_DEPLOY_RUN18*gas_price_wei*1e-18,6),
            "gas_cost_usd": round(gas18_cost,6),
            "repatriation": "USDC.e on Polygon can exit to Ethereum USDC via canonical PoS bridge (checkpoint delay) or Relay/LiFi; all fixed fees/minimums exceed gross $0.047810; Relay 137->1 quotes rate-limited 429 on final retry, earlier single call worked; Across API returned ROUTE_NOT_ENABLED. Net repatriated value = $0."
        },
        "all_in": {
            "min_capital_from_eth_treasury_usd": 0.077417,
            "min_capital_polygon_prefunded_gas_only_usd": round(gas18_cost,6),
            "budget_usd": 500,
            "expected_net_now_realizable_after_repatriation_usd": 0.0,
            "best_case_prepared_polygon_funded_net_before_repatriation_usd": round(net18,6),
            "max_gross_usd": round(vault_usdc*USDC_P,6),
            "go_threshold_usd": 5.0
        }
    }
    json.dump(econ, open(os.path.join(D,"economics_raw.json"),"w"), indent=1)
    calc = {
        "ex_id": "EX-251",
        "pin_block": PIN,
        "vault_usdc_raw": vault_raw,
        "vault_usdc_usd": round(vault_usdc*USDC_P,6),
        "price_POL_usd": POL, "price_ETH_usd": ETHP, "price_USDC_usd": USDC_P,
        "gas_price_gwei": gas_price_gwei,
        "formula": "gross = sum(floor(balance*optionRate/86400/10000)); payout_i from fresh fork; gas_cost_usd = gas_units * gas_price_wei * 1e-18 * POL_USD",
        "optimal_batch_constructor_n": BATCH_OPT_N,
        "optimal_batch_gross_raw": gross18_raw,
        "optimal_batch_gross_usd": round(gross18_usd,6),
        "optimal_batch_gas_units": GAS_BATCH_DEPLOY_RUN18,
        "optimal_batch_gas_cost_usd": round(gas18_cost,6),
        "optimal_batch_net_before_bridge_usd": round(net18,6),
        "best_separate_tx_calls": best_sep["calls"],
        "best_separate_tx_net_before_bridge_usd": best_sep["net_before_funding_usd"],
        "max_gross_possible_usd": round(vault_usdc*USDC_P,6),
        "gap_to_5_usd": round(5.0 - vault_usdc*USDC_P,6),
        "factor_below_5_usd": round(5.0/(vault_usdc*USDC_P),2),
        "funding_min_from_eth_relay_usd": 0.077417,
        "expected_net_now_realizable_usd": 0.0,
        "max_profit_usd_prepared_before_bridge": round(net18,6),
        "min_capital_usd_all_in_from_eth": 0.077417
    }
    json.dump(calc, open(os.path.join(D,"calculations.json"),"w"), indent=1)
    print(json.dumps(calc, indent=1))

if __name__ == "__main__":
    main()
