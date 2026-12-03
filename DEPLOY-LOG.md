# Deploy log — AutoDCA on Reactive Lasna (chain 5318007)

Run date: 2026-11-18, ~14:09–14:28 UTC (21:09–21:28 WIB)
Deployer / agent wallet: `0x402C1f2E376E19942F6da2B9EaCEd76B874170B7`

## 1. Funding

- Sepolia ETH balance verified before start: **0.05 ETH**
  (funding tx `0x7faa054a1e3d02eec44a1c4486a90d7a0ee5172304ce1d7d3df89a7d06b64c54`)
- Conversion (Sepolia → lREACT, 1 ETH → 100 lREACT):
  - `cast send 0x9b9BB25f1A81078C544C829c5EB7822d747Cf434 "request(address)" <wallet> --value 0.04ether`
  - Tx: `0xd21a6fa82e57ebd9b483b5471162da1af5254f93fec021249b2702f812e5e274`
    (Sepolia block 12161970, status success)
  - Received: **4.2 lREACT** on Lasna (landed within seconds)
  - Sepolia ETH remaining after conversion + gas: **~0.01 ETH** (buffer kept, as planned)

## 2. Deploy (`forge script script/Deploy.s.sol --rpc-url lasna --broadcast`)

Result: **ONCHAIN EXECUTION COMPLETE & SUCCESSFUL**

| Contract | Address | Deploy tx |
|---|---|---|
| USDt (TestToken) | `0xa0Fc3740a90ae793494718f8bbE1e29022B9eb8F` | `0xff7f1546f7ea861c44cb1c4ac9cbabab34fd72818fabfb38049e05d65cc320f6` |
| rETHt (TestToken) | `0xBd93dF91b0ebf8C344A7eA82f078078Bce15f23c` | `0x93d08ad6764f21790151f65a9527984062d0aa7f4faf392c6bcb27c679577d21` |
| SimpleSwap | `0x3a90341db4Ba0b76041570410857A6c136983F8d` | `0xed2d20424b0ae1e8542965ab12529b78467be8b9a424c947133ecaf1fc9108e1` |
| DcaClock | `0x2346eF54311f02D815D3dC2f958bddEe24C68C09` | `0xcd6ba4ef1b774d6bc334ca189735385bd54e3db6dd3ab5691347c229b1e3e139` |
| DcaVault | `0x45F8533860B4B121C527f528FcF1360953727B65` | `0xef34e44cb47149ab880f0d3d0d871618896f31e6b11a2c54a43a45437f6062bf` |
| AutoDcaReactive (RSC) | `0xC3a5152bcc7d5c48BbAa83C049cEadf2fc1A262d` | `0x853cd5a747970ccca9942539fd6b363ede4712334f44cb92b73435c42cde730c` |

- RSC funded with **1 lREACT** at construction (for subscription/callback debt).
- Pool seeded with 1,000 rETHt; deployer minted 10,000 USDt for the demo.
- Wallet lREACT after deploy: 2.659; after all demo txs: **2.633 lREACT**.

## 3. Demo loop (script/demo.sh)

| Step | Tx | Result |
|---|---|---|
| approve USDt → vault | (stdout discarded by script) | success (deposit below proves it) |
| deposit 100 USDt | `0x0234c470985e0a1edf9c14f387735417b6f5ea4fc8ad82b008d2d20f0845153e` | success, block 8657877 |
| createPlan (60 s, 10 USDt) | `0xc88cda93c204ca50ddf002afc5af78683e524dabf58ecf7d47e6d57ade40b2e2` | success, block 8657882 |
| tick #1 | `0xf088facfc34dc268187817459949355e782657f77f8a179d6a380f4a580dc722` | success, block 8657887, `Tick` event emitted |
| tick #2 (re-test after 12 min) | `0xa8ab87160bf771f9b80e9240c83964ca07de0f671a96e1a8ee838e5a1ba66d11` | success, block 8658322, `Tick` event emitted |

On-chain plan state (verified 14:28 UTC): interval 60, amountPerBuy 10 USDt,
nextDue = plan creation time (due immediately), **active = true**;
vault usdBalance = 100 USDt, assetBalance = 0.

### ⚠️ Callback / BuyExecuted: NOT YET DELIVERED (network-side wait)

