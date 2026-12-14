return {
    "folke/persistence.nvim",
    event = "BufReadPre", -- this will only start session saving when an actual file was opened
    opts = {
        -- save even when only terminals are open, VimLeavePre below skips empty sessions
        need = 0,
    },
    keys = {
        -- load the session for the current directory
        { "<leader>qs", function() require("persistence").load() end },
        -- select a session to load
        { "<leader>qS", function() require("persistence").select() end },
        -- load the last session
        { "<leader>ql", function() require("persistence").load({ last = true }) end },
        -- stop Persistence => session won't be saved on exit
        { "<leader>qd", function() require("persistence").stop() end },
    },

    init = function()
        -- Auto-load session for the cwd on startup
        vim.api.nvim_create_autocmd("VimEnter", {
            group = vim.api.nvim_create_augroup("restore_session", { clear = true }),
            callback = function()
                if vim.fn.argc() == 0 then
                    require("persistence").load()
                end
            end,
            nested = true,
        })

        -- Restored terminals get renamed back to their old term:// name, which
        -- leaves an unlisted dead buffer under the new name. Wipe those and
        -- the leftover buffer from `nvim <dir>`.
        vim.api.nvim_create_autocmd("User", {
            pattern = "PersistenceLoadPost",
            callback = function()
                for _, buf in ipairs(vim.api.nvim_list_bufs()) do
                    local name = vim.api.nvim_buf_get_name(buf)
                    if vim.bo[buf].buftype == "" and ((not vim.bo[buf].buflisted
                        and name:match("^term://")) or vim.fn.isdirectory(name) == 1) then
                        pcall(vim.api.nvim_buf_delete, buf, { force = true })
                    elseif vim.api.nvim_buf_is_loaded(buf) and vim.bo[buf].buftype == ""
                        and vim.bo[buf].filetype == "" and name ~= "" then
                        -- the first restored file can come back without a filetype
                        -- (lspconfig lazy loads on its BufReadPre). `filetype detect`
                        -- won't help, setf is a no-op inside this autocmd chain.
                        local ft = vim.filetype.match({ buf = buf })
                        if ft then
                            vim.bo[buf].filetype = ft
                        end
                    end
                end
            end,
        })

        -- nvim-tree state lives in a json next to the session file
        local function tree_state_file()
            return (require("persistence").current():gsub("%.vim$", ".nvimtree.json"))
        end

        -- Grab nvim-tree state (root, open folders, width, cursor). Called at the
        -- start of VimLeavePre, the snacks cleanup below makes nvim-tree reset
        -- its width and cursor.
        local tree_state
        local function capture_tree()
            tree_state = nil
            local ok, api = pcall(require, "nvim-tree.api")
            if not ok or not api.tree.is_visible() then
                return
            end
            local explorer = require("nvim-tree.core").get_explorer()
            local open_dirs = {}
            local function walk(nodes)
                for _, node in ipairs(nodes or {}) do
                    if node.group_next then
                        walk({ node.group_next })
                    elseif node.open then
                        table.insert(open_dirs, node.absolute_path)
                        walk(node.nodes)
                    end
                end
            end
            walk(explorer.nodes)

            local winid = api.tree.winid()
            local cursor = api.tree.get_node_under_cursor()
            tree_state = {
                root = explorer.absolute_path,
                open_dirs = open_dirs,
                width = vim.api.nvim_win_get_width(winid),
                cursor = cursor and cursor.absolute_path,
                focused = vim.api.nvim_get_current_win() == winid,
            }
        end

        -- Write it next to the session and close the tree so mksession doesn't
        -- store an empty window in its place
        vim.api.nvim_create_autocmd("User", {
            pattern = "PersistenceSavePre",
            callback = function()
                local file = tree_state_file()
                if not tree_state then
                    os.remove(file)
                    return
                end
                local f = io.open(file, "w")
                if f then
                    f:write(vim.json.encode(tree_state))
                    f:close()
                end
                require("nvim-tree.api").tree.close()
            end,
        })

        -- Reopen nvim-tree the way it was
        vim.api.nvim_create_autocmd("User", {
            pattern = "PersistenceLoadPost",
            callback = function()
                local f = io.open(tree_state_file(), "r")
                if not f then
                    return
                end
                local ok, state = pcall(vim.json.decode, f:read("*a"))
                f:close()
                if not ok or vim.fn.isdirectory(state.root) == 0 then
                    return
                end

                local api = require("nvim-tree.api")
                local prev_win = vim.api.nvim_get_current_win()
                api.tree.open({ path = state.root })
                local explorer = require("nvim-tree.core").get_explorer()
                -- parents come before children since they were walked top down
                for _, path in ipairs(state.open_dirs) do
                    local node = explorer:get_node_from_path(path)
                    if node and node.nodes and not node.open then
                        node:expand_or_collapse()
                    end
                end
                explorer.renderer:draw()
                vim.api.nvim_win_set_width(api.tree.winid(), state.width)
                if state.cursor then
                    explorer:focus_node_or_parent(explorer:get_node_from_path(state.cursor))
                end
                if not state.focused and vim.api.nvim_win_is_valid(prev_win) then
                    vim.api.nvim_set_current_win(prev_win)
                end
            end,
        })

        -- Clean up snacks buffers before saving
        vim.api.nvim_create_autocmd("VimLeavePre", {
            callback = function()
                capture_tree()
                local keep = false
                for _, buf in ipairs(vim.api.nvim_list_bufs()) do
                    if vim.api.nvim_buf_is_loaded(buf) then
                        local bt = vim.bo[buf].buftype
                        if vim.bo[buf].filetype:match("^snacks_") then
                            vim.api.nvim_buf_delete(buf, { force = true })
                        elseif vim.bo[buf].buflisted and (bt == "terminal" or (bt == ""
                            and vim.fn.filereadable(vim.api.nvim_buf_get_name(buf)) == 1)) then
                            keep = true
                        end
                    end
                end
                -- nothing worth saving, don't overwrite the old session
                if not keep and package.loaded["persistence"] then
                    require("persistence").stop()
                end
            end,
        })

        -- `nvim <dir>` with a saved session: act like `cd <dir> && nvim`. Done here
        -- because init runs before the arg buffers are opened (and nvim-tree hijacks them).
        -- Keep this last, requiring persistence registers its own VimLeavePre save.
        if vim.fn.argc() == 1 and vim.fn.isdirectory(vim.fn.argv(0)) == 1 then
            local cwd = vim.fn.getcwd()
            vim.fn.chdir(vim.fn.argv(0))
            if vim.fn.filereadable(require("persistence").current()) == 1 then
                vim.cmd("silent! %argdelete")
                -- swap out the (not yet loaded) directory buffer so nvim-tree
                -- doesn't hijack it after the session is restored
                local dir_buf = vim.api.nvim_get_current_buf()
                vim.cmd("enew")
                pcall(vim.api.nvim_buf_delete, dir_buf, { force = true })
            else
                vim.fn.chdir(cwd) -- no session here, leave nvim-tree as it is
            end
        end
    end,
}
