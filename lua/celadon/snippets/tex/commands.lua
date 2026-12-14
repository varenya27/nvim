local ls = require("luasnip")
local s = ls.snippet
local t = ls.text_node
local i = ls.insert_node

local function cmd(trig, name)
	return s({ trig = trig, snippetType = "autosnippet" }, { t(("\\%s{"):format(name)), i(1), t("}") })
end

ls.add_snippets("tex", {
	cmd("tb", "textbf"),
	cmd("ti", "textit"),
	cmd("em", "emph"),
	cmd("ttt", "texttt"),
	cmd("sec", "section"),
	cmd("ssec", "subsection"),
	cmd("sssec", "subsubsection"),
})
