# LegacyVault — a Dead Man's Switch for crypto inheritance

**Reactive Omni Buildathon — "Set It and Forget It" track** (DoraHacks, Dec 2026).
Built with the [Reactive Network](https://dev.reactive.network/) (Lasna testnet) + Ethereum Sepolia.

## The problem

If a wallet owner dies or permanently loses access, the crypto in their wallet
is gone forever. There is no "heir" on-chain.

## How it works

1. The owner deposits ETH into `LegacyVault` (Ethereum Sepolia), names an heir,
   and sets an inactivity threshold.
2. The owner "checks in" regularly via `checkIn()` — each check-in resets the timer.
3. `LegacyReactor` (Lasna testnet) subscribes to the vault's `CheckedIn` events
   and to Lasna `Cron10` ticks. If no check-in is seen for `threshold + 60s`,
   it requests **one** callback — then unsubscribes from everything so it stops
   being billed for Cron ticks.
4. The callback executes `LegacyVault.release(address)`, paying the whole vault
   balance to the heir. Full loop on-chain: deposit → silence → reactive tx
   (Lasna) → callback tx (Sepolia).

The vault enforces the inactivity threshold itself (on Sepolia time), so an
early or mistaken callback can never release funds. The reactor waits
`threshold + 60s` (Lasna time) to cover cross-chain clock skew.

## Demo parameters

- Demo threshold: **90 seconds** (constructor arg). Production deployments
  would use e.g. 180 days — the threshold is just a constructor argument.
- Demo loop (addresses + tx hashes below once deployed).

## Contracts

| Contract | Chain | Address |
|---|---|---|
| `LegacyReactor` | Reactive Lasna (5318007) | TBD |
| `LegacyVault` | Ethereum Sepolia (11155111) | TBD |

Sepolia callback proxy: `0xc9f36411C9897e7F959D99ffca2a0Ba7ee0D7bDA`

## Transactions (demo loop)

TBD after deployment — deposit / reactive / callback tx hashes.

## Run the tests

```bash
forge test
```

15 tests: vault unit (7), reactor unit with mocked system contract (7),
Sepolia fork vs the real callback proxy (1).

## Deploy

```bash
# 1. Reactor on Lasna
forge script script/DeployReactor.s.sol --rpc-url lasna --broadcast --private-key $PRIVATE_KEY
# 2. Vault on Sepolia (env: REACTOR=<lasna reactor>, HEIR=<heir address>)
forge script script/DeployVault.s.sol --rpc-url sepolia --broadcast --private-key $PRIVATE_KEY
# 3. Attach vault to reactor (env: REACTOR=<lasna reactor>, VAULT=<sepolia vault>)
forge script script/WatchVault.s.sol --rpc-url lasna --broadcast --private-key $PRIVATE_KEY
```

RPC endpoints are in `foundry.toml` (`lasna`, `sepolia`).

## AI disclosure

This project was built with AI assistance (Muse): the Solidity contracts,
tests, documentation and demo video were produced with AI help and reviewed by
the author. No AI-generated content is hidden — see the hackathon submission
for the full disclosure.
