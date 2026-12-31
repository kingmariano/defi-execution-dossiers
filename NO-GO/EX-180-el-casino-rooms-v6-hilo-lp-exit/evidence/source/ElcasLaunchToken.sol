// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";

interface ILaunchpadCreator { function creatorOf(address token) external view returns (address); }

/**
 * @title ElcasLaunchToken — a plain ERC-20 made by ElcasLaunchpad: fixed supply (1e9), 18 decimals, no mint, no tax,
 * no blacklist, no owner. It carries its own profile on-chain (logo, description, links), so no database is needed.
 *
 * LAUNCH PROTECTION. For the launch block and the next two, a wallet buying from the token's pool may hold at most 5 %
 * of the supply, and in the launch block itself only the creator's initial buy goes through. Sells and wallet-to-wallet
 * transfers are never limited, and the limits end by themselves.
 */
contract ElcasLaunchToken is ERC20 {
    uint256 public constant SUPPLY = 1_000_000_000 ether;
    uint256 public constant MAX_WALLET_BPS = 500;
    uint256 public constant PROTECT_BLOCKS = 2;

    struct Socials { string website; string x; string telegram; string discord; string farcaster; }

    address public immutable launchpad;
    address public liquidityPool;
    uint64  public launchBlock;
    string  public logo;
    string  public description;
    Socials internal _socials;

    event MetadataUpdated(string logo, string description);
    event SocialsUpdated(string website, string x, string telegram, string discord, string farcaster);

    error NotCreator(); error NotLaunchpad(); error LaunchProtected();

    constructor(string memory name_, string memory symbol_, string memory logo_, string memory description_, Socials memory s)
        ERC20(name_, symbol_)
    {
        launchpad = msg.sender;
        logo = logo_; description = description_; _socials = s;
        _mint(msg.sender, SUPPLY);
    }

    /// the launch wallet (fee payout); it can be handed over through the launchpad
    function creator() public view returns (address) { return ILaunchpadCreator(launchpad).creatorOf(address(this)); }

    function socials() external view returns (string memory website, string memory x, string memory telegram, string memory discord, string memory farcaster) {
        Socials storage s = _socials;
        return (s.website, s.x, s.telegram, s.discord, s.farcaster);
    }

    /// the creator keeps the profile up to date (logo URL / IPFS, description, links)
    function setMetadata(string calldata logo_, string calldata description_) external {
        if (msg.sender != creator()) revert NotCreator();
        logo = logo_; description = description_;
        emit MetadataUpdated(logo_, description_);
    }

    function setSocials(Socials calldata s) external {
        if (msg.sender != creator()) revert NotCreator();
        _socials = s;
        emit SocialsUpdated(s.website, s.x, s.telegram, s.discord, s.farcaster);
    }

    /// called once by the launchpad when the pool exists
    function setPool(address pool) external {
        if (msg.sender != launchpad || liquidityPool != address(0)) revert NotLaunchpad();
        liquidityPool = pool; launchBlock = uint64(block.number);
    }

    function _update(address from, address to, uint256 value) internal override {
        if (from == liquidityPool && from != address(0) && to != launchpad && block.number <= launchBlock + PROTECT_BLOCKS) {
            if (block.number == launchBlock && to != creator()) revert LaunchProtected();
            if (balanceOf(to) + value > SUPPLY * MAX_WALLET_BPS / 10_000) revert LaunchProtected();
        }
        super._update(from, to, value);
    }
}
