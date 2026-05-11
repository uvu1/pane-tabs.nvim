local M = {}

local config = require("pane-tabs.config")
local state = require("pane-tabs.state")
local kind = require("pane-tabs.buffers.kind")
local buffers = require("pane-tabs.buffers.list")
local utils = require("pane-tabs.utils")

local function resolve_width(width)
  if type(width) == "number" and width > 0 and width < 1 then
    return math.max(1, math.floor(vim.o.columns * width))
  end

  return math.max(1, math.floor(tonumber(width) or 1))
end

local function set_win_option(win, name, value)
  if not utils.is_valid_win(win) then
    return
  end

  pcall(vim.api.nvim_set_option_value, name, value, {
    win = win,
  })
end

local function setup_ai_win(win)
  local opts = config.get()

  if not utils.is_valid_win(win) then
    return
  end

  set_win_option(win, "winfixwidth", true)
  set_win_option(win, "number", false)
  set_win_option(win, "relativenumber", false)
  set_win_option(win, "signcolumn", "no")
  set_win_option(win, "foldcolumn", "0")
  set_win_option(win, "wrap", true)
  set_win_option(win, "linebreak", true)
  set_win_option(win, "breakindent", true)

  pcall(vim.api.nvim_win_set_width, win, resolve_width(opts.ai.width))
end

local function focus_fallback(exclude_win)
  for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
    if win ~= exclude_win and utils.is_valid_win(win) then
      vim.api.nvim_set_current_win(win)
      return true
    end
  end

  return false
end

local function provider_exists(name)
  local opts = config.get()
  return name and opts.ai.providers[name] ~= nil
end

local function ensure_pane_table(name)
  state.ai_panes = state.ai_panes or {}
  state.ai_panes[name] = state.ai_panes[name] or {}
  return state.ai_panes[name]
end

function M.provider_names()
  local opts = config.get()
  local providers = opts.ai.providers or {}
  local names = {}
  local seen = {}

  for _, name in ipairs(opts.ai.provider_order or {}) do
    if providers[name] and not seen[name] then
      table.insert(names, name)
      seen[name] = true
    end
  end

  local extra = {}
  for name, _ in pairs(providers) do
    if not seen[name] then
      table.insert(extra, name)
    end
  end

  table.sort(extra)

  for _, name in ipairs(extra) do
    table.insert(names, name)
  end

  return names
end

function M.provider_label(name)
  local opts = config.get()
  local provider = name and opts.ai.providers[name]

  return provider and (provider.label or provider.name) or name or opts.labels.ai
end

function M.provider_icon(name)
  local opts = config.get()
  local provider = name and opts.ai.providers[name]

  return provider and provider.icon or opts.icons.ai
end

local function default_provider_name()
  local opts = config.get()

  if provider_exists(opts.ai.default_provider) then
    return opts.ai.default_provider
  end

  return M.provider_names()[1]
end

local function placeholder_name(provider_name)
  return "pane-tabs://ai/" .. provider_name
end

local function find_buf_by_name(name)
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if utils.is_valid_buf(buf) and vim.api.nvim_buf_get_name(buf) == name then
      return buf
    end
  end

  return nil
end

local function create_placeholder_buf(provider_name)
  local name = placeholder_name(provider_name)
  local existing = find_buf_by_name(name)

  if existing then
    vim.b[existing].pane_tabs_placeholder = true
    vim.b[existing].pane_tabs_ai_provider = provider_name
    return existing
  end

  local buf = vim.api.nvim_create_buf(false, true)
  local label = M.provider_label(provider_name)

  local ok = pcall(vim.api.nvim_buf_set_name, buf, name)

  if not ok then
    existing = find_buf_by_name(name)

    if existing then
      pcall(vim.api.nvim_buf_delete, buf, {
        force = true,
      })
      vim.b[existing].pane_tabs_placeholder = true
      vim.b[existing].pane_tabs_ai_provider = provider_name
      return existing
    end
  end

  vim.bo[buf].buftype = "nofile"
  vim.bo[buf].bufhidden = "hide"
  vim.bo[buf].swapfile = false
  vim.bo[buf].filetype = "pane-tabs-ai"

  vim.b[buf].pane_tabs_placeholder = true
  vim.b[buf].pane_tabs_ai_provider = provider_name

  vim.api.nvim_buf_set_lines(buf, 0, -1, false, {
    label,
    "",
    "Run :PaneTabsOpenAI " .. provider_name,
  })

  return buf
end

local function pane_for_provider(provider_name)
  if not provider_exists(provider_name) then
    return nil
  end

  local pane = ensure_pane_table(provider_name)

  if not utils.is_valid_buf(pane.placeholder_buf) then
    pane.placeholder_buf = create_placeholder_buf(provider_name)
  end

  if not utils.is_valid_buf(pane.buf) then
    pane.buf = pane.placeholder_buf
  end

  return pane
end

