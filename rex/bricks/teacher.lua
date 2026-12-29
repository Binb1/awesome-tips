-- The part all teachers share: flashcards pop up while your agents work,
-- and disappear the second one of them needs you.
-- Used by thai-teacher.lua and portuguese-teacher.lua.
local DIR = os.getenv("HOME") .. "/.config/rex/bricks/"

-- t: label, script (the teacher's file), cards (the script that draws), bounds (x, y, width, height)
return function(t)
  local delay = rex.args.delay or 5 -- seconds of work before the cards show up

  local sessions = {} -- session -> { states, timer, card }

  local function get(id)
    sessions[id] = sessions[id] or { states = {} }
    return sessions[id]
  end

  local function hide(sid)
    local s = get(sid)
    if s.timer then s.timer:cancel(); s.timer = nil end
    if s.card then
      local card = s.card
      s.card = nil
      rex.call("block.close", { session_id = sid, block_id = card })
    end
  end

  local function show(sid)
    local s = get(sid)
    if s.timer or s.card then return end
    s.timer = rex.after(delay, function()
      s.timer = nil
      local layer, err = rex.session.new_layer{
        session_id = sid, bounds = t.bounds, focus = false,
        layout = rex.layout.block{
          flavor  = "com.superlogical.terminal.shell",
          label   = t.label,
          options = { command = { "/bin/zsh", DIR .. t.cards, t.script } },
        },
      }
      if err ~= nil then print("no cards: " .. err) return end
      s.card = layer.block_ids[1]
    end)
  end

  local function anyone_working(s)
    for _, state in pairs(s.states) do
      if state == "working" then return true end
    end
    return false
  end

  rex.on("terminal.program_status_changed", function(ctx, ev)
    local s   = get(ctx.session_id)
    local key = ctx.block_id .. "/" .. (ev.id or "")
    local old, new = s.states[key], ev.record and ev.record.state
    if new == old then return end
    s.states[key] = new
    if new == "working" then
      show(ctx.session_id)
    elseif new == "blocked" or new == "done" or new == "error" or not anyone_working(s) then
      hide(ctx.session_id)
    end
  end)

  -- An agent quit, or its pane was closed.
  local function forget(sid, block)
    local s = get(sid)
    if block == s.card then s.card = nil return end
    for key in pairs(s.states) do
      if key:sub(1, #block + 1) == block .. "/" then s.states[key] = nil end
    end
    if not anyone_working(s) then hide(sid) end
  end

  rex.on("terminal.program_status_removed", function(ctx, ev) forget(ctx.session_id, ctx.block_id) end)
  rex.on("block_closed", function(ctx, ev) forget(ctx.session_id, ev.block_id) end)
end
