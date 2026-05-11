local M = {}

M.defaults = {
  enabled = true,

  icons = {
    editor = "󰈙",
    ai = "󰚩",
    modified = "●",
  },

  labels = {
    editor = "Editor",
    ai = "AI",
  },

  filetypes = {
    explorer = {
      "snacks_layout_box",
      "snacks_picker_input",
      "snacks_picker_list",
      "snacks_picker_preview",
    },
    ai = {
      "codecompanion",
      "pane-tabs-ai",
    },
  },

  ai = {
    enabled = true,
    width = 0.38,

    default_provider = nil,
    provider_order = {},
    providers = {},

    auto_route = true,
    focus_on_open = true,
    focus_on_route = false,
    open_on_setup = false,

    sessions = {
      enabled = true,
      auto_save = false,
      save_on_close = true,
      save_on_exit = true,
      debounce_ms = 1000,
      directory = nil,
      max_entries = 100,
    },
  },

  highlights = {
    title = "PaneTabsTitle",
    active = "PaneTabsActive",
    active_edge = "PaneTabsActiveEdge",
    inactive = "PaneTabsInactive",
    inactive_edge = "PaneTabsInactiveEdge",
    separator = "PaneTabsSeparator",
  },
}

function M.setup(options)
  M.options = vim.tbl_deep_extend("force", vim.deepcopy(M.defaults), options or {})
end

function M.get()
  if not M.options then
    M.setup({})
  end
  return M.options
end

return M
