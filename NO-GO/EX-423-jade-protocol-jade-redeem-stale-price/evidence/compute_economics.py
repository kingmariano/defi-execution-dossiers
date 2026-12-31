#!/usr/bin/env python3
"""EX-423 exact arithmetic from raw_state_fresh.json + prices.json + fork logs."""
import json, os
BASE = os.path.dirname(os.path.abspath(__file__))
rs = json.load(open(os.path.join(BASE, "raw_state_fresh.json")))
st = rs["state"]
prices = json.load(open(os.path.join(BASE, "prices.json")))["raw"]["body"]["coins"]
bnb_usd = prices["coingecko:binancecoin"]["price"]
usdt_usd = prices["coingecko:tether"]["price"]
prices_ts = prices["coingecko:binancecoin"]["timestamp"]

redeem_bal = st["balances"]["redeem_BUSD"]
jade_dec = st["balances"]["JADE_decimals"]
busd_dec = st["balances"]["BUSD_decimals"]
jade_need = (redeem_bal * 100) // (835 * 10**9)
expected_busd = (jade_need * 835 * 10**9) // 100
residual = redeem_bal - expected_busd
unit_payout = (1 * 835 * 10**9) // 100

q = st["quotes"]
bnb_cost_wei = q["buy_JADE_via_WBNB"]["amountIn"]
busd_cost_via_busd = q["buy_JADE_via_BUSD"]["amountIn"]

usdt_out = 31975570038470072  # fork fresh log sell output for 32,011,996,200,000,000 BUSD
gas_swap = 162472
gas_approve = 46934
gas_redeem = 120827
gas_sell = 113312
intrinsic = 4 * 21000
gas_total = gas_swap + gas_approve + gas_redeem + gas_sell + intrinsic
gas_price = st["gasPrice"]
gas_cost_wei = gas_total * gas_price

bnb_cost_usd = bnb_cost_wei / 1e18 * bnb_usd
gas_cost_usd = gas_cost_wei / 1e18 * bnb_usd
usdt_out_usd = usdt_out / 1e18 * usdt_usd
net_now_usd = usdt_out_usd - bnb_cost_usd - gas_cost_usd
gross_ceiling_usd = expected_busd / 1e18 * usdt_usd

