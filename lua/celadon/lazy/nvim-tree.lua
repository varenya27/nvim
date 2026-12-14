-- snacks explorer style keys on top of the nvim-tree defaults
local function on_attach(bufnr)
    local api = require("nvim-tree.api")
    api.config.mappings.default_on_attach(bufnr)

    local function map(lhs, rhs, desc, mode)
        vim.keymap.set(mode or "n", lhs, rhs, { buffer = bufnr, noremap = true, silent = true, nowait = true, desc = "nvim-tree: " .. desc })
    end

    -- run fn on the marked nodes if there are any, otherwise on the cursor node
    local function on_marked(fn_marked, fn_single)
        return function()
            local marked = api.marks.list()
            if #marked > 0 then
                fn_marked(marked)
            else
                fn_single()
            end
        end
    end

    local search = require("celadon.tree_search")
    map("/", search.focus, "Search")
    map("f", search.focus, "Search")
    map("<Esc>", api.marks.clear, "Clear marks")

    -- j/k wrap around: down from the last entry goes to the first and back
    local function wrap_move(dir)
        return function()
            local first = require("nvim-tree.core").get_nodes_starting_line()
            local count = vim.api.nvim_buf_line_count(0) - first + 1
            if count <= 0 then
                return
            end
            local cur = vim.api.nvim_win_get_cursor(0)[1]
            local idx = (cur - first + dir * vim.v.count1) % count
            vim.api.nvim_win_set_cursor(0, { first + idx, 0 })
        end
    end
    map("j", wrap_move(1), "Down (wraps)")
    map("k", wrap_move(-1), "Up (wraps)")
    map("<Down>", wrap_move(1), "Down (wraps)")
    map("<Up>", wrap_move(-1), "Up (wraps)")

    -- <count>G / <count>gg jump to that entry number, without a count first/last entry
    local function goto_entry(default_last)
        return function()
            local first = require("nvim-tree.core").get_nodes_starting_line()
            local last = vim.api.nvim_buf_line_count(0)
            local line = default_last and last or first
            if vim.v.count > 0 then
                line = math.min(first + vim.v.count - 1, last)
            end
            vim.api.nvim_win_set_cursor(0, { line, 0 })
        end
    end
    map("G", goto_entry(true), "Go to entry (count) or last")
    map("gg", goto_entry(false), "Go to entry (count) or first")

    -- mark files with m (default), then copy / cut / delete them together
    map("c", on_marked(function(nodes)
        api.fs.copy.node(nodes)
        api.marks.clear()
    end, api.fs.copy.node), "Copy marked (or this), paste with p")
    map("x", on_marked(function(nodes)
        api.fs.cut(nodes)
        api.marks.clear()
    end, api.fs.cut), "Cut marked (or this), paste with p")
    map("d", on_marked(api.marks.bulk.delete, api.fs.remove), "Delete marked (or this)")

    -- <BS>: collapse the folder under the cursor, else the folder it's in.
    -- On a top level entry go up a directory, but never above ~ (or /)
    map("<BS>", function()
        local node = api.tree.get_node_under_cursor()
        local ex = require("nvim-tree.core").get_explorer()
        if not ex then
            return
        end
        if node == ex then
            node = nil -- cursor on the header
        end
        if node and node.nodes and node:last_group_node().open then
            api.node.open.edit(node)
            return
        end
        -- grouped folders (a/b/c on one row) belong to the group's first folder
        local parent = node and (node:get_parent_of_group() or node).parent
        if parent and parent ~= ex and parent.parent then
            api.node.navigate.parent_close(node)
            return
        end
        local root = vim.fs.normalize(ex.absolute_path)
        if root == vim.fs.normalize(vim.env.HOME) or root == "/" then
            return
        end
        api.tree.change_root_to_parent()
    end, "Collapse, or up a directory (stops at ~)")
    map(".", api.tree.change_root_to_node, "cd into folder")
    map("Z", api.tree.collapse_all, "Collapse all")
end

-- number column for the tree: relative distance on every entry, the
-- entry number (counted from the first file, not the buffer line) on the
-- cursor line, nothing on the header rows
function _G.CeladonTreeStatuscol()
    local first = require("nvim-tree.core").get_nodes_starting_line()
    if vim.v.virtnum ~= 0 or vim.v.lnum < first then
        return " "
    end
    if vim.v.relnum == 0 then
        return "%#CursorLineNr#%=" .. (vim.v.lnum - first + 1) .. " "
    end
    return "%#LineNr#%=" .. vim.v.relnum .. " "
end

