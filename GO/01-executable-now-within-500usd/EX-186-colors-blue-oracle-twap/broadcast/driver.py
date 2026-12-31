#!/usr/bin/env python3
"""EX-186 Colors full multi-block orchestrator (Sonic chain 146).

Default is READ-ONLY dry-run (no PRIVATE_KEY needed, no transaction sent).
Broadcast requires --broadcast plus env PRIVATE_KEY and CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX186
(and run.sh enforces chain id, codehash and live state gates).

Never prints private keys. All keys and RPC URLs come from environment.
"""
import json
import math
import os
import sys
import time

from web3 import Web3

RPC_URL = os.environ.get("RPC_URL", "https://sonic-rpc.publicnode.com").strip()
WS = "0x039e2fB66102314Ce7b64Ce5Ce3E5183bc94aD38"
BLUE = "0x11adA83cDD4771D280457bEeA4Fd130F67F6ECC7"
GREEN = "0xd1F4414c66E5e046635A179143820f4CBf0D3D3b"
RED = "0xc52A41B03d1E5C68E9873EfFd29fDf71799C5eA0"
USDC = "0x29219dd400f2Bf60E5a23d13Be72B486D4038894"
BLUE_PAIR = "0x962408C1758a9Ec73d421e13A5a2B88FE4dAB02e"
OLD_PAIR = "0x1c474DA2D8642FD606043e38C11Ed4D172333a52"
RED_PAIR = "0xB98eAa3f57C9C1671c4d7Fa9CBe846bd39dFF71A"
GREEN_PAIR = "0x9F3e35fC18C93314A8D74bBC6c648d8EBDFFa8Cf"
ORACLE = "0x06666C289c6166Dc2EedAA8dB42C4451aCe78238"
TREASURY = "0xd8C33f436f3f14E424b3c61043c73c3365De20c2"
BOARDROOM = "0x065442DD421D7bC6a1F6a193872882C61d159947"

OLD_SPEND = 1_980_565_482_683_416_182_784     # 1980.565482683416182784 wS
RED_SPEND = 55 * 10**18                          # 55 wS -> ~721,518 RED
MIN_NEW_SPEND = 4_211_363_418_021_636_000_000   # 4211.363418021636 wS -> spot ~2.60
BOUNDARY = 28_800
GAS_PRICE_FLOOR_WEI = 55_000_000_000

ABI_ERC20 = json.loads('[{"type":"function","name":"balanceOf","stateMutability":"view","inputs":[{"name":"a","type":"address"}],"outputs":[{"type":"uint256"}]},{"type":"function","name":"approve","stateMutability":"nonpayable","inputs":[{"name":"s","type":"address"},{"name":"v","type":"uint256"}],"outputs":[{"type":"bool"}]},{"type":"function","name":"decimals","stateMutability":"view","inputs":[],"outputs":[{"type":"uint8"}]}]')
ABI_ORACLE = json.loads('[{"type":"function","name":"update","stateMutability":"nonpayable","inputs":[],"outputs":[]},{"type":"function","name":"nextEpochPoint","stateMutability":"view","inputs":[],"outputs":[{"type":"uint256"}]},{"type":"function","name":"consult","stateMutability":"view","inputs":[{"name":"t","type":"address"},{"name":"a","type":"uint256"}],"outputs":[{"type":"uint144"}]}]')
ABI_TREASURY = json.loads('[{"type":"function","name":"allocateSeigniorage","stateMutability":"nonpayable","inputs":[],"outputs":[]},{"type":"function","name":"epoch","stateMutability":"view","inputs":[],"outputs":[{"type":"uint256"}]},{"type":"function","name":"nextEpochPoint","stateMutability":"view","inputs":[],"outputs":[{"type":"uint256"}]},{"type":"function","name":"getPegTokenPrice","stateMutability":"view","inputs":[{"name":"t","type":"address"}],"outputs":[{"type":"uint256"}]}]')
ABI_BOARDROOM = json.loads('[{"type":"function","name":"stake","stateMutability":"nonpayable","inputs":[{"name":"a","type":"uint256"}],"outputs":[]},{"type":"function","name":"claimReward","stateMutability":"nonpayable","inputs":[],"outputs":[]},{"type":"function","name":"requestWithdraw","stateMutability":"nonpayable","inputs":[{"name":"a","type":"uint256"}],"outputs":[]},{"type":"function","name":"finalizeWithdraw","stateMutability":"nonpayable","inputs":[],"outputs":[]},{"type":"function","name":"earned","stateMutability":"view","inputs":[{"name":"t","type":"address"},{"name":"m","type":"address"}],"outputs":[{"type":"uint256"}]},{"type":"function","name":"balanceOf","stateMutability":"view","inputs":[{"name":"a","type":"address"}],"outputs":[{"type":"uint256"}]}]')
ABI_PAIR = json.loads('[{"type":"function","name":"token0","stateMutability":"view","inputs":[],"outputs":[{"type":"address"}]},{"type":"function","name":"token1","stateMutability":"view","inputs":[],"outputs":[{"type":"address"}]},{"type":"function","name":"getReserves","stateMutability":"view","inputs":[],"outputs":[{"type":"uint112"},{"type":"uint112"},{"type":"uint32"}]}]')
ABI_SWAPPER = json.loads('[{"type":"function","name":"swapV2","stateMutability":"nonpayable","inputs":[{"name":"pair","type":"address"},{"name":"tokenIn","type":"address"},{"name":"amountIn","type":"uint256"},{"name":"feeBps","type":"uint256"},{"name":"minOut","type":"uint256"}],"outputs":[{"type":"uint256"}]},{"type":"function","name":"swapWSForUSDC","stateMutability":"nonpayable","inputs":[{"name":"wSIn","type":"uint256"},{"name":"minUSDC","type":"uint256"}],"outputs":[{"type":"uint256"}]},{"type":"function","name":"swapUSDCForWS","stateMutability":"nonpayable","inputs":[{"name":"usdcIn","type":"uint256"},{"name":"minWS","type":"uint256"}],"outputs":[{"type":"uint256"}]}]')


