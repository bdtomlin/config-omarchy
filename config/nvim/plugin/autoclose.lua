-- Tap a quote or bracket to insert it. A second tap of the same character,
-- within 300ms and right after the first, inserts the pair and leaves the
-- cursor between them. A third tap in that window jumps just past the closer.
-- Quotes and | repeat the tapped character. Brackets use the matching closer.

local window_ms = 300
local last = { char = "", time = 0, count = 0 }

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

local function char_after_cursor()
	local col = vim.api.nvim_win_get_cursor(0)[2]
	local line = vim.api.nvim_get_current_line()
	if col >= #line then
		return ""
	end
	return vim.fn.strcharpart(line, vim.fn.charidx(line, col), 1)
end

local function insert_char(char, move_after)
	local row, col = unpack(vim.api.nvim_win_get_cursor(0))
	vim.api.nvim_buf_set_text(0, row - 1, col, row - 1, col, { char })
	vim.api.nvim_win_set_cursor(0, { row, move_after and col + #char or col })
	-- set_cursor in an insert mapping otherwise drops the next typed key.
	vim.api.nvim_feedkeys("", "n", false)
end

local function move_past(char)
	local row, col = unpack(vim.api.nvim_win_get_cursor(0))
	vim.api.nvim_win_set_cursor(0, { row, col + #char })
	vim.api.nvim_feedkeys("", "n", false)
end

local function remember(open, now, count)
	last.char = open
	last.time = now
	last.count = count
end

local function pair_tap(open, close)
	local now = vim.uv.hrtime() / 1e6
	local recent = last.char == open and (now - last.time) <= window_ms
	local between = char_before_cursor() == open and char_after_cursor() == close

	if recent and last.count == 2 and between then
		last.char = ""
		last.time = 0
		last.count = 0
		move_past(close)
		return
	end

	if recent and last.count == 1 and char_before_cursor() == open then
		remember(open, now, 2)
		insert_char(close, false)
		return
	end

	remember(open, now, 1)
	insert_char(open, true)
end

for open, close in pairs(closers) do
	local lhs = open == "<" and "<lt>" or open
	vim.keymap.set("i", lhs, function()
		pair_tap(open, close)
	end)
end
