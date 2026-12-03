# AutoDCA — Set It and Forget It Dollar-Cost Averaging

**Track:** Reactive Omni Buildathon — *Set It and Forget It*
**Network:** Reactive Lasna testnet (chain ID 5318007)

Deposit once, set a plan, walk away. AutoDCA buys a fixed amount of an
asset on a schedule you choose — forever, with no keeper, no bot server,
and nothing to babysit. The schedule is enforced on-chain by a
[Reactive](https://reactive.network) smart contract.

## How it works

```
DcaClock.tick(user)  ──event──▶  AutoDcaReactive (Lasna)
                                      │  react(): verifies origin/topic,
                                      │  emits Callback
                                      ▼
Reactive Network ──callback tx──▶  DcaVault.executeBuy(rvmId, user)
                                      │  checks plan due + funded,
                                      │  swaps via SimpleSwap
                                      ▼
                               BuyExecuted(user, spent, bought, nextDue)
```

1. **DcaClock** (origin) — anyone can `tick(user)` to announce a schedule
   check. In production this role belongs to any periodic event source
   (keeper, oracle update, cron contract); stray ticks are harmless
   because the vault enforces due times itself.
2. **AutoDcaReactive** (reactive contract) — subscribes to `Tick` events
   in its constructor and forwards each one as a callback to the vault.
   It holds no user funds and makes no decisions; all logic lives in
   the vault.
3. **DcaVault** (destination) — holds user deposits and plans. Its
   `executeBuy` can only be called by the Reactive callback proxy
   (`authorizedSenderOnly`) and only for this reactive contract's RVM
   (`rvmIdOnly`). It buys through the swap pool, credits the user's
   asset balance, and advances the schedule — snapping forward instead
   of bursting if ticks were missed.
4. **SimpleSwap** — a fixed-rate pool standing in for a DEX so the demo
   is fully self-contained on testnet (ASSET reference price $2,500).
   Swapping this for a real Uniswap pool is a two-line change.
5. **TestToken** — minimal ERC-20 with open mint (valueless testnet
   tokens so anyone can reproduce the demo).

Users can withdraw their USD or accumulated asset at any time, and a
plan auto-cancels when the deposit runs out.

## Why Reactive?

A DCA bot normally means running a server 24/7, guarding a hot wallet,
and paying for infrastructure — for a task a contract can do alone.
Here the *trigger* is an on-chain event, the *decision* is on-chain
state, and the *execution* is a callback transaction. Omni's ~1s blocks
make the loop feel instant.

## Run it

```bash
# 1. Get lREACT: send Sepolia ETH (0.1 is plenty) to the faucet contract
#    0x9b9BB25f1A81078C544C829c5EB7822d747Cf434 (Ethereum Sepolia) or
#    0x2afaFD298b23b62760711756088F75B7409f5967 (Base Sepolia).
#    Rate: 1 ETH -> 100 lREACT.

# 2. Deploy everything to Lasna
forge script script/Deploy.s.sol --rpc-url lasna \
  --private-key $PRIVATE_KEY --broadcast

# 3. Run the demo loop (deposit -> plan -> tick -> buy lands)
USDT=<addr> RETH=<addr> VAULT=<addr> CLOCK=<addr> ./script/demo.sh

# Tests
forge test   # 9 tests: vault logic, access control, subscription, react()
```

## Layout

| File | Role |
|---|---|
| `src/TestToken.sol` | Minimal ERC-20 (open mint, testnet only) |
| `src/SimpleSwap.sol` | Fixed-rate swap pool (DEX stand-in) |
| `src/DcaClock.sol` | Origin event source (`Tick`) |
| `src/DcaVault.sol` | Destination: deposits, plans, buys (callback-guarded) |
| `src/AutoDcaReactive.sol` | Reactive contract: Tick → Callback |
| `test/AutoDca.t.sol` | Full test suite incl. mock Reactive system contract |
| `script/Deploy.s.sol` | One-shot deployment to Lasna |
| `script/demo.sh` | End-to-end demo with `cast` |

Built during the Reactive Omni Buildathon (Nov 5 – Dec 5, 2026).
MIT licensed.
