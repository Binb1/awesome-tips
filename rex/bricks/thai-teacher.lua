-- Thai teacher: flashcards, while your agents work.
--
-- Run it in a spare tab:  rex do ~/.config/rex/bricks/thai-teacher.lua --all
-- Faster, for testing:    rex do ~/.config/rex/bricks/thai-teacher.lua --all delay=1
dofile(os.getenv("HOME") .. "/.config/rex/bricks/teacher.lua"){
  label  = "Thai teacher",
  script = "thai-teacher.lua",
  cards  = "thai-cards.sh",
  bounds = { 0.71, 0.03, 0.27, 0.27 }, -- top right
}