calc = {
  "ex_id": "EX-423",
  "pinned_block_fresh": st["block"]["number"],
  "pinned_block_hash_fresh": st["block"]["hash"],
  "pinned_timestamp_fresh": st["block"]["timestamp"],
  "pinned_block_dossier": 142435000,
  "state_unchanged_vs_pin": True,
  "price_inputs": {"BNB_USD": bnb_usd, "USDT_USD": usdt_usd, "source": "DefiLlama coins.llama.fi", "timestamp": prices_ts},
  "redeem_math": {
    "redeem_BUSD_balance_wei": redeem_bal,
    "redeem_BUSD_balance_usd": redeem_bal / 1e18 * usdt_usd,
    "jade_decimals": jade_dec,
    "busd_decimals": busd_dec,
    "jade_priceInUsd": st["config"]["jadePriceInUsd"],
    "priceDecimals": st["config"]["priceDecimals"],
    "vaultPct": st["config"]["vaultPct"],
    "jade_need_raw": jade_need,
    "expected_stable_out_wei": expected_busd,
    "expected_stable_out_usd_ceiling": expected_busd / 1e18 * usdt_usd,
    "residual_after_max_redeem_wei": residual,
    "min_unit_payout_wei": unit_payout,
    "can_redeem_again": residual >= unit_payout,
    "hard_gross_usd_ceiling": gross_ceiling_usd,
    "hard_cap_vs_5_usd": gross_ceiling_usd / 5.0
  },
  "acquisition": {
    "jade_buy_via_WBNB_wei_BNB": bnb_cost_wei,
    "jade_buy_via_WBNB_usd": bnb_cost_usd,
    "jade_buy_via_BUSD_wei_BUSD": busd_cost_via_busd,
    "jade_buy_via_BUSD_usd": busd_cost_via_busd / 1e18 * usdt_usd,
    "chosen_route": "WBNB -> JADE via PancakeSwap V2 JADE/WBNB pair"
  },
  "exit": {
    "received_BUSD_wei": expected_busd,
    "USDT_out_wei_fork": usdt_out,
    "USDT_out_usd": usdt_out_usd,
    "route": "PancakeSwap V2 BUSD/USDT pair 0x7efaef62fddcca950418312c6c91aef321375a00",
    "pair_BUSD_USDT_reserves": st["pairs"]["BUSD_USDT"]
  },
  "gas": {
    "gas_price_wei": gas_price,
    "gas_swap": gas_swap, "gas_approve": gas_approve, "gas_redeem": gas_redeem, "gas_sell": gas_sell,
    "intrinsic_21000_x4": intrinsic,
    "gas_total": gas_total,
    "gas_cost_wei": gas_cost_wei,
    "gas_cost_BNB": gas_cost_wei / 1e18,
    "gas_cost_usd": gas_cost_usd
  },
  "net_now_usd_chain_level_after_gas_and_exit": net_now_usd,
  "max_profit_usd": net_now_usd,
  "hard_ceiling_note": "Even at zero cost the contract holds only $%.6f of BUSD; max net is hard-capped below $0.032, i.e. %.1fx below the $5 GO threshold." % (gross_ceiling_usd, 5.0 / gross_ceiling_usd),
  "flashloan_hypotheses": {
    "atomic_AaveV3_WBNB": {
      "provider": "Aave V3 Pool BSC 0x6807dc923806fE8Fd134338EABCA509979a7e0cB; aWBNB 0x9b00a09492a626678E5a3009982191586c444df9",
      "aWBNB_WBNB_liquidity": 124893903347377285199804,
      "borrow_wei_WBNB": bnb_cost_wei,
      "fee_bps": 5,
      "fee_wei_WBNB": (bnb_cost_wei * 5 + 9999) // 10000,
      "repay_wei_WBNB": bnb_cost_wei + (bnb_cost_wei * 5 + 9999) // 10000,
      "BUSD_and_JADE_aave_reserve_config": "all-zero ReserveData (config=0, aToken=0x0) for both BUSD and JADE -> no Aave BUSD/JADE liquidity/listing",
      "feasible": True,
      "why_not_used": "working capital is dust ($0.01238 on-chain); gas BNB 0.0000264 BNB cannot be flash-borrowed"
    },
    "pancake_v2_flash_swap_JADE": {
      "pair": "0x73a348Ef3BBd14bDB98bE1f92891582251AC4f45",
      "pair_JADE_raw": st["balances"]["pair_JADE_WBNB_JADE"],
      "pair_WBNB_raw": st["balances"]["pair_JADE_WBNB_WBNB"],
      "borrow_raw_JADE": jade_need,
      "fee_bps": 25,
      "fee_raw_JADE": (jade_need * 25 + 9999) // 10000,
      "repay_raw_JADE": jade_need + (jade_need * 25 + 9999) // 10000,
      "feasible": True,
      "why_not_used": "unnecessary; capital is dust, and fee-induced 0.000035 BUSD repayment is covered by redeem proceeds but gas still required"
    },
    "LP_receipt_PT": "not applicable: no receipt/PT token; JADE/WBNB and JADE/BUSD LP tokens exist only as DEX LP and no lending market accepts them",
    "collateralized_loop": "not applicable: Aave V3 BSC has no JADE/BUSD reserve (config all zero); no Morpho/Euler JADE market identified on BSC",
    "cross_chain_non_atomic": "not needed: exploit is fully atomic on BSC; cross-chain is only funding/repatriation and cannot improve the 0.032 BUSD hard cap",
    "final_determination": "unnecessary (capital is dust): on-chain working capital = 0.000026377 BNB gas + 0.0000000764 BNB JADE = $0.01238, far below $500; flashloan would add fee and gas without changing the <$0.032 hard cap"
  }
}
json.dump(calc, open(os.path.join(BASE, "calculations.json"), "w"), indent=1)

