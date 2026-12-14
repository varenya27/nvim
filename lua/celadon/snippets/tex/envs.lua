local ls = require("luasnip")
local s = ls.snippet
local t = ls.text_node
local i = ls.insert_node

local function env(trig, name, lines)
	return s({ trig = trig, snippetType = "autosnippet" }, lines(("\\begin{%s}"):format(name), ("\\end{%s}"):format(name)))
end

ls.add_snippets("tex", {
	env("envenum", "enumerate", function(begin_, end_)
		return { t({ begin_, "\t\\item " }), i(1), t({ "", end_ }) }
	end),
	env("envitem", "itemize", function(begin_, end_)
		return { t({ begin_, "\t\\item " }), i(1), t({ "", end_ }) }
	end),
	env("envdesc", "description", function(begin_, end_)
		return { t({ begin_, "\t\\item[" }), i(1), t("] "), i(2), t({ "", end_ }) }
	end),
	env("enveq", "equation", function(begin_, end_)
		return { t({ begin_, "\t" }), i(1), t({ "", end_ }) }
	end),
	env("envfig", "figure", function(begin_, end_)
		return {
			t({ begin_, "\t\\centering", "\t\\includegraphics[width=" }), i(1, "0.8"),
			t("\\linewidth]{"), i(2), t({ "}", "\t\\caption{" }), i(3),
			t({ "}", "\t\\label{fig:" }), i(0), t({ "}", end_ }),
		}
	end),
	env("envtab", "table", function(begin_, end_)
		return {
			t({ begin_, "\t\\centering", "\t\\begin{tabular}{" }), i(1, "c|c"),
			t({ "}", "\t\t" }), i(2), t({ "", "\t\\end{tabular}", "\t\\caption{" }), i(0), t({ "}", end_ }),
		}
	end),
})
