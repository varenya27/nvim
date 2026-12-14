return {
	"lervag/vimtex",
	lazy = false,
	init = function()
		vim.g.vimtex_view_method = "zathura"
		vim.g.vimtex_indent_on_enter = 1
		vim.g.vimtex_indent_lists={'enumerate','itemize'}
		vim.keymap.set("n","<leader>te",vim.cmd.VimtexCompile,{desc = "compile tex file"})
		vim.keymap.set("n", "<leader>tv", "<plug>(vimtex-view)", {desc = "view pdf at cursor (forward search)"})

		vim.api.nvim_create_autocmd("FileType", {
			pattern = "tex",
			callback = function(args)
				vim.keymap.set("i", "<CR>", function()
					local rest = vim.api.nvim_get_current_line():match("^%s*\\item%s*(.-)%s*$")
					if rest and rest ~= "" then
						return "\r\\item "
					end
					return "\r"
				end, { buffer = args.buf, expr = true, replace_keycodes = true })
			end,
		})
	end
}
