-- Tells the overlay which pane is active: one line of JSON per session,
-- each time something changes.
local KEEP = { ["Thai teacher"] = true, ["Portuguese teacher"] = true } -- panes to never hide, by label
local last, pending = {}, {}

local function report(sid)
  local view = rex.session.view{ session_id = sid }
  if view == nil then return end
  local out = { session = sid, label = view.label or "", panes = {}, keep = {} }

  local labels = {}
  local function walk(node, focused, tiled)
    local id, r = node.block_id, node.rect
    if id then
      if id == focused then out.active = r end
      if KEEP[labels[id] or ""] then out.keep[#out.keep + 1] = r
      elseif id ~= focused then out.panes[#out.panes + 1] = r end
      -- The width of the terminals gives away the width of the sidebar.
      if tiled and (out.share == nil or r[3] > out.share) then
        local s = rex.block.call("com.superlogical.terminal", "size", { session_id = sid, block_id = id })
        if s and s.cell_width_px then out.share, out.px = r[3], s.columns * s.cell_width_px end
      end
      return
    end
    walk(node.split.before, focused, tiled)
    walk(node.split.after, focused, tiled)
  end

  for _, w in ipairs(view.windows) do
    if w.window_id == view.active_window_id then
      for _, layer in ipairs(w.layers) do
        for _, b in ipairs(layer.blocks or {}) do labels[b.block_id] = b.label end
        walk(layer.layout, w.focused_block_id, layer.kind == "tiled")
      end
      if w.zoomed_block_id and w.zoomed_block_id == w.focused_block_id then
        out.active, out.panes, out.share, out.px = { 0, 0, 1, 1 }, {}, nil, nil
        local s = rex.block.call("com.superlogical.terminal", "size", { session_id = sid, block_id = w.zoomed_block_id })
        if s and s.cell_width_px then out.share, out.px = 1, s.columns * s.cell_width_px end
      end
    end
  end

  if #out.panes == 0 then out.panes = nil end
  if #out.keep == 0 then out.keep = nil end
  local line = rex.json.encode(out)
  if line ~= last[sid] then last[sid] = line; print(line) end
end

local function soon(ctx)
  local sid = ctx.session_id
  if sid == nil or pending[sid] then return end
  pending[sid] = rex.after(0.03, function() pending[sid] = nil; report(sid) end)
end

rex.on("session_view_changed", soon)
rex.on("session_label_changed", soon)
rex.on("terminal.size_changed", soon)
rex.after(0, function()
  for _, s in ipairs(rex.call("session.list", {}).sessions) do report(s.session_id) end
end)
