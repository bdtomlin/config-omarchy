-- Dim rust-analyzer's inactive #[cfg] code the way VS Code does.
-- VS Code draws that text at about 75% opacity (editorUnnecessaryCode.opacity
-- defaults to #000000c0) and leaves the syntax colors in place. Neovim's
-- DiagnosticUnnecessary highlight replaces those colors and underlines the
-- range, so this paints a dimmed foreground over each token instead.

local M = {}

-- 0xc0 / 0xff, the alpha of VS Code's default unnecessary-code opacity.
local opacity = 0.75

local namespace = vim.api.nvim_create_namespace("inactive-code-dim")
local group = vim.api.nvim_create_augroup("InactiveCodeDim", { clear = true })

local color_groups = {}
local fg_cache
local token_timers = {}

local function is_inactive(diagnostic)
  local code = diagnostic.code
  if code == "inactive_code" or code == "inactive-code" then
    return true
  end
  local message = diagnostic.message
  return type(message) == "string" and message:find("code is inactive due to #[cfg]", 1, true) == 1
end

local function channel(color, shift)
  return math.floor(color / 2 ^ shift) % 256
end

local function blend(fg, bg)
  local function mix(shift)
    local a = channel(fg, shift)
    local b = channel(bg, shift)
    return math.floor(a * opacity + b * (1 - opacity) + 0.5)
  end
  return mix(16) * 65536 + mix(8) * 256 + mix(0)
end

local function normal_colors()
  local hl = vim.api.nvim_get_hl(0, { name = "Normal", link = false })
  local fg = type(hl.fg) == "number" and hl.fg or (vim.o.background == "light" and 0x000000 or 0xffffff)
  local bg = type(hl.bg) == "number" and hl.bg or (vim.o.background == "light" and 0xffffff or 0x000000)
  return fg, bg
end

local function resolve_fg(hl_group)
  if hl_group == nil or hl_group == "" then
    return nil
  end
  local cached = fg_cache[hl_group]
  if cached ~= nil then
    return cached or nil
  end
  -- synIDtrans follows highlight links and the @capture.lang fallback chain,
  -- so @keyword.function.rust resolves to whatever actually paints "fn".
  local id = type(hl_group) == "number" and hl_group or vim.api.nvim_get_hl_id_by_name(hl_group)
  local hl = vim.api.nvim_get_hl(0, { id = vim.fn.synIDtrans(id), link = false })
  local fg = type(hl.fg) == "number" and hl.fg or false
  fg_cache[hl_group] = fg
  return fg or nil
end

local function group_for(color)
  local name = color_groups[color]
  if not name then
    name = string.format("InactiveDim_%06x", color)
    color_groups[color] = name
  end
  vim.api.nvim_set_hl(0, name, { fg = color })
  return name
end

local function clip(sr, sc, er, ec, line, line_len, from_col, to_col)
  if line < sr or line > er then
    return nil
  end
  if line == er and ec == 0 and line ~= sr then
    return nil
  end
  local start_col = line == sr and sc or 0
  local end_col = line == er and ec or line_len
  start_col = math.max(start_col, from_col)
  end_col = math.min(end_col, to_col)
  if start_col >= end_col then
    return nil
  end
  return start_col, end_col
end

local function add_span(spans, sr, sc, er, ec, priority, fg)
  if not fg then
    return
  end
  spans[#spans + 1] = { sr, sc, er, ec, priority, fg }
end

local function semantic_spans(bufnr, start_row, end_row)
  local spans = {}
  for name, id in pairs(vim.api.nvim_get_namespaces()) do
    if name:sub(1, 24) == "nvim.lsp.semantic_tokens" then
      local marks = vim.api.nvim_buf_get_extmarks(bufnr, id, { start_row, 0 }, { end_row, 0x7fffffff }, { details = true })
      for _, mark in ipairs(marks) do
        local details = mark[4]
        add_span(
          spans,
          mark[2],
          mark[3],
          details.end_row or mark[2],
          details.end_col or mark[3],
          details.priority or vim.hl.priorities.semantic_tokens,
          resolve_fg(details.hl_group)
        )
      end
    end
  end
  return spans
end

local function treesitter_spans(bufnr, start_row, end_row)
  local spans = {}
  local ok, parser = pcall(vim.treesitter.get_parser, bufnr)
  if not ok or not parser then
    return spans
  end
  local function collect()
    parser:parse()
    parser:for_each_tree(function(tree, lang_tree)
      local lang = lang_tree:lang()
      local query = vim.treesitter.query.get(lang, "highlights")
      if not query then
        return
      end
      for id, node, metadata in query:iter_captures(tree:root(), bufnr, start_row, end_row + 1) do
        local name = query.captures[id]
        if name and name:sub(1, 1) ~= "_" then
          local cap = metadata and metadata[id]
          local range = vim.treesitter.get_range(node, bufnr, cap)
          local raw_priority = metadata and (metadata.priority or (cap and cap.priority))
          add_span(
            spans,
            range[1],
            range[2],
            range[4],
            range[5],
            tonumber(raw_priority) or vim.hl.priorities.treesitter,
            resolve_fg("@" .. name .. "." .. lang)
          )
        end
      end
    end)
  end
  pcall(collect)
  return spans
end

local function segments(spans, line, line_len, from_col, to_col)
  local points = { from_col, to_col }
  local covering = {}
  for _, span in ipairs(spans) do
    local start_col, end_col = clip(span[1], span[2], span[3], span[4], line, line_len, from_col, to_col)
    if start_col then
      covering[#covering + 1] = { start_col, end_col, span[5], span[6] }
      points[#points + 1] = start_col
      points[#points + 1] = end_col
    end
  end
  table.sort(points)

  local merged = {}
  local previous = nil
  for i = 1, #points - 1 do
    local start_col = points[i]
    local end_col = points[i + 1]
    if start_col ~= end_col then
      local priority = -math.huge
      local fg = nil
      for _, item in ipairs(covering) do
        if item[1] <= start_col and end_col <= item[2] and item[3] >= priority then
          priority = item[3]
          fg = item[4]
        end
      end
      if previous and previous[3] == fg and previous[2] == start_col then
        previous[2] = end_col
      else
        previous = { start_col, end_col, fg }
        merged[#merged + 1] = previous
      end
    end
  end
  return merged
end

local function line_range(diagnostic, line, line_len)
  local first = line == diagnostic.lnum
  local last = line == diagnostic.end_lnum
  if last and diagnostic.end_col == 0 and diagnostic.end_lnum ~= diagnostic.lnum then
    return nil
  end
  local start_col = first and diagnostic.col or 0
  local end_col = last and diagnostic.end_col or line_len
  start_col = math.max(0, math.min(start_col, line_len))
  end_col = math.max(0, math.min(end_col, line_len))
  if start_col >= end_col then
    return nil
  end
  return start_col, end_col
end

function M.paint(bufnr)
  if not vim.api.nvim_buf_is_valid(bufnr) then
    return
  end
  local diagnostics = {}
  for _, diagnostic in ipairs(vim.diagnostic.get(bufnr)) do
    if is_inactive(diagnostic) then
      diagnostics[#diagnostics + 1] = diagnostic
    end
  end

  vim.api.nvim_buf_clear_namespace(bufnr, namespace, 0, -1)
  if #diagnostics == 0 then
    return
  end

  fg_cache = {}
  local fg, bg = normal_colors()
  local line_count = vim.api.nvim_buf_line_count(bufnr)
  local start_row = line_count
  local end_row = 0
  for _, diagnostic in ipairs(diagnostics) do
    start_row = math.min(start_row, diagnostic.lnum)
    end_row = math.max(end_row, diagnostic.end_lnum or diagnostic.lnum)
  end
  start_row = math.max(0, math.min(start_row, line_count - 1))
  end_row = math.max(0, math.min(end_row, line_count - 1))

  local spans = treesitter_spans(bufnr, start_row, end_row)
  vim.list_extend(spans, semantic_spans(bufnr, start_row, end_row))

  local lines = vim.api.nvim_buf_get_lines(bufnr, start_row, end_row + 1, false)
  local priority = vim.hl.priorities.diagnostics
  for _, diagnostic in ipairs(diagnostics) do
    local first = math.max(diagnostic.lnum, start_row)
    local last = math.min(diagnostic.end_lnum or diagnostic.lnum, end_row)
    for line = first, last do
      local text = lines[line - start_row + 1] or ""
      local start_col, end_col = line_range(diagnostic, line, #text)
      if start_col then
        for _, segment in ipairs(segments(spans, line, #text, start_col, end_col)) do
          local color = blend(segment[3] or fg, bg)
          vim.api.nvim_buf_set_extmark(bufnr, namespace, line, segment[1], {
            end_row = line,
            end_col = segment[2],
            hl_group = group_for(color),
            priority = priority,
            strict = false,
          })
        end
      end
    end
  end
end

local function schedule_paint(bufnr)
  if token_timers[bufnr] then
    return
  end
  token_timers[bufnr] = vim.defer_fn(function()
    token_timers[bufnr] = nil
    M.paint(bufnr)
  end, 40)
end

local function keep_other_diagnostics(handler)
  local show = handler.show
  handler.show = function(ns, bufnr, diagnostics, opts)
    local kept = {}
    for _, diagnostic in ipairs(diagnostics) do
      if not is_inactive(diagnostic) then
        kept[#kept + 1] = diagnostic
      end
    end
    if #kept > 0 then
      show(ns, bufnr, kept, opts)
    end
  end
end

function M.setup()
  if M._setup then
    return
  end
  M._setup = true

  keep_other_diagnostics(vim.diagnostic.handlers.underline)
  keep_other_diagnostics(vim.diagnostic.handlers.signs)

  vim.api.nvim_create_autocmd("DiagnosticChanged", {
    group = group,
    callback = function(args)
      M.paint(args.buf)
    end,
  })
  vim.api.nvim_create_autocmd("LspTokenUpdate", {
    group = group,
    callback = function(args)
      schedule_paint(args.buf)
    end,
  })
  vim.api.nvim_create_autocmd("ColorScheme", {
    group = group,
    callback = function()
      color_groups = {}
      for _, bufnr in ipairs(vim.api.nvim_list_bufs()) do
        if vim.api.nvim_buf_is_loaded(bufnr) then
          M.paint(bufnr)
        end
      end
    end,
  })
end

return M
