# claude_summary.md

## Overview
Personal neovim config. `init.lua` loads `lua/celadon/` (options, remaps, netrw, a small ipython repl in `repl.lua`) and lazy.nvim, which loads one plugin spec per file from `lua/celadon/lazy/`. Active theme is tokyonight (storm, transparent).

## Current State
- Plugins: snacks (picker, dashboard, notifier, image), lspconfig + mason + nvim-cmp, treesitter, nvim-tree, telescope, lualine, ibl, which-key, fugitive, undotree, persistence, oscyank, vimtex, image.nvim, ansi.nvim, autopairs, surround
- Unused plugins removed 2026-10-26 (see log)
- Startup ~0.21 s warm with no file (was ~0.5-0.58 s); lspconfig/mason/cmp, treesitter(+context), ibl load on BufReadPre/BufReadPost/BufNewFile; telescope on its keys / `:Telescope`

## Key Findings
- Real nvim is 0.11.3 AppImage (`~/.local/bin/nvim-linux-x86_64.appimage`, aliased in `~/.bash_aliases`). `/usr/bin/nvim` is 0.9.5: no LSP, and snacks.image errors (`invalid key: create`)
- mason-lspconfig v2 has no `handlers`; server settings must go through `vim.lsp.config(...)`, mason-lspconfig auto-enables installed servers (incl. ruff)
- Snacks references map moved to `grr` so 0.11 defaults `grn` / `gra` / `gri` work (old `gr` with `nowait` blocked them)
- Keymap clashes left: `<leader>/` (comment vs snacks grep), `gy` (clipboard vs lsp type def), `<leader>e` (nvim-tree vs disabled snacks explorer), `<leader>sl` (repl vs snacks loclist). nvim-tree's `m`/`c`/`x`/`d`/`<Tab>`/`P` now differ from its defaults (see 2026-10-26 log)
- image.nvim and snacks.image both enabled
- ibl pulls in `vim.lsp` (~90 ms) at require time via its inlay_hints module, so it has to be lazy too
- Sessions (`lazy/persistence.lua`): `:mksession` with `terminal` in sessionoptions saves native `:term` windows as `term://{cwd}//{pid}:{cmd}`; restore spawns a fresh shell in that cwd (no scrollback, ipython not relaunched)
- `nvim <dir>`: nvim-tree hijacks the dir buffer before VimEnter, so the dir arg is handled in the spec's `init` (runs before arg buffers open). `require("persistence")` there registers its VimLeavePre save, so that block must stay last in `init`
- nvim-tree state is not in `:mksession`; saved separately to `<session>.nvimtree.json` (root, open dirs, width, cursor node, focus). Captured at the very start of VimLeavePre because the snacks buffer cleanup makes nvim-tree reset width/cursor
- Restoring a session: first file read triggers lazy load of lspconfig (BufReadPre) and comes back with no filetype (no LSP/treesitter). `filetype detect` can't fix it inside the VimEnter autocmd chain (`:setf` no-ops once FileType fired, see `did_filetype()`), so LoadPost sets `vim.bo.filetype = vim.filetype.match(...)` directly
- `nvim <dir>`: init swaps the unloaded dir buffer for an empty one, otherwise nvim-tree hijacks it after restore and resets width/cursor
- nvim-tree doesn't hijack an empty directory (no files), not a bug
- Tree search is `Snacks.picker.files` (cwd = tree root, hidden = true) laid over the tree window via `win_screenpos`; its rounded input sits where the bar is. Replaced the earlier rg listing + folder expansion, which was slow. Picking a file inside a dotdir turns the tree's dotfiles filter off so it can be revealed
- Search bar + path line need 4 header rows; nvim-tree hardcodes 1, so tree_search overrides `Builder.build_header`, `core.get_nodes_starting_line`, `Explorer.find_node` (nvim-tree pinned at d277467 in lazy-lock). If those change, `patch()` bails and the stock header comes back
- Root row "highlight" when going up past the first file was nvim-tree's `full_name` popup for the long root line: the CursorMoved clamp moved the cursor without nvim-tree noticing. Clamp now re-fires CursorMoved
- `group_empty`: a grouped row (`lua/celadon`) counts as a child of its first folder; nvim-tree's `parent_close` on a top-level group jumps the cursor to line 1, so `<BS>` checks `get_parent_of_group()` itself
- Testing UI: run nvim in `tmux -L claudetest` detached and `capture-pane -p`; image.nvim kitty backend errors inside tmux
- Snacks terminals hang `qa!` in headless tests; user only uses native terminals
- Colorschemes other than the active one are `lazy = true`; lazy.nvim loads them on `:colorscheme <name>`

