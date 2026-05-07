local M = {}

-- check if a table contains a specified value
-- @param tbl table|nil the table to search
-- @param value any the value to search for
-- @return boolean true if the value is found, false otherwise
function M.contains(tbl, value)
  for _, v in ipairs(tbl or {}) do
    if v == value then
      return true
    end
  end
  return false
end

M.contain = M.contains

-- check if a buffer is valid
-- @param buf number|nil the buffer to check
-- @return boolean true if the buffer is valid, false otherwise
function M.is_valid_buf(buf)
  return buf and vim.api.nvim_buf_is_valid(buf)
end

-- check if a window is valid
-- @param win number|nil the window to check
-- @return boolean true if the window is valid, false otherwise
function M.is_valid_win(win)
  return win and vim.api.nvim_win_is_valid(win)
end

-- find the window showing a specified buffer in current tabpage
-- @param buf number|nil the buffer to search
-- @return number|nil the window showing the buffer, or nil if not found
function M.find_win_showing_buf(buf)
  if not M.is_valid_buf(buf) then
    return nil
  end

  for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
    if vim.api.nvim_win_is_valid(win) and vim.api.nvim_win_get_buf(win) == buf then
      return win
    end
  end
  return nil
end

function M.is_empty_unnamed_buf(buf)
  if not M.is_valid_buf(buf) then
    return false
  end

  if not vim.api.nvim_buf_is_loaded(buf) then
    return false
  end

  if vim.api.nvim_buf_get_name(buf) ~= "" then
    return false
  end

  if vim.bo[buf].buftype ~= "" then
    return false
  end

  if vim.bo[buf].modified then
    return false
  end

  if vim.api.nvim_buf_line_count(buf) > 1 then
    return false
  end

  local line = vim.api.nvim_buf_get_lines(buf, 0, 1, false)[1]

  return line == nil or line == ""
end

return M
