local M = {}

local tabs = require("pane-tabs.render.tabs")

function M.render(current_buf)
  -- EditorPane: keep the pane title hidden; render only editor buffer tabs.
  return tabs.render("editor", "No buffers", current_buf)
end

return M
