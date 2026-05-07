local M = {}

local config = require("pane-tabs.config")
local kind = require("pane-tabs.buffers.kind")

function M.label(buf)
  local opts = config.get()

  if not vim.api.nvim_buf_is_valid(buf) then
    return "[Invalid]"
  end

  if kind.is_ai(buf) then
    local ok, ai = pcall(require, "pane-tabs.pane.ai")

    if ok then
      return ai.provider_label(vim.b[buf].pane_tabs_ai_provider)
    end

    return opts.labels.ai
  end

  local name = vim.api.nvim_buf_get_name(buf)

  if name == "" then
    name = "[No Name]"
  else
    name = vim.fn.fnamemodify(name, ":t")
  end

  if vim.bo[buf].modified then
    name = name .. " " .. opts.icons.modified
  end

  return name
end

function M.by_kind(kind_name)
  if kind_name == "ai" then
    local ok, ai = pcall(require, "pane-tabs.pane.ai")

    if ok then
      return ai.buffers()
    end
  end

  local result = {}

  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    local ok = false

    if kind_name == "editor" then
      ok = kind.is_editor(buf)
    elseif kind_name == "explorer" then
      ok = kind.is_explorer(buf)
    end

    if ok then
      table.insert(result, buf)
    end
  end

  return result
end

function M.first_editor()
  local bufs = M.by_kind("editor")
  return bufs[1]
end

function M.create_empty_editor_buf()
  local buf = vim.api.nvim_create_buf(true, false)
  vim.api.nvim_buf_set_name(buf, "")

  return buf
end

function M.first_editor_or_empty()
  return M.first_editor() or M.create_empty_editor_buf()
end

return M
