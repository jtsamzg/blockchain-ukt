// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/utils/Pausable.sol";

contract UTKToken is ERC20, Ownable, Pausable {
    address public vaultContract;
    bool public vaultSet = false;

    event VaultContractSet(address indexed vaultAddress);
    event TokensMinted(address indexed to, uint256 amount);

    constructor() ERC20("UTK Token", "UTK") Ownable(msg.sender) {}

    /**
     * @dev Set the vault contract address. Can only be called once by the owner.
     * @param _vaultAddress The address of the vault contract
     */
    function setVaultContract(address _vaultAddress) external onlyOwner {
        require(!vaultSet, "Vault contract already set");
        require(_vaultAddress != address(0), "Invalid vault address");
        vaultContract = _vaultAddress;
        vaultSet = true;
        emit VaultContractSet(_vaultAddress);
    }

    /**
     * @dev Transfer function - users can freely transfer tokens but not back to vault
     * @param to The recipient address
     * @param amount The amount to transfer
     */
    function transfer(address to, uint256 amount) public virtual override returns (bool) {
        require(to != vaultContract, "Cannot transfer tokens back to vault contract");
        return super.transfer(to, amount);
    }

    /**
     * @dev TransferFrom function - users can freely transfer tokens but not back to vault
     * @param from The sender address
     * @param to The recipient address
     * @param amount The amount to transfer
     */
    function transferFrom(address from, address to, uint256 amount) public virtual override returns (bool) {
        require(to != vaultContract, "Cannot transfer tokens back to vault contract");
        return super.transferFrom(from, to, amount);
    }

    /**
     * @dev Mint additional tokens. Only owner can call this function and only to vault contract.
     * @param amount The amount to mint
     */
    function mint(uint256 amount) external onlyOwner {
        require(vaultSet, "Vault contract not set");
        _mint(vaultContract, amount);
        emit TokensMinted(vaultContract, amount);
    }

    /**
     * @dev Pause all token transfers
     */
    function pause() external onlyOwner {
        _pause();
    }

    /**
     * @dev Unpause all token transfers
     */
    function unpause() external onlyOwner {
        _unpause();
    }
}
