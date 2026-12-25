-- <leader>j on a long markdown list item must indent every wrapped line to the
-- item's text. The nvim-treesitter indentexpr used to break the third line on.

vim.cmd('enew')
vim.bo.filetype = 'markdown'

local words = ('lorem ipsum '):rep(30)
vim.api.nvim_buf_set_lines(0, 0, -1, false, { '1. ' .. words, '2. ' .. words })
vim.api.nvim_win_set_cursor(0, { 1, 0 })

-- No bang, so that the mapping is used
vim.cmd('normal ' .. vim.g.mapleader .. 'j')

local items = 0
local lines = vim.api.nvim_buf_get_lines(0, 0, -1, false)
for i, line in ipairs(lines) do
  if line:match('^%d%. ') then
    items = items + 1
  else
    assert(line:match('^   %S'), ('bad indent on line %d: %q'):format(i, line))
  end
end

assert(items == 2, ('expected 2 list items, got %d'):format(items))
assert(#lines >= 6, ('expected at least 6 lines, got %d'):format(#lines))
