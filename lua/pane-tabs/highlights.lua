local M = {}

function M.setup()
  vim.cmd("highlight default PaneTabsTitle guifg=#353042 guibg=#ea7599 gui=bold")
  vim.cmd("highlight default PaneTabsActive guifg=#353042 guibg=#FFA7C4 gui=bold")
  vim.cmd("highlight default PaneTabsActiveEdge guifg=#FFA7C4 guibg=NONE")
  vim.cmd("highlight default PaneTabsInactive guifg=#fff5fb guibg=#857282")
  vim.cmd("highlight default PaneTabsInactiveEdge guifg=#857282 guibg=NONE")
  vim.cmd("highlight default PaneTabsSeparator guifg=#857282 guibg=NONE")
end

return M
