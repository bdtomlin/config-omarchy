vim.pack.add({ { src = "https://github.com/jtprogru/pack-ui.nvim" } })

require("pack_ui").setup({
	border = "rounded", -- any nvim_open_win border
	title = " vim.pack ",
	max_width = 100,
	width_ratio = 0.9,
	height_ratio = 0.85,
	zindex = 50, -- float stacking order; lower it (e.g. 1) if a GUI like Neovide draws it in front
	auto_check = false, -- on setup, check remotes and notify if updates exist
	auto_update = false, -- on setup, apply every available update automatically
	keymaps = {
		prefix = "<leader>p",
		status = "s", -- <leader>ps -> :PackStatus
		update_all = "U", -- <leader>pU -> :PackUpdateAll
	},
	-- Buffer-local keys inside the float. Each takes a string or a list of
	-- keys; set one to `false` to unbind it. Independent of `keymaps`:
	-- `keymaps = false` only turns off the global maps above.
	window_keymaps = {
		close = { "q", "<Esc>" },
		toggle_mark = { "<Space>", "<Tab>" },
		mark_all = { "a" },
		update_marked = { "u" },
		update_all = { "U" },
		remove_marked = { "d" },
		refresh = { "r", "R" },
		changelog = { "<CR>", "K" },
	},
})
