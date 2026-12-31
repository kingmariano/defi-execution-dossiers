# EX-402 calculations (pinned BSC block 142304660)

- BNB/USD from Pancake USDT/WBNB pair `0x16b9a828...0daE`: 6,176,431.889150638096686870 USDT / 13,587.563920671790221847 WBNB = **$454.5651/BNB**.
- Pancake TRY/WBNB pair `0xf4F8758B...B52D`: reserves 0.007709130433644313 WBNB / 3.922834367555793792 TRY = **0.001965194 BNB/TRY = $0.89331/TRY**.
- Fegex P_bc26 stored records: 0.707951832946855948 TRY / 0.000995814709563578 fBNB = **0.001406614 BNB/TRY** = 71.58% of market.
- Free reserves: actual TRY 9.358110044842606818 - _totalSupply1 8.650158211895750870 = **0.707951832946855948 TRY**; actual fBNB 3.162917538076614401 - _totalSupply2 3.161753234919122292 = **0.001164303157492109 fBNB**.
- Free-reserve absolute value: 0.7079518*$0.89331 + 0.001164303*$454.5651 = $0.63242 + $0.52925 = **$1.16167** (< $5).
- Dossier direction A fresh fork: 0.0002 BNB input -> first SELL reverts ERR_MATH_APPROX; delta **-0.0002 BNB = -$0.09091** (plus gas).
- Current best reverse BUY->Pancake path (pristine fork): input 0.00015 BNB; gross **+0.000019202048 BNB = $0.00873**; exec gas 533,425 + ~27,000 intrinsic/calldata = 560,425 x 50,000,000 wei = 0.000028021 BNB = **$0.01274**; net **-$0.00401**. Break-even gas price = 19.202e12/533,425 = 35.998e6 wei (0.036 gwei) excluding intrinsic. At zero gas gross still $0.00873.
- Minimum on-chain capital: 0.00015 + 0.00002802 = 0.00017802 BNB = **$0.08092**.
- Bridge: Relay 0.001 ETH -> 0.003323296 BNB impact -$0.030084; BSC->ETH 0.0001 BNB -> 0.000013534 ETH impact -$0.024612. Roundtrip fixed fee >= $0.055 > gross.
- Max all-in net = $0; expected net now = $0.
