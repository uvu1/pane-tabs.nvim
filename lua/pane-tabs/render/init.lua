local M = {}

local config = require("pane-tabs.config")
local kind = require("pane-tabs.buffers.kind")
local utils = require("pane-tabs.utils")

local function render_win()
  local win = tonumber(vim.g.statusline_winid)

  if utils.is_valid_win(win) then
    return win
  end

  return vim.api.nvim_get_current_win()
end

function M.click(minwid)
  local buf = tonumber(minwid)

  if buf and utils.is_valid_buf(buf) then
    vim.api.nvim_set_current_buf(buf)
  end
end

function M.render()
  local opts = config.get()

  if not opts.enabled then
    return ""
  end

  local win = render_win()
  local buf = vim.api.nvim_win_get_buf(win)
  local current_kind = kind.current(buf)

  if current_kind == "explorer" then
    return ""
  end

  if current_kind == "ai" then
    return require("pane-tabs.render.ai").render(buf)
  end

  if current_kind == "editor" then
    return require("pane-tabs.render.editor").render(buf)
  end

  return ""
end

return M
