-- Run from the plugin root with nvim --headless -u NONE -l tests/format.lua
vim.opt.runtimepath:prepend(vim.fn.getcwd())
vim.cmd.runtime("ftdetect/onda.lua")
local onda = require("onda")
onda.setup()

local path = vim.fn.tempname() .. ".on"
local saved = { "sample:", "  out1 = 0.0" }
local raw = { "sample:", "    out1=1.0" }
local formatted = { "sample:", "  out1 = 1.0" }
local function edit(lines)
  vim.api.nvim_buf_set_lines(0, 0, -1, false, lines)
end
local function check(actual, expected)
  assert(vim.deep_equal(actual, expected), vim.inspect({ actual = actual, expected = expected }))
end

vim.fn.writefile(saved, path)
vim.cmd.edit(vim.fn.fnameescape(path))
vim.bo.filetype = "onda"
edit(raw)
vim.api.nvim_buf_set_mark(0, "a", 2, 4, {})
vim.cmd.OndaFormat()
check(vim.api.nvim_buf_get_lines(0, 0, -1, false), formatted)
check(vim.api.nvim_buf_get_mark(0, "a")[1], 2)
check(vim.fn.readfile(path), saved)
edit(raw)
vim.cmd.write()
check(vim.fn.readfile(path), raw)
onda.setup({ format_on_save = true })
vim.bo.fileformat = "dos"
vim.cmd.write()
check(vim.fn.readfile(path, "b"), { formatted[1] .. "\r", formatted[2] .. "\r", "" })
local tick = vim.api.nvim_buf_get_changedtick(0)
vim.cmd.OndaFormat()
check(vim.api.nvim_buf_get_changedtick(0), tick)

local invalid = { "sample:", "    out1=)" }
local errors = {}
vim.notify = function(message, level)
  if level == vim.log.levels.ERROR then table.insert(errors, message) end
end
edit(invalid)
vim.cmd.write()
check(vim.fn.readfile(path), invalid)
assert(#errors == 1 and errors[1]:find("Onda formatting failed", 1, true))
for _, contents in ipairs({ { "" }, {} }) do
  vim.fn.writefile(contents, path)
  vim.cmd("edit!")
  vim.cmd.OndaFormat()
  check(vim.bo.modified, #contents > 0)
  vim.cmd.write()
  check(vim.fn.getfsize(path), 0)
end
vim.fn.delete(path)
