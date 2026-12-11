vim.pack.add({ "https://github.com/otavioschwanck/arrow.nvim" })

require("arrow").setup({
	leader_key = ";", -- Recommended to be a single key
	buffer_leader_key = "m", -- Per Buffer Mappings
})
