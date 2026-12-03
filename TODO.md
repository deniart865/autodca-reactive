# TODO — remaining steps to a submitted BUIDL

State as of 2026-11-18: code complete, `forge build` clean, **9/9 tests
pass**, deploy + demo scripts ready. Everything below is blocked on
accounts/funding that need a browser session (parent agent / Deni).

## 1. Fund the agent wallet (browser, ~2 min)

Agent wallet: `0x402C1f2E376E19942F6da2B9EaCEd76B874170B7`
(key in `~/workspace/dorahacks/credentials.json`, chmod 600, testnet only)

- Get ≥ 0.1 Sepolia ETH to that address from any faucet
  (Alchemy/QuickNode/PoW faucet — all are browser flows), **or**
  Base Sepolia ETH (faucet contracts accept either chain).
- Then convert to lREACT from the shell:
  `cast send 0x9b9BB25f1A81078C544C829c5EB7822d747Cf434 --rpc-url https://ethereum-sepolia-rpc.publicnode.com --private-key $KEY "request(address)" 0x402C1f2E376E19942F6da2B9EaCEd76B874170B7 --value 0.1ether`
  (Base Sepolia variant: contract `0x2afaFD298b23b62760711756088F75B7409f5967`, RPC https://sepolia.base.org)

## 2. Deploy + run the loop (shell, ~5 min once funded)

```bash
cd ~/workspace/dorahacks/reactive-omni-buildathon
export PATH="$HOME/.foundry/bin:$PATH"
export PRIVATE_KEY=<from credentials.json>
forge script script/Deploy.s.sol --rpc-url lasna --private-key $PRIVATE_KEY --broadcast
# copy the printed addresses into SUBMISSION.md, then:
USDT=.. RETH=.. VAULT=.. CLOCK=.. ./script/demo.sh
# record the tick tx + BuyExecuted tx hashes into SUBMISSION.md
```

## 3. GitHub repo (needs deniart865 login)

`gh` on this VM is not logged in. Either `gh auth login` as deniart865
or push from Deni's own machine:
create public repo `autodca-reactive`, push this directory (MIT license
already in README; add LICENSE file on push if desired).

## 4. Demo video (< 3 min)

Shotlist (terminal recording is fine):
1. Show README architecture diagram (10s).
2. Run `forge test` — 9/9 pass (15s).
3. Run demo.sh live: deposit → plan → tick (30s).
4. Open lasna.reactscan.net: Tick tx → reactive tx → callback tx with
   BuyExecuted log; show vault balances changed (60s).
5. Closing line: "No keeper. No bot server. The contract is the bot."
Upload to YouTube (Deni's account) — paste link into SUBMISSION.md.

## 5. DoraHacks account + submit (browser)

- Register on dorahacks.io (GitHub OAuth as deniart865 is fastest;
  no KYC, free). Join "Reactive Omni Buildathon", submit BUIDL using
  SUBMISSION.md, select track **Set It and Forget It**.
- Deadline: **2026-12-06 03:00 WIB**. Verify the BUIDL is listed.

## Optional second entry (checkpointed, not started)

- **Terminal 3 Build+Scale Agent Micro Grant** — $1,800 cash pool,
  top 2 builders, deadline 2026-12-24 15:59 UTC (23:59 WIB). Needs a
  Terminal 3 account/DID (free, terminal3.io Agent Developer Kit),
  a Rust/WASM/JS agent using their ADK, repo + demo video.
- **Aevum Builder Challenge #1** — Solidity/Foundry, deadline
  2026-12-11 16:00 UTC. Prize not visible in public listings —
  verify on the DoraHacks detail page before investing build time.
