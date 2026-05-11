local M = {}

local function refresh()
  vim.cmd.redrawstatus()
end

function M.setup()
  vim.api.nvim_create_autocmd({
    "BufEnter",
    "BufWinEnter",
    "WinEnter",
    "FileType",
    "BufModifiedSet",
    "BufAdd",
    "BufDelete",
    "BufWipeout",
    "VimResized",
    "WinResized",
  }, {
    group = vim.api.nvim_create_augroup("PaneTabsRefresh", { clear = true }),
    callback = function()
      refresh()
    end,
  })

  vim.api.nvim_create_autocmd({ "FileType", "BufEnter" }, {
    group = vim.api.nvim_create_augroup("PaneTabsAIRoute", { clear = true }),
    callback = function(args)
      local config = require("pane-tabs.config")
      local utils = require("pane-tabs.utils")

      local opts = config.get()

      if not opts.ai.enabled then
        return
      end

      if not opts.ai.auto_route then
        return
      end

      local buf = args.buf

      vim.schedule(function()
        if not utils.is_valid_buf(buf) then
          return
        end

        if vim.b[buf].pane_tabs_placeholder then
          return
        end

        local kind = require("pane-tabs.buffers.kind")
        local ai = require("pane-tabs.pane.ai")

        if kind.is_ai(buf) then
          ai.move_buffer_to_ai(buf, {
            focus = opts.ai.focus_on_route,
            close_source = true,
          })
        end
      end)
    end,
  })

  vim.api.nvim_create_autocmd("WinClosed", {
    group = vim.api.nvim_create_augroup("PaneTabsWinClosed", { clear = true }),
    callback = function()
      local state = require("pane-tabs.state")
      local utils = require("pane-tabs.utils")

      if state.ai_win and not utils.is_valid_win(state.ai_win) then
        require("pane-tabs.pane.ai.sessions").save_for_event("close", {
          notify = false,
        })

        state.ai_win = nil
      end

      refresh()
    end,
  })
end

return M
