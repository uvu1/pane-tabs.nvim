local M = {}

local config = require("pane-tabs.config")
local buffers = require("pane-tabs.buffers.list")
local utils = require("pane-tabs.utils")

local function hl(group)
  return "%#" .. group .. "#"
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

local function render_tab(buf, current)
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
    buffers.label(buf),
    " ",
    hl(edge_group),
    "",
    "%X",
    hl(opts.highlights.separator),
  })
end

function M.render(kind_name, empty_label, current_buf)
  local opts = config.get()
  local current = current_buf or vim.api.nvim_get_current_buf()
  local chunks = {}

  for _, buf in ipairs(buffers.by_kind(kind_name)) do
    table.insert(chunks, render_tab(buf, current))
  end

  if #chunks == 0 then
    return hl(opts.highlights.inactive) .. " " .. empty_label .. " " .. hl(opts.highlights.separator)
  end

  return table.concat(chunks, hl(opts.highlights.separator) .. " ") .. hl(opts.highlights.separator)
end

return M
