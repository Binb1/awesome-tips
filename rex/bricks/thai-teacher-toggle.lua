-- Puts "Thai Teacher: On / Off" in the command palette.
local SCRIPT = os.getenv("HOME") .. "/.config/rex/bricks/thai-teacher.lua"

rex.action{
  name  = "thai_teacher",
  title = "Thai Teacher: On / Off",
  run   = function(ctx, args)
    -- Already on? Stop the script, and the card if one is showing.
    local off = rex.exec{ "/usr/bin/pkill", "-f", "^[^ ]*rex do [^ ]*/thai-teacher[.]lua --all" }
    if off and off.ok then
      rex.exec{ "/usr/bin/pkill", "-f", "^/bin/zsh [^ ]*/thai-cards[.]sh" }
      return { on = false }
    end
    local w, err = rex.session.new_window{
      focus  = false,
      layout = rex.layout.block{
        flavor  = "com.superlogical.terminal.shell",
        options = { command = { "rex", "do", SCRIPT, "--all" } },
      },
    }
    if err ~= nil then error(err, 0) end
    return { on = true }
  end,
}
