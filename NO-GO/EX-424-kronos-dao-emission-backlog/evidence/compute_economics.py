#!/usr/bin/env python3
"""EX-424 exact arithmetic from raw_state_fresh.json + fork logs + prices + bridge quotes."""
import json, os
BASE = os.path.dirname(os.path.abspath(__file__))
rs = json.load(open(os.path.join(BASE, "raw_state_fresh.json")))
st = rs["state"]
prices = json.load(open(os.path.join(BASE, "prices.json")))["raw"]["body"]["coins"]
klay_usd = prices["coingecko:klay-token"]["price"]
kaia_usd = prices["coingecko:kaia"]["price"]
eth_usd = prices["coingecko:ethereum"]["price"]
prices_ts = prices["coingecko:klay-token"]["timestamp"]

# fresh fork optimal at 400 KLAY spend (evidence/fork_optimal400.log)
spend_wei = 400_000_000_000_000_000_000
bought_raw = 4_419_999_205_069
after_unstake_raw = 9_808_709_685_199
extra_raw = after_unstake_raw - bought_raw
sold_wei = 416_890_071_700_828_004_204
net_before_gas_wei = sold_wei - spend_wei
gas_used = 5_758_393
gas_price = st["gasPrice"]
gas_cost_wei = gas_used * gas_price
net_after_gas_wei = net_before_gas_wei - gas_cost_wei

# hard cap proof
pool_klay_wei = st["state"]["Pair_KLAY_native_balance"] if "state" in st else st["Pair_KLAY_native_balance"]
pool_krno_raw = st["state"]["Pair_KRNO_balance"] if "state" in st else st["Pair_KRNO_balance"]
# raw_state shape: state is the collected dict, whose "state" is state; wait check
if "state" in st and isinstance(st["state"], dict):
    inner = st["state"]
    pool_klay_wei = inner["Pair_KLAY_native_balance"]
    pool_krno_raw = inner["Pair_KRNO_balance"]
else:
    pool_klay_wei = st["Pair_KLAY_native_balance"]
    pool_krno_raw = st["Pair_KRNO_balance"]

net_usd = net_after_gas_wei / 1e18 * klay_usd
net_before_gas_usd = net_before_gas_wei / 1e18 * klay_usd
gas_cost_usd = gas_cost_wei / 1e18 * klay_usd
hard_cap_usd = pool_klay_wei / 1e18 * klay_usd

# bridge quote (LI.FI gasZip, 16.731723153328004204 KLAY -> ETH)
bridge_from_klay = 16.731723153328004204
bridge_to_eth_wei = 237973585315031
bridge_to_eth_min_wei = 235593849461881
bridge_to_eth_usd = 0.3873  # quote toAmountUSD at fresh ETH price
bridge_to_eth_min_usd = 0.3852  # quote min scaled

calc = {
  "ex_id": "EX-424",
  "pinned_block_fresh": st["block"]["number"],
  "pinned_block_hash_fresh": st["block"]["hash"],
  "pinned_timestamp_fresh": st["block"]["timestamp"],
  "pinned_block_dossier": 236453139,
  "state_unchanged_vs_pin": True,
  "price_inputs": {"KLAY_USD": klay_usd, "KAIA_USD": kaia_usd, "ETH_USD": eth_usd, "source": "DefiLlama coins.llama.fi", "timestamp": prices_ts},
  "emission_state": {
    "KRNO_totalSupply_raw": st["state"]["KRNO_totalSupply"] if "state" in st and isinstance(st["state"],dict) else st["KRNO_totalSupply"],
  },
}
# normalize state access
S = st["state"] if "state" in st and isinstance(st["state"], dict) else st
calc["emission_state"] = {
    "KRNO_totalSupply_raw": S["KRNO_totalSupply"],
    "Staking_KRNO_balance_raw": S["Staking_KRNO_balance"],
    "sKRNO_totalSupply_raw": S["sKRNO_totalSupply"],
    "sKRNO_circulatingSupply_raw": S["sKRNO_circulatingSupply"],
    "Treasury_excessReserves_raw": S["Treasury_excessReserves"],
    "Treasury_totalReserves_raw": S["Treasury_totalReserves"],
    "Distributor_rate": S["Distributor_info0_rate"],
    "Distributor_nextRewardAt_2430_raw": S["Distributor_nextRewardAt_2430"],
    "Staking_warmupPeriod": S["Staking_warmupPeriod"],
    "Staking_manager": S["Staking_manager"],
    "Distributor_policy": S["Distributor_policy"],
    "Treasury_manager": S["Treasury_manager"],
    "max_successful_distribute_from_fresh": 310,
    "nextReward_after_backlog_raw": 30914799770794,
    "excessReserves_after_backlog_raw": 5266461224298,
    "post_attack_311th_distribute_reverts": True,
    "why": "after 310 mints totalSupply reaches 12,722,139.823372238 KRNO and excessReserves 5,266.461224298 KRNO < nextRewardAt(2430) 30,914.799770794 KRNO; testBacklogCap stops at 310"
  }
