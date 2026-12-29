-- The on/off switch all teachers share.
local DIR = os.getenv("HOME") .. "/.config/rex/bricks/"

return function(t)
  rex.action{
    name  = t.name,
    title = t.title,
    run   = function(ctx, args)
      -- Already on? Stop the script, and the cards that are showing.
      local off = rex.exec{ "/usr/bin/pkill", "-f", "^[^ ]*rex do [^ ]*/" .. t.lang .. "-teacher[.]lua --all" }
      rex.exec{ "/usr/bin/pkill", "-f", "^/bin/zsh [^ ]*/" .. t.lang .. "-cards[.]sh" }
      if off and off.ok then return { on = false } end
      local w, err = rex.session.new_window{
        focus  = false,
        layout = rex.layout.block{
          flavor  = "com.superlogical.terminal.shell",
          options = { command = { "rex", "do", DIR .. t.lang .. "-teacher.lua", "--all" } },
        },
      }
      if err ~= nil then error(err, 0) end
      return { on = true }
    end,
  }
end
