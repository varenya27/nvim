-- ============================================================
-- File: tree_search.lua
-- Created: 2026-10-26
-- Purpose: Search bar on top of nvim-tree that opens a snacks file picker over the tree for the tree's root (hidden files too).
-- Author: Claude
-- ============================================================
--
-- Layout of the tree window:
--   rows 1-3  bordered search bar (a float sitting on top of 3 blank lines)
--   row  4    full path of the tree root
--   row  5+   files, indented 2 more than the root line
-- nvim-tree assumes at most one header line, so build_header,
-- get_nodes_starting_line and find_node are overridden to make room.
-- If those internals ever change, patch() returns false and the tree
-- falls back to the stock header without the bar.
--
-- Searching opens Snacks.picker.files laid over the tree window, its input
-- box sits where the bar is. <CR> opens the file and reveals it in the tree.

local M = {}

local HEADER = 4 -- rows above the first node
local ns = vim.api.nvim_create_namespace("celadon_tree_search")

local state = {
    buf = nil, -- search bar buffer
    win = nil, -- search bar float
    picker = nil, -- open snacks picker
}

local function explorer()
    local ok, core = pcall(require, "nvim-tree.core")
    return ok and core.get_explorer() or nil
end

local function tree_win()
    local w = require("nvim-tree.api").tree.winid()
    if w and vim.api.nvim_win_is_valid(w) then
        return w
    end
end