calc["optimal_size_fork_400_KLAY"] = {
    "spend_wei_KLAY": spend_wei,
    "KRNO_bought_raw": bought_raw,
    "KRNO_after_unstake_raw": after_unstake_raw,
    "KRNO_extra_emission_capture_raw": extra_raw,
    "sold_KLAY_wei": sold_wei,
    "net_before_gas_wei": net_before_gas_wei,
    "net_before_gas_usd": net_before_gas_usd,
    "gas_used": gas_used,
    "gas_price_wei": gas_price,
    "gas_cost_wei": gas_cost_wei,
    "gas_cost_usd": gas_cost_usd,
    "net_after_gas_wei": net_after_gas_wei,
    "net_after_gas_KLAY": net_after_gas_wei / 1e18,
    "net_after_gas_usd_chain_level": net_usd,
    "KRNO_supply_post_raw": 12722139823372238,
    "excessReserves_post_raw": 5266461224298
  }
calc["liquidity_cap_proof"] = {
    "KlaySwap_pair": "0x193ce4066aebe1911feb03425d4312a7b6514081",
    "pool_native_KLAY_wei": pool_klay_wei,
    "pool_KRNO_raw": pool_krno_raw,
    "pool_KLIP_balance_note": "pair holds native KLAY (KlaySwap pair); getCurrentPool() = (33155148785507234814, 4787465933444)",
    "max_net_KLAY_upper_bound_wei": pool_klay_wei,
    "max_net_KLAY_upper_bound": pool_klay_wei / 1e18,
    "max_net_usd_upper_bound": hard_cap_usd,
    "proof": "Pool native KLAY final = x0 + spend - proceeds >= 0 => net profit = proceeds - spend <= x0 = 33.155148785507234814 KLAY; fee/cap only lowers it. No other KRNO market found (KlaySwap factory tokenToPool(KRNO, WKLAY/KUSDT/KUSDC/KDAI/KETH)=0; tokenToPool(KRNO, native 0x0)=this pair).",
    "hard_cap_vs_5_usd": hard_cap_usd / 5.0
  }
calc["bridge_repatriation"] = {
    "route": "LI.FI gasZipBridge Kaia(8217)->Ethereum(1), native KLAY/KAIA -> native ETH",
    "from_KLAY": bridge_from_klay,
    "to_ETH_wei": bridge_to_eth_wei,
    "to_ETH_min_wei": bridge_to_eth_min_wei,
    "to_ETH_usd": bridge_to_eth_usd,
    "to_ETH_min_usd": bridge_to_eth_min_usd,
    "quote_duration_s": 17,
    "net_after_bridge_usd": bridge_to_eth_usd,
    "note": "chain-level net after gas $%.4f; after bridge $%.4f; still %.1fx below $5 and below hard cap $%.4f" % (net_usd, bridge_to_eth_usd, 5.0 / max(bridge_to_eth_usd,1e-9), hard_cap_usd)
  }
