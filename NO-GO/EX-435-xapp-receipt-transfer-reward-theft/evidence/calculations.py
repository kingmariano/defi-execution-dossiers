#!/usr/bin/env python3
"""Exact arithmetic for EX-435 derived from fresh pinned evidence JSON."""
import json
import os
import sys
from decimal import Decimal, getcontext

getcontext().prec = 70
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.dirname(os.path.abspath(__file__))


def load(name):
    with open(os.path.join(OUT, name)) as f:
        return json.load(f)


def out_uniswap(r_in, r_out, amt_in):
    a = amt_in * 997
    return r_out * a // (r_in * 1000 + a)


def swap_xusd_out(x, r_usdc, r_xusd):
    return r_xusd * x * 997 // (r_usdc * 1000 + x * 997)


def main():
    snap = load("state_snapshot_fresh.json")
    pairs = load("raw_abci_factory_pairs.json")["pairs"]
    prices = load("prices_fresh.json")["defillama_coins"]["coins"]
    meta = load("live_checks_meta.json")

    xfi_usd = Decimal(str(prices["crossfi:0xC537D12bd626B135B251cCa43283EFF69eC109c4"]["price"]))
    usdc_usd = Decimal(str(prices["crossfi:0x7bBcE15166bBc008EC1aDF9b3D6bbA0602FCE7Ba"]["price"]))
    eth_usd = Decimal(str(prices["coingecko:ethereum"]["price"]))
    target = snap["target"]
    native = target["max_earned_wei"]
    gross_xfi = Decimal(native) / Decimal(10**18)
    external_mark_usd = gross_xfi * xfi_usd

    # pairs index 10/11 = XUSD/WXFI and USDC/XUSD; index 2 = USDC/WXFI; index 1 = WETH/WXFI
    p10, p11, p2, p1 = pairs[10], pairs[11], pairs[2], pairs[1]
    assert p10["token0"].lower() == "0x8bd5fe9286b039cc38d9b63865a8e87736382ccf"
    assert p10["token1"].lower() == "0xc537d12bd626b135b251cca43283eff69ec109c4"
    assert p11["token0"].lower() == "0x7bbce15166bbc008ec1adf9b3d6bba0602fce7ba"
    assert p11["token1"].lower() == "0x8bd5fe9286b039cc38d9b63865a8e87736382ccf"
    assert p2["token0"].lower() == "0x7bbce15166bbc008ec1adf9b3d6bba0602fce7ba"
    assert p2["token1"].lower() == "0xc537d12bd626b135b251cca43283eff69ec109c4"
    assert p1["token0"].lower() == "0xa084d905e3f35c6b86b5e672c2e72b0472dda1e3"
    assert p1["token1"].lower() == "0xc537d12bd626b135b251cca43283eff69ec109c4"

    # direct USDC/WXFI route
    direct_usdc_raw = out_uniswap(p2["reserve1"], p2["reserve0"], native)
    direct_usdc_usd = Decimal(direct_usdc_raw) / Decimal(10**6) * usdc_usd

    # two-hop WXFI -> XUSD (pair 10) -> USDC (pair 11)
    xusd_out = out_uniswap(p10["reserve1"], p10["reserve0"], native)
    twohop_usdc_raw = out_uniswap(p11["reserve1"], p11["reserve0"], xusd_out)
    twohop_usdc_usd = Decimal(twohop_usdc_raw) / Decimal(10**6) * usdc_usd

    # direct WETH/WXFI route (WETH is bridged asset; mark only, no USDC exit)
    weth_out = out_uniswap(p1["reserve1"], p1["reserve0"], native)
    weth_usd_mark = Decimal(weth_out) / Decimal(10**18) * eth_usd

    # optimize split between direct USDC and two-hop for USDC output (continuous, exact formula)
    def usdc_A(a):
        if a <= 0:
            return Decimal(0)
        return Decimal(p2["reserve0"]) * Decimal(a) * Decimal(997) / (
            Decimal(p2["reserve1"]) * Decimal(1000) + Decimal(a) * Decimal(997)
        )

    def usdc_B(b):
        if b <= 0:
            return Decimal(0)
        t0 = Decimal(p10["reserve0"]) * Decimal(b) * Decimal(997) / (
            Decimal(p10["reserve1"]) * Decimal(1000) + Decimal(b) * Decimal(997)
        )
        return Decimal(p11["reserve0"]) * t0 * Decimal(997) / (
            Decimal(p11["reserve1"]) * Decimal(1000) + t0 * Decimal(997)
        )

    best = (Decimal(-1), Decimal(0))
    for i in range(0, 2001):
        b = Decimal(native) * Decimal(i) / Decimal(2000)
        tot = usdc_A(Decimal(native) - b) + usdc_B(b)
        if tot > best[0]:
            best = (tot, b)
    opt_usdc_raw_dec, opt_b = best
    opt_usd = opt_usdc_raw_dec / Decimal(10**6) * usdc_usd

    # upper-bound 3-way including WETH at ETH spot (no bridge cost)
    def weth_usd(c):
        if c <= 0:
            return Decimal(0)
        w = Decimal(p1["reserve0"]) * Decimal(c) * Decimal(997) / (
            Decimal(p1["reserve1"]) * Decimal(1000) + Decimal(c) * Decimal(997)
        )
        return w * eth_usd / Decimal(10**18)

    best3 = (Decimal(-1), None)
    for i in range(0, 101):
        for j in range(0, 101 - i):
            a = Decimal(native) * Decimal(i) / Decimal(100)
            b = Decimal(native) * Decimal(j) / Decimal(100)
            c = Decimal(native) - a - b
            tot = usdc_A(a) * usdc_usd / Decimal(10**6) + usdc_B(b) * usdc_usd / Decimal(10**6) + weth_usd(c)
            if tot > best3[0]:
                best3 = (tot, (a, b, c))
    upper3_usd, split3 = best3

    # min capital: exact simulation of swap + add liquidity to mint T LP in lpUSD pair
    T = target["max_T_lp_units"]
    S = snap["pair_lpusd"]["totalSupply"]
    R0 = snap["pair_lpusd"]["reserve0_raw"]  # USDC
    R1 = snap["pair_lpusd"]["reserve1_raw"]  # XUSD
    need0_pre = (T * R0 + S - 1) // S
    need1_pre = (T * R1 + S - 1) // S
    lo, hi = 0, R0 * 10 + 1
    while lo + 1 < hi:
        mid = (lo + hi) // 2
        y = swap_xusd_out(mid, R0, R1)
        req1 = (T * (R1 - y) + S - 1) // S
        if y >= req1:
            hi = mid
        else:
            lo = mid
    x_swap = hi
    y_out = swap_xusd_out(x_swap, R0, R1)
    need1_post = (T * (R1 - y_out) + S - 1) // S
    need0_post = (T * (R0 + x_swap) + S - 1) // S
    need0 = need0_post
    need1 = need1_post
    U = x_swap + need0_post
    minted = min(need0_post * S // (R0 + x_swap), need1_post * S // (R1 - y_out))
    newS = S + minted
    newR0 = R0 + x_swap + need0_post
    newR1 = R1 - y_out + need1_post
    burn0 = minted * newR0 // newS
    burn1 = minted * newR1 // newS
    r0b = newR0 - burn0
    r1b = newR1 - burn1
    xusd_total = burn1 + (y_out - need1_post)
    unwind_usdc = out_uniswap(r1b, r0b, xusd_total)
    total_unwind_usdc = burn0 + unwind_usdc
    round_trip_loss_usdc = (U - total_unwind_usdc) / 1e6

    gas_units = 1_500_000
    base_fee_wei = 500_000_000_000
    gas_xfi_wei = gas_units * base_fee_wei
    gas_xfi = gas_xfi_wei / 1e18
    gas_usd = gas_xfi * float(xfi_usd)
    gas_token_buffer_xfi = 1.0
    min_capital_usd = U / 1e6 * float(usdc_usd) + gas_usd + gas_token_buffer_xfi * float(xfi_usd)

    # route table for all WXFI pairs
    route_table = []
    for p in pairs:
        if p["token1"].lower() != "0xc537d12bd626b135b251cca43283eff69ec109c4":
            continue
        if p["reserve1"] == 0:
            continue
        out0 = out_uniswap(p["reserve1"], p["reserve0"], native)
        route_table.append({
            "pair_index": p["index"], "pair": p["pair"], "token0": p["token0"],
            "reserve0": p["reserve0"], "reserve1_wxfi": p["reserve1"],
            "blockTimestampLast": p["blockTimestampLast"],
            "out_token0_raw": out0,
            "usd_exit_verified": (
                "USDC direct (pair 2)" if p["index"] == 2 else
                "XUSD then USDC via pair 11 (lpXFI pair 10)" if p["index"] == 10 else
                "WETH/WXFI pair; WETH marked at ETH spot but no direct USD exit" if p["index"] == 1 else
                "unpriced/unknown token pair; no verified USD exit"
            ),
        })

    economics = {
        "source_height": snap["height"],
        "source_block_time": snap["block_time"],
        "chain_halted": meta["stagnant"],
        "gross_extraction": {
            "max_T_lp_units": T,
            "max_earned_xfi_wei": native,
            "max_earned_xfi": str(gross_xfi),
            "residual_xfi_wei": target["residual_wei"],
            "external_xfi_price_usd": str(xfi_usd),
            "external_mark_usd": str(external_mark_usd),
            "note": "External spot mark is not a realizable exit; on-chain DEX route math below is used."
        },
        "exit_routes": {
            "direct_usdc_wxfi": {
                "pair": p2["pair"], "reserves_usdc_raw": p2["reserve0"], "reserves_wxfi_raw": p2["reserve1"],
                "out_usdc_raw": direct_usdc_raw, "out_usdc": direct_usdc_raw / 1e6, "usd": str(direct_usdc_usd),
            },
            "twohop_wxfi_xusd_usdc": {
                "pair10": p10["pair"], "pair11": p11["pair"],
                "out_xusd_raw": xusd_out, "out_usdc_raw": twohop_usdc_raw,
                "out_usdc": twohop_usdc_raw / 1e6, "usd": str(twohop_usdc_usd),
            },
            "direct_weth_wxfi_mark_only": {
                "pair": p1["pair"], "out_weth_raw": weth_out, "out_weth": weth_out / 1e18,
                "mark_usd_at_eth_spot": str(weth_usd_mark),
                "note": "WETH is a bridged asset (deBridge wrapper) with no direct USD pool; converting to ETH requires a bridge not verifiable while CrossFi is halted, so this is an upper-bound mark."
            },
            "optimized_split_direct_and_twohop": {
                "out_usdc_raw_continuous": str(opt_usdc_raw_dec),
                "split_twohop_wxfi_wei": str(opt_b),
                "split_direct_wxfi_wei": str(Decimal(native) - opt_b),
                "usd": str(opt_usd),
                "note": "Best USDC-realizable exit at pinned reserves after 0.30% UniswapV2 fee and price impact."
            },
            "upper_bound_including_weth_mark": {
                "usd": str(upper3_usd),
                "split_wxfi_wei": {k: str(v) for k, v in zip(["direct_usdc", "twohop", "weth"], split3)},
                "note": "Includes WETH marked at ETH spot without bridge/exit cost; even this upper bound is < $5."
            },
            "route_table": route_table,
        },
        "gas": {
            "assumed_gas_units": gas_units,
            "base_fee_and_min_gas_price_wei": base_fee_wei,
            "gas_xfi": gas_xfi,
            "gas_usd": gas_usd,
            "gas_token_buffer_xfi": gas_token_buffer_xfi,
            "note": "CrossFi min_gas_price/base_fee from fresh /evmos/feemarket/v1/params and /base_fee; 1.5M gas covers approve+swaps+addLiquidity+stake+transfer+getReward+withdraw+burn; no L1 data fee."
        },
        "min_capital": {
            "lp_need_usdc_raw": need0,
            "lp_need_xusd_raw": need1,
            "usdc_swap_in_raw": x_swap,
            "xusd_out_raw": y_out,
            "total_usdc_needed_raw": U,
            "total_usdc_needed": U / 1e6,
            "total_usdc_needed_usd": U / 1e6 * float(usdc_usd),
            "round_trip_unwind_usdc_raw": total_unwind_usdc,
            "round_trip_loss_usdc": round_trip_loss_usdc,
            "gas_usd": gas_usd,
            "gas_token_buffer_usd": gas_token_buffer_xfi * float(xfi_usd),
            "min_capital_usd_onchain": min_capital_usd,
            "budget_usd": 500,
            "fits_500_budget": min_capital_usd <= 500,
            "note": "On-chain capital only; any CEX/deBridge funding fixed fee is UNVERIFIED and additive."
        },
        "max_profit_usd_realizable_usdc": float(opt_usd),
        "max_profit_upper_bound_with_weth_mark_usd": float(upper3_usd),
        "expected_profit_now_usd": 0.0,
        "expected_profit_now_note": "CrossFi mainnet is halted at height 10748935 since 2026-09-15T22:00:11Z; 0x transaction can be included, so realizable value now is $0. Even on chain resume, best USDC exit at pinned reserves is $4.03 < $5 floor.",
        "loop": {
            "loopable": False,
            "loops": 0,
            "one_shot": True,
            "reason": "Finite reward pool (145.502950933785081638 XFI); periodFinish=1753784611 < timestamp, dt=0 so rewardPerTokenStored never grows; after one T claim, paid[receiver]=RPT and residual 13,431,966 wei < 1 wei per LP unit step, cannot be claimed by any T split. No repeat/stream."
        }
    }
    with open(os.path.join(OUT, "economics_calc.json"), "w") as f:
        json.dump(economics, f, indent=1)

    exit_liquidity = {
        "height": snap["height"],
        "pairs_total": len(pairs),
        "wxfi_pair_count": len(route_table),
        "wxfi_pairs": route_table,
        "priced_verified_exits": {
            "USDC": {"token": "0x7bBcE15166bBc008EC1aDF9b3D6bbA0602FCE7Ba", "price_usd": str(usdc_usd), "pairs": [p2["pair"], p11["pair"]]},
            "WETH": {"token": "0xa084d905e3f35C6b86B5e672C2e72B0472ddA1e3", "note": "deBridge wrapped ETH; only WETH/WXFI pool, marked at ETH spot for upper bound; no USD exit"}
        },
        "unpriced_or_dead_wxfi_pairs": [
            {"pair_index": r["pair_index"], "pair": r["pair"], "token0": r["token0"], "reason": r["usd_exit_verified"]}
            for r in route_table if r["pair_index"] not in (1, 2, 10)
        ],
        "max_usdc_exit_usd": float(opt_usd),
    }
    with open(os.path.join(OUT, "exit_liquidity_fresh.json"), "w") as f:
        json.dump(exit_liquidity, f, indent=1)

    flash = {
        "height": snap["height"],
        "required_principal": {
            "T_lp_units": str(T),
            "T_lp_value_share_pct": target.get("max_T_lp_units") and snap["pair_lpusd"]["share_pct"],
            "lp_components": {
                "usdc_raw_ceil": need0, "xusd_raw_ceil": need1,
                "usdc": need0 / 1e6, "xusd": need1 / 1e18
            },
            "total_usdc_needed_raw": U,
            "total_usdc_needed_usd": U / 1e6 * float(usdc_usd)
        },
        "hypotheses": [
            {
                "hypothesis": "1. Atomic flashloan of required asset (LP receipt slpUSD or pair LP)",
                "result": "not available",
                "detail": "The stakeable asset is the xSwap lpUSD pair token 0xae5b... (T=2,357,113,441,022 raw). No lending market on CrossFi lists this LP token; xSwap pairs do not hold their own LP; holders are 3 xApp staking contracts / LPs with no flash-lender interface. slpUSD receipt exists only after staking and has no market. No Balancer/Aave/Morpho/Euler deployment on CrossFi (canonical addresses have no LCD account; DefiLlama CrossFi protocols only xSwap/PhoLend($0)/xAssets/xApp/XFI staking)."
            },
            {
                "hypothesis": "2. Atomic flash-swap of underlying USDC+XUSD (or USDC acquisition-only) on xSwap V2 pairs",
                "result": "feasible in principle, unnecessary",
                "provider_pairs": [
                    {"pair": p2["pair"], "asset": "USDC", "live_reserve_at_pin": p2["reserve0"], "decimals": 6, "reserve_usd": p2["reserve0"] / 1e6 * float(usdc_usd)},
                    {"pair": p10["pair"], "asset": "XUSD", "live_reserve_at_pin": p10["reserve0"], "decimals": 18, "reserve_xusd": p10["reserve0"] / 1e18}
                ],
                "interface": "UniswapV2Pair.swap(uint256 amount0Out, uint256 amount1Out, address to, bytes data); callback uniswapV2Call(address,uint256,uint256,bytes); pair runtime code hash 0x94422c... contains selector 0x022c0d9f (swap) and xSwap factory allPairs 14 pair state at height 10748935",
                "amounts": {"borrow_usdc_raw": need0, "borrow_xusd_raw": need1},
                "fee_bps": 30,
                "fee_math": {
                    "usdc_fee_raw": (need0 * 30 + 9999) // 10000,
                    "usdc_repay_raw": need0 + (need0 * 30 + 9999) // 10000,
                    "xusd_fee_raw": (need1 * 30 + 9999) // 10000,
                    "xusd_repay_raw": need1 + (need1 * 30 + 9999) // 10000,
                    "total_fee_usd_approx": str(Decimal(need0) / Decimal(1e6) * usdc_usd * Decimal("0.003") + Decimal(need1) / Decimal(1e18) * usdc_usd * Decimal("0.003")),
                },
                "repayment_path": "borrow 3.386245 USDC from pair 0x8d1a + 1.82648 XUSD from pair 0x90b7 (both reserves > borrow by >50x) -> addLiquidity to lpUSD mint T LP -> approve+stake(T) -> transfer slpUSD to fresh -> getReward (145.5 XFI) -> withdraw(T) -> burn T LP -> swap returned XUSD to USDC; repayment 3.396401 USDC + 1.831959 XUSD comes from burn proceeds 3.386 USDC + 1.8265 XUSD plus sale of XFI (~$4), leaving positive net before gas/fee. Fee ~$0.021. No fork test possible because CrossFi EVM RPC returns 525/404 and chain is halted; exact interface/reserves verified via ABCI at pin."
            },
            {
                "hypothesis": "3. Acquisition-only flashloan of USDC (6.851132 USDC) to buy XUSD and mint T LP",
                "result": "feasible in principle, unnecessary",
                "math": {
                    "borrow_usdc_raw": U,
                    "fee_0_3pct_usdc_raw": (U * 30 + 9999) // 10000,
                    "repay_usdc_raw": U + (U * 30 + 9999) // 10000,
                    "post_exploit_lp_unwind_usdc_raw": total_unwind_usdc,
                    "xfi_sale_usdc_raw_verified": str(int(opt_usdc_raw_dec)),
                    "coverage_of_repay_by_unwind_plus_exit": total_unwind_usdc + int(opt_usdc_raw_dec) > U + (U * 30 + 9999) // 10000,
                    "net_before_gas_usd": str(Decimal(total_unwind_usdc + int(opt_usdc_raw_dec) - U - (U * 30 + 9999) // 10000) / Decimal(1e6) * usdc_usd)
                },
                "note": "Feasible but not needed: capital requirement $6.86 is far inside $500 budget. Flash-swap fee ~$0.02 reduces tiny net."
            },
            {
                "hypothesis": "4. LP/receipt/PT token flashloan",
                "result": "not applicable/impossible",
                "detail": "No PT token; slpUSD ERC20 receipt is minted only by stake() and burned by withdraw(); no secondary market or lender. Existing stakers hold 85,076,665,833,395 raw receipt but no approval/lending contract to borrow it."
            },
            {
                "hypothesis": "5. Flashloan + collateralized loop",
                "result": "not applicable",
                "detail": "No verified lending market on CrossFi at pin (canonical Aave/Balancer/Morpho/Euler/Compound/UniswapV3 addresses have no LCD account; DefiLlama shows only PhoLend with TVL $0). No collateral/borrow loop exists; also LP principal is fully recovered so leverage adds only fee/risk."
            },
            {
                "hypothesis": "6. Cross-chain / non-atomic substitute",
                "result": "not feasible now; unnecessary even if live",
                "detail": "Exploit is a single-chain atomic 4-call sequence; no cross-chain message. CrossFi chain halted at height 10748935 since 2026-09-15T22:00:11Z, no tx can be included; official CrossFi bridge hosts return 521, DLN supported-chains API omits CrossFi, IBC client_states/connections empty. Best non-atomic funding if chain resumed: pre-fund ~$6.86 USDC + ~1 XFI gas from ETH treasury/CEX, no atomic cross-chain flashloan exists or is needed."
            }
        ],
        "final_determination": "unnecessary (capital $6.86 << $500 budget; exact numbers above). Feasible alternative exists via xSwap V2 flash-swap fee ~$0.02 but adds cost/risk; no flashloan used.",
        "flashloan_feasible": False,
        "flashloan_fee_usd": 0.0
    }
    with open(os.path.join(OUT, "flashloan_hypotheses.json"), "w") as f:
        json.dump(flash, f, indent=1)

    print(json.dumps({
        "gross_xfi": str(gross_xfi),
        "direct_usdc_usd": str(direct_usdc_usd),
        "twohop_usdc_usd": str(twohop_usdc_usd),
        "optimized_usdc_usd": str(opt_usd),
        "weth_mark_usd": str(weth_usd_mark),
        "upper3_usd": str(upper3_usd),
        "min_capital_usd": min_capital_usd,
        "gas_usd": gas_usd,
        "round_trip_loss_usdc": round_trip_loss_usdc,
    }, indent=1))


if __name__ == "__main__":
    main()