return {
    "nvim-tree/nvim-tree.lua",
    dependencies = { "nvim-tree/nvim-web-devicons", },
    keys = {
        { "<leader>e", "<cmd>NvimTreeToggle<CR>", desc = "File tree" },
        { "<leader>r", "<cmd>NvimTreeRefresh<CR>", desc = "Refresh file tree" },
    },
    lazy = false, -- needed at startup to take over `nvim <dir>`
    config = function()
        require("nvim-tree").setup({
            on_attach = on_attach,
            sort = {
                sorter = "filetype",
            },
            view = {
                adaptive_size = false,
                width = 35,
                side = "left",
                number = false,
                relativenumber = true, -- drawn by CeladonTreeStatuscol
                signcolumn = "no",
                cursorline = true,
                preserve_window_proportions = true,
            },
            renderer = {
                root_folder_label = ":~", -- drawn by celadon.tree_search under the search bar
                full_name = true,
                group_empty = true,
                highlight_git = "name",
                highlight_opened_files = "name",
                highlight_bookmarks = "all",
                highlight_clipboard = "all",
                indent_width = 2,
                indent_markers = {
                    enable = true,
                    inline_arrows = false,
                    icons = {
                        corner = "└",
                        edge = "│",
                        item = "├",
                        bottom = "╴",
                        none = " ",
                    },
                },
                icons = {
                    git_placement = "right_align",
                    diagnostics_placement = "right_align",
                    bookmarks_placement = "after",
                    modified_placement = "after",
                    padding = " ",
                    show = {
                        folder_arrow = false,
                    },
                    glyphs = {
                        bookmark = "●",
                        modified = "●",
                        folder = {
                            default = "󰉋",
                            open = "󰝰",
                            empty = "󰉖",
                            empty_open = "󰷏",
                            symlink = "󱧮",
                            symlink_open = "󱧮",
                        },
                        -- M modified, A staged, U untracked, D deleted, R renamed, ! conflict
                        git = {
                            unstaged = "M",
                            staged = "A",
                            unmerged = "!",
                            renamed = "R",
                            untracked = "U",
                            deleted = "D",
                            ignored = "◌",
                        },
                    },
                },
            },
            live_filter = {
                always_show_folders = false,
            },
            diagnostics = {
                enable = true,
                show_on_dirs = true,
                icons = { hint = "", info = "", warning = "", error = "" },
            },
            modified = {
                enable = true,
            },
            filters = {
                dotfiles = true,
            },
            git = {
                enable = true,
                ignore = false,
                timeout = 500,
            },
        })

        require("celadon.tree_search").setup()

        -- :NvimTreeReset, root back to the cwd with every folder collapsed
        vim.api.nvim_create_user_command("NvimTreeReset", function()
            local tree = require("nvim-tree.api").tree
            if not tree.is_visible() then
                tree.open()
            end
            tree.change_root(vim.fn.getcwd())
            tree.collapse_all()
        end, { desc = "Reset nvim-tree to the cwd, all folders collapsed" })

        -- no cursor block in the tree, the cursorline shows where you are
        local function set_highlights()
            vim.api.nvim_set_hl(0, "NvimTreeHiddenCursor", { blend = 100, nocombine = true })
            vim.api.nvim_set_hl(0, "NvimTreeCursorLine", { link = "Visual" })
        end
        set_highlights()

        local saved_guicursor
        local function restore_cursor()
            if saved_guicursor then
                vim.o.guicursor = saved_guicursor
                saved_guicursor = nil
            end
        end
        local group = vim.api.nvim_create_augroup("CeladonTreeCursor", { clear = true })
        local function update_cursor()
            if vim.bo.filetype == "NvimTree" then
                saved_guicursor = saved_guicursor or vim.o.guicursor
                -- only normal/visual, keep the cursor in the cmdline
                vim.o.guicursor = saved_guicursor .. ",n-v:NvimTreeHiddenCursor"
            else
                restore_cursor()
            end
        end
        vim.api.nvim_create_autocmd({ "WinEnter", "BufEnter", "FileType" }, { group = group, callback = update_cursor })
        -- nvim-tree opens its window without firing WinEnter
        local api = require("nvim-tree.api")
        api.events.subscribe(api.events.Event.TreeOpen, function()
            vim.schedule(update_cursor)
            -- entry numbers instead of snacks' statuscolumn
            local w = api.tree.winid()
            if w then
                vim.wo[w].foldcolumn = "0"
                vim.wo[w].numberwidth = 1
                vim.wo[w].statuscolumn = "%!v:lua.CeladonTreeStatuscol()"
            end
        end)
        vim.api.nvim_create_autocmd("VimLeavePre", { group = group, callback = restore_cursor })
        vim.api.nvim_create_autocmd("ColorScheme", { group = group, callback = set_highlights })
    end
}
