# EX-318 UNVERIFIED items and blockers

1. **Full historical set of residual approvals is not exhaustively enumerated.**
   NFPMT supply is 3,349,896 (storage slot9 = `0x331d88`, confirmed at pinned block and latest).
   Enumerating every token / ApprovalForAll history requires archive logs across ~112M blocks;
   the accessible public BSC endpoints cap `eth_getLogs` at ~5,000 blocks per call and the
   archive endpoint returned HTTP 403 after the initial reads. We confirmed the two dossier
   victims token 8 (owner `0x2F5c...ed7b`) and token 10 (owner `0xcF22...bFa1`) are still
   approved to `0x203b` at block 142281351, and that all first 20 tokens except 8/10 are not
   approved. Additional approved tokens, if any, do **not** change the verdict: realizable
   exit value is $0 because there is no observable buyer, so max realizable profit remains $0.

2. **Exact BSC legacy 0x203b BNB balance at pin was not re-read** due the same public RPC
   403; the contract forwards all msg.value to royalty/beneficiary/seller and the dossier read
   0 at block 141968000. The fork test proves the exploit path does not depend on contract
   balance and leaves no trapped funds.

3. **Current marketplace v2 `listItem` spoof behavior** was not re-tested (no known
   vulnerability claimed; different implementation/proxy). Sibling table marks it patched/
   current family not vulnerable in dossier; not material because exit is $0.

4. **opBNB deployments** (`0x29d265...` proxy, `0x4d277...` impl) were not re-read live in
   this pass; dossier mapped them as non-extractable (current v2, not legacy v0). Not material
   to the legacy BSC finding; marked UNVERIFIED as a sibling.

5. **Bridge quotes**: Binance network fee/minimum are live from the public Binance endpoint
   (`bridge_fees_binance.json`). Symbiosis/Stargate quote APIs were rate-limited/not queried;
   bridge routes are documented but the exact cross-chain quote is UNVERIFIED. Irrelevant to
   GO/NO-GO because realizable value is $0 and gas-only capital is ~$0.05.

6. **Any off-chain OTC buyer** for NFPrompt NFTs is unobservable and excluded from
   realizable value; do not count speculative private sales as cash.
