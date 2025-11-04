const hre = require("hardhat");

async function main() {
  const [deployer] = await hre.ethers.getSigners();

  console.log("Deploying Storage Network contract with account:", deployer.address);

  const StorageNetwork = await hre.ethers.getContractFactory("StorageNetwork");
  const storageNetwork = await StorageNetwork.deploy();

  await storageNetwork.deployed();

  console.log("Storage Network deployed to:", storageNetwork.address);
}

main()
  .then(() => process.exit(0))
  .catch(error => {
    console.error(error);
    process.exit(1);
  });
