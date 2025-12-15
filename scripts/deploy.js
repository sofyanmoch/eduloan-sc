// Deployment script untuk EduLoan smart contract
// Compatible dengan Hardhat atau Ethers.js

const hre = require("hardhat");

async function main() {
  console.log("🚀 Deploying EduLoan Contract to Mantle Network...\n");

  // Get deployer account
  const [deployer] = await hre.ethers.getSigners();
  console.log("📝 Deploying with account:", deployer.address);

  // Check balance
  const balance = await hre.ethers.provider.getBalance(deployer.address);
  console.log("💰 Account balance:", hre.ethers.formatEther(balance), "MNT\n");

  // Deploy contract
  console.log("⏳ Deploying EduLoan contract...");
  const EduLoan = await hre.ethers.getContractFactory("EduLoan");
  const eduLoan = await EduLoan.deploy();

  await eduLoan.waitForDeployment();
  const contractAddress = await eduLoan.getAddress();

  console.log("✅ EduLoan deployed to:", contractAddress);
  console.log("👤 Admin address:", deployer.address);

  // Fund the contract dengan initial capital
  console.log("\n💵 Funding contract with initial capital...");
  const fundAmount = hre.ethers.parseEther("50"); // 50 MNT
  const fundTx = await deployer.sendTransaction({
    to: contractAddress,
    value: fundAmount
  });
  await fundTx.wait();
  console.log("✅ Funded with:", hre.ethers.formatEther(fundAmount), "MNT");

  // Verify contract balance
  const contractBalance = await eduLoan.contractBalance();
  console.log("📊 Contract balance:", hre.ethers.formatEther(contractBalance), "MNT");

  console.log("\n" + "=".repeat(60));
  console.log("📋 DEPLOYMENT SUMMARY");
  console.log("=".repeat(60));
  console.log("Network:", hre.network.name);
  console.log("Contract Address:", contractAddress);
  console.log("Admin Address:", deployer.address);
  console.log("Initial Balance:", hre.ethers.formatEther(contractBalance), "MNT");
  console.log("=".repeat(60));

  console.log("\n📝 Save this contract address for interaction:");
  console.log(`export EDULOAN_ADDRESS="${contractAddress}"`);

  // Verify on explorer (jika di testnet/mainnet)
  if (hre.network.name !== "hardhat" && hre.network.name !== "localhost") {
    console.log("\n⏳ Waiting for block confirmations...");
    await eduLoan.deploymentTransaction().wait(5);

    console.log("\n🔍 Verifying contract on block explorer...");
    try {
      await hre.run("verify:verify", {
        address: contractAddress,
        constructorArguments: [],
      });
      console.log("✅ Contract verified successfully!");
    } catch (error) {
      console.log("⚠️  Verification failed:", error.message);
      console.log("You can verify manually at: https://explorer.testnet.mantle.xyz/address/" + contractAddress);
    }
  }

  console.log("\n✨ Deployment complete! Ready to accept loan applications.");
}

main()
  .then(() => process.exit(0))
  .catch((error) => {
    console.error(error);
    process.exit(1);
  });
