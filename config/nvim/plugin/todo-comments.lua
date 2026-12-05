vim.pack.add({
	"https://github.com/folke/todo-comments.nvim",
})

require("todo-comments").setup({
	keywords = {
		-- Merges with the built-in TODO entry. "todo!" is case-sensitive.
		TODO = { alt = { "todo!" } },
	},
	highlight = {
		-- todo!() is code, so the treesitter comment check would drop it.
		comments_only = false,
		-- "wide" paints one column before the match and one after it.
		keyword = "bg",
		pattern = {
			[[.*<(KEYWORDS)\s*:]],
			-- Group 1 is the highlighted text. Group 2 is the keyword name.
			[[.*<((todo!)\([^)]*\))]],
		},
	},
	search = {
		-- :TodoQuickFix / :TodoTelescope use ripgrep, which has its own pattern.
		pattern = [[\b(KEYWORDS):|\btodo!]],
	},
})
