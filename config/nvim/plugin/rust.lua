vim.pack.add({
	"https://github.com/rust-lang/rust.vim",
})

local function close_output(buf)
	for _, win in ipairs(vim.fn.win_findbuf(buf)) do
		if #vim.api.nvim_list_wins() > 1 and vim.api.nvim_win_is_valid(win) then
			vim.api.nvim_win_close(win, true)
		end
	end
	if vim.api.nvim_buf_is_valid(buf) then
		vim.api.nvim_buf_delete(buf, { force = true })
	end
end

local function attach_close(buf)
	if vim.b[buf].cargo_output_q or vim.bo[buf].buftype ~= "terminal" then
		return
	end
	vim.b[buf].cargo_output_q = true
	vim.keymap.set("n", "q", function()
		close_output(buf)
	end, { buffer = buf, nowait = true, silent = true, desc = "Close cargo output" })
	vim.keymap.set("n", "<cr>", function()
		close_output(buf)
	end, { buffer = buf, nowait = true, silent = true, desc = "Close cargo output" })
	vim.keymap.set("n", "<esc>", function()
		close_output(buf)
	end, { buffer = buf, nowait = true, silent = true, desc = "Close cargo output" })
end

local function cargo(cmd)
	if vim.bo.modified and vim.bo.buftype == "" and vim.api.nvim_buf_get_name(0) ~= "" then
		vim.cmd.update()
	end
	local fired = false
	local id = vim.api.nvim_create_autocmd("TermOpen", {
		once = true,
		callback = function(ev)
			fired = true
			attach_close(ev.buf)
		end,
	})
	vim.cmd(cmd)
	if not fired then
		pcall(vim.api.nvim_del_autocmd, id)
	end
	vim.cmd("stopinsert")
	pcall(vim.cmd, "normal! G")
end

vim.keymap.set("n", "<leader>rr", function()
	cargo("Cruntarget")
end, { desc = "Cargo Run Rust code" })
vim.keymap.set("n", "<leader>rt", function()
	cargo("Cargo test -q")
end, { desc = "Cargo Run Rust tests" })
vim.keymap.set("n", "<leader>rt", function()
	cargo("Cargo nextest run")
end, { desc = "Cargo Run Rust tests" })