## Next Steps
- Resolve keymap clashes, pick one image plugin
- Overlaps to decide on: telescope vs snacks picker, undotree vs snacks undo, nvim-tree vs snacks explorer

## Update Log
### 2026-10-26 19:52
- `lazy/nvim-tree.lua`: `:NvimTreeReset` opens the tree if closed, sets root to cwd, collapses all
- Verified headless: root back to cwd, open folder collapsed, works with tree closed

### 2026-10-26 19:50
- `lazy/nvim-tree.lua` `<BS>`: collapse folder under cursor if open, else collapse the folder it's in (cursor moves there), on a top-level entry go up a directory; never above `~` or `/`
- Verified headless from `~/.config/nvim/lua/celadon/lazy/colors.lua`: collapses lazy, lua/celadon, goes up to ~/.config, collapses nvim, up to ~, then stops

### 2026-10-26 03:56
- `lazy/nvim-tree.lua`: number column via `_G.CeladonTreeStatuscol` (statuscolumn on the tree window, relativenumber on): relative distance on entries, entry number (from first file, not buffer line) on the cursor line, blank on header rows
  - `<count>G` / `<count>gg` jump to entry number; plain `G`/`gg` go to last/first entry
- Verified in tmux: numbers render, `10G` lands on the 10th entry, `k` counts match

### 2026-10-26 03:53
- `lazy/nvim-tree.lua`: `j`/`k`/`<Down>`/`<Up>` wrap between first and last entry (counts wrap too), first entry from patched `core.get_nodes_starting_line()`
- Verified in tmux: k at top -> last, j at bottom -> first, 5j over 3 entries lands right

### 2026-10-26 03:52
- `tree_search.lua` rewritten around snacks.picker: `/` (or `f`, or landing on the bar) opens `Snacks.picker.files` over the tree (hidden files, no preview); `<CR>` opens the file in the first normal window and reveals it in the tree
  - bar is now just a button; removed rg listing, expansion, `clear()`
- `lazy/nvim-tree.lua`: `F` removed, `<Esc>` only clears marks; `lazy/persistence.lua`: dropped the search clear call
- Verified in tmux: picker overlays tree, filters, nested + dotdir picks open and reveal

### 2026-10-26 03:47
- `lazy/nvim-tree.lua`: left gutter cut from 2 cols (signcolumn + snacks statuscolumn) to 1 (empty foldcolumn, statuscolumn cleared on TreeOpen, signcolumn no)

### 2026-10-26 03:45
- `tree_search.lua`: root line icon `󰙅` (was the folder icon); `padding.get_indent_markers` wrapped to add 2 spaces so files sit one level right of the root; header clamp re-fires CursorMoved so the root line never shows the cursor highlight
- Verified in tmux: `gg k k`, `G gg k`, `k k k k` leave the root row unhighlighted, first row highlighted

### 2026-10-26 03:41
- `lazy/nvim-tree.lua`: cursor hidden in the tree (guicursor `n-v:NvimTreeHiddenCursor`, hl blend=100; restored on leaving, in cmdline, in the search bar, on exit); `NvimTreeCursorLine` linked to `Visual` for a full row highlight
  - nvim-tree opens its window without WinEnter, so also hooked its `TreeOpen` event
- Verified headless: guicursor switches on open/focus, re-enter, restores on leave

### 2026-10-26 03:37
- New `lua/celadon/tree_search.lua`: bordered search bar float on top of the tree, full root path under it, then files; searches the whole root incl. hidden files
  - bar: `<CR>`/`<Esc>` back to tree keeping results, `<C-c>` clear; tree: `/` or `f` search, `F` or `<Esc>` clear (Esc also clears marks)
- `lazy/nvim-tree.lua`: signcolumn as left padding, indent guides linked to Comment so they show, git glyphs now letters (M modified, A staged, U untracked, D deleted, R renamed, ! conflict, ◌ ignored), winbar removed
  - keys back to defaults for `m` (mark), `<Tab>` (preview), `P`; removed `h`/`l`; `c`/`x`/`d` act on marked files, `p` pastes
- `lazy/persistence.lua`: clears an active tree search before capturing tree state
- Tested in tmux: search finds nested + hidden files, Esc restores tree, git letters, m + x + p moved 2 items, Tab preview, session restore shows bar

