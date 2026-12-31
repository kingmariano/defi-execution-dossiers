# Negative controls — EX-262

1. **EOA as EIP7412 implementer fails**: calling `multicall{value:0.01}` with two `fulfillOracleQuery(EOA, "")` calls reverts with empty data `0x` (fresh fork test `test_eoa_revert_reason`, block 77019396). A contract sink implementing `fulfillOracleQuery(bytes) payable` is required.
2. **Second execution after drain reverts**: fresh fork test `test_eoaDirect_k2_repeat_fails` confirms once the 0.01 ETH balance is removed, a second 2-subcall multicall with 0.01 ETH cannot pay 2 x 0.01 and reverts. Copycat/race failure loses only gas.
3. **Current Engine proxy dust is not profitable**: proxy `0xe331...` holds 3,530 wei; fresh fork `test_proxyDust_k2` drains it successfully but 3,530 wei = $0.0000054 at $1,540.63, far below gas >$0.0004. Not counted.
4. **Historical implementations 0xD1F1... and 0x6b17... hold 0 ETH** at pin; only `0x7219...` holds value.
5. **Old impl snxUSD is not moved by the ETH path**: `fulfillOracleQuery` only forwards `msg.value`; `multicall` delegatecalls only old-impl code; fresh state shows 4.99 snxUSD remains before/after simulation.
6. **EIP-7702 warning**: Base mainnet address `0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266` (a common anvil default) has EIP-7702 delegation code `0xef01008a67b5020ee254ef48e3b6a04927f39baf7e408a`. In a first local anvil run, forwarding proceeds to that address triggered delegated code and sent the ETH onward; a fresh EOA (`0x...bEEF`, code `0x`) receives and retains the 0.02 ETH. Broadcast README tells users to use a fresh EOA.
