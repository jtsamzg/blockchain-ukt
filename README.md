# Deployment

1. Add env variables from .env
    * `PRIVATE_KEY` of your wallet
    * `GOERLI_URL` from either alchemy or infuria
2. `npx harhat compile`
2. `npx hardhat run ./scripts/deploy.ts --network sepolia`
3.  Output should look like this
USDK deployed to: 0x7C043d4D2b505740742dF6Fdb79C5caEe08728a5

4. type `npx hardhat verify <ADDRESS> <CONSTRUCTOR_ARGS> --sepolia`
ex: npx hardhat verify 0x7C043d4D2b505740742dF6Fdb79C5caEe08728a5 --network sepolia
