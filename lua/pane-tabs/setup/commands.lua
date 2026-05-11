local M = {}

local function complete_provider()
  return require("pane-tabs.pane.ai").provider_names()
end

local function complete_session()
  local result = {}

  for _, session in ipairs(require("pane-tabs.pane.ai").list_sessions()) do
    table.insert(result, session.id)
  end

  return result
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

  vim.api.nvim_create_user_command("PaneTabsNewAI", function(args)
    ai.new_session(args.args)
  end, {
    nargs = "?",
    complete = complete_provider,
    desc = "Open a new AI pane session",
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

  vim.api.nvim_create_user_command("PaneTabsSaveAI", function(args)
    local session, err = ai.save_session(args.args)

    if not session then
      vim.notify(err or "Could not save AI session", vim.log.levels.ERROR)
    end
  end, {
    nargs = "?",
    complete = complete_provider,
    desc = "Save current AI pane session",
  })

  vim.api.nvim_create_user_command("PaneTabsLoadAI", function(args)
    if args.args == "" then
      ai.select_session()
      return
    end

    local chat, err = ai.load_session(args.args)

    if not chat then
      vim.notify(err or "Could not load AI session", vim.log.levels.ERROR)
    end
  end, {
    nargs = "?",
    complete = complete_session,
    desc = "Load an AI pane session",
  })

  vim.api.nvim_create_user_command("PaneTabsDeleteAI", function(args)
    local ok, err = ai.delete_session(args.args)

    if not ok then
      vim.notify(err or "Could not delete AI session", vim.log.levels.ERROR)
      return
    end

    vim.notify("Deleted AI session: " .. args.args, vim.log.levels.INFO)
  end, {
    nargs = 1,
    complete = complete_session,
    desc = "Delete an AI pane session",
  })
end

return M
