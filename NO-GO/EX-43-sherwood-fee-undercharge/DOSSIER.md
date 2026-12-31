# Sherwood — `SherwoodVault` charges protocol fee only on `extAmount`, allowing self-labelled relayer fee to evade ~half of the withdrawal/swap fee

- **Campaign / target:** remaining-defi-categories, `sherwood` (queue rank 481, Privacy, track `privacy-ai`), wave 10 agent 16.
- **Chain / protocol:** Robinhood Chain chainId 4663 (plus discovered zero-value Ethereum deployment and Solana zkcash program). Sherwood is a ZK privacy mixer + shielded DEX on Robinhood Chain.
- **Core addresses (Robinhood):**
  - `SherwoodVault` (immutable custodian, live verified deployed source): `0xf54013b8BE8fdFcF0CD1fD727c803F16c2450736` (15.568701 ETH + 21,695.544474 USDG + 62,820,239.11 SHERWOOD + 2.334939 WZEC + stock tokens; TVL ~US$53.6k)
  - `Verifier2`: `0x3d7bEA6294BC033fAA7e0e06F2D94088106CDb79`; `Hasher` `0x71C526201461b1DFD4964429439f656378eFC2bd`; `Hasher4` `0x03b2637fe5d20d24457236974bCECe6ecf22587e`
  - `SwapLogic` ERC1967 proxy: `0x52445Ae1B988CfDc668EB15628629ED7d0890C6A` (impl `0x10562a98b0eB2BFF853275da5F34BF498192d45B`, logicVersion 2, admin `0x9308...`)
  - Quote assets live at audit: ETH, USDG `0x5fc5360D0400a0Fd4f2af552ADD042D716F1d168`, SHERWOOD `0xD4DC6B48Ad73EC51E71D9B8F65568f88609b92c1`, WZEC `0xf740b7B89C19E3EF6A1963D673C5F2B4B47D7919`, CEC185 `0xCEC185eB182c47d1bA1EFc84e6959e18cd620Be4`; `permissionlessSwaps=true`; `withdrawFeeBps=50`, `swapFeeBps=50`; protocol fee recipient `0x6cEE2DC8A42A5AA3f28799ea8Ebd23Ea5e07cc08`.
- **Bug class:** U-07 / PRI-05 — protocol fee is computed only on `extAmount` (withdrawals) or `amountIn` (quote-input swaps), while `ExtData.fee` is a second, prover-chosen debit paid to an arbitrary `feeRecipient`; a user can label most of their own note value as "relayer fee" payable to themselves (`feeRecipient = self`), so only the remainder is fee-bearing.

## Bug

Live deployed `SherwoodVault` (verified source at `0x93080bdF...` deployment; see `work/sherwood/evidence/deployed_SherwoodVault.sol`) computes in `transact` withdrawal branch (`SherwoodVault.sol:524-571`):

```solidity
uint256 amt = uint256(-_extData.extAmount);
uint256 pFee = _feeOn(amt, withdrawFeeBps);   // fee base is amt only
uint256 net = amt - pFee;
... pay net to recipient; _payProtocolFee(assetId, token, pFee);
if (_extData.fee > 0) {
    require(_isQuote(token), "fee must be a quote asset");
    ... pay _extData.fee to _extData.feeRecipient;
}
```

The ZK circuit enforces `inputs = outputs + amt + fee` via `publicAmount = extAmount - fee` (`calculatePublicAmount`, `SherwoodVault.sol:861-878`), and `calculatePublicAmount` only requires `amt > fee` for withdrawals (`uint256(-extAmount) > fee`). It does **not** require `feeRecipient` to be the submitter/relayer, nor does it include `extData.fee` in the protocol-fee base. Therefore a user withdrawing a note worth `V` can set:

- `extAmount = -amt`, `fee = V - amt`, `feeRecipient = self`, `recipient = self`, with `amt > fee` (choose `amt ≈ V/2 + 1`),
- get `amt - pFee` as `recipient` plus `fee` as `feeRecipient`,
- pay the protocol only `pFee = floor(amt * drawFeeBps / 10000)` on roughly half of the note value,

instead of `floor(V * withdrawFeeBps / 10000)`.