class Driver:
    def __init__(self, broadcast):
        self.w3 = Web3(Web3.HTTPProvider(RPC_URL, request_kwargs={"timeout": 60}))
        if not self.w3.is_connected():
            raise RuntimeError("RPC unreachable")
        self.broadcast = broadcast
        self.chain = self.w3.eth.chain_id
        if self.chain != 146:
            raise RuntimeError(f"wrong chain id {self.chain}, expected 146")
        self.swapper_addr = os.environ.get("SWAPPER_ADDRESS", "").strip()
        self.account = None
        self.nonce = None
        if broadcast:
            pk = os.environ.get("PRIVATE_KEY", "").strip()
            if not pk:
                raise RuntimeError("PRIVATE_KEY env required for --broadcast")
            if not self.swapper_addr:
                raise RuntimeError("SWAPPER_ADDRESS env required for --broadcast")
            self.account = self.w3.eth.account.from_key(pk)
            self.addr = self.account.address
            self.nonce = self.w3.eth.get_transaction_count(self.addr, "pending")
        else:
            self.addr = os.environ.get("ADDRESS", "0x0000000000000000000000000000000000000001")
        self.erc20 = {a: self.w3.eth.contract(address=Web3.to_checksum_address(a), abi=ABI_ERC20) for a in (WS, BLUE, GREEN, RED, USDC)}
        self.swapper = self.w3.eth.contract(address=Web3.to_checksum_address(self.swapper_addr), abi=ABI_SWAPPER) if self.swapper_addr else None
        self.oracle = self.w3.eth.contract(address=Web3.to_checksum_address(ORACLE), abi=ABI_ORACLE)
        self.treasury = self.w3.eth.contract(address=Web3.to_checksum_address(TREASURY), abi=ABI_TREASURY)
        self.boardroom = self.w3.eth.contract(address=Web3.to_checksum_address(BOARDROOM), abi=ABI_BOARDROOM)

    def blk(self):
        b = self.w3.eth.get_block("latest")
        return int(b.number), int(b.timestamp)

    def send(self, fn, gas=600_000, desc=""):
        if not self.broadcast:
            raise RuntimeError("send() called in dry-run")
        tx = fn.build_transaction({
            "from": self.addr,
            "nonce": self.nonce,
            "chainId": 146,
            "gas": int(gas),
            "gasPrice": max(int(self.w3.eth.gas_price), GAS_PRICE_FLOOR_WEI),
        })
        signed = self.account.sign_transaction(tx)
        raw = getattr(signed, "raw_transaction", None) or signed.rawTransaction
        h = self.w3.eth.send_raw_transaction(raw)
        rcpt = self.w3.eth.wait_for_transaction_receipt(h, timeout=180)
        self.nonce += 1
        if rcpt.status != 1:
            raise RuntimeError(f"tx reverted {h.hex()} {desc}")
        b = self.w3.eth.get_block(rcpt.blockNumber)
        print(f"[tx] {desc} block={rcpt.blockNumber} ts={int(b.timestamp)} gas={rcpt.gasUsed} hash=0x{h.hex().replace('0x','')}")
        return rcpt, int(b.timestamp), int(rcpt.blockNumber)

    def wait_next_block(self, prev_num):
        while True:
            n, ts = self.blk()
            if n > prev_num:
                return n, ts
            time.sleep(0.7)

    def preflight_plan(self):
        n, ts = self.blk()
        B = ((ts // BOUNDARY) + 1) * BOUNDARY
        ws = self.erc20[WS].functions.balanceOf(self.addr).call()
        epoch = self.treasury.functions.epoch().call()
        next_ep = self.treasury.functions.nextEpochPoint().call()
        o_next = self.oracle.functions.nextEpochPoint().call()
        price = self.treasury.functions.getPegTokenPrice(Web3.to_checksum_address(BLUE)).call()
        print(json.dumps({
            "mode": "DRY_RUN" if not self.broadcast else "BROADCAST",
            "chain_id": self.chain, "block": n, "timestamp": ts,
            "next_boundary_B": B, "seconds_to_B": B - ts,
            "treasury_nextEpochPoint": next_ep,
            "treasury_epoch": epoch, "oracle_nextEpochPoint": o_next,
            "blue_price_thb_1e18": price, "ws_balance_wei": str(ws),
            "min_ws_requirement_wei": str(RED_SPEND + OLD_SPEND + MIN_NEW_SPEND),
            "swapper": self.swapper_addr, "plans": [
                "buy RED (55 wS) + stake in Boardroom before boundary",
                "anchor oracle.update at last block before 8h boundary B",
                "manipulate BLUE pair at first block >= B with dynamic wS spend",
                "trigger Treasury.allocateSeigniorage() in later block, then ~171 backlog calls one per block, claim every 7 epochs",
                "sell BLUE across both pools + GREEN salary, unwind RED, optionally sell wS->USDC via swapper",
            ],
        }, indent=2))
        if self.broadcast:
            need = RED_SPEND + OLD_SPEND + MIN_NEW_SPEND
            if ws < need:
                raise RuntimeError(f"wS balance {ws} < required {need}")
            if next_ep > ts:
                raise RuntimeError("Treasury already caught up; not in stale backlog state")

    def run(self):
        if not self.broadcast:
            self.preflight_plan()
            print("DRY-RUN complete: no PRIVATE_KEY used, no tx signed or sent.")
            return
        self.preflight_plan()
        for t in (WS, BLUE, GREEN, RED, USDC):
            rcpt, _, _ = self.send(self.erc20[t].functions.approve(Web3.to_checksum_address(self.swapper_addr), 2**256 - 1), desc=f"approve {t} -> swapper")
        # 1) Buy RED with 55 wS and stake in Boardroom
        rcpt, _, bnum = self.send(self.swapper.functions.swapV2(Web3.to_checksum_address(RED_PAIR), Web3.to_checksum_address(WS), RED_SPEND, 30, int(os.environ.get("MIN_RED_OUT", "0"))), gas=300_000, desc="swap 55 wS->RED")
        rcpt, _, bnum = self.send(self.erc20[RED].functions.approve(Web3.to_checksum_address(BOARDROOM), 2**256 - 1), desc="approve RED->Boardroom")
        red_bal = self.erc20[RED].functions.balanceOf(self.addr).call()
        rcpt, _, bnum = self.send(self.boardroom.functions.stake(red_bal), gas=400_000, desc="stake RED")
        # 2) Wait for late window before next 8h boundary B and anchor oracle
        n, ts = self.blk()
        B = ((ts // BOUNDARY) + 1) * BOUNDARY
        lead = int(os.environ.get("ANCHOR_LEAD_SECONDS", "7"))
        print(f"[wait] anchor lead={lead}s B={B} now={ts}")
        while True:
            n, ts = self.blk()
            if ts >= B - lead:
                break
            time.sleep(0.8)
        B = ((ts // BOUNDARY) + 1) * BOUNDARY if ts < B else B
        # If we somehow passed B while waiting, target next boundary.
        if ts >= B:
            B = ((ts // BOUNDARY) + 1) * BOUNDARY
        rcpt, A, bnum = self.send(self.oracle.functions.update(), gas=400_000, desc="anchor oracle.update")
        if A >= B:
            raise RuntimeError(f"anchor too late: A={A} >= B={B}; wait next boundary and re-run")
        print(f"[anchor] A={A} B={B} window_to_boundary={B-A}s")
        # 3) Wait for boundary, then manipulate (old pool optional extra wS, new pool dynamic spend)
        while True:
            n, ts = self.blk()
            if ts >= B:
                break
            time.sleep(0.8)
        # compute live factor & required target spot
        (r0, r1, _) = self.w3.eth.contract(address=Web3.to_checksum_address(BLUE_PAIR), abi=ABI_PAIR).functions.getReserves().call()
        old_spot = r0 / r1
        consult_price = self.oracle.functions.consult(Web3.to_checksum_address(BLUE), 10**18).call()
        factor = consult_price / old_spot  # THB per wS (approx, units cancel)
        # conservative estimate of swap block timestamp and 1-second minimum manipulated interval
        d_old_guess = max(1, (ts + 4) - A)
        d_manip = 1
        q = (1.024e18 / factor) * 1.03 if factor > 0 else 1.30
        P_req = (q * (d_old_guess + d_manip) - old_spot * d_old_guess) / d_manip
        P_req = max(P_req, 2.60)
        # solve spend S for post-spot P_req (0.3% fee)
        f = 0.997
        Acoef = f
        Bcoef = r0 * (1 + f)
        Ccoef = r0 * r0 - P_req * r1 * r0
        disc = max(0.0, Bcoef * Bcoef - 4 * Acoef * Ccoef)
        new_spend = int(((-Bcoef + math.sqrt(disc)) / (2 * Acoef)))
        new_spend = max(new_spend, MIN_NEW_SPEND)
        ws_bal = self.erc20[WS].functions.balanceOf(self.addr).call()
        max_new = ws_bal - OLD_SPEND
        if new_spend > max_new:
            raise RuntimeError(f"required new spend {new_spend} > available {max_new}; lower timing risk or next boundary")
        print(f"[plan] ts={ts} A={A} d_old_guess={d_old_guess} factor={factor:.6f} q={q:.6f} P_req={P_req:.4f} new_spend={new_spend}")
        rcpt, _, bnum = self.send(self.swapper.functions.swapV2(Web3.to_checksum_address(OLD_PAIR), Web3.to_checksum_address(WS), OLD_SPEND, 50, 0), gas=350_000, desc="manipulate old BLUE pool")
        rcpt, S, bnum = self.send(self.swapper.functions.swapV2(Web3.to_checksum_address(BLUE_PAIR), Web3.to_checksum_address(WS), new_spend, 30, 0), gas=350_000, desc="manipulate oracle BLUE pool")
        actual_old = S - A
        print(f"[swap] S={S} actual_old_duration={actual_old}s")
        # verify post-swap spot enough for 1s manipulated interval
        (nr0, nr1, _) = self.w3.eth.contract(address=Web3.to_checksum_address(BLUE_PAIR), abi=ABI_PAIR).functions.getReserves().call()
        P_act = nr0 / nr1
        P_need_actual = (q * (actual_old + 1) - old_spot * actual_old) / 1
        if P_act < P_need_actual:
            print(f"[ABORT-TRIGGER] P_act={P_act} < P_need={P_need_actual}; unwinding BLUE back")
            self._dump_blues_and_green()
            self._unwind_red()
            raise RuntimeError("manipulation insufficient for observed block gap; unwound")
        # 4) Wait for a block timestamp > S then trigger allocateSeigniorage
        while True:
            n, tnow = self.blk()
            if tnow > S:
                break
            time.sleep(0.7)
        before_epoch = self.treasury.functions.epoch().call()
        rcpt, T, bnum = self.send(self.treasury.functions.allocateSeigniorage(), gas=900_000, desc="trigger allocateSeigniorage")
        price_after = self.treasury.functions.getPegTokenPrice(Web3.to_checksum_address(BLUE)).call()
        epoch_after = self.treasury.functions.epoch().call()
        if price_after <= 1_000_100_000_000_000_000 or epoch_after <= before_epoch:
            print(f"[ABORT] post-trigger price={price_after} epoch={epoch_after}")
            self._dump_blues_and_green()
            self._unwind_red()
            raise RuntimeError("trigger did not expand; unwound")
        print(f"[trigger] T={T} epoch={epoch_after} price={price_after}")
        # 5) backlog calls one per block, claim every 7 epochs to avoid 8-epoch burn
        count = 1
        last_block = bnum
        while count < 300:
            n, ts_now = self.blk()
            nxt = self.treasury.functions.nextEpochPoint().call()
            if nxt > ts_now:
                break
            n, ts_now = self.wait_next_block(last_block)
            rcpt, _, last_block = self.send(self.treasury.functions.allocateSeigniorage(), gas=900_000, desc=f"backlog allocate #{count+1}")
            count += 1
            if count % 7 == 0:
                rcpt, _, last_block = self.send(self.boardroom.functions.claimReward(), gas=450_000, desc=f"claimReward chunk @epoch {self.treasury.functions.epoch().call()}")
        print(f"[backlog] calls={count} treasury_epoch={self.treasury.functions.epoch().call()}")
        earned = self.boardroom.functions.earned(Web3.to_checksum_address(BLUE), self.addr).call()
        if earned > 0:
            rcpt, _, last_block = self.send(self.boardroom.functions.claimReward(), gas=450_000, desc="claimReward final")
        # 6) sell all BLUE across both pools, GREEN salary
        self._dump_blues_and_green()
        # 7) unwind RED
        self._unwind_red()
        final_ws = self.erc20[WS].functions.balanceOf(self.addr).call()
        final_usdc = self.erc20[USDC].functions.balanceOf(self.addr).call()
        print(f"[done] final_wS_wei={final_ws} final_USDC_units={final_usdc}")
        if os.environ.get("EXIT_TO_USDC", "1") == "1":
            rcpt, _, _ = self.send(self.swapper.functions.swapWSForUSDC(final_ws, int(os.environ.get("MIN_USDC_OUT", "0"))), gas=350_000, desc="sell final wS -> USDC via Shadow V3")
            final_usdc = self.erc20[USDC].functions.balanceOf(self.addr).call()
            print(f"[exit] final_USDC_units_after_swap={final_usdc}")

    def _pair_ws(self, pair):
        p = self.w3.eth.contract(address=Web3.to_checksum_address(pair), abi=ABI_PAIR)
        r0, r1, _ = p.functions.getReserves().call()
        t0 = p.functions.token0().call().lower()
        if t0 == WS.lower():
            return r0
        return r1

    def _dump_blues_and_green(self):
        blue_bal = self.erc20[BLUE].functions.balanceOf(self.addr).call()
        if blue_bal > 0:
            old_ws = self._pair_ws(OLD_PAIR)
            new_ws = self._pair_ws(BLUE_PAIR)
            part_old = blue_bal * old_ws // (old_ws + new_ws) if old_ws + new_ws > 0 else 0
            part_new = blue_bal - part_old
            if part_old > 0:
                self.send(self.swapper.functions.swapV2(Web3.to_checksum_address(OLD_PAIR), Web3.to_checksum_address(BLUE), part_old, 50, 0), gas=450_000, desc="sell BLUE old pool")
            if part_new > 0:
                self.send(self.swapper.functions.swapV2(Web3.to_checksum_address(BLUE_PAIR), Web3.to_checksum_address(BLUE), part_new, 30, 0), gas=450_000, desc="sell BLUE new pool")
        green_bal = self.erc20[GREEN].functions.balanceOf(self.addr).call()
        if green_bal > 0:
            self.send(self.swapper.functions.swapV2(Web3.to_checksum_address(GREEN_PAIR), Web3.to_checksum_address(GREEN), green_bal, 30, 0), gas=300_000, desc="sell GREEN salary -> USDC")

    def _unwind_red(self):
        n, _ = self.blk()
        self.wait_next_block(n)
        staked = self.boardroom.functions.balanceOf(self.addr).call()
        if staked > 0:
            rcpt, _, last_block = self.send(self.boardroom.functions.requestWithdraw(staked), gas=350_000, desc="requestWithdraw RED")
            self.wait_next_block(last_block)
            rcpt, _, last_block = self.send(self.boardroom.functions.finalizeWithdraw(), gas=300_000, desc="finalizeWithdraw RED")
            red_bal = self.erc20[RED].functions.balanceOf(self.addr).call()
            if red_bal > 0:
                self.send(self.swapper.functions.swapV2(Web3.to_checksum_address(RED_PAIR), Web3.to_checksum_address(RED), red_bal, 30, 0), gas=300_000, desc="sell RED -> wS")


if __name__ == "__main__":
    broadcast = "--broadcast" in sys.argv
    if broadcast and os.environ.get("CONFIRM_BROADCAST") != "YES_I_UNDERSTAND_EX186":
        print("ABORT: set CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX186", file=sys.stderr)
        sys.exit(2)
    Driver(broadcast).run()
