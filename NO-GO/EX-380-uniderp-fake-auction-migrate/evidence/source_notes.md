# EX-380 source / re-derivation notes

- Fresh pin: Unichain block **67856398**, hash `0xd9647b1f8f7521fbba4632cd55c9b669fe845770495bdaa0e2fb90cd444bd2eb`, timestamp 1798604757 (2026-12-30T04:25:57Z). Chain id 130.
- Launcher proxy `0xb42B41140d921b621246016eC0ecb8dbE3216948`: 855 bytes, sha256 `0x...` in raw state; EIP-1967 impl slot = `0x1b2bad098d6d54c58ac67be2b7ded59c87ffd260` (22,311 bytes). `deployFee()` = 690,000,000,000,000 wei; `hooks()` = `0x782d2a5624cfac246fd8f001ccd4d7582a0b8444`; `teamRecipient()` = Safe `0xb275...`; `version()` = 5.
- Historical exploit tx `0x86bb7b...` at block 64457530 (pre 64457529): contract creation from `0x04b078...` (nonce 0) with input = 4,793 bytes `exploit_creation.hex` and value 690,000,000,000,000 wei. Historical post balance 901,111,808 wei equals live balance at fresh pin — no deploy-fee inflow for 3,398,868 seconds (~39.34 days).
- Decompiled launcher (research/.../recon/heimdall_launcher/decompiled.sol):
  - selector `0x87252692` launch path checks `msg.value == deployFee` ("invalid fee") and accepts arbitrary factory/auction addresses (attacker-controlled auction/factory).
  - selector `0x5494bb` `migrate(address)` only checks mapped auction has code, calls sweepCurrency/sweepUnswept/sweepUnsoldTokens, then trusts `currencyRaised()` / `clearingPrice()` staticcalls; spends the launcher's existing ETH as v4 LP.
  - Mock auction `0x0c4f...` returns `msg.sender.balance` for `currencyRaised()` and `2^128` for `clearingPrice()`; mock factory `0xa6a2...` mints token `0xc36f...` (AAAA/BBBB, 100B supply) via `setToken`.
- Current live fork test (evidence/UniDerpFork.t.sol; output fork_test_output.log):
  - block 67856398: launcher 901,111,808 wei -> gross to attacker 883,089,571 wei (exact floor(0.98*901,111,808)), launcher ends 1,520,107,520 wei due PoolManager refund; net after deployFee = -689,116,910,429 wei.
  - historical replay at 64457529: launcher 191,820,000,000,000,000 -> 901,111,808, gross 187,983,600,000,000,000 wei.
  - synthetic 0.004/0.01 ETH: gross 0.98x confirms exact linear relation; break-even & $5 threshold computed in calculations.json.
- Tokens `e7ca` (DONCCA) and `c36f` (AAAA/BBBB): both 18 decimals, 100,000,000,000 supply; launcher holds 30B each; DexScreener `/tokens/` returns `pairs: null`; no observable exit, realizable value $0.
