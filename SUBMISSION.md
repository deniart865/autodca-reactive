# DoraHacks BUIDL submission — Reactive Omni Buildathon

**Event:** https://dorahacks.io/hackathon/reactive-omni-buildathon/detail
**Track:** Set It and Forget It
**Deadline:** 2026-12-05 20:00 UTC = **2026-12-06 03:00 WIB**
**Prize:** track 1st $2,000 / runner-up $250, paid in REACT (pool $5,500)

## Form fields (paste-ready)

- **BUIDL name:** AutoDCA — Set-and-Forget Dollar-Cost Averaging
- **Tagline:** Deposit once. A reactive contract buys for you on schedule — no keeper, no bot, no babysitting.
- **Description:** (use README.md, sections "How it works" + "Why Reactive?")
- **Repository:** https://github.com/deniart865/autodca-reactive (public, pushed 2026-12-03)
- **Deployed contract addresses (Lasna, chain 5318007):** legacy stack deployed 2026-11-18 (see DEPLOY-LOG.md); **Omni pair redeployed 2026-12-03** (see DEPLOY-LOG.md §7)
  - USDt (TestToken): 0xa0Fc3740a90ae793494718f8bbE1e29022B9eb8F
  - rETHt (TestToken): 0xBd93dF91b0ebf8C344A7eA82f078078Bce15f23c
  - SimpleSwap: 0x3a90341db4Ba0b76041570410857A6c136983F8d
  - DcaClock: 0x2346eF54311f02D815D3dC2f958bddEe24C68C09
  - DcaVault (legacy): 0x45F8533860B4B121C527f528FcF1360953727B65
  - AutoDcaReactive (legacy): 0xC3a5152bcc7d5c48BbAa83C049cEadf2fc1A262d
  - **AutoDcaReactiveOmni: 0x22653622c48c348bf12527731969d034e5ad7bff**
  - **DcaVaultOmni: 0x8b05fe8c01dadf99f1301c03bae7c1be4d1f52e8**
- **Full-loop transaction hashes:**
  - Legacy loop: deposit 0x0234c470985e0a1edf9c14f387735417b6f5ea4fc8ad82b008d2d20f0845153e, create-plan 0xc88cda93c204ca50ddf002afc5af78683e524dabf58ecf7d47e6d57ade40b2e2, ticks 0xf088facfc34dc268187817459949355e782657f77f8a179d6a380f4a580dc722 / 0xa8ab87160bf771f9b80e9240c83964ca07de0f671a96e1a8ee838e5a1ba66d11 — legacy callback never delivered (pipeline dead chain-wide on legacy; verified 2026-12-03, see DEPLOY-LOG.md §7).
  - **Omni loop (2026-12-03):**
    - Deploy RSC tx: 0xa5e18c108b5c118b0d4aae49e7c21331527e5ba71c14efb27b205de05a3dbdc6
    - Deploy vault tx: 0x3f7c796a0c9fa7f9ecb2aa11eaab094ea1e76eab871caed771c3a221b2f16630
    - Approve tx: 0xaf076d3359a9037b51dbfc8152bf14875efb74c5ee73006bb2ce39fd4240d9d1
    - Deposit tx: 0xe8ebec9a8aec4e69e9284ac982cead86aa98ae05fcdaf5cc07b445c03e9954bb
    - Create-plan tx: 0x2b5ece4da2a8fc4f8c1da7a1e62025beb500b5e0e5e4abbf7a08d1d460a18f6e
    - Tick #1 tx (origin event): 0x0e2a1bf5e79b6a66c558974439f7d3705b4ae48154ca659c0b551f29e7dc1e03 (block 9,839,118)
    - Reactive tx #1: 0x10bcef530a7cc1ac6fc964c4c41998f0708cf9cc17e5a84f3d5f04ccdbc437d5 (block 9,839,119) — TickForwarded + CallbackRequest emitted ✓
    - Tick #2 tx: 0xd9849fe7cc863c9da050809f09cd1dc5016116094f10e18f82d28bcb3eb08800 (block 9,839,378); reactive tx #2: 0xe24cbef79cd6fb4cc77596af601e998dced32a585d65bbba4360b3e5101ddbf1 — CallbackRequest ✓
    - Callback / BuyExecuted tx: PENDING network-side delivery as of 2026-12-03 (getCallbacks empty chain-wide, incl. 17h-old cross-chain requests; RSC healthy, reserves funded, 2 callback requests outstanding; plan active + due so delivery can still land asynchronously).
  - Explorer: https://lasna.reactscan.net
- **Demo video (< 3 min):** RECORDED 2026-12-03 — `autodca-demo.mp4` (90 s, terminal-style: title → how it works → architecture → real `forge test` 18/18 → on-chain tx chain → closing line; callback-pending note stated honestly on screen). Local file: `~/workspace/goals/dorahacks-reactive-omni-buildathon/files/autodca-demo.mp4`. Upload unlisted to YouTube at submit time and paste the link here.

## Submission checklist

- [x] Repo public on GitHub — https://github.com/deniart865/autodca-reactive (2026-12-03)
- [x] Contracts deployed, addresses above filled in
- [ ] At least one full loop executed on-chain (tick → callback → BuyExecuted) — Omni pair: tick → react() → CallbackRequest proven on-chain 2026-12-03; callback delivery pending network-side (see DEPLOY-LOG.md §7)
- [x] Demo video recorded (autodca-demo.mp4, 90 s, 2026-12-03) — upload unlisted to YouTube at submit time
- [ ] BUIDL submitted on the DoraHacks page before 2026-12-06 03:00 WIB
- [ ] Verify the BUIDL appears under the hackathon's BUIDLs tab
