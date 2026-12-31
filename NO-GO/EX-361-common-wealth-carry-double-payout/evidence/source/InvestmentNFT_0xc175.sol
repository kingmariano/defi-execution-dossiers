// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.18;

import {ERC721Upgradeable} from "@openzeppelin/contracts-upgradeable/token/ERC721/ERC721Upgradeable.sol";
import {ERC721EnumerableUpgradeable} from "@openzeppelin/contracts-upgradeable/token/ERC721/extensions/ERC721EnumerableUpgradeable.sol";
import {ERC721URIStorageUpgradeable} from "@openzeppelin/contracts-upgradeable/token/ERC721/extensions/ERC721URIStorageUpgradeable.sol";
import {IERC165Upgradeable} from "@openzeppelin/contracts-upgradeable/utils/introspection/IERC165Upgradeable.sol";
import {IERC721Upgradeable} from "@openzeppelin/contracts-upgradeable/token/ERC721/IERC721Upgradeable.sol";
import {ERC2981Upgradeable} from "@openzeppelin/contracts-upgradeable/token/common/ERC2981Upgradeable.sol";
import {CheckpointsUpgradeable} from "@openzeppelin/contracts-upgradeable/utils/CheckpointsUpgradeable.sol";
import {CountersUpgradeable} from "@openzeppelin/contracts-upgradeable/utils/CountersUpgradeable.sol";
import {EnumerableSetUpgradeable} from "@openzeppelin/contracts-upgradeable/utils/structs/EnumerableSetUpgradeable.sol";
import {IInvestmentNFT} from "./interfaces/IInvestmentNFT.sol";
import {IMarketplace} from "./interfaces/IMarketplace.sol";
import {_add, _subtract} from "./libraries/Utils.sol";
import {OwnablePausable} from "./OwnablePausable.sol";
import {Base64} from "@openzeppelin/contracts/utils/Base64.sol";
import {IInvestmentFund} from "./interfaces/IInvestmentFund.sol";
import {BASIS_POINT_DIVISOR} from "./libraries/Constants.sol";

error InvestmentNft__AlreadyMinter();
error InvestmentNft__NotMinter();
error InvestmentNft__InvalidTokenValue();
error InvestmentNft__NotTokenOwner();
error InvestmentNft__SplitLimitExceeded();
error InvestmentNft__TokenValuesBeforeAfterSplitMismatch();
error InvestmentNft__InvestmentTooLow();
error InvestmentNft__TokenNotExists(uint256 _tokenId);
error InvestmentNft__TokenListed();
error InvestmentNft__InvalidMarketplaceAddress();
error InvestmentNft__NotCalledByMarketplace();
error InvestmentNFT__ZeroAddress();
error InvestmentNFT__NoTokensToMerge();
error InvestmentNFT__ArrayLengthMismatch();
error InvestmentNFT__TokenValueCorrectionAlreadyApplied();
error InvestmentNft__NotFund();
error InvestmentNft__InvalidAssetReturnBps();
error InvestmentNft__AssetReturnExceedsRemaining();

/**
 * @title Investment NFT contract
 */