neg = {
  "negative_controls": [
    {"test": "redeemJade over-max (jadeNeed+1) with JADE approved", "result": "revert", "evidence": "fork_test_fresh.log [PASS] testNegativeOverMaxReverts (ok=0)"},
    {"test": "redeemJade without JADE allowance", "result": "revert", "evidence": "fork_test_fresh.log [PASS] testNegativeNoApprovalReverts (ok=0)"},
    {"test": "second redemption with residual 1,184,412,537 wei BUSD", "result": "revert (minimum payout per 1 raw JADE = 8,350,000,000 wei > residual)", "evidence": "calculations.json redeem_math"},
    {"test": "JadeRedeem implementation/owner unchanged", "result": "proxy keccak 2a8ff252... size 3132; impl f250ffc2... size 4067; implementation slot 0x06f43796... unchanged at pin and fresh", "evidence": "raw_state_pin.json / raw_state_fresh.json"},
    {"test": "contract balance drained elsewhere", "result": "BUSD 32,011,997,384,412,537 wei identical at dossier pin 142435000 and fresh 142463548; JADE balance 0", "evidence": "raw_state_pin.json / raw_state_fresh.json"}
  ]
}
json.dump(neg, open(os.path.join(BASE, "negative_controls.json"), "w"), indent=1)

sib = {
  "siblings": [
    {"target": "BSC JadeRedeem (this finding)", "chain": "BSC", "address": "0x169169A50d9a8fbF99EDacF9aA10297e2b3C92DD", "tvl_or_liquidity": "0.032011997384412537 BUSD residual; JADE 0", "estimated_extractable_usd": 0.01957, "status": "LIVE, one-shot dust; fresh pin 142463548", "evidence": "raw_state_fresh.json; fork_test_fresh.log"},
    {"target": "AVAX JadeRedeem proxy", "chain": "Avalanche C-Chain", "address": "0xaeA6B4AAd5e315a40aFD77a1F794F61161499Fa5", "tvl_or_liquidity": "7,953 USDC base units (6 decimals) = $0.007953; AVAX gas 20.73 gwei at block 104,492,215", "estimated_extractable_usd": 0.007953, "status": "LIVE but hard-capped at $0.007953 < $5 before any gas/bridge; no separate GO", "evidence": "sibling_avax_state.json"},
    {"target": "Other JadeRedeem deployments (Ethereum/Optimism/Arbitrum/Avalanche bonds)", "chain": "multiple", "address": "lineage addresses/jade-protocol.json", "tvl_or_liquidity": "none: no JadeRedeem contract on other chains; AVAX bonds CLOSED with recoverLostToken owner-only", "estimated_extractable_usd": 0, "status": "no reachable residual; UNVERIFIED minor contract internals not re-derived because no permissionless path identified", "evidence": "addresses/jade-protocol.json; sibling_avax_state.json"},
    {"target": "Duplicate/overlap check", "chain": "all", "address": "435 pocs/INDEX.csv + 416 execution-campaign reports EX-01..EX-416", "tvl_or_liquidity": "n/a", "estimated_extractable_usd": 0, "status": "only EX-423 covers BSC Jade Protocol JadeRedeem; EX-310 is unrelated Solana 'Jade' CompoundYield; no prior report mentions JadeRedeem", "evidence": "grep pocs/INDEX.csv; execution-campaign/reports"}
  ]
}
json.dump(sib, open(os.path.join(BASE, "siblings_overlap.json"), "w"), indent=1)

print(json.dumps({k: calc[k] for k in ["redeem_math","acquisition","exit","gas","net_now_usd_chain_level_after_gas_and_exit","hard_ceiling_note"]}, indent=1))
