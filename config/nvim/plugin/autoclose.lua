-- Double-tap to insert a pair and leave the cursor between them.
-- One tap inserts that character immediately. A second tap of the same
-- character, within the window and right after the first, inserts the closer.
-- Quotes repeat the tapped character. Brackets use the matching closer.

local window_ms = 300
local last = { char = "", time = 0 }

local closers = {
	["'"] = "'",
	['"'] = '"',
	["`"] = "`",
	["("] = ")",
	["["] = "]",
	["{"] = "}",
	["<"] = ">",
	["|"] = "|",
}

local function char_before_cursor()
	local col = vim.api.nvim_win_get_cursor(0)[2]
	if col == 0 then
		return ""
	end
	local line = vim.api.nvim_get_current_line()
	return vim.fn.strcharpart(line, vim.fn.charidx(line, col) - 1, 1)
end

local function insert_char(char, move_after)
	local row, col = unpack(vim.api.nvim_win_get_cursor(0))
	vim.api.nvim_buf_set_text(0, row - 1, col, row - 1, col, { char })
	vim.api.nvim_win_set_cursor(0, { row, move_after and col + #char or col })
	-- set_cursor in an insert mapping otherwise drops the next typed key.
	vim.api.nvim_feedkeys("", "n", false)
end

local function double_tap(open, close)
	local now = vim.uv.hrtime() / 1e6
	if last.char == open and (now - last.time) <= window_ms and char_before_cursor() == open then
		last.char = ""
		last.time = 0
		insert_char(close, false)
		return
	end
	last.char = open
	last.time = now
	insert_char(open, true)
end

for open, close in pairs(closers) do
	local lhs = open == "<" and "<lt>" or open
	vim.keymap.set("i", lhs, function()
		double_tap(open, close)
	end)
end
