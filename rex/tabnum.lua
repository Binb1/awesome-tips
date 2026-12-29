-- Number every tab across all sessions of this server, in sidebar order:
-- "1. Rex setup", "2. Fodmap-app", ... Run with `rex do tabnum.lua --all`
-- (rex/apply.sh installs a LaunchAgent that does). Each Rex host runs its own
-- copy: labels live on the server, so every client sees them, and events never
-- cross servers, so one copy can't follow another host without polling.
--
-- A tab's name is kept and only the "N. " prefix is managed:
--   - a tab you named (or an agent named) keeps that name;
--   - an unnamed tab ("Window 1a2b3c4d") follows its focused pane's terminal title
--     live, minus leading spinner glyphs ("◐ Rex setup" -> "Rex setup");
--   - renaming a tab to "" makes it follow the terminal title again.
-- Exits when this file changes so launchd restarts it on the new version.

local TERMINAL = "com.superlogical.terminal"
local SELF = debug.getinfo(1, "S").source:gsub("^@", "")
local STATE = os.getenv("HOME") .. "/.local/state/rex-tabnum.json"

-- window_id -> { mirror = bool, base = string, set = string }
local state = {}
local titles = {} -- block_id -> cleaned terminal title

local function load_state()
  local f = io.open(STATE)
  if not f then return end
  local ok, t = pcall(rex.json.decode, f:read("*a"))
  f:close()
  if ok and type(t) == "table" then state = t end
end

local function save_state()
  rex.exec{ "mkdir", "-p", (STATE:gsub("/[^/]*$", "")) }
  local f = io.open(STATE, "w")
  if not f then return end
  f:write(rex.json.encode(state))
  f:close()
end

local function strip_number(s) return (s:gsub("^%d+%.%s+", "")) end
-- "◐ Rex setup " -> "Rex setup", "robin@mac:~/x" -> "~/x"
local function clean_title(s)
  return ((s or ""):gsub("^[^%w~/]+", ""):gsub("^[%w._-]+@[%w._-]+:%s*", ""):gsub("%s+$", ""))
end

local function title_of(session_id, block_id)
  if not block_id then return "" end
  local r = rex.block.call(TERMINAL, "title", { session_id = session_id, block_id = block_id })
  local t = clean_title(r and r.title)
  titles[block_id] = t
  return t
end

local function renumber()
  local list = rex.call("session.list")
  if not list then return end
  local n, seen, changed = 0, {}, false
  for _, s in ipairs(list.sessions or {}) do
    local view = rex.call("session.view", { session_id = s.session_id })
    for _, w in ipairs(view and view.windows or {}) do
      n = n + 1
      local id, label = w.window_id, w.label or ""
      seen[id] = true
      local st = state[id]
      if not (st and label == st.set) then
        -- First sight, or someone renamed the tab: decide what it should show.
        if label == "" or label == "Window " .. id:sub(-8)
          -- no saved state but it looks like ours: "N. <its terminal title>"
          or (not st and label:match("^%d+%.%s") and strip_number(label) == title_of(s.session_id, w.focused_block_id)) then
          st = { mirror = true }
        else
          st = { mirror = false, base = strip_number(label) }
        end
        state[id], changed = st, true
      end
      local base = st.base
      if st.mirror then
        base = title_of(s.session_id, w.focused_block_id)
        if base == "" then base = "shell" end
      end
      local want = n .. ". " .. base
      if want ~= label then
        local _, err = rex.call("session.set_window_label", { session_id = s.session_id, window_id = id, label = want })
        if err then rex.log("warn", "relabel " .. id .. ": " .. tostring(err)) end
      end
      if st.set ~= want then st.set, changed = want, true end
    end
  end
  for id in pairs(state) do
    if not seen[id] then state[id], changed = nil, true end
  end
  if changed then save_state() end
end

-- Events come in bursts (a split fires several); renumber once they settle.
local pending
local function schedule()
  if pending then pending:cancel() end
  pending = rex.after(0.2, renumber)
end

for _, e in ipairs({ "session_created", "session_destroyed", "session_label_changed",
                     "window_created", "window_closed", "window_label_changed",
                     "session_view_changed" }) do
  rex.on(e, schedule)
end

-- Claude's spinner retitles the terminal several times a second; only act when
-- the cleaned title really changes.
rex.on("terminal.title_changed", function(ctx, ev)
  local t = clean_title(ev.title)
  if titles[ctx.block_id] ~= t then
    titles[ctx.block_id] = t
    schedule()
  end
end)

local function read_self()
  local f = io.open(SELF)
  if not f then return nil end
  local s = f:read("*a")
  f:close()
  return s
end
local source = read_self()
rex.every(5, function()
  local now = read_self()
  if now and now ~= source then rex.stop(0) end
end)

load_state()
renumber()