The same construction applies to `executeSwap` when `tokenIn` is a quote asset (`SherwoodVault.sol:718-736`): protocol `feeIn` is computed only on `amountIn` while `extData.fee` is paid separately to `feeRecipient` from the withdrawn amount (and `relayerFeeOut` must be 0 in that branch). On the non-quote->quote path (`!inIsQuote`) `feeOut` is computed on the **measured vault output balance delta**; with `permissionlessSwaps=true` and user-chosen V4 `routeData` the output-side fee can be reduced to dust by redirecting most of the swap output in the router's commands and leaving only dust to the vault (not separately PoC'd; related fee-base weakness).

## Path (historical fork proof)

- Pinned Robinhood fork block: **143,413,467** (proof roots generated against USDG tree epoch 0, `nextIndex = 690`, `getLastRoot(treeId) = 0x02e5ec79...`; verified matching at execution block).
- `FeeUndercharge.t.sol` (`test_FeeUnderchargeOnRelayerFeeLeg` **PASS**, gas 2,871,032):
  1. Fund attacker `0x1111...` with `V = 1,000,000,000` USDG base units (1,000 USDG) from an external USDG holder; approve vault.
  2. Deposit `V` USDG into the live vault using a valid Groth16 deposit proof generated with the published `transaction2` circuit artifacts (zero dummy inputs, output note commitment `Poseidon4(V, pubkey, blinding, assetId)`); deployed `Verifier2`/`Vault.verifyProof` accept it (`verifyProof = true`).
  3. Withdraw with a second valid Groth16 proof: `extAmount = -500,000,001`, `fee = 499,999,999`, `feeRecipient = attacker`, `recipient = attacker`; input note `V`, outputs zero, `publicAmount = FIELD - V`. `amt > fee` holds; vault pays `recipient` `amt - pFee = 497,500,001` and `feeRecipient` `499,999,999`, and charges protocol fee `floor(500,000,001 * 50 / 10000) = 2,500,000`.
  4. Before/after state (base units, USDG 6 decimals):
     - Attacker starting balance: `+1,000,000,000` after funding; after deposit: `0` delta (back to pre-deposit baseline); after withdrawal: **+997,500,000** (`997.5 USDG`) net gain from the note.
     - Protocol fee recipient (`0x6cee...`): **+2,500,000 (2.5 USDG)**.
     - Under normal fee on full `V` at live `withdrawFeeBps = 50`: protocol should receive **`floor(1,000,000,000 * 50 / 10000) = 5,000,000` (5 USDG)**; user should net **995,000,000 (995 USDG)**.
     - Vault USDG balance: returns exactly to its pre-deposit level (all `V` left as recipient+fee+protocol fee); no user principal loss; extraction is the **2,500,000 base units (2.5 USDG)** of protocol fee revenue retained by the user per 1,000 USDG withdrawn (generalizes: up to ~`V * withdrawFeeBps / 20000` = ~0.25% of `V`).
- Proof generator: `work/sherwood/fuzz/gen_fee_proofs.js`; encoded proofs/roots in `work/sherwood/fuzz/evidence/fee_proofs.json`; Solidity constants `test/FeeProofData.sol`.

## Economics

- Capital at risk: none beyond gas; the note remains the user's own and the vault accounting is exact (`V` debited, `V` paid out across recipient/self-fee/protocol fee). This is fee evasion, not theft of other users' principal.
- Profit vs normal behavior: for amount `V` in a quote asset, choose `amt ≈ V/2` and `fee ≈ V/2`; protocol fee falls from `V*50/10000 = 0.5%` to `≈ V*25/10000 = 0.25%` (subject to integer floor); savings ≈ `0.25% * V`. At `V = 1,000 USDG` savings is **2.5 USDG**; at `V = 100,000 USDG` savings **250 USDG**. Net positive after gas on Robinhood Chain at current gas prices for any amount above a few USDG.
- Same evasion applies to quote-input swaps (`swapFeeBps=50` on `amountIn` only) and potentially output-side V4 swaps via route recipient redirection/dust output measurement (not necessary for the proven path).
- Gate: user needs a valid shield note in a quote asset and a locally generated Groth16 proof (circuit wasm/zkey are public in the Sherwood wallet extension / frontend); no role, allowlist, or admin permission.

## PoC