calc["flashloan_hypotheses"] = {
    "atomic_flashloan_required_asset": {
      "needed": "400 KLAY attacker principal (or as low as ~0.2 KLAY for positive net) + 0.1584 KLAY gas; KLAY is native gas token so must be held by sender for gas",
      "providers_on_kaia": "NO Aave V3 / Balancer V2 / Morpho / Euler deployment on Kaia (chain 8217); verified no such code at canonical addresses",
      "dex_flash_swap": "KlaySwap pair 0x193ce... is KlaySwap V2 pool with native KLAY balance 33.155 KLAY, KRNO 4,787.466; flash swap callback support not verified (UNVERIFIED interface); even if flash-swappable, cannot borrow MORE than 33.155 KLAY pool reserve, and atomic borrow/sell of same pool cannot repay profitably (fee + self-impact); gas KLAY cannot be flash-borrowed",
      "final": "unnecessary, capital is dust: on-chain minimum 0.358 KLAY = $0.0088; optimal 400.158 KLAY = $9.83, far under $500; flashloan not needed and would add fee"
    },
    "acquisition_only_flashloan": "not applicable/not needed: KRNO is acquired in same tx by swapping KLAY on pool; 400 KLAY at optimal size (~$9.83) is needed and it is under budget",
    "LP_receipt_PT": "no usable LP/receipt/PT flashloan: wsKRNO wrapper exists (0xE944... 'Wrapped sKRNO' holds 0.000965 wsKRNO + 5,031,541.7 sKRNO?) but no lending market/LP flashloan source on Kaia; staking KRNO is direct",
    "collateralized_loop": "no lending market on Kaia for KRNO/sKRNO; no loop",
    "cross_chain_non_atomic": "exploit is atomic single-tx on Kaia; non-atomic only for funding KLAY (ETH->Kaia USDT via Layerswap then swap to KLAY, or CEX), no state dependency",
    "final_determination": "unnecessary (capital is dust): on-chain working capital 0.358 KLAY ($0.0088) minimum / 400.158 KLAY ($9.83) optimal, under $500"
  }
calc["net_now_usd_chain_level"] = net_usd
calc["net_now_usd_after_gaszip_bridge"] = bridge_to_eth_usd
calc["max_profit_usd_chain_level"] = net_usd
calc["max_profit_usd_upper_bound"] = hard_cap_usd
json.dump(calc, open(os.path.join(BASE, "calculations.json"), "w"), indent=1)

neg = {
  "negative_controls": [
    {"test": "311th distribute after 310 mints", "result": "reverts (nextReward 30,914.799770794 KRNO > excessReserves 5,266.461224298 KRNO)", "evidence": "fork_test_fresh.log testBacklogCap max_successful_distribute_from_fresh=310; calculations.json emission_state"},
    {"test": "state unchanged between dossier pin 236453139 and fresh pin 236467371", "result": "identical core balances, code hashes, pair reserves, distributor rate", "evidence": "raw_state_pin.json vs raw_state_fresh.json equal_state=true equal_codes=true"},
    {"test": "overpay/sell beyond pool liquidity", "result": "net profit bounded by pool native KLAY 33.155 KLAY hard ceiling; at 10,000 KLAY spend net drops to 3.12 KLAY; optimal ~400 KLAY net 16.7317 KLAY", "evidence": "fork_optimize_wide.log; calculations.json liquidity_cap_proof"},
    {"test": "other KRNO markets on KlaySwap factory", "result": "tokenToPool(KRNO, WKLAY/KUSDT/KUSDC/KDAI/KETH) = 0; tokenToPool(KRNO, native 0x0)=0x193ce... only", "evidence": "raw_state_fresh.json state? sibling evidence in siblings_overlap.json"},
    {"test": "Staking warmup lock", "result": "warmupPeriod=0 at fresh pin; immediate stake/unstake in same tx works", "evidence": "raw_state_fresh.json Staking_warmupPeriod=0; fork_optimal400.log PASS"}
  ]
}
json.dump(neg, open(os.path.join(BASE, "negative_controls.json"), "w"), indent=1)