function M.patch()
    local ok1, Builder = pcall(require, "nvim-tree.renderer.builder")
    local ok2, core = pcall(require, "nvim-tree.core")
    local ok3, Explorer = pcall(require, "nvim-tree.explorer")
    if not (ok1 and ok2 and ok3)
        or type(Builder.build_header) ~= "function"
        or type(core.get_nodes_starting_line) ~= "function"
        or type(Explorer.find_node) ~= "function" then
        return false
    end

    Builder.build_header = function(self)
        for _ = 1, HEADER - 1 do
            table.insert(self.lines, "")
        end
        local root = "󰙅 " .. vim.fn.fnamemodify(self.explorer.absolute_path, ":~")
        table.insert(self.lines, root)
        self.index = HEADER - 1
        self:insert_highlight({ "NvimTreeRootFolder" }, 0, #root)
        self.index = HEADER
    end

    -- shift every file row right so the root line reads as a level above
    local ok4, pad = pcall(require, "nvim-tree.renderer.components.padding")
    if ok4 and type(pad.get_indent_markers) == "function" then
        local get_indent_markers = pad.get_indent_markers
        pad.get_indent_markers = function(...)
            local markers = get_indent_markers(...)
            markers.str = "  " .. markers.str
            return markers
        end
    end

    core.get_nodes_starting_line = function()
        return HEADER + 1
    end

    -- stock find_node counts 1 header line, plus 1 more while filtering
    local find_node = Explorer.find_node
    Explorer.find_node = function(self, fn)
        local node, i = find_node(self, fn)
        if node and self.live_filter.filter then
            i = i - 1
        end
        return node, i + HEADER - 1
    end
    return true
end

-- open the file, then show it in the tree
local function open_and_reveal(picker, item)
    picker:close()
    if not item then
        return
    end
    local path = Snacks.picker.util.path(item)
    if not path then
        return
    end
    local api = require("nvim-tree.api")

    -- open in the first normal window of this tab, or a new split
    local target
    for _, w in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
        local b = vim.api.nvim_win_get_buf(w)
        if vim.api.nvim_win_get_config(w).relative == "" and vim.bo[b].buftype == "" then
            target = w
            break
        end
    end
    if target then
        vim.api.nvim_set_current_win(target)
        vim.cmd.edit(vim.fn.fnameescape(path))
    else
        vim.cmd("wincmd l | vsplit " .. vim.fn.fnameescape(path))
    end

    -- a match inside a dotfile/dotdir can only be shown with hidden files on
    local ex = explorer()
    local rel = ex and path:sub(#ex.absolute_path + 2) or ""
    if ex and ex.filters.state.dotfiles and ("/" .. rel):find("/%.") then
        api.filter.dotfiles.toggle()
    end
    api.tree.find_file({ buf = path, open = true, focus = false })
end

function M.focus()
    local w = tree_win()
    local ex = explorer()
    if not w or not ex then
        return
    end
    if state.picker and not state.picker.closed then
        state.picker:focus()
        return
    end
    local pos = vim.fn.win_screenpos(w)
    state.picker = Snacks.picker.files({
        cwd = ex.absolute_path,
        hidden = true,
        title = "Search",
        confirm = open_and_reveal,
        on_close = function()
            state.picker = nil
        end,
        layout = {
            hidden = { "preview" },
            layout = {
                backdrop = false,
                row = pos[1] - 1,
                col = pos[2] - 1,
                width = vim.api.nvim_win_get_width(w),
                height = vim.api.nvim_win_get_height(w),
                border = "none",
                box = "vertical",
                { win = "input", height = 1, border = "rounded", title = "{title} {live} {flags}" },
                { win = "list", border = "none" },
            },
        },
    })
end

local function update_hint()
    vim.api.nvim_buf_clear_namespace(state.buf, ns, 0, -1)
    vim.api.nvim_buf_set_extmark(state.buf, ns, 0, 0, {
        virt_text = { { "󰍉 ", "NvimTreeSearchIcon" }, { "Search", "NvimTreeSearchHint" } },
        virt_text_pos = "overlay",
    })
end

local function bar_buf()
    if state.buf and vim.api.nvim_buf_is_valid(state.buf) then
        return state.buf
    end
    local buf = vim.api.nvim_create_buf(false, true)
    vim.bo[buf].bufhidden = "hide"
    vim.bo[buf].filetype = "NvimTreeSearch"
    state.buf = buf
    update_hint()
    vim.bo[buf].modifiable = false
    -- the bar is only a button, landing on it (mouse, <C-w>) opens the picker
    vim.api.nvim_create_autocmd("WinEnter", {
        buffer = buf,
        callback = function()
            vim.schedule(function()
                local w = tree_win()
                if w then
                    vim.api.nvim_set_current_win(w)
                end
                M.focus()
            end)
        end,
    })
    return buf
end

local function bar_config(w)
    local width = vim.api.nvim_win_get_width(w)
    return {
        relative = "win",
        win = w,
        row = 0,
        col = 1,
        width = math.max(width - 4, 1),
        height = 1,
        border = "rounded",
        style = "minimal",
        zindex = 45,
        focusable = true,
    }
end

-- show the bar on the tree window, or move it there if the tree moved
function M.show()
    local w = tree_win()
    if not w then
        M.hide()
        return
    end
    if state.win and vim.api.nvim_win_is_valid(state.win) then
        if vim.api.nvim_win_get_config(state.win).win == w then
            vim.api.nvim_win_set_config(state.win, bar_config(w))
            return
        end
        M.hide()
    end
    state.win = vim.api.nvim_open_win(bar_buf(), false, bar_config(w))
    vim.wo[state.win].winhighlight = "Normal:NvimTreeNormal,FloatBorder:NvimTreeSearchBorder"
end

function M.hide()
    if state.win and vim.api.nvim_win_is_valid(state.win) then
        vim.api.nvim_win_close(state.win, true)
    end
    state.win = nil
end

local function set_highlights()
    vim.api.nvim_set_hl(0, "NvimTreeSearchBorder", { link = "FloatBorder", default = true })
    vim.api.nvim_set_hl(0, "NvimTreeSearchIcon", { link = "Special", default = true })
    vim.api.nvim_set_hl(0, "NvimTreeSearchHint", { link = "Comment", default = true })
    vim.api.nvim_set_hl(0, "NvimTreeIndentMarker", { link = "Comment" })
end

function M.setup()
    if not M.patch() then
        return
    end
    set_highlights()

    local api = require("nvim-tree.api")
    api.events.subscribe(api.events.Event.TreeOpen, M.show)
    api.events.subscribe(api.events.Event.TreeRendered, function()
        vim.schedule(M.show)
    end)
    api.events.subscribe(api.events.Event.TreeClose, M.hide)

    local group = vim.api.nvim_create_augroup("CeladonTreeSearch", { clear = true })
    vim.api.nvim_create_autocmd({ "WinResized", "VimResized", "TabEnter", "WinClosed" }, {
        group = group,
        callback = function()
            vim.schedule(M.show)
        end,
    })
    vim.api.nvim_create_autocmd("ColorScheme", { group = group, callback = set_highlights })
    -- keep the cursor off the header rows
    vim.api.nvim_create_autocmd("CursorMoved", {
        group = group,
        pattern = "NvimTree_*",
        callback = function()
            local cur = vim.api.nvim_win_get_cursor(0)
            if cur[1] <= HEADER and vim.api.nvim_buf_line_count(0) > HEADER then
                vim.api.nvim_win_set_cursor(0, { HEADER + 1, cur[2] })
                -- let nvim-tree see the new position, else its full_name popup
                -- for the (long) root line stays up and looks highlighted
                pcall(vim.api.nvim_exec_autocmds, "CursorMoved", { buffer = 0 })
            end
        end,
    })
end

return M
