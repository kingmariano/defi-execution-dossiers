#!/usr/bin/env python3
"""EX-305 Crypto Lottery (Polygon/Celo/Avalanche) fresh-pin arithmetic."""
import json

PRICES = {"POL": 0.053927, "CELO": 0.04939245, "AVAX": 5.51, "ETH": 1542.18}
# Fresh pins and live state (see lottery_fresh_state.json)
CHAINS = {
    "polygon": {"chain_id": 137, "pin": 99926046, "balance": 5840000000000000000,
                 "ticket": 1000000000000000000, "payout": 10000000000000000000,
                 "spent": 4160000000000000000, "secret": 102, "unit": "POL",
                 "decimals": 18, "gas_price_wei": 275000000000, "gas_used": 1455733,
                 "price_usd": PRICES["POL"]},
    "celo": {"chain_id": 42220, "pin": 86693844, "balance": 1000000000000000000,
             "ticket": 1000000000000000000, "payout": 10000000000000000000,
             "spent": 9000000000000000000, "secret": 0, "unit": "CELO",
             "decimals": 18, "gas_price_wei": 202572379428, "gas_used": 1449791,
             "price_usd": PRICES["CELO"]},
    "avalanche": {"chain_id": 43114, "pin": 104415588, "balance": 100000000000000000,
                   "ticket": 50000000000000000, "payout": 500000000000000000,
                   "spent": 400000000000000000, "secret": 0, "unit": "AVAX",
                   "decimals": 18, "gas_price_wei": 20000000000, "gas_used": 1479267,
                   "price_usd": PRICES["AVAX"]},
}

out = {"prices_usd": PRICES, "chains": {}, "totals": {}}
totals = {"gross_usd": 0.0, "gas_usd": 0.0, "upfront_usd": 0.0, "net_after_gas_usd": 0.0}
for name, c in CHAINS.items():
    scale = 10 ** c["decimals"]
    gross_unit = c["balance"] / scale
    gross_usd = gross_unit * c["price_usd"]
    spent_unit = c["spent"] / scale
    spent_usd = spent_unit * c["price_usd"]
    gas_unit = c["gas_used"] * c["gas_price_wei"] / 1e18
    gas_usd = gas_unit * c["price_usd"]
    out["chains"][name] = {
        "chain_id": c["chain_id"], "pin_block": c["pin"], "unit": c["unit"],
        "lottery_balance_raw": str(c["balance"]), "lottery_balance_native": gross_unit,
        "ticket_price_raw": str(c["ticket"]), "payout_raw": str(c["payout"]),
        "secret_slot30": c["secret"],
        "attacker_spent_raw": str(c["spent"]), "attacker_spent_native": spent_unit,
        "gross_usd": round(gross_usd, 6),
        "gas_used_fork": c["gas_used"], "gas_price_wei": c["gas_price_wei"],
        "gas_native": gas_unit, "gas_usd": round(gas_usd, 6),
        "net_after_gas_usd": round(gross_usd - gas_usd, 6),
        "upfront_usd": round(spent_usd, 6),
        "min_capital_chain_with_gas_usd": round(spent_usd + gas_usd, 6),
        "loopable": False,
        "post_exploit_balance_raw": 0,
        "cl_token_dex_pairs": 0,
    }
    totals["gross_usd"] += gross_usd
    totals["gas_usd"] += gas_usd
    totals["upfront_usd"] += spent_usd
    totals["net_after_gas_usd"] += gross_usd - gas_usd

totals = {k: round(v, 6) for k, v in totals.items()}
totals["min_capital_all_three_usd"] = round(totals["upfront_usd"] + totals["gas_usd"], 6)
out["totals"] = totals

# Bridge notes: Across live suggested-fees quotes (evidence/across_quotes.json)
out["bridge_notes"] = {
    "across_eth_to_poly_usdc_1usd_relay_fee_usd": 0.004843,
    "across_poly_to_eth_usdc_1usd_relay_fee_usd": 0.011378,
    "across_eth_to_avax_usdc_1usd_relay_fee_usd": 0.021233,
    "across_avax_to_eth_usdc_1usd_relay_fee_usd": 0.011378,
    "across_celo_routes": "ROUTE_NOT_ENABLED at quote time; fallback Relay/LiFi/Squid or CEX",
    "lifi_relay_quote_status": "UNVERIFIED live quotes at 2026-12-30 (LiFi rate-limit 429 'retry in 1 hour'; Relay /quote 429 requires API key for /quote/v3). Route names and fallbacks documented in evidence/bridge_and_mempool_notes.md.",
    "estimated_roundtrip_bridge_fee_usd": 0.06,
    "reported_expected_net_after_gas_and_est_bridge_usd": round(totals["net_after_gas_usd"] - 0.06, 4),
    "reported_max_gross_usd": round(totals["gross_usd"], 4),
}

# Flashloan hypotheses (see lender_liquidity_reads.txt)
out["flashloan"] = {
    "decision": "unnecessary (capital is dust/under budget with exact numbers)",
    "upfront_total_all_chains_usd": round(totals["upfront_usd"], 4),
    "min_capital_total_with_gas_usd": totals["min_capital_all_three_usd"],
    "budget_usd": 500,
    "atomic_native_flashloan": {
        "polygon": "feasible: Aave V3 aWPOL liquidity 28,370,178.27 WPOL (5bps) and Balancer V2 Vault 877,379.84 WPOL (0%); unnecessary for $0.22",
        "avalanche": "feasible: Aave V3 aWAVAX liquidity 10,142,671.25 WAVAX (5bps); unnecessary for $2.20",
        "celo": "no Aave V3 pool at canonical address; Balancer vault wrapped CELO 0.000429 < 9 CELO needed; self-fund dust $0.44",
    },
    "acquisition_only": "not needed; required native ticket+topup is $0.22/$0.44/$2.20 per chain and is recovered in the same tx",
    "lp_receipt_pt_flashloan": "not applicable: no LP/receipt/PT token is used by the exploit",
    "flashloan_plus_collateralized_loop": "not applicable: no collateral/leverage loop; single-shot drain of pre-existing native balance; not repeatable",
    "cross_chain_non_atomic": "exploit is atomic per chain; no multi-block lock or cross-chain leg inside exploit",
}

print(json.dumps(out, indent=1))
