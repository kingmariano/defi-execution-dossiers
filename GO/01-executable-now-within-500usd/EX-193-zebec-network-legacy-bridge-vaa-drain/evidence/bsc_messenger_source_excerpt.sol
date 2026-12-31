// Verified BSC Messenger.sol excerpt (Sourcify full match, chain 56, 0xF3Cc99F17503f986dCC56667eb0ce1Ee3d3e3365)
// Full raw metadata/source in bsc_messenger_verified_source.json

    function process_instant_token_transfer(
        uint64 amount, 
        bytes memory sender,
        bytes memory withdrawer,
        bytes memory token_mint
    ) public payable {
        nonce++;
        bytes memory encoded_data = Encoder.encode_process_instant_token_transfer(
            Messages.ProcessTransferToken({
                amount: amount,
                toChain: getChainId(),
                receiver: withdrawer,
                token_mint: token_mint,
                sender: sender
            })
        );
         _bridgeInstructionInWormhole(
            nonce,
            encoded_data,
            _arbiter_fee
        );
        emit InstantTokenTransfer(sender, token_mint, amount, nonce);
    }

    // sender will withdraw 
    function process_token_withdrawal(
        uint64 amount, 
        bytes memory sender,
        bytes memory token_mint
    ) public payable {
        nonce++;
        bytes memory encoded_data = Encoder.encode_process_token_withdrawal(
            Messages.ProcessWithdrawToken({
                amount: amount,
                toChain: getChainId(),
    function _bridgeInstructionInWormhole(uint32 nonceValue, bytes memory stream, uint256 arbiterFee) internal returns(uint64 sequence){

        uint256 wormholeFee = _wormhole.messageFee();

        require(wormholeFee < msg.value, "value is smaller than wormhole fee");

        uint256 amount = msg.value - wormholeFee;

        require(arbiterFee <= amount, "fee is bigger than amount minus wormhole fee");

        uint256 normalizedArbiterFee = normalizeAmount(arbiterFee, 18);

        // refund dust
        uint dust = amount - deNormalizeAmount(normalizedArbiterFee, 18);
        if (dust > 0) {
            payable(msg.sender).transfer(dust);
        }

        // deposit into WETH
        _weth.deposit{
            value : amount - dust
        }();

        sequence = _wormhole.publishMessage(nonceValue, stream, CONSISTENCY_LEVEL);
    }

    function normalizeAmount(uint256 amount, uint8 decimals) internal pure returns(uint256){
        if (decimals > 8) {
            amount /= 10 ** (decimals - 8);
        }
        return amount;
    }

    function deNormalizeAmount(uint256 amount, uint8 decimals) internal pure returns(uint256){
        if (decimals > 8) {