As of 14:28 UTC — ~13 min after tick #1 and ~5 min after tick #2, across
~730 Lasna blocks of polling — the Reactive Network has **not yet reacted**:
no `TickForwarded` event from the RSC, no `BuyExecuted` on the vault, RSC
balance untouched at exactly 1.0 lREACT (no callback was attempted/charged).

Diagnosis (everything on our side verified):
- The RSC constructor's `service.subscribe(...)` did run: the system contract
  at `0x0000…fffFfF` has code on Lasna (22,151 bytes), so `detectVm()` set
  `vm = false` at deploy; a reverting subscribe would have reverted the deploy.
- Subscribed topic = `keccak256("Tick(address,uint256)")` =
  `0x4003cdd4…7007`, identical to the topic_0 of both tick txs.
- Callback proxy `0x8888…8888` exists on Lasna (239 bytes); vault was
  constructed with it; plan is active and due; vault holds the funds.
- Conclusion: the delay is on the Reactive Network's Lasna event-ingestion
  side. The loop can still complete asynchronously — the plan stays active
  and due, and any later tick (or the pending reactions) will trigger it.

Re-check / re-trigger (one command each):
```bash
cast call 0x45F8533860B4B121C527f528FcF1360953727B65 --rpc-url https://lasna-rpc.rnk.dev/ \
  "assetBalance(address)(uint256)" 0x402C1f2E376E19942F6da2B9EaCEd76B874170B7   # > 0 once the buy lands
cast send 0x2346eF54311f02D815D3dC2f958bddEe24C68C09 --rpc-url https://lasna-rpc.rnk.dev/ \
  --private-key $KEY "tick(address)" 0x402C1f2E376E19942F6da2B9EaCEd76B874170B7  # fire another tick
cast logs --rpc-url https://lasna-rpc.rnk.dev/ --address 0x45F8533860B4B121C527f528FcF1360953727B65 \
  "BuyExecuted(address,uint256,uint256,uint64)" --from-block 8657887            # harvest the callback tx hash
```
Expected once delivered: assetBalance = 4,000,000,000,000,000 (0.004 rETHt),
usdBalance = 90,000,000.

## 4. Balances at end of run

- Sepolia ETH: ~0.0100 ETH
- lREACT (wallet): 2.6326
- lREACT (RSC): 1.0000
- No further funding needed unless many more ticks/demos are run
  (deploy + demo consumed ~1.57 lREACT of the 4.2 converted).

## 5. Callback diagnosis (2026-11-18 ~16:40–16:55 UTC, READ-ONLY — no fix applied)

