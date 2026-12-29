-- Puts "Pixelate: On / Off" in the command palette.
local DIR = os.getenv("HOME") .. "/.config/rex/bricks/"
-- "rex" is only on the PATH inside Rex's terminals, not here.
local REX = os.getenv("HOME") .. "/Library/Application Support/com.superlogical.rex/RexServer/Versions/Current/Rex Server.app/Contents/MacOS/rex"

rex.action{
  name  = "pixelate",
  title = "Pixelate: On / Off",
  description = "Hides everything but the active pane",
  run   = function(ctx, args)
    local off = rex.exec{ "/usr/bin/pkill", "-f", "^[^ ]*/bricks/bin/pixelate " }
    if off and off.ok then return { on = false } end
    local h, err = rex.exec.start(
      { DIR .. "bin/pixelate", "--watch", DIR .. "pixelate-watch.lua", "--rex", REX },
      { detach = true, stdout = false, stderr = false })
    if h == nil then error(err, 0) end
    local r = h:wait(1.5) -- still running after that? Then all is well.
    if r and r.code == 77 then
      error("Allow Screen Recording in System Settings > Privacy & Security, then try again", 0)
    elseif r and r.code == 78 then
      error("Couldn't ask Rex which pane is active", 0)
    elseif r then
      error("Pixelate stopped right away (exit " .. r.code .. ")", 0)
    end
    return { on = true }
  end,
}