contract InvestmentNFT is
    ERC721EnumerableUpgradeable,
    ERC721URIStorageUpgradeable,
    ERC2981Upgradeable,
    OwnablePausable,
    IInvestmentNFT
{
    using CheckpointsUpgradeable for CheckpointsUpgradeable.History;
    using CountersUpgradeable for CountersUpgradeable.Counter;
    using EnumerableSetUpgradeable for EnumerableSetUpgradeable.AddressSet;

    uint256 private constant SPLIT_LIMIT = 10;
    uint256 private constant DECIMALS = 100000;
    uint256 private constant INTEGERS = 1000;

    /**
     * @notice Minimum investment value
     */
    uint256 public minimumValue;

    /**
     * @notice Investment value assigned to token
     */
    mapping(uint256 => uint256) public tokenValue;

    CountersUpgradeable.Counter private _tokenIdCounter;
    mapping(address => bool) private _minters;

    EnumerableSetUpgradeable.AddressSet private _investors;
    mapping(address => CheckpointsUpgradeable.History) private _accountValueHistory;
    CheckpointsUpgradeable.History private _totalValueHistory;

    Metadata public metadata;
    IMarketplace private s_marketplace;
    mapping(uint256 => bool) private s_isListed;

    IInvestmentFund private s_fundContract;
    bool public tokenValueCorrectionApplied;

    /**
     * @notice Cumulative asset-return bps applied via provideProfit (10000 = 100% of original tokenValue).
     * @dev Additive, not compounded. remaining = 10000 - distributed.
     *      Uninitialized (0) means nothing has been returned yet.
     */
    uint256 private s_distributedAssetBps;

    /**
     * @notice History of asset-return haircuts. Each provideProfit with bps > 0 appends one.
     */
    AssetReturn[] private s_assetReturns;

    /// @custom:oz-upgrades-unsafe-allow constructor
    constructor() {
        _disableInitializers();
    }

    /**
     * @notice Initializes the contract
     * @param name Investment NFT name
     * @param symbol Investment NFT symbol
     * @param owner Contract owner
     * @param royaltyAccount Address where to send royalty
     * @param royaltyValue Royalty value in basis points
     * @param _minimumValue Minimum investment value
     * @param _metadata Metadata structure
     */
    function initialize(
        string memory name,
        string memory symbol,
        address owner,
        address royaltyAccount,
        uint96 royaltyValue,
        uint256 _minimumValue,
        Metadata memory _metadata,
        IMarketplace _marketplace
    ) public initializer {
        // Initialize base contracts in linearized order to satisfy OZ Upgrades checks
        __Context_init();
        __ERC165_init();
        __ERC721_init(name, symbol);
        __ERC721Enumerable_init();
        __ERC721URIStorage_init();
        __OwnablePausable_init(owner);
        _setDefaultRoyalty(royaltyAccount, royaltyValue);

        _minters[owner] = true;
        minimumValue = _minimumValue;
        metadata = Metadata({
            name: _metadata.name,
            description: _metadata.description,
            image: _metadata.image,
            externalUrl: _metadata.externalUrl
        });
        s_marketplace = _marketplace;
    }

    /**
     * @notice Adds account to minter list
     * @param account Address to be added
     */
    function addMinter(address account) external onlyOwner {
        if (_minters[account]) revert InvestmentNft__AlreadyMinter();

        _minters[account] = true;
        emit MinterAdded(_msgSender(), account);
    }

    /**
     * @notice Removes account from minter list
     * @param account Address to be removed
     */
    function removeMinter(address account) external onlyOwner {
        if (!_minters[account]) revert InvestmentNft__NotMinter();

        _minters[account] = false;
        emit MinterRemoved(_msgSender(), account);
    }

    /**
     * @notice Returns if account has minter rights
     * @param account Address to check rights for
     */
    function isMinter(address account) external view returns (bool) {
        return _minters[account];
    }

    /**
     * @inheritdoc IInvestmentNFT
     */
    function mint(address to, uint256 value) external whenNotPaused {
        if (!_minters[_msgSender()]) revert InvestmentNft__NotMinter();
        if (value < minimumValue) revert InvestmentNft__InvestmentTooLow();
        _mintWithURI(to, value);
    }

    /**
     * @inheritdoc IInvestmentNFT
     */
    function split(uint256 tokenId, uint256[] calldata values) external virtual whenNotPaused {
        _validateSplit(tokenId, values);

        _burn(tokenId);
        _resetTokenRoyalty(tokenId);

        address owner = _msgSender();
        for (uint256 i; i < values.length; ) {
            _mintWithURI(owner, values[i]);
            unchecked {
                i++;
            }
        }

        emit TokenSplitted(_msgSender(), tokenId);
    }

    /**
     * @inheritdoc IInvestmentNFT
     */
    function merge(uint256[] calldata tokenIds) external virtual whenNotPaused {
        if (tokenIds.length < 2) revert InvestmentNFT__NoTokensToMerge();

        uint256 totalValue;

        for (uint256 i; i < tokenIds.length; ) {
            uint256 tid = tokenIds[i];
            if (_msgSender() != ownerOf(tid)) revert InvestmentNft__NotTokenOwner();
            if (s_marketplace.getListingByTokenId(address(this), tid).listed) {
                revert InvestmentNft__TokenListed();
            }

            totalValue += tokenValue[tid];

            _burn(tid);
            _resetTokenRoyalty(tid);
            unchecked {
                i++;
            }
        }

        uint256 newTokenId = _tokenIdCounter.current();
        _mintWithURI(_msgSender(), totalValue);

        emit TokensMerged(_msgSender(), newTokenId, tokenIds);
    }

    /**
     * @inheritdoc IInvestmentNFT
     */
    function burn(uint256 tokenId) external whenNotPaused {
        if (!_isApprovedOrOwner(_msgSender(), tokenId)) revert InvestmentNft__NotTokenOwner();

        uint256 value = tokenValue[tokenId];
        _burn(tokenId);

        emit TokenBurned(_msgSender(), tokenId, value);
    }

    /**
     * @inheritdoc IInvestmentNFT
     */
    function tokenValueBatch(uint256[] calldata tokenIds) external view returns (uint256[] memory values) {
        values = new uint256[](tokenIds.length);
        for (uint256 i; i < tokenIds.length; ) {
            if (!_exists(tokenIds[i])) revert InvestmentNft__TokenNotExists(tokenIds[i]);
            values[i] = tokenValue[tokenIds[i]];
            unchecked {
                i++;
            }
        }
        return values;
    }

    /**
     * @inheritdoc IInvestmentNFT
     */
    function remainingAssetBps() public view returns (uint256) {
        return BASIS_POINT_DIVISOR - s_distributedAssetBps;
    }

    /**
     * @inheritdoc IInvestmentNFT
     */
    function distributedAssetBps() external view returns (uint256) {
        return s_distributedAssetBps;
    }

    /**
     * @inheritdoc IInvestmentNFT
     */
    function effectiveTokenValue(uint256 tokenId) public view returns (uint256) {
        if (!_exists(tokenId)) revert InvestmentNft__TokenNotExists(tokenId);
        return (tokenValue[tokenId] * remainingAssetBps()) / BASIS_POINT_DIVISOR;
    }

    /**
     * @inheritdoc IInvestmentNFT
     */
    function effectiveTokenValueBatch(uint256[] calldata tokenIds) external view returns (uint256[] memory values) {
        values = new uint256[](tokenIds.length);
        uint256 remaining = remainingAssetBps();
        for (uint256 i; i < tokenIds.length; ) {
            if (!_exists(tokenIds[i])) revert InvestmentNft__TokenNotExists(tokenIds[i]);
            values[i] = (tokenValue[tokenIds[i]] * remaining) / BASIS_POINT_DIVISOR;
            unchecked {
                i++;
            }
        }
    }

    /**
     * @inheritdoc IInvestmentNFT
     */
    function getAssetReturnsCount() external view returns (uint256) {
        return s_assetReturns.length;
    }

    /**
     * @inheritdoc IInvestmentNFT
     */
    function getAssetReturn(uint256 index) external view returns (AssetReturn memory) {
        return s_assetReturns[index];
    }

    /**
     * @inheritdoc IInvestmentNFT
     */
    function getAssetReturns() external view returns (AssetReturn[] memory) {
        return s_assetReturns;
    }

    /**
     * @inheritdoc IInvestmentNFT
     * @dev Additive vs original tokenValue. 20% then 20% → 60 remaining, not 64.
     */
    function applyAssetReturn(uint256 reductionBps) external {
        if (_msgSender() != address(s_fundContract)) revert InvestmentNft__NotFund();
        if (reductionBps == 0 || reductionBps > BASIS_POINT_DIVISOR) {
            revert InvestmentNft__InvalidAssetReturnBps();
        }

        uint256 remaining = remainingAssetBps();
        if (reductionBps > remaining) revert InvestmentNft__AssetReturnExceedsRemaining();

        s_distributedAssetBps += reductionBps;
        uint256 newRemaining = remainingAssetBps();

        s_assetReturns.push(
            AssetReturn({bps: reductionBps, remainingAssetBps: newRemaining, timestamp: block.timestamp})
        );

        emit AssetReturnApplied(_msgSender(), reductionBps, newRemaining);
    }

    /**
     * @inheritdoc IInvestmentNFT
     */
    function applyTokenValueCorrection(uint256[] calldata tokenIds, uint256[] calldata newValues) external onlyOwner {
        if (tokenValueCorrectionApplied) revert InvestmentNFT__TokenValueCorrectionAlreadyApplied();
        if (tokenIds.length != newValues.length) revert InvestmentNFT__ArrayLengthMismatch();

        tokenValueCorrectionApplied = true;

        for (uint256 i; i < tokenIds.length; ) {
            uint256 tokenId = tokenIds[i];
            uint256 newValue = newValues[i];
            if (!_exists(tokenId)) revert InvestmentNft__TokenNotExists(tokenId);
            if (newValue == 0) revert InvestmentNft__InvalidTokenValue();

            uint256 oldValue = tokenValue[tokenId];
            if (oldValue != newValue) {
                address tokenOwner = ownerOf(tokenId);
                tokenValue[tokenId] = newValue;
                _onTokenValueCorrected(tokenOwner, oldValue, newValue);
            }

            unchecked {
                i++;
            }
        }

        emit TokenValuesCorrected(_msgSender(), tokenIds, newValues);
    }

    /**
     * @inheritdoc IInvestmentNFT
     */ function setMetadataName(string memory _name) external override onlyOwner {
        metadata.name = _name;

        emit MetadataNameChanged(_name);
    }

    /**
     * @inheritdoc IInvestmentNFT
     */ function setMetadataDescription(string memory _description) external override onlyOwner {
        metadata.description = _description;

        emit MetadataDescriptionChanged(_description);
    }

    /**
     * @inheritdoc IInvestmentNFT
     */ function setMetadataImage(string memory _image) external override onlyOwner {
        metadata.image = _image;

        emit MetadataImageChanged(_image);
    }

    /**
     * @inheritdoc IInvestmentNFT
     */ function setMetadataExternalUrl(string memory _extenralUrl) external override onlyOwner {
        metadata.externalUrl = _extenralUrl;

        emit MetadataExternalUrlChanged(_extenralUrl);
    }

    /**
     * @inheritdoc IInvestmentNFT
     */ function setMinimumValue(uint256 _minimumValue) external override onlyOwner {
        minimumValue = _minimumValue;

        emit MinimumValueChanged(_minimumValue);
    }

    /**
     * @inheritdoc IInvestmentNFT
     */ function setAllMetadata(Metadata memory _metadata) external override onlyOwner {
        metadata.name = _metadata.name;
        metadata.description = _metadata.description;
        metadata.image = _metadata.image;
        metadata.externalUrl = _metadata.externalUrl;

        emit MetadataChanged(_metadata.name, _metadata.description, _metadata.image, _metadata.externalUrl);
    }

    /**
     * @inheritdoc IInvestmentNFT
     */
    function setMarketplaceAddress(address _address) external onlyOwner {
        if (_address == address(0)) revert InvestmentNft__InvalidMarketplaceAddress();
        s_marketplace = IMarketplace(_address);

        emit MarketplaceAddressChanged(_address);
    }

    /**
     * @inheritdoc IInvestmentNFT
     */
    function setRoyalty(address _address, uint96 _value) external onlyOwner {
        if (_address == address(0)) revert InvestmentNFT__ZeroAddress();
        _setDefaultRoyalty(_address, _value);

        emit RoyaltyChanged(_address, _value);
    }

    /**
     * @inheritdoc IInvestmentNFT
     */
    function getInvestmentValue(address account) public view virtual returns (uint256) {
        return _accountValueHistory[account].latest();
    }

    /**
     * @inheritdoc IInvestmentNFT
     */
    function getPastInvestmentValue(address account, uint256 blockNumber) public view virtual returns (uint256) {
        return _accountValueHistory[account].getAtProbablyRecentBlock(blockNumber);
    }

    /**
     * @inheritdoc IInvestmentNFT
     */
    function getTotalInvestmentValue() public view virtual returns (uint256) {
        return _totalValueHistory.latest();
    }

    /**
     * @inheritdoc IInvestmentNFT
     */
    function getPastTotalInvestmentValue(uint256 blockNumber) public view virtual returns (uint256) {
        return _totalValueHistory.getAtProbablyRecentBlock(blockNumber);
    }

    /**
     * @inheritdoc IInvestmentNFT
     */
    function getParticipation(address account) external view returns (uint256, uint256) {
        return (getInvestmentValue(account), getTotalInvestmentValue());
    }

    /**
     * @inheritdoc IInvestmentNFT
     */
    function getPastParticipation(address account, uint256 blockNumber) external view returns (uint256, uint256) {
        return (getPastInvestmentValue(account, blockNumber), getPastTotalInvestmentValue(blockNumber));
    }

    /**
     * @inheritdoc IInvestmentNFT
     */
    function getInvestors() external view returns (address[] memory) {
        return _investors.values();
    }

    /**
     * @inheritdoc IInvestmentNFT
     */
    function marketplace() external view returns (address) {
        return address(s_marketplace);
    }

    /**
     * @dev Returns the metadata JSON for the given tokenId
     */
    function tokenURI(
        uint256 tokenId
    ) public view override(ERC721Upgradeable, ERC721URIStorageUpgradeable) returns (string memory) {
        string memory json = Base64.encode(
            bytes(
                string(
                    abi.encodePacked(
                        '{"name": "',
                        metadata.name,
                        '",',
                        '"description": "',
                        metadata.description,
                        '",',
                        '"image_data": "',
                        tokenImageWithPercentage(tokenId),
                        '",',
                        '"external_url": "',
                        metadata.externalUrl,
                        '",',
                        '"attributes": [{"trait_type":"value","value":"',
                        getSharePercentage(tokenId),
                        '"}]',
                        "}"
                    )
                )
            )
        );

        // Create token URI
        return string(abi.encodePacked("data:application/json;base64,", json));
    }

    /**
     * @inheritdoc IInvestmentNFT
     */
    function getSharePercentage(uint256 _tokenId) public view override returns (string memory) {
        if (!_exists(_tokenId)) revert InvestmentNft__TokenNotExists(_tokenId);

        uint256 nominator = tokenValue[_tokenId];
        uint256 denominator = getTotalInvestmentValue();

        // Calculate percentage
        uint256 percentage = (nominator * DECIMALS) / denominator; // Multiply by 100000 to get six decimals

        // Convert percentage to string
        string memory percentageString = toString(percentage / INTEGERS); // Divide by 1000 to get back to four decimals

        // Get the digits after the decimal point
        uint256 digits = percentage % INTEGERS;

        if (digits == 0) {
            percentageString = string(abi.encodePacked(percentageString, "%"));
        } else {
            // Pad with zeros if necessary
            string memory decimalDigits = digits < 10
                ? string(abi.encodePacked("00", toString(digits)))
                : (digits < 100 ? string(abi.encodePacked("0", toString(digits))) : toString(digits));
            // Append the decimal point and four digits after it
            percentageString = string(abi.encodePacked(percentageString, ".", decimalDigits, "%"));
        }

        return percentageString;
    }

    /**
     * @inheritdoc IInvestmentNFT
     */
    function getSharePercentages(uint256[] memory _tokenIds) public view override returns (string[] memory) {
        // Create a string array to store the share percentages
        string[] memory percentages = new string[](_tokenIds.length);

        // Loop through each tokenId
        for (uint256 i = 0; i < _tokenIds.length; i++) {
            // Call getSharePercentage for each tokenId and store it in the percentages array
            percentages[i] = getSharePercentage(_tokenIds[i]);
        }

        // Return the array of share percentages
        return percentages;
    }

    /**
     * @inheritdoc IInvestmentNFT
     */
    function getFontSize(uint256 _tokenId) public view returns (string memory) {
        uint256 stringLength = bytes(getSharePercentage(_tokenId)).length;
        string memory lengthString;
        if (stringLength == 2) {
            lengthString = toString(40);
        } else if (stringLength == 3) {
            lengthString = toString(35);
        } else if (stringLength == 4) {
            lengthString = toString(30);
        } else if (stringLength == 5) {
            lengthString = toString(25);
        } else if (stringLength == 6) {
            lengthString = toString(23);
        } else if (stringLength == 7) {
            lengthString = toString(20);
        }
        return lengthString;
    }

    /**
     * @inheritdoc IInvestmentNFT
     */
    function tokenImageWithPercentage(uint256 _tokenId) public view override returns (string memory) {
        string memory textElement = string(
            abi.encodePacked(
                "<text x='85%' y='15%' font-size='",
                getFontSize(_tokenId),
                "' fill='white' text-anchor='middle' dominant-baseline='middle'>",
                getSharePercentage(_tokenId),
                "</text>"
            )
        );

        return string(abi.encodePacked(metadata.image, textElement, "</svg>"));
    }

    /**
     * @inheritdoc IERC165Upgradeable
     */
    function supportsInterface(
        bytes4 interfaceId
    )
        public
        view
        virtual
        override(IERC165Upgradeable, ERC721Upgradeable, ERC721EnumerableUpgradeable, ERC2981Upgradeable)
        returns (bool)
    {
        return
            interfaceId == type(IInvestmentNFT).interfaceId ||
            ERC2981Upgradeable.supportsInterface(interfaceId) ||
            super.supportsInterface(interfaceId);
    }

    function _mintWithURI(address to, uint256 value) private {
        if (value <= 0) revert InvestmentNft__InvalidTokenValue();

        uint256 tokenId = _tokenIdCounter.current();
        _tokenIdCounter.increment();

        tokenValue[tokenId] = value;
        _safeMint(to, tokenId);
    }

    function _burn(uint256 tokenId) internal override(ERC721Upgradeable, ERC721URIStorageUpgradeable) {
        super._burn(tokenId);
        tokenValue[tokenId] = 0;
        _resetTokenRoyalty(tokenId);
    }

    function _validateSplit(uint256 tokenId, uint256[] calldata values) private view {
        if (s_marketplace.getListingByTokenId(address(this), tokenId).listed) {
            revert InvestmentNft__TokenListed();
        }
        if (_msgSender() != ownerOf(tokenId)) revert InvestmentNft__NotTokenOwner();
        if (values.length > SPLIT_LIMIT) revert InvestmentNft__SplitLimitExceeded();
        uint256 valuesSum = 0;
        uint256 minimumNftValue = minimumValue;
        for (uint256 i; i < values.length; ) {
            if (values[i] < minimumNftValue) revert InvestmentNft__InvestmentTooLow();
            valuesSum += values[i];
            unchecked {
                i++;
            }
        }
        if (valuesSum != tokenValue[tokenId]) revert InvestmentNft__TokenValuesBeforeAfterSplitMismatch();
    }

    function _beforeTokenTransfer(
        address from,
        address to,
        uint256 tokenId,
        uint256 batchSize
    ) internal override(ERC721Upgradeable, ERC721EnumerableUpgradeable) whenNotPaused {
        super._beforeTokenTransfer(from, to, tokenId, batchSize);
        if (s_marketplace.getListingByTokenId(address(this), tokenId).listed) {
            s_marketplace.cancelListing(address(this), tokenId);
        }
    }

    function _afterTokenTransfer(
        address from,
        address to,
        uint256 firstTokenId,
        uint256 batchSize
    ) internal virtual override {
        super._afterTokenTransfer(from, to, firstTokenId, batchSize);

        if (from != to) {
            if (from == address(0)) {
                _onTokenMinted(to, firstTokenId);
            } else if (to == address(0)) {
                _onTokenBurned(from, firstTokenId);
            } else {
                _onTokenTransferred(from, to, firstTokenId);
            }
        }
    }

    function _onTokenMinted(address to, uint256 tokenId) internal virtual {
        uint256 value = tokenValue[tokenId];
        _totalValueHistory.push(_add, value);
        _addAccountValue(to, value);
    }

    function _onTokenBurned(address from, uint256 tokenId) internal virtual {
        uint256 value = tokenValue[tokenId];
        _totalValueHistory.push(_subtract, value);
        _subtractAccountValue(from, value);
    }

    function _onTokenTransferred(address from, address to, uint256 tokenId) internal virtual {
        uint256 value = tokenValue[tokenId];
        _subtractAccountValue(from, value);
        _addAccountValue(to, value);
    }

    function _onTokenValueCorrected(address account, uint256 oldValue, uint256 newValue) internal virtual {
        if (newValue > oldValue) {
            uint256 delta = newValue - oldValue;
            _totalValueHistory.push(_add, delta);
            _addAccountValue(account, delta);
        } else {
            uint256 delta = oldValue - newValue;
            _totalValueHistory.push(_subtract, delta);
            _subtractAccountValue(account, delta);
        }
    }

    function _addAccountValue(address account, uint256 value) internal virtual {
        _accountValueHistory[account].push(_add, value);
        _investors.add(account);
    }

    /**
     * @inheritdoc ERC721Upgradeable
     */
    function approve(address to, uint256 tokenId) public virtual override(ERC721Upgradeable, IERC721Upgradeable) {
        super.approve(to, tokenId);
        if (to != address(s_marketplace) && s_marketplace.getListingByTokenId(address(this), tokenId).listed) {
            s_marketplace.cancelListing(address(this), tokenId);
        }
    }

    /**
     * @inheritdoc ERC721Upgradeable
     */
    function setApprovalForAll(
        address operator,
        bool approved
    ) public virtual override(ERC721Upgradeable, IERC721Upgradeable) {
        super.setApprovalForAll(operator, approved);
        if (operator == address(s_marketplace) && !approved) {
            uint256 balance = balanceOf(_msgSender());
            for (uint256 i; i < balance; ) {
                uint256 tokenId = tokenOfOwnerByIndex(_msgSender(), i);
                if (s_marketplace.getListingByTokenId(address(this), tokenId).listed) {
                    s_marketplace.cancelListing(address(this), tokenId);
                }
                unchecked {
                    i++;
                }
            }
        }
    }

    function _subtractAccountValue(address account, uint256 value) internal virtual {
        _accountValueHistory[account].push(_subtract, value);
        if (balanceOf(account) == 0) {
            _investors.remove(account);
        }
    }

    // Function to convert uint to string
    function toString(uint256 value) private pure returns (string memory) {
        if (value == 0) {
            return "0";
        }
        uint256 temp = value;
        uint256 digits;
        while (temp != 0) {
            digits++;
            temp /= 10;
        }
        bytes memory buffer = new bytes(digits);
        while (value != 0) {
            digits -= 1;
            buffer[digits] = bytes1(uint8(48 + uint256(value % 10)));
            value /= 10;
        }
        return string(buffer);
    }

    /**
     * @notice Get detailed information about a token's value and claim status
     * @param _tokenId ID of the token to query
     * @return _tokenValue The value of the token
     * @return _unclaimedTokens Tokens that are available to be claimed for this NFT
     * @return _claimedTokens Tokens that have already been claimed for this NFT
     */
    function getTokenClaimDetails(
        uint256 _tokenId
    ) external view returns (uint256 _tokenValue, uint256 _unclaimedTokens, uint256 _claimedTokens) {
        if (!_exists(_tokenId)) revert InvestmentNft__TokenNotExists(_tokenId);

        // Get the token value
        _tokenValue = tokenValue[_tokenId];

        // Get the owner of the token
        address owner = ownerOf(_tokenId);

        // Get the fund contract
        address fundAddress = address(s_fundContract);

        // If fund contract is not set or if there are no payouts yet, return only token value
        if (fundAddress == address(0)) {
            return (_tokenValue, 0, 0);
        }

        IInvestmentFund fund = IInvestmentFund(fundAddress);

        // Handle the case where there are no payouts yet
        try fund.getPayoutsCount() returns (uint256 payoutsCount) {
            if (payoutsCount == 0) {
                // If there are no payouts yet, just return the token value
                return (_tokenValue, 0, 0);
            }
        } catch {
            // If the call fails, return only token value
            return (_tokenValue, 0, 0);
        }

        // Get owner's total investment value
        uint256 ownerTotalValue = getInvestmentValue(owner);

        // Calculate token's proportion of owner's total investment
        uint256 proportion = ownerTotalValue > 0 ? (_tokenValue * 1e18) / ownerTotalValue : 0;

        // Get available unclaimed funds for the owner
        uint256 availableAmount;
        try fund.getAvailableFundsDetails(owner) returns (uint256 amount, uint256, uint256) {
            availableAmount = amount;
        } catch {
            // If getAvailableFundsDetails fails, return just the token value
            return (_tokenValue, 0, 0);
        }

        // Calculate unclaimed amount for this NFT
        _unclaimedTokens = (availableAmount * proportion) / 1e18;

        // Calculate the total income the token is entitled to
        uint256 totalIncome;
        try fund.totalIncome() returns (uint256 income) {
            totalIncome = income;
        } catch {
            return (_tokenValue, _unclaimedTokens, 0);
        }

        uint256 totalInvestmentValue = getTotalInvestmentValue();
        uint256 totalEntitlement = totalInvestmentValue > 0 ? (totalIncome * _tokenValue) / totalInvestmentValue : 0;

        // Calculate claimed tokens by subtracting unclaimed from total entitlement
        _claimedTokens = totalEntitlement > _unclaimedTokens ? totalEntitlement - _unclaimedTokens : 0;

        return (_tokenValue, _unclaimedTokens, _claimedTokens);
    }

    function _setFundContract(address _fundAddress) internal {
        if (_fundAddress == address(0)) revert InvestmentNFT__ZeroAddress();
        s_fundContract = IInvestmentFund(_fundAddress);
        emit FundContractSet(_fundAddress);
    }

    /**
     * @notice Sets the fund contract address
     * @param _fundAddress Address of the fund contract
     */
    function setFundContract(address _fundAddress) external onlyOwner {
        _setFundContract(_fundAddress);
    }

    function fundContract() external view returns (address) {
        return address(s_fundContract);
    }

    event FundContractSet(address fundContract);

    uint256[34] private __gap;
}