### 2026-10-26 03:19
- `lazy/nvim-tree.lua` restyled like the snacks explorer:
  - no numbers/signcolumn, `│ ├ └` guides, no folder arrows, snacks folder/git/diagnostic glyphs right aligned, selection `●`
  - winbar: root folder name on the left, `/ search` hint (or `searching`) on the right
  - root label moved out of the buffer into the winbar
- Snacks style keys (`on_attach`, on top of the nvim-tree defaults):

| key | action |
|---|---|
| `/` | live filter (bar at top of tree) |
| ... | (superseded, see newer entry) |

- `<leader>e` / `<leader>r` moved into lazy `keys` (were bare `vim.keymap.set` inside the setup table)
- Tested headless: render, winbar, filter, marking 2 files + `m` moved both into `dest/`; session restore still reopens tree with winbar

### 2026-10-26 03:13
- `lazy/persistence.lua`: nvim-tree now restored with the session
  - PersistenceSavePre writes `<session>.nvimtree.json` and closes the tree before `:mksession`; removed if the tree was closed
  - PersistenceLoadPost reopens it at the saved root, expands saved dirs, sets width, cursor node, focus
  - fixed restored files missing filetype/LSP/treesitter (regression from lspconfig lazy load)
- Tested headless: c.py + a.txt + `:term` + tree (width 50, 2 dirs open, cursor on a nested file) restored identically over repeated `nvim`, `nvim proj`, `nvim proj/`, `nvim ./proj`, `nvim .`; pyright+ruff attach and treesitter active on restored c.py
- Only the current tabpage's tree is tracked

### 2026-10-26 03:03
- `lazy/persistence.lua` rewritten:
  - `nvim <dir>` / `nvim .` restore the session like `cd <dir> && nvim` (only if a session exists, else nvim-tree as before)
  - `need = 0` so terminal-only sessions save; VimLeavePre calls `stop()` when no readable file or terminal is listed, so an empty quit doesn't overwrite a session
  - PersistenceLoadPost wipes dead unlisted `term://` buffers left by the session's `:file` rename, and the dir buffer
  - keymaps moved into `keys` (were bare `vim.keymap.set` calls inside the spec table)
- Tested headless: file + 2 native terminals restore via `nvim`, `nvim proj`, `nvim proj/`, `nvim ./proj`, abs path, `nvim .`; empty dir doesn't create a session
- Note: earlier headless tests from `~/.config/nvim` overwrote that dir's saved session

### 2026-10-26 02:50
- Lazy-loaded: `lazy/nvim-lspconfig.lua` (BufReadPre/BufNewFile, `:Mason`, `:LspInfo`), `lazy/treesitter.lua` + `lazy/treesitter-context.lua` (BufReadPost/BufNewFile, TS cmds), `lazy/indent-blankline.lua` (BufReadPost/BufNewFile), `lazy/telescope.lua` (keymaps moved into `keys`, `cmd = "Telescope"`)
- `lazy/image.lua`: moved refresh autocmds out of the setup table into one autocmd using `require("image")`
- Verified headless on a .py file: pyright + ruff attach, treesitter highlight active, `<leader>pf` / `<C-p>` / `grr` mapped

| | before | after |
|---|---|---|
| `nvim` (no file), warm | ~505-580 ms | ~210-225 ms |

### 2026-10-26 01:47
- `lazy/nvim-lspconfig.lua`: replaced mason-lspconfig `handlers` with `vim.lsp.config` (`*` capabilities, lua_ls, pyright); dropped copilot cmp source; diagnostic float `source = true`
- `lazy/snacks.lua`: references `gr` (nowait) -> `grr`
- `~/.bash_aliases`: added `EDITOR` / `VISUAL` pointing to the 0.11 AppImage
- Verified headless on 0.11.3: pyright gets igwn pythonPath + basic/workspace, lua_ls gets globals, snippetSupport on, grn/gra reachable
### 2026-10-26 01:16
- Reviewed all plugin specs, measured startup with `nvim --startuptime`
- Removed unused: milli.nvim, luarocks.nvim (`lazy/milli.lua`, `lazy/luarocks.lua` deleted), conform.nvim, LuaSnip, cmp_luasnip, cmp-path, cmp-cmdline (from `lazy/nvim-lspconfig.lua`); ran `:Lazy clean` (also removed orphan markdown-preview.nvim)
- `lazy/colors.lua`: merged duplicate tokyonight specs, made other themes lazy, removed rose-pine's call to `ColorMyPencils()`
