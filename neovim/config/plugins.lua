-- Plugins are managed by the built-in vim.pack; see `:help vim.pack`.
--
-- Missing plugins are installed on startup, at the revision in the lockfile.
-- Run `:packupdate` to update them, then commit the lockfile. To remove one,
-- delete it from this file, restart, and run `:packdel <name>`.

-- This must run before any plugin loads and before parsers are installed
require('packer_migration').run(vim.fn.stdpath('data'))

-- Cache compiled Lua modules
vim.loader.enable()

-- Keep the lockfile in the dotfiles repo. This must be set before the first use
-- of vim.pack.
vim.o.packlockfile = vim.fn.expand('~/.dotfiles/neovim/nvim-pack-lock.json')

-- Hooks must be registered before vim.pack.add()
vim.api.nvim_create_autocmd('PackChanged', {
  group = vim.api.nvim_create_augroup('pack_hooks', { clear = true }),
  callback = function(ev)
    -- Parsers must match the plugin's queries. A fresh install needs no hook,
    -- because the parsers are installed below.
    local data = ev.data
    if data.spec.name == 'nvim-treesitter' and data.kind == 'update' and data.active then
      vim.cmd('TSUpdate')
    end
  end,
})

local function gh(repo)
  return 'https://github.com/' .. repo
end

vim.pack.add({
  -- Colors
  gh('tjdevries/colorbuddy.nvim'),
  { src = gh('catppuccin/nvim'), name = 'catppuccin' },

  -- Package manager for LSP, DAP, linters, and formatters
  gh('williamboman/mason.nvim'),
  gh('williamboman/mason-lspconfig.nvim'),

  -- Pictograms for nvim's language server popups
  gh('onsails/lspkind-nvim'),

  -- Autocompletion
  gh('hrsh7th/nvim-cmp'),
  gh('hrsh7th/cmp-nvim-lsp'),
  gh('hrsh7th/cmp-path'),
  gh('hrsh7th/cmp-buffer'),
  gh('hrsh7th/cmp-omni'),
  gh('windwp/nvim-autopairs'),
  gh('numToStr/Comment.nvim'),

  -- Quickstart configs for nvim's language server
  gh('neovim/nvim-lspconfig'),

  -- Incremental syntax highlighter
  { src = gh('nvim-treesitter/nvim-treesitter'), version = 'main' },

  -- Fuzzy finder
  gh('nvim-lua/plenary.nvim'),
  gh('nvim-telescope/telescope.nvim'),

  -- Better vim.ui and vim.notify interfaces
  gh('stevearc/dressing.nvim'),
  gh('rcarriga/nvim-notify'),

  -- Snazzier statusline and bufferline
  gh('nvim-tree/nvim-web-devicons'),
  gh('nvim-lualine/lualine.nvim'),
  { src = gh('akinsho/bufferline.nvim'), version = 'main' },

  -- File tree explorer
  gh('stevearc/oil.nvim'),

  -- Autodetect tabstop and shiftwidth
  gh('tpope/vim-sleuth'),
}, { confirm = false })

-- Better vim.notify interface; set up first so that later warnings use it
vim.notify = require('notify')

-- Better vim.ui interface
require('dressing').setup()

-- Package manager for LSP, DAP, linters, and formatters
-- mason must be set up before mason-lspconfig
require('mason').setup()
require('mason-lspconfig').setup()

-- Autocompletion
do
  local cmp = require('cmp')
  cmp.setup({
    completion = {
      completeopt = 'menu,menuone,noinsert',
    },
    mapping = cmp.mapping.preset.insert({
      ['<C-Space>'] = cmp.mapping.complete(),
      ['<C-e>'] = cmp.mapping.abort(),
      ['<CR>'] = cmp.mapping.confirm({ select = true }),
    }),
    sources = cmp.config.sources({
      { name = 'nvim_lsp' },
      { name = 'nvim_lua' },
      { name = 'buffer'   },
      { name = 'path'     },
    })
  })
end

require("nvim-autopairs").setup()
require('Comment').setup()

