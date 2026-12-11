-- Enter between an empty bracket pair splits it onto three lines, cursor on the middle:
--   {|}  ->  {
--              |
--            }
-- The middle line is indented one shiftwidth past the opener's line. Any other
-- Enter is a normal newline. Quotes are left alone.

local closers = {
	["("] = ")",
	["["] = "]",
	["{"] = "}",
	["<"] = ">",
}

local function char_at(line, byte)
	if byte < 0 or byte >= #line then
		return ""
	end
	return vim.fn.strcharpart(line, vim.fn.charidx(line, byte), 1)
end

local function around_cursor()
	local col = vim.api.nvim_win_get_cursor(0)[2]
	local line = vim.api.nvim_get_current_line()
	local before = col == 0 and "" or char_at(line, col - 1)
	return before, char_at(line, col)
end

local function feed(keys)
	-- "i" runs these before keys already queued after Enter. "n" keeps <CR> from
	-- mapping itself again. "t" counts as typed so undo stays with the insert.
	vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes(keys, true, false, true), "int", false)
end

local function indent_unit()
	if not vim.bo.expandtab then
		return "\t"
	end
	return string.rep(" ", vim.fn.shiftwidth())
end

-- Replace an empty pair with three lines and stay in insert mode on the middle line.
local function expand_empty_pair()
	local before, after = around_cursor()
	if closers[before] ~= after then
		return false
	end

	local row, col = unpack(vim.api.nvim_win_get_cursor(0))
	local line = vim.api.nvim_get_current_line()
	local head = line:sub(1, col)
	local tail = line:sub(col + 1)
	local base = head:match("^[	 ]*") or ""
	local middle = base .. indent_unit()

	vim.api.nvim_buf_set_lines(0, row - 1, row, true, { head, middle, base .. tail })
	vim.api.nvim_win_set_cursor(0, { row + 1, #middle })
	-- set_cursor in an insert mapping otherwise drops the next typed key.
	vim.api.nvim_feedkeys("", "n", false)
	return true
end

vim.keymap.set("i", "<CR>", function()
	if not expand_empty_pair() then
		feed("<CR>")
	end
end)
