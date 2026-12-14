local ls = require("luasnip")
local s = ls.snippet
local t = ls.text_node
local i = ls.insert_node

local utils = require("luasnip-latex-snippets.util.utils")
local is_math = utils.with_opts(utils.is_math, false)

local function subsup(trig, symbol)
	return s({
		trig = trig,
		wordTrig = false,
		snippetType = "autosnippet",
		condition = is_math,
	}, { t(symbol .. "{"), i(1), t("}") })
end

ls.add_snippets("tex", {
	subsup("_", "_"),
	subsup("^", "^"),
})