-- Language servers
do
  vim.lsp.config('rust_analyzer', {
    settings = {
      ['rust-analyzer'] = {
        cargo = { allFeatures = true },
        check = {
          command = 'clippy',
          extraArgs = { '--no-deps' },
        },
      },
    },
  })

  -- Only enable servers that are installed, to avoid a warning per buffer
  local servers = {
    cue           = 'cue',
    gopls         = 'gopls',
    rust_analyzer = 'rust-analyzer',
    terraformls   = 'terraform-ls',
    tsc           = 'tsc', -- built into TypeScript 7+; ts_ls needs older versions
    yamlls        = 'yaml-language-server',
  }
  for name, exe in pairs(servers) do
    if vim.fn.executable(exe) == 1 then
      vim.lsp.enable(name)
    end
  end
end

-- Incremental syntax highlighter
do
  -- Installing parsers requires the tree-sitter CLI
  if vim.fn.executable('tree-sitter') == 1 then
    require('nvim-treesitter').install({
      'bash', 'c', 'cpp', 'css', 'diff',
      'gitignore', 'go', 'graphql', 'html',
      'java', 'javascript', 'json', 'lua',
      'markdown', 'markdown_inline', 'perl', 'python', 'regex',
      'rust', 'sql', 'svelte', 'terraform', 'toml', 'tsx',
      'typescript', 'vim', 'vimdoc', 'yaml',
    })
  else
    vim.notify('nvim-treesitter: tree-sitter CLI not found, skipping parser install', vim.log.levels.WARN)
  end

  local function start(buf)
    -- Fails when there is no parser for the filetype; keep regex syntax
    -- Markdown keeps autoindent: the treesitter indentexpr returns 0 inside
    -- list items, which breaks the hanging indent when formatting with gq
    if pcall(vim.treesitter.start, buf) and vim.bo[buf].filetype ~= 'markdown' then
      vim.bo[buf].indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
    end
  end

  -- Register the built-in filetype autocmds first, so that their indentexpr
  -- doesn't override the one set in start()
  vim.cmd('filetype plugin indent on')
  vim.api.nvim_create_autocmd('FileType', {
    group = vim.api.nvim_create_augroup('treesitter_start', { clear = true }),
    callback = function(ev) start(ev.buf) end,
  })

  -- `syntax on` in options.vim may have already loaded the first buffer
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_loaded(buf) and vim.bo[buf].filetype ~= '' then
      start(buf)
    end
  end
end

-- Fuzzy finder
do
  pcall(require('telescope').load_extension, 'fzf')

  local ts = require('telescope.builtin')
  vim.keymap.set('n', '<leader>fb', ts.buffers,    { desc = '[f]uzzy [b]uffers' })
  vim.keymap.set('n', '<leader>ff', ts.find_files, { desc = '[f]uzzy [f]iles'   })
  vim.keymap.set('n', '<leader>fg', ts.live_grep,  { desc = '[f]uzzy [g]rep'    })
  vim.keymap.set('n', '<leader>fh', ts.oldfiles,   { desc = '[f]uzzy [h]istory' })
end

-- Statusline
require('lualine').setup({
  options = {
    icons_enabled = true,
    theme = 'tomorrow',
    section_separators = '',
    component_separators = '',
    disabled_filetypes = {},
    always_divide_middle = true,
  },
  sections = {
    lualine_a = { 'mode' },
    lualine_b = { 'branch' },
    lualine_c = {
      { 'filename', path = 1 },
    },
    lualine_x = {
      'encoding',
      {
        'fileformat',
        symbols = {
          unix = 'unix',
          dos = 'win',
          mac = 'mac',
        },
      },
      'filetype',
    },
    lualine_y = { 'progress' },
    lualine_z = {
      'location',
      {
        'diagnostics',
        sources = { 'nvim_diagnostic' },
      },
      {
        require('statusline.trailing_space'),
        color = 'WarningMsg',
      },
    },
  },
  tabline = {},
  extensions = { 'oil' },
})

-- File tree explorer
do
  local oil = require('oil')
  oil.setup()
  vim.keymap.set('n', '<leader>ft', oil.open_float, { desc = '[f]ile [t]ree' })
end

-- Bufferline
require('bufferline').setup({
  options = {
    numbers = 'buffer_id',
    close_command = 'bdelete! %d',
    indicator = {
      icon = "▎",
      style = "icon",
    },
    buffer_close_icon = "",
    modified_icon = "●",
    close_icon = "",
    left_trunc_marker = "",
    right_trunc_marker = "",
    max_name_length = 18,
    max_prefix_length = 15,
    tab_size = 10,
    diagnostics = false,
  },
})
