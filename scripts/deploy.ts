import { ethers } from "hardhat";

async function main() {
  console.log("Deploying UTK Token and Vault contracts...");

  // Get the deployer account
  const [deployer] = await ethers.getSigners();
  console.log("Deploying contracts with account:", deployer.address);

  // Define initial balance (1 million tokens with 18 decimals)
  const initialBalance = ethers.parseEther("1000000");

  // Deploy UTK Token contract
  const UTKToken = await ethers.getContractFactory("UTKToken");
  const utkToken = await UTKToken.deploy();
  console.log("UTK Token deployed to:", utkToken.address);

  // Deploy Vault contract
  const UTKVault = await ethers.getContractFactory("UTKVault");
  const utkVault = await UTKVault.deploy(utkToken.address, deployer.address);
  console.log("UTK Vault deployed to:", utkVault.address);

  // Set the vault contract address in the token contract
  const setVaultTx = await utkToken.setVaultContract(utkVault.address);
  await setVaultTx.wait();
  console.log("Vault contract address set in token contract");

  // Transfer initial tokens to vault
  const mintUTKTx = await utkToken.mint(initialBalance);
  await mintUTKTx.wait();
  console.log("Initial tokens were minted to vault:", ethers.formatEther(initialBalance), "UTK");

  console.log("\n" + "=".repeat(60));
  console.log("🚀 DEPLOYMENT SUCCESSFUL!");
  console.log("=".repeat(60));
  console.log("\n📋 CONTRACT ADDRESSES:");
  console.log("─".repeat(40));
  console.log("UTK Token Contract:", utkToken.address);
  console.log("UTK Vault Contract:", utkVault.address);
  console.log("Super Admin:", deployer.address);
  console.log("\n💰 TOKEN INFORMATION:");
  console.log("─".repeat(40));
  console.log("Initial Token Supply:", ethers.formatEther(initialBalance), "UTK");
  console.log("Vault Balance:", ethers.formatEther(await utkToken.balanceOf(utkVault.address)), "UTK");
  console.log("\n" + "=".repeat(60));

  console.log("\nNext Steps:");
  console.log("1. Add 5 admin addresses using utkVault.addAdmin(address)");
  console.log("2. Create transfer requests using utkVault.createTransferRequest(recipient, amount)");
  console.log("3. Sign transfer requests using utkVault.signTransferRequest(requestId)");
  console.log("4. Users can unlock tokens after 3 months using utkVault.unlockTokens()");
  console.log("5. After unlocking, users can freely transfer their tokens");
  console.log("6. To mint additional tokens, use utkToken.mint(amount) - tokens go directly to vault");
}

main()
  .then(() => process.exit(0))
  .catch((error) => {
    console.error(error);
    process.exit(1);
  });
