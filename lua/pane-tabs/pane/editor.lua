local M = {}

local buffers = require("pane-tabs.buffers.list")
local kind = require("pane-tabs.buffers.kind")
local utils = require("pane-tabs.utils")

local function editor_win()
  local current_win = vim.api.nvim_get_current_win()

  if utils.is_valid_win(current_win) and kind.is_editor(vim.api.nvim_win_get_buf(current_win)) then
    return current_win
  end

  for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
    if utils.is_valid_win(win) and kind.is_editor(vim.api.nvim_win_get_buf(win)) then
      return win
    end
  end

  return nil
end

local function switch(delta)
  local bufs = buffers.by_kind("editor")

  if #bufs == 0 then
    return
  end

  local win = editor_win()
  local current = win and vim.api.nvim_win_get_buf(win) or vim.api.nvim_get_current_buf()
  local current_index = nil

  for index, buf in ipairs(bufs) do
    if buf == current then
      current_index = index
      break
    end
  end

  local next_index = current_index and ((current_index - 1 + delta) % #bufs) + 1
    or (delta > 0 and 1 or #bufs)
  local next_buf = bufs[next_index]

  if not utils.is_valid_buf(next_buf) then
    return
  end

  if utils.is_valid_win(win) then
    vim.api.nvim_set_current_win(win)
  end

  vim.api.nvim_set_current_buf(next_buf)
end

function M.prev()
  switch(-1)
end

function M.next()
  switch(1)
end

return M
