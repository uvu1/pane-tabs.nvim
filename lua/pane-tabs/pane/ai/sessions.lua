local M = {}

local config = require("pane-tabs.config")
local state = require("pane-tabs.state")
local utils = require("pane-tabs.utils")

local schema_version = 1
local empty_session_err = "AI session is empty"
local uv = vim.uv or vim.loop

local function normalize_path(path)
  if vim.fs and vim.fs.normalize then
    return vim.fs.normalize(path)
  end

  return vim.fn.fnamemodify(path, ":p"):gsub("/$", "")
end

local function sessions_opts()
  local opts = config.get()
  return opts.ai and opts.ai.sessions or {}
end

local function session_dir()
  local opts = sessions_opts()

  return normalize_path(opts.directory or (vim.fn.stdpath("state") .. "/pane-tabs/ai-sessions"))
end

local function ensure_dir()
  local dir = session_dir()
  vim.fn.mkdir(dir, "p")
  return dir
end

local function now()
  return os.date("!%Y-%m-%dT%H:%M:%SZ")
end

local function session_id()
  local seed = ("%s:%s:%s"):format(os.time(), uv.hrtime(), math.random())
  return vim.fn.sha256(seed):sub(1, 16)
end

local function session_path(id)
  return ensure_dir() .. "/" .. id .. ".json"
end

local function is_path(value)
  return type(value) == "string" and (value:find("/", 1, true) or value:find("%.json$"))
end

local function resolve_session_path(session)
  if type(session) == "table" then
    return session.path or (session.id and session_path(session.id)) or nil
  end

  if type(session) ~= "string" or session == "" then
    return nil
  end

  if is_path(session) then
    return normalize_path(vim.fn.expand(session))
  end

  return session_path(session)
end

local function read_json(path)
  local ok, lines = pcall(vim.fn.readfile, path)

  if not ok then
    return nil, "Could not read session: " .. path
  end

  local ok_decode, data = pcall(vim.json.decode, table.concat(lines, "\n"))

  if not ok_decode or type(data) ~= "table" then
    return nil, "Invalid session JSON: " .. path
  end

  data.path = path
  return data
end

local function write_json(path, data)
  local ok_encode, encoded = pcall(vim.json.encode, data)

  if not ok_encode then
    return false, "Could not encode AI session"
  end

  local tmp = path .. ".tmp"
  local ok_write, result = pcall(vim.fn.writefile, { encoded }, tmp)

  if not ok_write or result ~= 0 then
    return false, ok_write and "Could not write AI session" or result
  end

  local ok_rename, renamed, rename_err = pcall(uv.fs_rename, tmp, path)

  if not ok_rename or not renamed then
    pcall(vim.fn.delete, tmp)
    return false, ok_rename and rename_err or renamed
  end

  return true
end

local function provider_exists(name)
  local opts = config.get()
  return name and opts.ai.providers[name] ~= nil
end

local function provider_for_buf(buf)
  if not utils.is_valid_buf(buf) then
    return nil
  end

  local name = vim.b[buf].pane_tabs_ai_provider

  if provider_exists(name) then
    return name
  end

  for provider_name, pane in pairs(state.ai_panes or {}) do
    if pane.buf == buf or pane.placeholder_buf == buf then
      return provider_name
    end
  end

  return nil
end

local function chat_for_buf(buf)
  local ok, codecompanion = pcall(require, "codecompanion")

  if not ok or type(codecompanion.buf_get_chat) ~= "function" then
    return nil
  end

  local ok_chat, chat = pcall(codecompanion.buf_get_chat, buf)

  return ok_chat and chat or nil
end

local function codecompanion_user_role()
  local ok, codecompanion_config = pcall(require, "codecompanion.config")

  if ok and codecompanion_config.constants and codecompanion_config.constants.USER_ROLE then
    return codecompanion_config.constants.USER_ROLE
  end

  return "user"
end

local function messages_with_input_prompt(messages)
  messages = vim.deepcopy(messages or {})

  table.insert(messages, {
    role = codecompanion_user_role(),
    content = "",
  })

  return messages
end

