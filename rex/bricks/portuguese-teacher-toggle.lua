-- Puts "Portuguese Teacher: On / Off" in the command palette.
dofile(os.getenv("HOME") .. "/.config/rex/bricks/teacher-toggle.lua"){
  name  = "portuguese_teacher",
  title = "Portuguese Teacher: On / Off",
  lang  = "portuguese", -- portuguese-teacher.lua and portuguese-cards.sh
}
