vim.pack.add({ "https://github.com/lukas-reineke/indent-blankline.nvim" })

local hooks = require("ibl.hooks")

-- The built-in scope follows treesitter nodes, so the active guide jumps and
-- disappears. These hooks color the guide for the cursor line's indent instead.
hooks.clear_all()

local function indent_highlights()
	vim.api.nvim_set_hl(0, "IblIndent", { fg = "#3B3B3B" })
	vim.api.nvim_set_hl(0, "IblScope", { fg = "#DAA485" })
end

hooks.register(hooks.type.HIGHLIGHT_SETUP, indent_highlights)

local function whitespace_width(whitespace, tabstop)
	local width = 0
	for i = 1, #whitespace do
		local char = whitespace:sub(i, i)
		if char == "\t" then
			width = width + (tabstop - (width % tabstop))
		else
			width = width + 1
		end
	end
	return width
end

local function line_indent(line, shiftwidth, tabstop)
	local whitespace = line:match("^[ \t]*") or ""
	local blank = whitespace == line
	local level = math.floor(whitespace_width(whitespace, tabstop) / shiftwidth)
	return level, blank
end

local function active_scope(bufnr, win)
	local shiftwidth = vim.bo[bufnr].shiftwidth
	local tabstop = vim.bo[bufnr].tabstop
	if tabstop == 0 then
		tabstop = 8
	end
	if shiftwidth == 0 then
		shiftwidth = tabstop
	end

	local lines = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)
	local count = #lines
	if count == 0 or shiftwidth == 0 then
		return nil
	end

	local row = vim.api.nvim_win_get_cursor(win)[1]
	if row > count then
		row = count
	end

	local level, blank = line_indent(lines[row], shiftwidth, tabstop)
	if blank then
		local found = false
		for i = row - 1, 1, -1 do
			level, blank = line_indent(lines[i], shiftwidth, tabstop)
			if not blank then
				row = i
				found = true
				break
			end
		end
		if not found then
			for i = row + 1, count do
				level, blank = line_indent(lines[i], shiftwidth, tabstop)
				if not blank then
					row = i
					found = true
					break
				end
			end
		end
		if not found then
			return nil
		end
	end

	if level == 0 then
		return nil
	end

	local first = row
	while first > 1 do
		local prev_level, prev_blank = line_indent(lines[first - 1], shiftwidth, tabstop)
		if not prev_blank and prev_level < level then
			break
		end
		first = first - 1
	end

	local last = row
	while last < count do
		local next_level, next_blank = line_indent(lines[last + 1], shiftwidth, tabstop)
		if not next_blank and next_level < level then
			break
		end
		last = last + 1
	end

	return { level = level, first = first, last = last }
end

local function is_indent_cell(hl)
	if type(hl) == "string" then
		return hl:find("@ibl.indent.char", 1, true) ~= nil
	end
	if type(hl) ~= "table" then
		return false
	end
	for _, name in ipairs(hl) do
		if type(name) == "string" and name:find("@ibl.indent.char", 1, true) then
			return true
		end
	end
	return false
end

local cache = { tick = -1, bufnr = -1, level = 0, first = 1, last = 0 }

local function scope_for(tick, bufnr)
	if cache.tick == tick and cache.bufnr == bufnr then
		return cache
	end

	cache.tick = tick
	cache.bufnr = bufnr
	cache.level = 0

	local win = vim.api.nvim_get_current_win()
	if vim.api.nvim_win_get_buf(win) ~= bufnr then
		win = nil
		for _, candidate in ipairs(vim.api.nvim_list_wins()) do
			if vim.api.nvim_win_get_buf(candidate) == bufnr then
				win = candidate
				break
			end
		end
	end
	if not win then
		return cache
	end

	local scope = active_scope(bufnr, win)
	if scope then
		cache.level = scope.level
		cache.first = scope.first
		cache.last = scope.last
	end
	return cache
end

hooks.register(hooks.type.VIRTUAL_TEXT, function(tick, bufnr, row, virt_text)
	local scope = scope_for(tick, bufnr)
	local line = row + 1
	if scope.level == 0 or line < scope.first or line > scope.last then
		return virt_text
	end

	local seen = 0
	for _, cell in ipairs(virt_text) do
		if is_indent_cell(cell[2]) then
			seen = seen + 1
			if seen == scope.level then
				cell[2] = "IblScope"
				break
			end
		end
	end
	return virt_text
end)

require("ibl").setup({
	indent = {
		char = "▏",
		highlight = "IblIndent",
	},
	scope = {
		enabled = false,
	},
})