local function current_ai_buf(provider_name)
  if provider_name and provider_name ~= "" then
    local pane = (state.ai_panes or {})[provider_name]

    if pane and utils.is_valid_buf(pane.buf) and not vim.b[pane.buf].pane_tabs_placeholder then
      return pane.buf
    end
  end

  local current = vim.api.nvim_get_current_buf()

  if utils.is_valid_buf(current) and not vim.b[current].pane_tabs_placeholder and provider_for_buf(current) then
    return current
  end

  local active_provider = provider_name or state.ai_provider
  local pane = active_provider and (state.ai_panes or {})[active_provider]

  if pane and utils.is_valid_buf(pane.buf) and not vim.b[pane.buf].pane_tabs_placeholder then
    return pane.buf
  end

  return nil
end

local function ai_session_buffers()
  local bufs = {}
  local seen = {}

  local function add(buf)
    if not utils.is_valid_buf(buf) or seen[buf] or vim.b[buf].pane_tabs_placeholder then
      return
    end

    if not provider_for_buf(buf) then
      return
    end

    seen[buf] = true
    table.insert(bufs, buf)
  end

  for _, pane in pairs(state.ai_panes or {}) do
    add(pane.buf)
  end

  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    add(buf)
  end

  return bufs
end

local function auto_save_enabled(event)
  local opts = sessions_opts()

  if not opts.enabled then
    return false
  end

  if event == "change" then
    return opts.auto_save == true
  end

  if event == "close" then
    return opts.save_on_close ~= false
  end

  if event == "exit" then
    return opts.save_on_exit ~= false
  end

  return true
end

local function cancel_save_timer(buf)
  state.ai_session_timers = state.ai_session_timers or {}

  local timer = state.ai_session_timers[buf]

  if not timer then
    return
  end

  state.ai_session_timers[buf] = nil
  timer:stop()
  timer:close()
end

local function normalize_title(value)
  value = vim.trim(value or "")

  if value ~= "" then
    return value
  end

  return "AI Session"
end

local function compact_title(value)
  value = vim.trim((value or ""):gsub("%s+", " "))

  if value == "" then
    return nil
  end

  local max_chars = 80

  if vim.fn.strchars(value) > max_chars then
    return vim.fn.strcharpart(value, 0, max_chars) .. "..."
  end

  return value
end

local function content_text(content)
  if type(content) == "string" then
    return content
  end

  if type(content) ~= "table" then
    return ""
  end

  local chunks = {}

  local function add(value)
    if type(value) == "string" then
      table.insert(chunks, value)
    elseif type(value) == "table" then
      add(value.text)
      add(value.content)
      add(value.message)
    end
  end

  if content.text or content.content or content.message then
    add(content)
  else
    for _, item in ipairs(content) do
      add(item)
    end
  end

  return table.concat(chunks, " ")
end

local function prompt_title(messages)
  local user_role = codecompanion_user_role()

  for index = #(messages or {}), 1, -1 do
    local message = messages[index]

    if type(message) == "table" and (message.role == user_role or message.role == "user") then
      local title = compact_title(content_text(message.content))

      if title then
        return title
      end
    end
  end

  return nil
end

local function has_user_prompt(messages)
  return prompt_title(messages) ~= nil
end

local function session_title(chat, provider_name)
  local title = chat and prompt_title(chat.messages)

  if title then
    return title
  end

  if chat and chat.title and chat.title ~= "" then
    return chat.title
  end

  local provider = provider_name and config.get().ai.providers[provider_name]

  return normalize_title(provider and (provider.name or provider.label) or provider_name)
end

local function display_title(session)
  local fallback = session and (session.title or session.id)

  return prompt_title(session and session.messages) or normalize_title(fallback)
end

local function session_record(buf, opts)
  opts = opts or {}

  local chat = chat_for_buf(buf)

  if not chat then
    return nil, "AI session save currently supports CodeCompanion chat buffers"
  end

  local provider_name = opts.provider or provider_for_buf(buf) or state.ai_provider
  local provider = provider_name and config.get().ai.providers[provider_name] or nil
  local id = opts.id or vim.b[buf].pane_tabs_ai_session_id or session_id()
  local path = session_path(id)
  local previous = vim.fn.filereadable(path) == 1 and read_json(path) or nil
  local created_at = previous and previous.created_at or now()

  return {
    version = schema_version,
    id = id,
    title = normalize_title(opts.title or session_title(chat, provider_name)),
    provider = provider_name,
    adapter = opts.adapter or (provider and provider.adapter) or nil,
    command = provider and provider.command or "CodeCompanionChat",
    source = "codecompanion",
    cwd = uv.cwd(),
    created_at = created_at,
    updated_at = now(),
    chat_id = chat.id,
    messages = vim.deepcopy(chat.messages or {}),
    settings = vim.deepcopy(chat.settings or {}),
    path = path,
  }