- `research/campaigns/remaining-defi-categories/waves/wave_10/work/sherwood/fuzz/test/FeeUndercharge.t.sol` — `test_FeeUnderchargeOnRelayerFeeLeg()` **PASS** at Robinhood block `143413467` (log: `work/sherwood/fuzz/test_output.txt`; proof files: `work/sherwood/fuzz/evidence/fee_proofs.json`; `Verifier2.verifyProof`/`Vault.verifyProof` verification script: `work/sherwood/fuzz/verify_proof.js` (both returned `true` for deposit and withdrawal proofs)).
- Reproduction:
  ```bash
  # proofs were generated at USDG tree epoch 0 nextIndex=690 root 0x02e5ec79... (matching block 143413467)
  cd research/campaigns/remaining-defi-categories/waves/wave_10/work/sherwood/fuzz
  forge test --fork-url https://robinhood-rpc.publicnode.com --match-contract FeeUnderchargeTest -vv
  ```
  (If the live USDG tree has advanced, regenerate proofs with `node gen_fee_proofs.js` at the fork block; script fetches filledSubtrees/zeros and builds a valid deposit + split-withdrawal pair.)

## Related live-surface notes / ruled-out issues

- **Deployed vault differs from GitHub main snapshot**: live vault has per-`(asset,epoch)` trees, quote gating, `permissionlessSwaps`, and split `withdrawFeeBps`/`swapFeeBps` (no `protocolFeeBps`). We extracted the verified deployed source via Blockscout/Sourcify (`work/sherwood/evidence/deployed_SherwoodVault.sol`) and tested against the deployed bytecode. The snapshot's 3-arg `transact` selector is absent from live bytecode.
- **StealthDepositForwarder**: the snapshot source's EIP-3009 proof-substitution issue is **mitigated in live forwarder implementation `0x3b673aa8e780db8c6597177106bb4c42cabbb595`** (proxy `0x5F6fdFd8aeBB1e9386cC2121924D678a200E8C1F`). Live code computes a public pure helper `0xb2d70dc2` over `(outputCommitments[0], outputCommitments[1], extDataHash)` and checks `auth[2]` (EIP-3009 nonce) equals that hash (`CustomError 0xcb23fe26` on mismatch). Forge fork test: nonce=`keccak256("poc-nonce")` reverts; nonce=`0xb2d70dc2(proof)` succeeds (test passed as a legitimate deposit). A watcher cannot substitute its own proof/extData because the victim's EIP-3009 signature binds the nonce, which binds note output commitments and extDataHash. Note: this v2 binding is incompatible with a random-nonce client (the current frontend/wallet source picks a random nonce), which appears to make current random-nonce sponsored deposits revert until clients compute the bound nonce; that is a liveness/client-compat issue, not a theft path. `depositWithPermit` (selector `0x1d3fad9b`) is absent from live implementation.
- **qVault (`0x3f1Cc50ee664e82608E9Bb1fAA4c77daF72c0743`)**: live but holds only 0.001 ETH / 0 USDG; owner `0x9308...` (EOA) can upgrade; canonical public-input encoding + nullifier checks reviewed; no unprivileged bypass found within scope.
- **WZEC / stealth registry / announcer / migrator**: proxies initialized, admin/owner EOAs, no unprivileged mint/upgrade; `RewardClaimer` holds 0.2458 WZEC but unverified source and no value path found.
- **Legacy lineage vaults**: 0xF5Ba8899... (old Robinhood vault generation, 0.0001 ETH + 0.018668 USDG) and 0xe8843fa5... (0.000375 ETH) are dust-only; included in `addresses/sherwood.json` lineage.
- **Forwarder/old vaults / other chains**: Ethereum vault `0xF5Ba...` has 0.00023 ETH and zero token balances; Solana `zkcash` program `GiZYK8...` holds 15.27069596 SOL in `sol_pool` PDA but its Rust source is not in any published repo cloned; address/account/IDL state recorded, source audit incomplete (address_discovery status `partial` for extra chain).

## Risks / fix

- Fix: charge `withdrawFeeBps`/`swapFeeBps` on the **total amount debited from notes** (i.e., `amt + extData.fee` for `transact`; `amountIn + extData.fee` for quote-input `executeSwap`) or restrict `extData.feeRecipient` to an approved relayer/require `fee` be signed separately by the user and reimbursed only to the submitter/relayer, and for swaps avoid trusting V4 routeData recipient by constraining output to the vault. Re-run the fee math with `extData.fee` included in `_feeOn` and update tests.
- PoC uses fork-only funding via `vm.prank` of an external USDG holder to give the attacker a note; real attacker supplies its own USDG. Proof artifacts are public (`sherwood-wallet-extension/public/circuits/transaction2.{wasm,zkey}`); no privileged setup.
