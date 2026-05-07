local M = {}

local tabs = require("pane-tabs.render.tabs")

function M.render(current_buf)
  -- AIPane: keep the pane title hidden; provider names live in the tabs.
  return tabs.render("ai", "No AI buffers", current_buf)
end

return M