end

local function prune()
  local max_entries = tonumber(sessions_opts().max_entries)

  if not max_entries or max_entries <= 0 then
    return
  end

  local sessions = M.list()

  for index = max_entries + 1, #sessions do
    pcall(vim.fn.delete, sessions[index].path)
  end
end

function M.list()
  local dir = session_dir()

  if vim.fn.isdirectory(dir) ~= 1 then
    return {}
  end

  local files = {}

  if vim.fs.dir then
    for name, type_ in vim.fs.dir(dir) do
      if type_ == "file" and name:match("%.json$") then
        table.insert(files, dir .. "/" .. name)
      end
    end
  else
    files = vim.fn.globpath(dir, "*.json", false, true)
  end

  local sessions = {}

  for _, path in ipairs(files) do
    local data = read_json(path)

    if data then
      table.insert(sessions, data)
    end
  end

  table.sort(sessions, function(a, b)
    return (a.updated_at or "") > (b.updated_at or "")
  end)

  return sessions
end

function M.save_buffer(buf, opts)
  opts = opts or {}

  if not utils.is_valid_buf(buf) then
    return nil, "Invalid AI buffer"
  end

  local data, err = session_record(buf, opts)

  if not data then
    return nil, err
  end

  if opts.skip_empty and not has_user_prompt(data.messages) then
    return nil, empty_session_err
  end

  local ok, write_err = write_json(data.path, data)

  if not ok then
    return nil, write_err
  end

  vim.b[buf].pane_tabs_ai_session_id = data.id
  vim.b[buf].pane_tabs_ai_session_path = data.path

  prune()

  if opts.notify ~= false then
    vim.notify("Saved AI session: " .. data.title, vim.log.levels.INFO)
  end

  return data
end

function M.save(provider_name, opts)
  opts = vim.tbl_extend("force", opts or {}, {
    provider = provider_name ~= "" and provider_name or nil,
  })

  local buf = current_ai_buf(opts.provider)

  if not buf then
    return nil, "No AI buffer to save"
  end

  return M.save_buffer(buf, opts)
end

function M.save_all(opts)
  opts = vim.tbl_extend("force", {
    notify = false,
  }, opts or {})

  local saved = {}
  local first_err

  for _, buf in ipairs(ai_session_buffers()) do
    cancel_save_timer(buf)

    local data, err = M.save_buffer(
      buf,
      vim.tbl_extend("force", opts, {
        provider = provider_for_buf(buf) or opts.provider,
      })
    )

    if data then
      table.insert(saved, data)
    elseif err ~= empty_session_err and not first_err then
      first_err = err
    end
  end

  if #saved == 0 then
    return nil, first_err or "No AI buffers to save"
  end

  return saved
end

function M.save_for_event(event, opts)
  if not auto_save_enabled(event) then
    return {}
  end

  opts = vim.tbl_extend("force", opts or {}, {
    skip_empty = true,
  })

  return M.save_all(opts)
end

function M.delete(session)
  local path = resolve_session_path(session)

  if not path then
    return false, "No AI session specified"
  end

  if vim.fn.filereadable(path) ~= 1 then
    return false, "AI session does not exist: " .. path
  end

  vim.fn.delete(path)

  return true
end