**Verdict: the stack was deployed on the deprecated legacy Lasna. The Reactive
Network's live testnet is the Omni fork (launched 2026-05-25/26, per
blog.reactive.network "Reactive's Next Chapter"): new RPC
`https://lasna-omni-rpc.rnk.dev`, new explorer `lasna-omni.reactscan.net`,
CometBFT, NO RVM, and a NEW system contract for subscriptions/callbacks
("Existing subscription and callback formats supported… New contracts can use
the new system contract"). Our deploy used the legacy RPC
(`lasna-rpc.rnk.dev`), the legacy system contract `0x0000…fffFfF`, and the
vendored legacy reactive-lib. The legacy chain still produces blocks, but its
reactive delivery pipeline is dead chain-wide (see evidence #5). The §3
conclusion ("network-side Lasna ingestion delay, loop can complete
asynchronously") is superseded: this is not a delay, it is a dead pipeline on
a superseded network generation.**

Evidence (all read-only, legacy Lasna unless noted):

1. **Subscription registered correctly.** The RSC deploy tx
   (`0x853cd5a7…c42cde730c`) receipt contains the system contract's Subscribe
   log: subscriber = RSC `0xC3a5152b…62d`, chain_id topic = `0x512577` =
   5,318,007, contract topic = DcaClock `0x2346eF54…8C09`, data = Tick
   topic_0 `0x4003cdd4…7007` + 3× REACTIVE_IGNORE. Criteria match both tick
   txs exactly (tick receipts verified: Tick log present, topic_0 identical,
   topic_1 = user).
2. **RSC state healthy, never charged, never paused.** Balance = exactly
   1.0000 lREACT; `debt(RSC)` at the system contract = 0; the ONLY
   system-contract log mentioning the RSC since deploy is the Subscribe log
   (no pause/unsubscribe/reactivation events). The vendored AbstractReactive
   is the non-pausable variant and has no paused flag to set.
3. **Tick #1 WAS delivered once.** Block 8,657,888 (one block after tick #1)
   holds reactive tx `0xa8895c918ec0a8edbbbe7c85f5ff23cf6e29a8f98943f32b3bce6519d925f344`
   (rnkTxType `r`, status success, from network operator
   `0x038E06667e42782E571EaB20432b9237F9bD6B82`) calling `0x8888…8888` with
   (RSC address, the exact Tick LogRecord). Its receipt holds only gateway
   bookkeeping logs — no Callback event, no TickForwarded — and no callback
   tx ever reached the vault (vault logs since deploy: only Deposited +
   PlanCreated; balances unchanged).
4. **Tick #2 was never even delivered.** No `0x8888…8888` log with topic_1 =
   RSC exists after block 8,657,888.
5. **The stall is global, not ours.** Log-delivery events (topic_0
   `0xe2ec8138…a316` at `0x8888…8888`) for ALL reactive contracts in legacy
   blocks 8,663,622–8,666,622: **zero**. The legacy sequencer/RVM pipeline is
   not delivering for anyone.
6. **No Sepolia side exists.** Deploy.s.sol deployed every contract via the
   Lasna RPC; there is no code at the vault's address on Sepolia, and the
   RSC emits callbacks with chain_id = 5318007 (Lasna itself). Nothing is
   pending or failed on Sepolia — the "destination" was always Lasna.
7. `react()` code paths re-checked against the delivered LogRecord bytes:
   chain_id, `_contract`, topic_0 all match its `require`s; the failure is
   upstream of our code (delivery/relay), not in it. Also noted: the legacy
   same-chain (Lasna→Lasna) origin+callback loop was never a documented
   legacy flow (legacy pattern = external origin/destination chains, e.g.
   Sepolia); same-chain reactivity is the Omni model (cf. the Cron system
   contract pattern in current docs).

### Fix options (NONE executed — diagnosis was read-only)

- **A — Redeploy on Omni Lasna (recommended, cheapest viable).** Same design,
  current Omni system-contract interface per current docs (single
  environment, no `detectVm()`/RVM duality; DcaClock-on-same-chain or the
  Cron system contract as the tick source). Needs agent-wallet transactions:
  convert part of the remaining ~0.0100 Sepolia ETH (1 ETH → 100 lREACT) and
  redeploy + re-run the demo on `lasna-omni-rpc.rnk.dev`. Measured legacy
  burn for deploy+demo excluding RSC funding was ~0.57 lREACT, so
  ~0.006–0.010 Sepolia ETH → ~0.6–1.0 Omni lREACT (fund the RSC with ~0.25
  instead of 1.0) covers it — entirely from the existing testnet buffer, no
  real funds. Caveats: legacy lREACT (2.6326 wallet + 1.0 in the RSC) does
  NOT carry over to Omni; the Omni RPC was unreachable from this VM's shell
  during diagnosis (egress proxy tunnel error — same class of block seen
  before), so verify Omni RPC reachability before starting.
- **B — Hybrid rescue on the legacy stack (not viable).** Move DcaClock +
  DcaVault to Sepolia and redeploy the RSC on legacy Lasna with a cross-chain
  subscription (the documented legacy pattern). Nominal cost ~0.002–0.005
  Sepolia ETH + ~0.1–0.3 legacy lREACT. Rejected: legacy delivery is dead
  chain-wide (evidence #5), so this cannot complete the loop either.
- **C — Wait (rejected).** 0 cost, but ~8,500+ blocks with zero deliveries
  for any contract makes spontaneous recovery implausible; the BUIDL would
  stay without a BuyExecuted hash.

## 6. Omni redeploy attempt (2026-11-18 ~16:51–17:05 UTC) — BLOCKED at step 1: Omni Lasna RPC unreachable from this VM

Fix option A was started but stopped before any spend: the Omni Lasna RPC
could not be reached from this VM by any route, so no conversion, no
redeploy, no demo. **Total testnet spend: 0** (Sepolia buffer verified
intact at 0.0099996 ETH after the attempt).

Reachability evidence (all from this VM, egress proxy env from
`/etc/environment.d/80-hatch-egress.conf` active):

| Target | Result |
|---|---|
| `lasna-omni-rpc.rnk.dev` eth_chainId via curl (×6, incl. 3 spaced retries) | curl 52 "Empty reply from server" — proxy CONNECT + TLS succeed, upstream closes without responding |
| same via `cast chain-id` | "tunnel error: unexpected end of file" |
| same via python `requests` | RemoteDisconnected |
| same over http:// (port 80) / `--http2` / `--tlsv1.2` | empty reply / proxy CONNECT aborted |
| `lasna-omni.reactscan.net` (root + `/api/v2/stats`) | curl 52, same failure |
| **Control:** `lasna-rpc.rnk.dev` (legacy) via same proxy | ✅ chainId 5318007, block 8,666,770 |
| **Control:** `mainnet-rpc.rnk.dev` (Omni mainnet) via same proxy | ✅ chainId 1597 (0x63d) |

So the proxy path and rnk.dev in general work; the failure is specific to
the two `lasna-omni-*` hosts (same failure class the §5 diagnosis hit).

Alternate-endpoint check (current docs list Lasna RPC as
`lasna-rpc.rnk.dev`): verified on-chain to still be the **legacy** chain,
not Omni — legacy system contract at `0x0000…fffFfF` = 22,151 bytes,
`0x8888…8888` holds only the 239-byte legacy callback proxy (the Omni
system contract does not exist there), legacy block height continuing,
old stack + 2.6326 legacy lREACT intact. Not a valid Omni target.

Omni interface facts gathered from current docs (for the next attempt):
system contract `0x8888888888888888888888888888888888888888` (shared
mainnet + Lasna); `react(LogRecord memory)` guarded by `onlySystem`
(msg.sender == system contract), no `vm`/`detectVm()`; subscriptions via
`SYSTEM.subscribe(chainId, contract, topic0, IGNORE×3)` (same signature);
callbacks via `SYSTEM.requestCallbackV_1_0({chainId, recipient, gasLimit,
payload})` instead of the emitted `Callback` event; faucet unchanged
(Sepolia `0x9b9BB25f…Cf434` `request(address)`, 1 ETH → 100 lREACT).

**Next step when Omni Lasna becomes reachable from this VM (or from a
different egress):** convert ~0.008 Sepolia ETH, port `AutoDcaReactive` +
the vendored reactive-lib to the Omni interface above, redeploy the stack,
re-run the demo, and replace this section's status with the Omni
addresses + BuyExecuted hash.

## 7. Omni redeploy — 2026-12-03 (reaction proven, callback delivery pending)

**Egress resolved without Simular Box:** hostname `lasna-omni-rpc.rnk.dev`
is dead (VM: empty reply; Simular Box: proxy CONNECT 502), but
`https://lasna-rpc.rnk.dev/` now serves the Omni Lasna chain (chainId
5318007, explorer lasna.reactscan.net) — proven by `rnk_getCommittedSequenceFrontier`
responding and 424 logs at `0x8888…8888` in 3,000 blocks (pipeline alive).

**Legacy RSC cannot run on Omni (cheap test done):** migrated subscription
found via Reactive MCP `get_rc_health`; debt 0.0123367 lREACT paid via
`depositTo` (tx 0xc788bbf531ff87f5a11bda34c01e3c6b9060ad1e507e6005e894dfea07090a4f),
tick #3 (tx 0xd89619b83c97209e0eed7a21d1b81cc8d3b6b529fd151b3b7ea328849438842d)
charged one reaction but produced no TickForwarded/BuyExecuted — legacy
vmOnly/Callback-event model fails on Omni.

**Omni port (hand-written minimal interface from official docs; the
downloaded reactive-lib-omni was execution-risk-flagged and removed, not
used):**
- `src/omni/ISystemContract.sol` — subscribe/unsubscribe,
  requestCallbackV_1_0(CallbackConfiguration_V_1_0), depositTo, debt/reserves,
  LogRecord struct.
- `src/omni/AutoDcaReactiveOmni.sol` — `react()` onlySystem, return-early
  filter, payload `executeBuy(address,address)` with address(0) placeholder,
  requestCallbackV_1_0(chainId=block.chainid, recipient=vault, gasLimit 1,000,000).
- `src/omni/DcaVaultOmni.sol` — same vault logic; onlyProxy + injected
  reactive-sender check.
- `script/DeployOmni.s.sol`, `test/AutoDcaOmni.t.sol` (MockOmniSystem etched
  at 0x8888). forge test 18/18 pass (9 legacy + 9 Omni). MCP
  `check_rc_source`: OK_SOURCE, no pitfalls.

**Deployed 2026-12-03 (Lasna):**
- AutoDcaReactiveOmni `0x22653622c48c348bf12527731969d034e5ad7bff`
  (deploy tx 0xa5e18c108b5c118b0d4aae49e7c21331527e5ba71c14efb27b205de05a3dbdc6;
  setVault tx 0xed0150cd676ea7fb64c7950cc2959098ddfeee37674a7f814521ed0d978f9fc7)
- DcaVaultOmni `0x8b05fe8c01dadf99f1301c03bae7c1be4d1f52e8`
  (tx 0x3f7c796a0c9fa7f9ecb2aa11eaab094ea1e76eab871caed771c3a221b2f16630)
- Both funded 0.2 lREACT reserves via `depositTo` (txs 0x49dac2c2…98548,
  0x9744ae58…eae); reuses existing USDt/rETHt/SimpleSwap/DcaClock.
- MCP `get_rc_health`: HEALTHY, 1/1 subscriptions active, 0 reverts.

**Demo loop (2026-12-03):** approve 0xaf076d33…d9d1 → deposit 100 USDt
0xe8ebec9a…bb → createPlan(60, 10e6) 0x2b5ece4d…f6e → tick #1
0x0e2a1bf5…e03 (block 9,839,118) → **reactive tx #1
0x10bcef530a7cc1ac6fc964c4c41998f0708cf9cc17e5a84f3d5f04ccdbc437d5
(block 9,839,119): TickForwarded + CallbackRequest emitted, reaction charged
0.01272 lREACT** → tick #2 0xd9849fe7…800 (block 9,839,378) → reactive tx #2
0xe24cbef79cd6fb4cc77596af601e998dced32a585d65bbba4360b3e5101ddbf1:
CallbackRequest again ✓.

**Callback delivery: PENDING network-side.** As of ~40 min / ~600 blocks
after tick #1: no BuyExecuted, vault reserves untouched (0.2, no charge),
`getCallbacks(reactiveTx)` empty — but also empty for cross-chain requests
17h old (60k blocks), and MCP trace reports no CallbackPosted events in
30k blocks chain-wide: result-posting appears off on Lasna, so delivery
cannot be read from the system contract; for same-chain it would appear as
a tx to the vault. Plan is active + due and 2 callback requests are
outstanding, so a buy can still land asynchronously. Poll:
`cast call <vault> 'assetBalance(address)(uint256)' <user>` (expect
4000000000000000) + `cast logs --address <vault> "BuyExecuted(address,uint256,uint256,uint64)" --from-block 9839118`.

**Same-chain delivery probe (2026-12-03, later same day):**
`SelfCallbackProbe` 0x818977f08517397fe96225f68393769a74e15d3b
(`src/omni/SelfCallbackProbe.sol`, deploy via `script/DeployProbe.s.sol`)
subscribes to the same Tick and requests a callback to ITSELF. Tick #3
(0x219df8a42fc58020f594a3ef9fd914bfa391375bf6df06ba26cc04de771f0234, block
9,840,259) → probe reacted (tx
0x84dd514ae148437929e4e26ca33d6cc507122b64100d7cd5c23fe6f4c8154d2c, block
9,840,260) → `pingCount` still 0 after ~25 min. The main RSC also reacted
to tick #3 (3rd TickForwarded, 3rd CallbackRequest). Conclusion: same-chain
callback delivery is uniformly pending network-side on Lasna right now —
not a recipient-design issue. All doc checklist items pass (gasLimit
1,000,000 ≥ 100,000 minimum, recipients funded with zero debt, recipients
have code, injected-sender checks match deployed addresses; 18/18 forge
tests pass). Final state at head 9,840,996: vault assetBalance 0,
usdBalance 100e6, RSC reserves 0.16184, vault reserves 0.2 (uncharged),
probe reserves 0.08760, deployer 1.5332 lREACT. Re-check periodically
until the BUIDL deadline (2026-12-06 03:00 WIB); the plan stays active and
due, so any late delivery executes the buy immediately.