local function provider_for_buf(buf)
  if not utils.is_valid_buf(buf) then
    return nil
  end

  local provider_name = vim.b[buf].pane_tabs_ai_provider

  if provider_exists(provider_name) then
    return provider_name
  end

  for name, pane in pairs(state.ai_panes or {}) do
    if pane.buf == buf or pane.placeholder_buf == buf then
      return name
    end
  end

  return nil
end

local function register_provider_buf(provider_name, buf)
  if not provider_exists(provider_name) or not utils.is_valid_buf(buf) then
    return
  end

  local pane = pane_for_provider(provider_name)

  if not pane then
    return
  end

  pane.buf = buf
  vim.b[buf].pane_tabs_ai_provider = provider_name
  vim.b[buf].pane_tabs_placeholder = nil
end

function M.setup()
  local opts = config.get()

  if not opts.ai.enabled then
    return
  end

  state.ai_provider = default_provider_name()
  state.ai_panes = state.ai_panes or {}

  for _, name in ipairs(M.provider_names()) do
    pane_for_provider(name)
  end

  require("pane-tabs.pane.ai.sessions").setup()
end

function M.get_provider_name()
  if provider_exists(state.ai_provider) then
    return state.ai_provider
  end

  state.ai_provider = default_provider_name()
  return state.ai_provider
end

function M.get_provider(name)
  local opts = config.get()
  local provider_name = name or M.get_provider_name()

  return opts.ai.providers[provider_name], provider_name
end

function M.pane_buf(provider_name)
  local pane = pane_for_provider(provider_name or M.get_provider_name())

  return pane and pane.buf or nil
end

function M.buffers()
  local result = {}

  for _, name in ipairs(M.provider_names()) do
    local buf = M.pane_buf(name)

    if utils.is_valid_buf(buf) then
      table.insert(result, buf)
    end
  end

  return result
end

function M.ensure(provider_name)
  local opts = config.get()

  if not opts.ai.enabled then
    return nil
  end

  provider_name = provider_name or M.get_provider_name()

  local buf = M.pane_buf(provider_name)

  if utils.is_valid_win(state.ai_win) then
    if utils.is_valid_buf(buf) then
      vim.api.nvim_win_set_buf(state.ai_win, buf)
    end

    setup_ai_win(state.ai_win)
    return state.ai_win
  end

  local current_win = vim.api.nvim_get_current_win()

  vim.cmd(("botright %dvnew"):format(resolve_width(opts.ai.width)))

  local ai_win = vim.api.nvim_get_current_win()

  if utils.is_valid_buf(buf) then
    vim.api.nvim_win_set_buf(ai_win, buf)
  end

  state.ai_win = ai_win
  setup_ai_win(ai_win)

  if utils.is_valid_win(current_win) then
    vim.api.nvim_set_current_win(current_win)
  end

  return ai_win
end

function M.set_provider(name)
  if not provider_exists(name) then
    vim.notify("Unknown AI provider: " .. tostring(name), vim.log.levels.WARN)
    return false
  end

  state.ai_provider = name
  pane_for_provider(name)
  vim.cmd.redrawstatus()

  return true
end

function M.switch(provider_name, switch_opts)
  switch_opts = switch_opts or {}
  provider_name = provider_name or M.get_provider_name()

  if not M.set_provider(provider_name) then
    return
  end

  local previous_win = vim.api.nvim_get_current_win()
  local win = M.ensure(provider_name)

  if not utils.is_valid_win(win) then
    return
  end

  local buf = M.pane_buf(provider_name)

  if utils.is_valid_buf(buf) then
    vim.api.nvim_win_set_buf(win, buf)
  end

  if switch_opts.focus == true then
    vim.api.nvim_set_current_win(win)
  elseif utils.is_valid_win(switch_opts.restore_win) then
    vim.api.nvim_set_current_win(switch_opts.restore_win)
  elseif utils.is_valid_win(previous_win) then
    vim.api.nvim_set_current_win(previous_win)
  end
end

function M.focus()
  M.switch(M.get_provider_name(), {
    focus = true,
  })
end

function M.close()
  require("pane-tabs.pane.ai.sessions").save_for_event("close", {
    notify = false,
  })

  if utils.is_valid_win(state.ai_win) then
    vim.api.nvim_win_close(state.ai_win, true)
  end

  state.ai_win = nil
end

function M.toggle()
  if utils.is_valid_win(state.ai_win) then
    M.close()
  else
    M.focus()
  end
end

