local M = {}

local function complete_provider()
  return require("pane-tabs.pane.ai").provider_names()
end

function M.setup()
  local ai = require("pane-tabs.pane.ai")
  local editor = require("pane-tabs.pane.editor")

  vim.api.nvim_create_user_command("PaneTabsPrevEditor", function()
    editor.prev()
  end, {
    desc = "Switch to previous editor buffer",
  })

  vim.api.nvim_create_user_command("PaneTabsNextEditor", function()
    editor.next()
  end, {
    desc = "Switch to next editor buffer",
  })

  vim.api.nvim_create_user_command("PaneTabsOpenAI", function(args)
    ai.open(args.args)
  end, {
    nargs = "?",
    complete = complete_provider,
    desc = "Open CodeCompanion AI provider",
  })

  vim.api.nvim_create_user_command("PaneTabsSwitchAI", function(args)
    if args.args == "" then
      ai.next_provider()
      return
    end

    ai.switch(args.args, {
      focus = true,
    })
  end, {
    nargs = "?",
    complete = complete_provider,
    desc = "Switch AI provider",
  })

  vim.api.nvim_create_user_command("PaneTabsNextAI", function()
    ai.next_provider()
  end, {
    desc = "Switch to next AI provider",
  })

  vim.api.nvim_create_user_command("PaneTabsToggleAI", function()
    ai.toggle()
  end, {
    desc = "Toggle AI pane",
  })

  vim.api.nvim_create_user_command("PaneTabsFocusAI", function()
    ai.focus()
  end, {
    desc = "Focus AI pane",
  })

  vim.api.nvim_create_user_command("PaneTabsCloseAI", function()
    ai.close()
  end, {
    desc = "Close AI pane",
  })

  vim.api.nvim_create_user_command("PaneTabsMoveToAI", function()
    ai.move_current_to_ai()
  end, {
    desc = "Move current buffer to AI pane",
  })
end

return M
