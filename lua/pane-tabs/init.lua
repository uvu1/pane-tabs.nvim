local M = {}

function M.setup(opts)
  local config = require("pane-tabs.config")
  local highlights = require("pane-tabs.highlights")
  local commands = require("pane-tabs.setup.commands")
  local autocmds = require("pane-tabs.setup.autocmds")
  local ai = require("pane-tabs.pane.ai")

  config.setup(opts)
  ai.setup()
  highlights.setup()
  commands.setup()
  autocmds.setup()

  vim.opt.showtabline = 0
  vim.opt.winbar = "%{%v:lua.require'pane-tabs.render'.render()%}"

  if config.get().ai.open_on_setup then
    vim.schedule(function()
      require("pane-tabs.pane.ai").ensure()
    end)
  end
end

return M
