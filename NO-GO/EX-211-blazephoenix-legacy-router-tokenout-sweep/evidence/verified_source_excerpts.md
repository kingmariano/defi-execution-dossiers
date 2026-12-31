# Deployed bytecode / source verification

Legacy Router 0xc08Dd989c974e25185907A81394c8a4EE66b195C is unverified on BaseScan; it was re-derived from deployed runtime bytecode (10,410 bytes, codehash 0x5d5217243b91099036f9f195b5e23694ff143f14aa790fff5702746d86045f06, unchanged at blocks 74512823 and 74760000).

On-chain getters confirmed by fork test / run.sh:
- `VERSION() = "1.0.0"` (run.sh preflight).
- Function selector `0x36457c51` = `swapExactIn(Route,uint256,uint256,address,uint256)` (matches ABI recovered by dossier and our unsigned_tx.json).
- Fresh fork execution of the actual deployed bytecode at block 74760000: call with WETH input 1e12 wei and a WETH/USDC V2 leg with hop metadata tokenIn=WETH/tokenOut=WETH transfers the Router's entire preexisting WETH balance 76,749,516,707,846 wei to recipient and leaves Router WETH = 0 (fork_test.log).
- Negative controls on same fork: comparator routers 0x365e... and 0xa0b5... keep their preexisting ~48.64e12 wei WETH after normal USDC->WETH swaps (fork_test.log), confirming delta-safe comparators.
