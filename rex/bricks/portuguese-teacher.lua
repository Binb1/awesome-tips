-- Portuguese teacher: Brazilian verbs to conjugate, while your agents work.
--
-- Run it in a spare tab:  rex do ~/.config/rex/bricks/portuguese-teacher.lua --all
-- Faster, for testing:    rex do ~/.config/rex/bricks/portuguese-teacher.lua --all delay=1
dofile(os.getenv("HOME") .. "/.config/rex/bricks/teacher.lua"){
  label  = "Portuguese teacher",
  script = "portuguese-teacher.lua",
  cards  = "portuguese-cards.sh",
  bounds = { 0.71, 0.32, 0.27, 0.32 }, -- right, just below the Thai card
}
