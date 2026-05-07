local M = {}

local config = require("pane-tabs.config")
local buffers = require("pane-tabs.buffers.list")
local utils = require("pane-tabs.utils")

local function hl(group)
  return "%#" .. group .. "#"
end

local function render_win()
  local win = tonumber(vim.g.statusline_winid)

  if utils.is_valid_win(win) then
    return win
  end

  return vim.api.nvim_get_current_win()
end

local function display_width(text)
  return vim.fn.strdisplaywidth(text or "")
end

local function escape_statusline(text)
  return (text or ""):gsub("%%", "%%%%")
end

local function tab_text(label)
  return " " .. label .. " "
end

local function truncate_width(text, max_width)
  text = text or ""

  if display_width(text) <= max_width then
    return text
  end

  local ellipsis = "…"
  local ellipsis_width = display_width(ellipsis)

  if max_width <= 0 then
    return ""
  end

  if max_width <= ellipsis_width then
    return ellipsis
  end

  local parts = {}
  local width = 0
  local target = max_width - ellipsis_width

  for _, codepoint in utf8.codes(text) do
    local char = utf8.char(codepoint)
    local char_width = display_width(char)

    if width + char_width > target then
      break
    end

    width = width + char_width
    table.insert(parts, char)
  end

  return table.concat(parts) .. ellipsis
end

function M.click(minwid)
  local buf = tonumber(minwid)

  if buf and utils.is_valid_buf(buf) then
    local provider_name = vim.b[buf].pane_tabs_ai_provider

    if provider_name then
      require("pane-tabs.pane.ai").switch(provider_name, {
        focus = true,
      })
      return
    end

    vim.api.nvim_set_current_buf(buf)
  end
end

local function render_tab(buf, current, label)
  local opts = config.get()
  local active = buf == current
  local group = active and opts.highlights.active or opts.highlights.inactive
  local edge_group = active
      and (opts.highlights.active_edge or opts.highlights.separator)
    or (opts.highlights.inactive_edge or opts.highlights.separator)

  return table.concat({
    hl(edge_group),
    "%" .. buf .. "@v:lua.require'pane-tabs.render.tabs'.click@",
    "",
    hl(group),
    " ",
    escape_statusline(label),
    " ",
    hl(edge_group),
    "",
    "%X",
    hl(opts.highlights.separator),
  })
end

local function make_item(buf, current, label_width)
  local label = buffers.label(buf)

  if label_width then
    label = truncate_width(label, label_width)
  end

  return {
    buf = buf,
    render = render_tab(buf, current, label),
    width = display_width(tab_text(label)),
  }
end

local function marker(text)
  local opts = config.get()

  return {
    render = hl(opts.highlights.separator) .. text,
    width = display_width(text),
  }
end

local function range_width(items, first, last, sep_width, left_marker, right_marker)
  local width = 0
  local chunks = last - first + 1

  if left_marker then
    width = width + left_marker.width
    chunks = chunks + 1
  end

  if right_marker then
    width = width + right_marker.width
    chunks = chunks + 1
  end

  for index = first, last do
    width = width + items[index].width
  end

  return width + (sep_width * math.max(0, chunks - 1))
end

local function choose_range(items, current_index, available, sep_width, left_marker, right_marker)
  local total = #items
  local best = nil

  for first = 1, current_index do
    for last = current_index, total do
      local has_left = first > 1 and left_marker or nil
      local has_right = last < total and right_marker or nil
      local width = range_width(items, first, last, sep_width, has_left, has_right)

      if width <= available then
        local count = last - first + 1
        local balance = math.abs(((first + last) / 2) - current_index)

        if
          not best
          or count > best.count
          or (count == best.count and balance < best.balance)
          or (count == best.count and balance == best.balance and width > best.width)
        then
          best = {
            first = first,
            last = last,
            count = count,
            balance = balance,
            width = width,
          }
        end
      end
    end
  end

  if best then
    return best.first, best.last
  end

  return current_index, current_index
end

local function render_chunks(items, first, last, sep, left_marker, right_marker)
  local chunks = {}

  if left_marker then
    table.insert(chunks, left_marker.render)
  end

  for index = first, last do
    table.insert(chunks, items[index].render)
  end

  if right_marker then
    table.insert(chunks, right_marker.render)
  end

  return table.concat(chunks, sep)
end

function M.render(kind_name, empty_label, current_buf)
  local opts = config.get()
  local current = current_buf or vim.api.nvim_get_current_buf()
  local bufs = buffers.by_kind(kind_name)

  if #bufs == 0 then
    return hl(opts.highlights.inactive) .. " " .. empty_label .. " " .. hl(opts.highlights.separator)
  end

  local win = render_win()
  local available = utils.is_valid_win(win) and vim.api.nvim_win_get_width(win) or vim.o.columns
  local sep = hl(opts.highlights.separator) .. " "
  local sep_width = display_width(" ")
  local left_marker = marker("‹")
  local right_marker = marker("›")
  local items = {}
  local current_index = 1

  for index, buf in ipairs(bufs) do
    local item = make_item(buf, current)

    table.insert(items, item)

    if buf == current then
      current_index = index
    end
  end

  local first, last = choose_range(items, current_index, available, sep_width, left_marker, right_marker)
  local has_left = first > 1
  local has_right = last < #items

  local selected_width = range_width(
    items,
    first,
    last,
    sep_width,
    has_left and left_marker or nil,
    has_right and right_marker or nil
  )

  if first == last and selected_width > available then
    local marker_width = (has_left and left_marker.width or 0) + (has_right and right_marker.width or 0)
    local marker_count = (has_left and 1 or 0) + (has_right and 1 or 0)
    local sep_count = marker_count
    local label_width = available - marker_width - (sep_width * sep_count) - display_width(tab_text(""))

    items[first] = make_item(items[first].buf, current, math.max(1, label_width))
  end

  return render_chunks(
    items,
    first,
    last,
    sep,
    has_left and left_marker or nil,
    has_right and right_marker or nil
  ) .. hl(opts.highlights.separator)
end

return M
