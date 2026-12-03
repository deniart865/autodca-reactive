#!/usr/bin/env bash
# End-to-end demo on Reactive Lasna after running Deploy.s.sol.
# Fill in the addresses printed by the deploy script (or export them).
set -euo pipefail

RPC="https://lasna-rpc.rnk.dev/"
: "${PRIVATE_KEY:?export PRIVATE_KEY (agent wallet, see ~/workspace/dorahacks/credentials.json)}"
: "${USDT:?}"; : "${RETH:?}"; : "${VAULT:?}"; : "${CLOCK:?}"
USER=$(cast wallet address --private-key "$PRIVATE_KEY")

echo "== user: $USER"
echo "== approve + deposit 100 USDt, create plan: 10 USDt every 60s"
cast send "$USDT" --rpc-url "$RPC" --private-key "$PRIVATE_KEY" "approve(address,uint256)" "$VAULT" 100000000 >/dev/null
cast send "$VAULT" --rpc-url "$RPC" --private-key "$PRIVATE_KEY" "deposit(uint256)" 100000000
cast send "$VAULT" --rpc-url "$RPC" --private-key "$PRIVATE_KEY" "createPlan(uint64,uint256)" 60 10000000

echo "== tick the clock -> reactive contract reacts -> callback buys"
cast send "$CLOCK" --rpc-url "$RPC" --private-key "$PRIVATE_KEY" "tick(address)" "$USER"

echo "== waiting 20s for the reactive loop to deliver the callback..."
sleep 20
echo "asset balance in vault (expect 4000000000000000 = 0.004 rETHt):"
cast call "$VAULT" --rpc-url "$RPC" "assetBalance(address)(uint256)" "$USER"
echo "usd balance in vault (expect 90000000):"
cast call "$VAULT" --rpc-url "$RPC" "usdBalance(address)(uint256)" "$USER"
echo "== BuyExecuted logs:"
cast logs --rpc-url "$RPC" --address "$VAULT" "BuyExecuted(address,uint256,uint256,uint64)" --from-block latest-500 2>/dev/null || \
  cast logs --rpc-url "$RPC" --address "$VAULT" "BuyExecuted(address,uint256,uint256,uint64)"