function M.load(session, opts)
  opts = opts or {}

  local path = resolve_session_path(session)

  if not path then
    return nil, "No AI session specified"
  end

  local data, err = read_json(path)

  if not data then
    return nil, err
  end

  if data.source ~= "codecompanion" then
    return nil, "Unsupported AI session source: " .. tostring(data.source)
  end

  local ok, codecompanion = pcall(require, "codecompanion")

  if not ok or type(codecompanion.chat) ~= "function" then
    return nil, "CodeCompanion is required to load this AI session"
  end

  local provider_name = opts.provider or data.provider
  local provider = provider_name and config.get().ai.providers[provider_name] or nil
  local adapter = opts.adapter or data.adapter or (provider and provider.adapter)
  local previous_win = vim.api.nvim_get_current_win()
  local chat = codecompanion.chat({
    auto_submit = false,
    messages = messages_with_input_prompt(data.messages),
    params = adapter and { adapter = adapter } or nil,
  })

  if not chat or not utils.is_valid_buf(chat.bufnr) then
    return nil, "Could not create CodeCompanion chat from AI session"
  end

  local buf = chat.bufnr

  if data.settings and type(chat.apply_settings) == "function" then
    pcall(function()
      chat:apply_settings(data.settings)
    end)
  end

  local title = display_title(data)

  if title and type(chat.set_title) == "function" then
    pcall(function()
      chat:set_title(title)
    end)
  end

  vim.b[buf].pane_tabs_ai_session_id = data.id
  vim.b[buf].pane_tabs_ai_session_path = data.path

  if provider_name then
    vim.b[buf].pane_tabs_ai_provider = provider_name
  end

  require("pane-tabs.pane.ai").move_buffer_to_ai(buf, {
    provider = provider_name,
    focus = opts.focus ~= false,
    close_source = true,
    restore_win = previous_win,
  })

  if opts.notify ~= false then
    vim.notify("Loaded AI session: " .. title, vim.log.levels.INFO)
  end

  return chat, data
end

function M.select(opts)
  opts = opts or {}

  local sessions = M.list()

  if #sessions == 0 then
    vim.notify("No AI sessions found", vim.log.levels.INFO)
    return
  end

  vim.ui.select(sessions, {
    prompt = opts.prompt or "AI Sessions",
    format_item = function(item)
      local provider = item.provider and (" [" .. item.provider .. "]") or ""
      local updated = item.updated_at and (" " .. item.updated_at) or ""
      return display_title(item) .. provider .. updated
    end,
  }, function(item)
    if item then
      M.load(item, opts)
    end
  end)
end

function M.schedule_save(buf)
  if not auto_save_enabled("change") or not utils.is_valid_buf(buf) then
    return
  end

  state.ai_session_timers = state.ai_session_timers or {}

  local existing = state.ai_session_timers[buf]

  if existing then
    existing:stop()
    existing:close()
  end

  local timer = uv.new_timer()
  state.ai_session_timers[buf] = timer

  timer:start(
    tonumber(sessions_opts().debounce_ms) or 1000,
    0,
    vim.schedule_wrap(function()
      state.ai_session_timers[buf] = nil
      timer:stop()
      timer:close()

      M.save_buffer(buf, {
        notify = false,
        skip_empty = true,
      })
    end)
  )
end

function M.setup()
  local opts = sessions_opts()

  if not opts.enabled then
    return
  end

  local group = vim.api.nvim_create_augroup("PaneTabsAISessions", { clear = true })

  if opts.auto_save or opts.save_on_close ~= false then
    vim.api.nvim_create_autocmd("User", {
      group = group,
      pattern = "CodeCompanionChatCreated",
      callback = function(args)
        local buf = args.data and args.data.bufnr

        if not utils.is_valid_buf(buf) or state.ai_session_callbacks[buf] then
          return
        end

        vim.schedule(function()
          local chat = chat_for_buf(buf)

          if not chat then
            return
          end

          state.ai_session_callbacks[buf] = true

          if opts.auto_save then
            for _, event in ipairs({ "on_submitted", "on_ready", "on_completed", "on_cancelled" }) do
              chat:add_callback(event, function(c)
                M.schedule_save(c.bufnr)
              end)
            end
          end

          if opts.save_on_close ~= false then
            chat:add_callback("on_closed", function(c)
              cancel_save_timer(c.bufnr)

              M.save_buffer(c.bufnr, {
                notify = false,
                skip_empty = true,
              })
            end)
          end
        end)
      end,
    })
  end

  if opts.save_on_exit ~= false then
    vim.api.nvim_create_autocmd("VimLeavePre", {
      group = group,
      callback = function()
        M.save_for_event("exit", {
          notify = false,
        })
      end,
    })
  end
end

return M
