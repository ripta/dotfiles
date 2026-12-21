-- Highlight on yank
vim.api.nvim_create_autocmd('TextYankPost', {
  pattern = '*',
  group = vim.api.nvim_create_augroup('YankHighlight', { clear = true }),
  callback = function()
    vim.highlight.on_yank()
  end,
})

-- Neovim already maps K, grn, gra, grr, gri and insert-mode <C-s> on attach.
-- These add only what the defaults lack.
vim.api.nvim_create_autocmd('LspAttach', {
  group = vim.api.nvim_create_augroup('UserLspConfig', { clear = true }),
  callback = function(evt)
    local opts = { buffer = evt.buf }
    vim.keymap.set('n', 'gD', vim.lsp.buf.declaration, opts)
    vim.keymap.set('n', 'gd', vim.lsp.buf.definition, opts)
    vim.keymap.set({ 'n', 'v' }, '<leader>ca', vim.lsp.buf.code_action, opts)
    vim.keymap.set('n', '<leader>F', function()
      vim.lsp.buf.format { async = true }
    end, opts)
  end,
})

-- vim.api.nvim_create_autocmd('BufWritePre', {
--   group = vim.api.nvim_create_augroup('LspFormat', {}),
--   callback = function()
--     require('plugins.lsp.formatting').format()
--   end,
-- })

-- vim.api.nvim_create_autocmd('BufWritePre', {
--   pattern = '*.go',
--   group = vim.api.nvim_create_augroup('GoFormat', {}),
--   callback = function()
--     require('go.format').goimport()
--   end,
-- })
