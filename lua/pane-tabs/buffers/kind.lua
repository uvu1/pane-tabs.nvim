local M = {}

local config = require("pane-tabs.config")
local utils = require("pane-tabs.utils")

function M.is_explorer(buf)
  if not utils.is_valid_buf(buf) then
    return false
  end

  local opts = config.get()
  local ft = vim.bo[buf].filetype

  return utils.contains(opts.filetypes.explorer, ft)
end

function M.is_ai(buf)
  if not utils.is_valid_buf(buf) then
    return false
  end

  if M.is_explorer(buf) then
    return false
  end

  local opts = config.get()
  local ft = vim.bo[buf].filetype
  local name = vim.api.nvim_buf_get_name(buf):lower()

  if vim.b[buf].pane_tabs_ai_provider then
    return true
  end

  if utils.contains(opts.filetypes.ai, ft) then
    return true
  end

  if vim.bo[buf].buftype ~= "" then
    if name:match("codecompanion") then
      return true
    end

    if name:match("copilot") then
      return true
    end

    if name:match("codex") then
      return true
    end

    if name:match("sidekick") then
      return true
    end
  end

  return false
end

function M.is_editor(buf)
  if not utils.is_valid_buf(buf) then
    return false
  end

  if not vim.api.nvim_buf_is_loaded(buf) then
    return false
  end

  if not vim.bo[buf].buflisted then
    return false
  end

  if M.is_explorer(buf) or M.is_ai(buf) then
    return false
  end

  if utils.is_empty_unnamed_buf(buf) then
    return false
  end

  return vim.bo[buf].buftype == ""
end

function M.current(buf)
  if M.is_explorer(buf) then
    return "explorer"
  end

  if M.is_ai(buf) then
    return "ai"
  end

  if M.is_editor(buf) then
    return "editor"
  end

  return "other"
end

return M
