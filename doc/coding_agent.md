These four tools combine into a complete agent workflow inside **Zed + Antigravity**: **grill-me** sharpens the design, **graphify** maps your codebase into a queryable knowledge graph, **ponytail** keeps implementation minimal, and **RTK (Rust Token Killer)** compresses terminal command outputs so your context window stays clean.

Because Antigravity runs inside Zed as an external ACP agent, it reads global skills from `~/.agents/skills/` (or `~/.gemini/config/skills/`) and project-local skills from `.agents/skills/`.

---

### 1. Install All Four Tools

Run these commands in your terminal (`Ctrl+`` in Zed) to install the CLI binaries and register the skills globally for Antigravity:

```bash
# 1. Install RTK (CLI proxy for token compression) & initialize for Antigravity
cargo install --git https://github.com/rtk-ai/rtk
rtk init -g --agent antigravity

# 2. Install Graphify (codebase knowledge graph) & register for Antigravity
uv tool install graphifyy          # or: pipx install graphifyy
graphify install --platform agents
graphify antigravity install

# 3. Install Ponytail (minimalist coding discipline) & Grill-Me (design interviewer)
npx -y skills@latest add DietrichGebert/ponytail --agent antigravity --skill ponytail -y
npx -y skills@latest add mattpocock/skills --agent antigravity --skill grill-me --skill grilling -y

```

*(Note: `grill-me` depends on the underlying `grilling` skill from the same repository, so installing both ensures it runs properly.)*

**Verification:**

1. Check that all skills appear in your global directory:
```bash
ls ~/.agents/skills/

```


You should see `graphify`, `ponytail`, `grill-me`, and `grilling`.
2. Restart your Antigravity thread in Zed (`Cmd/Ctrl + Shift + P` → `agent: new thread`) and type `/` in the Antigravity prompt box—all four slash commands should appear in the autocomplete menu.

---

### 2. How They Work Together (End-to-End Workflow)

Rather than triggering everything at once, run them in sequence across the lifecycle of a feature or bug fix:

| Stage | Tool / Command | What It Does | When to Trigger |
| --- | --- | --- | --- |
| **1. Map** | `/graphify .` | Builds `graphify-out/` (AST code map + `GRAPH_REPORT.md`) so the agent queries architecture instead of grepping raw files. | Once on a new repo, or `/graphify --update` after major changes. |
| **2. Clarify** | `/grill-me <idea>` | Relentlessly interviews you in rounds to resolve edge cases and architectural trade-offs before writing code. | Before building a new feature or ambiguous refactor. |
| **3. Implement** | `/ponytail full` | Forces "lazy senior dev" discipline—reuses existing code paths and stops at the smallest correct change. | Right after `/grill-me` finishes, before Antigravity starts editing files. |
| **4. Execute** | **RTK** *(automatic)* | Intercepts `git`, `cargo`, `npm`, `pytest`, etc., stripping noise before outputs enter Antigravity's context. | Runs automatically in the background whenever Antigravity runs shell commands. |

---

### 3. Practical Tips for Zed + Antigravity

* **Keep `grill-me` and `ponytail` out of conflict:** Start a fresh Antigravity session when running `/grill-me`. Once the decision tree is settled, invoke `/ponytail full` in the **same thread** so it implements the exact decisions you just agreed on without over-engineering.
* **Verify RTK is saving tokens:** After Antigravity runs a few tests or `git` commands, run `rtk gain` in Zed's terminal to see how many tokens were stripped. If Antigravity ever drifts and invokes unaliased commands, check `~/.gemini/GEMINI.md` to confirm `rtk init` appended the global rules.
* **Zed-native vs. Antigravity skills:** If you also switch to Zed's built-in agent, Zed reads `~/.agents/skills/` natively too. If Antigravity only picks up skills from `~/.gemini/config/skills/` on your setup, symlink them once:
```bash
mkdir -p ~/.gemini/config && ln -s ~/.agents/skills ~/.gemini/config/skills

```
