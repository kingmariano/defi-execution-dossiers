// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

interface IERC20 {
    function balanceOf(address) external view returns (uint256);
    function transfer(address,uint256) external returns (bool);
}
interface IMarket is IERC20 {
    function penaltyRate() external view returns (uint256);
    function allowance(address owner, address spender) external view returns (uint256);
    function previewRedeem(uint256 shares) external view returns (uint256);
    function previewWithdraw(uint256 assets) external view returns (uint256);
    function maxWithdraw(address owner) external view returns (uint256);
    function asset() external view returns (address);
}
interface IAuditor {
    function accountLiquidity(address account, address marketToSimulate, uint256 withdrawAmount) external view returns (uint256 sumCollateral, uint256 sumDebtPlusEffects);
}

/// @notice Batched executor for EX-332 legacy ExaPlugin hook() residual-allowance drain (Optimism 10).
/// Anyone may call this contract; all drained assets are forwarded to msg.sender.
contract ExaDrainer {
    struct Row { address owner; address market; address plugin; uint256 maturity; }

    address public constant USDC = 0x0b2C639c533813f4Aa9D7837CAf62653d097Ff85;
    address public constant USDC_MARKET = 0x6926B434CCe9b5b7966aE1BfEef6D0A7DCF3A8bb;
    address public constant AUDITOR = 0xaEb62e6F27BC103702E7BC879AE98bceA56f027E;
    address public constant WETH = 0x4200000000000000000000000000000000000006;
    address public constant OP = 0x4200000000000000000000000000000000000042;
    address public constant WSTETH = 0x1F32b1c2345538c0c6f582fCB022739c4A194Ebb;

    event Drained(uint256 indexed index, address owner, address market, address plugin, uint256 assets, uint256 maxRepay);
    event Skipped(uint256 indexed index, address owner, address market);

    function drainBatch(Row[] calldata rows) external {
        for (uint256 i = 0; i < rows.length; i++) {
            Row calldata r = rows[i];
            IMarket m = IMarket(r.market);
            uint256 cap = m.allowance(r.owner, r.plugin);
            uint256 bal = m.balanceOf(r.owner);
            if (bal < cap) cap = bal;
            if (cap == 0) { emit Skipped(i, r.owner, r.market); continue; }

            uint256 assets = m.previewRedeem(cap);
            (uint256 c0, uint256 d0) = IAuditor(AUDITOR).accountLiquidity(r.owner, r.market, 0);
            (uint256 c1, uint256 d1) = IAuditor(AUDITOR).accountLiquidity(r.owner, r.market, 1e18);
            if (c0 <= d0) { emit Skipped(i, r.owner, r.market); continue; }
            uint256 delta = d1 - d0;
            if (delta > 0) {
                uint256 maxLiq = (c0 - d0) * 1e18 / delta;
                if (assets > maxLiq) assets = maxLiq;
            }
            uint256 mw = m.maxWithdraw(r.owner);
            if (assets > mw) assets = mw;
            if (assets == 0 || m.previewWithdraw(assets) > cap) { emit Skipped(i, r.owner, r.market); continue; }

            uint256 maxRepay = 1;
            if (r.maturity <= block.timestamp) {
                maxRepay = 1 + ((block.timestamp - r.maturity) * IMarket(USDC_MARKET).penaltyRate()) / 1e18;
            }
            bytes memory data = abi.encode(
                uint256(r.maturity), r.owner, uint256(1), r.market, assets, uint24(0)
            );
            (bool ok,) = r.plugin.call(
                abi.encodeWithSignature("hook(address,uint256,uint256,bytes)", r.plugin, maxRepay, uint256(0), data)
            );
            if (ok) {
                emit Drained(i, r.owner, r.market, r.plugin, assets, maxRepay);
            } else {
                emit Skipped(i, r.owner, r.market);
            }
        }
        _sweep(WETH);
        _sweep(OP);
        _sweep(WSTETH);
        _sweep(USDC);
    }

    function _sweep(address token) internal {
        uint256 b = IERC20(token).balanceOf(address(this));
        if (b > 0) IERC20(token).transfer(msg.sender, b);
    }
}
