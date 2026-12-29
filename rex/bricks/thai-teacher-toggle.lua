-- Puts "Thai Teacher: On / Off" in the command palette.
dofile(os.getenv("HOME") .. "/.config/rex/bricks/teacher-toggle.lua"){
  name  = "thai_teacher",
  title = "Thai Teacher: On / Off",
  lang  = "thai", -- thai-teacher.lua and thai-cards.sh
}
