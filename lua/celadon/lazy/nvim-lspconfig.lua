return {
	"neovim/nvim-lspconfig",
	event = { "BufReadPre", "BufNewFile" },
	cmd = { "Mason", "LspInfo" },
	dependencies = {
		"williamboman/mason.nvim",
		"williamboman/mason-lspconfig.nvim",
		"hrsh7th/cmp-nvim-lsp",
		"hrsh7th/cmp-buffer",
		"hrsh7th/nvim-cmp",
		"j-hui/fidget.nvim",
		"rafamadriz/friendly-snippets",
	},
	config = function()
		local cmp = require('cmp')
		local cmp_lsp = require("cmp_nvim_lsp")
		local capabilities = vim.tbl_deep_extend(
			"force",
			{},
			vim.lsp.protocol.make_client_capabilities(),
			cmp_lsp.default_capabilities())

<<<<<<< HEAD
        require("fidget").setup({
			progress = {
				ignore = { "ltex_plus" },
			},
		})

		local luasnip = require("luasnip")
		luasnip.config.setup({ enable_autosnippets = true })
		require("luasnip.loaders.from_lua").lazy_load({
			paths = vim.fn.stdpath("config") .. "/lua/celadon/snippets"
		})
		require("luasnip.loaders.from_vscode").lazy_load()
				--     require("mason").setup()
				--     require("mason-lspconfig").setup({
				--         ensure_installed = {
				--             "lua_ls",
				-- "bashls",
				-- "pyright",
				-- "clangd",
				-- "ltex_plus"
				--             -- "rust_analyzer",
				--         },
				--         handlers = {
				--             function(server_name) -- default handler (optional)
				--                 require("lspconfig")[server_name].setup {
				--                     capabilities = capabilities
				--                 }
				--             end,
=======
		require("fidget").setup({})

		-- nvim 0.11 style: settings go through vim.lsp.config, mason-lspconfig
		-- then calls vim.lsp.enable for every installed server
		vim.lsp.config("*", { capabilities = capabilities })

		vim.lsp.config("lua_ls", {
			settings = {
				Lua = {
					runtime = { version = "LuaJIT" },
					diagnostics = {
						globals = { "vim", "bit", "it", "describe", "before_each", "after_each" },
					},
					workspace = {
						checkThirdParty = false,
					},
				},
			},
		})

		vim.lsp.config("pyright", {
			settings = {
				python = {
					pythonPath = "/work/pi_vvarma_umassd_edu/vupadhyaya_umassd_edu/.conda/envs/igwn/bin/python",
					analysis = {
						autoSearchPaths = true,
						diagnosticMode = "workspace",
						useLibraryCodeForTypes = true,
						typeCheckingMode = "basic",
					},
				},
			},
		})
		require("mason").setup()
		require("mason-lspconfig").setup({
			ensure_installed = { "lua_ls", "pyright", "bashls", "clangd", "rust_analyzer" },
		})

		local cmp_select = { behavior = cmp.SelectBehavior.Select }

		cmp.setup({
			snippet = {
				expand = function(args)
					luasnip.lsp_expand(args.body)
				end,
			},
			mapping = cmp.mapping.preset.insert({
				['<C-p>'] = cmp.mapping.select_prev_item(cmp_select),
				['<C-n>'] = cmp.mapping.select_next_item(cmp_select),
				['<CR>'] = cmp.mapping.confirm({ select = true }),
				["<C-Space>"] = cmp.mapping.complete(),
				["<Tab>"] = cmp.mapping(function(fallback)
					if luasnip.expand_or_jumpable() then
						luasnip.expand_or_jump()
					else
						fallback()
					end
				end, { "i", "s" }),
				["<S-Tab>"] = cmp.mapping(function(fallback)
					if luasnip.jumpable(-1) then
						luasnip.jump(-1)
					else
						fallback()
					end
				end, { "i", "s" }),
			}),
			sources = cmp.config.sources({
				{ name = 'nvim_lsp' },
				{ name = 'luasnip' },
			}, {
					{ name = 'buffer' },
				})
		})

		vim.diagnostic.config({
			float = {
				focusable = false,
				style = "minimal",
				border = "rounded",
				source = true,
				header = "",
				prefix = "",
			},
		})
	end
}