function M.open(provider_name)
  local opts = config.get()
  local previous_win = vim.api.nvim_get_current_win()

  provider_name = provider_name ~= "" and provider_name or nil
  provider_name = provider_name or M.get_provider_name()

  if not M.set_provider(provider_name) then
    return
  end

  local pane = pane_for_provider(provider_name)

  if not pane then
    return
  end

  if utils.is_valid_buf(pane.buf) and not vim.b[pane.buf].pane_tabs_placeholder then
    M.switch(provider_name, {
      focus = opts.ai.focus_on_open,
      restore_win = previous_win,
    })
    return
  end

  local win = M.ensure(provider_name)

  if not utils.is_valid_win(win) then
    return
  end

  vim.api.nvim_set_current_win(win)

  local provider, resolved_name = M.get_provider(provider_name)

  if not provider then
    vim.notify("No AI provider configured", vim.log.levels.WARN)
    return
  end

  local command = provider.command or "CodeCompanionChat"
  local adapter = provider.adapter

  if not adapter or adapter == "" then
    vim.notify("No CodeCompanion adapter configured for provider: " .. resolved_name, vim.log.levels.WARN)
    return
  end

  local ok, err = pcall(vim.cmd, command .. " adapter=" .. adapter)

  if not ok then
    vim.notify(err, vim.log.levels.ERROR)

    if utils.is_valid_win(previous_win) then
      vim.api.nvim_set_current_win(previous_win)
    end

    return
  end

  local buf = vim.api.nvim_get_current_buf()

  if utils.is_valid_buf(buf) then
    register_provider_buf(resolved_name, buf)
    M.move_buffer_to_ai(buf, {
      provider = resolved_name,
      focus = opts.ai.focus_on_open,
      close_source = true,
      restore_win = previous_win,
    })
  end

  if not opts.ai.focus_on_open and utils.is_valid_win(previous_win) then
    vim.api.nvim_set_current_win(previous_win)
  end
end

function M.new_session(provider_name)
  provider_name = provider_name ~= "" and provider_name or nil
  provider_name = provider_name or M.get_provider_name()

  if not provider_exists(provider_name) then
    vim.notify("Unknown AI provider: " .. tostring(provider_name), vim.log.levels.WARN)
    return
  end

  local pane = pane_for_provider(provider_name)

  if pane and utils.is_valid_buf(pane.buf) and not vim.b[pane.buf].pane_tabs_placeholder then
    local _, err = M.save_session(provider_name, {
      notify = false,
    })

    if err then
      vim.notify(err, vim.log.levels.WARN)
    end
  end

  if pane then
    pane.buf = pane.placeholder_buf
  end

  M.open(provider_name)
end

function M.move_buffer_to_ai(buf, move_opts)
  move_opts = move_opts or {}

  local opts = config.get()

  if not opts.ai.enabled then
    return
  end

  if not utils.is_valid_buf(buf) then
    return
  end

  if vim.b[buf].pane_tabs_placeholder then
    return
  end

  if not kind.is_ai(buf) then
    return
  end

  local provider_name = move_opts.provider or provider_for_buf(buf) or M.get_provider_name()
  local current_win = vim.api.nvim_get_current_win()
  local source_win = utils.find_win_showing_buf(buf)
  local ai_win = M.ensure(provider_name)

  if not utils.is_valid_win(ai_win) then
    return
  end

  if provider_exists(provider_name) then
    state.ai_provider = provider_name
    register_provider_buf(provider_name, buf)
  end

  vim.api.nvim_win_set_buf(ai_win, buf)
  state.ai_win = ai_win
  setup_ai_win(ai_win)

  if source_win and source_win ~= ai_win and utils.is_valid_win(source_win) then
    if move_opts.close_source then
      pcall(vim.api.nvim_win_close, source_win, true)
    else
      local fallback = buffers.first_editor_or_empty()
      vim.api.nvim_win_set_buf(source_win, fallback)
    end
  end

  if move_opts.focus == true then
    vim.api.nvim_set_current_win(ai_win)
  elseif utils.is_valid_win(move_opts.restore_win) then
    vim.api.nvim_set_current_win(move_opts.restore_win)
  elseif utils.is_valid_win(current_win) then
    vim.api.nvim_set_current_win(current_win)
  else
    focus_fallback(ai_win)
  end
end

function M.move_current_to_ai()
  local opts = config.get()
  local buf = vim.api.nvim_get_current_buf()

  M.move_buffer_to_ai(buf, {
    provider = provider_for_buf(buf) or M.get_provider_name(),
    focus = opts.ai.focus_on_route,
  })
end

function M.next_provider()
  local names = M.provider_names()
  local current = M.get_provider_name()

  if #names == 0 then
    return
  end

  local next_index = 1

  for i, name in ipairs(names) do
    if name == current then
      next_index = i + 1
      break
    end
  end

  if next_index > #names then
    next_index = 1
  end

  M.switch(names[next_index], {
    focus = true,
  })
end

function M.save_session(provider_name, opts)
  return require("pane-tabs.pane.ai.sessions").save(provider_name, opts)
end

function M.load_session(session, opts)
  return require("pane-tabs.pane.ai.sessions").load(session, opts)
end

function M.select_session(opts)
  return require("pane-tabs.pane.ai.sessions").select(opts)
end

function M.delete_session(session)
  return require("pane-tabs.pane.ai.sessions").delete(session)
end

function M.list_sessions(opts)
  return require("pane-tabs.pane.ai.sessions").list(opts)
end

return M