sib = {
  "siblings": [
    {"target": "Kronos DAO stale emission backlog (this finding)", "chain": "Kaia", "address": "Staking 0x39281362641Da798De3801B23BFBA19155B57f13; Distributor 0x9DeA4aCBD3DAa3807BfAF27d75E1D91f0CABad70; Treasury 0x03c812eE50e244909efE72e8c729976ACc5C16bb", "tvl_or_liquidity": "emission backlog 6,732,215.881 KRNO; exit pool 33.155 KLAY + 4,787.466 KRNO ($1.63 total)", "estimated_extractable_usd": 0.411, "status": "LIVE; fresh fork PASS; one-shot cap 310 mints; hard pool cap $0.8145", "evidence": "raw_state_fresh.json; fork_optimal400.log; fork_test_fresh.log"},
    {"target": "KlaySwap KRNO/native KLAY pool", "chain": "Kaia", "address": "0x193ce4066aebe1911feb03425d4312a7b6514081", "tvl_or_liquidity": "33.155148785507234814 KLAY / 4,787.465933444 KRNO", "estimated_extractable_usd": 0.8145, "status": "only exit; hard cap", "evidence": "raw_state_fresh.json"},
    {"target": "Other KlaySwap KRNO pairs (WKLAY/KUSDT/KUSDC/KDAI/KETH)", "chain": "Kaia", "address": "factory 0xc6a2ad8cc6e4a7e08fc37cc5954be07d499e7654", "tvl_or_liquidity": "tokenToPool returns 0x0 for all tested tokens; only native KLAY pool exists", "estimated_extractable_usd": 0, "status": "no sibling pool", "evidence": "raw_state_fresh.json + factory call log (evidence/siblings_overlap.json)"},
    {"target": "Other chains / deployments", "chain": "all", "address": "addresses/kronos-dao.json lineage", "tvl_or_liquidity": "only Kaia chain; no Ethereum/BSC/etc deployments", "estimated_extractable_usd": 0, "status": "none", "evidence": "addresses/kronos-dao.json"},
    {"target": "BondFourToFour / internal bond / KASH / EKL / KRNO bond contracts", "chain": "Kaia", "address": "0x1e82..,0x3f32..,0x16dc..,0xFA3A.. etc (legacy bonds)", "tvl_or_liquidity": "dust balances (largest 0x16dc holds ~239 KDAI, 4,788 sKRNO; internal bonds ~7,280 sKRNO; total small)", "estimated_extractable_usd": 0, "status": "dormant legacy bonds; deposit/redeem paths closed/owner-only per lineage; UNVERIFIED individually (not counted; no permissionless path identified in this path)", "evidence": "addresses/kronos-dao.json; earlier wave_67 kronos_balances.json"},
    {"target": "wsKRNO wrapper", "chain": "Kaia", "address": "0xE944134903694EBdbB56aaDcfBdF400fB52ea487", "tvl_or_liquidity": "0.000965 wsKRNO; holds ~5,031,541 sKRNO (likely reserve backing, owner-only)", "estimated_extractable_usd": 0, "status": "no permissionless extract identified; UNVERIFIED wrapper withdrawal mechanics", "evidence": "addresses/kronos-dao.json; wave_67 kronos_balances.json (not in current workspace)"},
    {"target": "Duplicate/overlap check", "chain": "all", "address": "435 pocs/INDEX.csv + 416 execution-campaign reports", "tvl_or_liquidity": "n/a", "estimated_extractable_usd": 0, "status": "only EX-424 covers Kronos DAO / KRNO; EX-423 is separate BSC Jade Protocol; no prior EX report mentions Kronos/KRNO", "evidence": "grep pocs/INDEX.csv; execution-campaign/reports"}
  ]
}
json.dump(sib, open(os.path.join(BASE, "siblings_overlap.json"), "w"), indent=1)
print(json.dumps({k: calc[k] for k in ["optimal_size_fork_400_KLAY","liquidity_cap_proof","bridge_repatriation","net_now_usd_chain_level","net_now_usd_after_gaszip_bridge"]}, indent=1))
