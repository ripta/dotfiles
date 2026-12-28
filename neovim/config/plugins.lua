vim.g.plugin_home = vim.fn.stdpath('data') .. '/site/pack/packer'

-- bootstrap_packer(): ensure the plugin manager (packer) is installed by
-- git-cloning it. The return value is false if packer was already installed,
-- or true if this is the first time packer was installed.
--
-- Once installed, packer manages packer itself; see the `init(use)` function
-- farther down in this file.
--
-- XXX(ripta): what if installation fails?
local function bootstrap_packer()
  local dir = vim.g.plugin_home .. '/opt/packer.nvim'

  if vim.loop.fs_stat(dir) then
    -- vim.api.nvim_echo({ { 'packer.nvim is installed', 'Type' } }, true, { })
    return false
  end

  vim.api.nvim_echo({ { 'Installing packer.nvim...', 'Type' } }, true, { })

  local repo = 'https://github.com/wbthomason/packer.nvim'
  local cmd = string.format('!git clone --depth=1 %s %s', repo, dir)
  vim.cmd(cmd)
  return true
end

local first_time = bootstrap_packer()
vim.cmd('packadd packer.nvim')

local packer = require('packer')
local util = require('packer.util')

local function init(use)
  -- Impatient should always be first
  use {
    'lewis6991/impatient.nvim',
    config = function()
      require('impatient')
    end,
  }

  -- Packer can manage packer
  use { 'wbthomason/packer.nvim', opt = true }

  use { 'tjdevries/colorbuddy.nvim' }
  use {
    'catppuccin/nvim',
    as = 'catpuccin',
    after = 'colorbuddy.nvim',
  }

  -- Package manager for LSP, DAP, linters, and formatters
  use {
    'williamboman/mason.nvim',
  }
  use {
    'williamboman/mason-lspconfig.nvim',
    config = function()
      -- mason must be set up first, and packer doesn't guarantee config order
      require('mason').setup()
      require('mason-lspconfig').setup()
    end,
  }

  -- Pictograms for nvim's language server popups
  use { 'onsails/lspkind-nvim', event = 'VimEnter' }

  -- Autocompletion
  use {
    'hrsh7th/nvim-cmp',
    after = 'lspkind-nvim',
    config = function()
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
    end,
  }
  use { 'hrsh7th/cmp-nvim-lsp', after = 'nvim-cmp' }
  use { 'hrsh7th/cmp-path',     after = 'nvim-cmp' }
  use { 'hrsh7th/cmp-buffer',   after = 'nvim-cmp' }
  use { 'hrsh7th/cmp-omni',     after = 'nvim-cmp' }
  use {
    'windwp/nvim-autopairs',
    event = 'InsertEnter',
    config = function()
        require("nvim-autopairs").setup()
    end,
  }
  use {
    'numToStr/Comment.nvim',
    config = function()
      require('Comment').setup()
    end,
  }

  -- Quickstart configs for nvim's language server
  use {
    'neovim/nvim-lspconfig',
    after = 'cmp-nvim-lsp',
    config = function()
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
    end,
  }

  -- Incremental syntax highlighter
  use {
    'nvim-treesitter/nvim-treesitter',
    branch = 'main',
    run = ':TSUpdate',
    config = function()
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
    end,
  }

  -- Fuzzy finder
  use { 'nvim-lua/plenary.nvim' }
  use {
    'nvim-telescope/telescope.nvim',
    config = function()
      pcall(require('telescope').load_extension, 'fzf')

      local ts = require('telescope.builtin')
      vim.keymap.set('n', '<leader>fb', ts.buffers,    { desc = '[f]uzzy [b]uffers' })
      vim.keymap.set('n', '<leader>ff', ts.find_files, { desc = '[f]uzzy [f]iles'   })
      vim.keymap.set('n', '<leader>fg', ts.live_grep,  { desc = '[f]uzzy [g]rep'    })
      vim.keymap.set('n', '<leader>fh', ts.oldfiles,   { desc = '[f]uzzy [h]istory' })
    end,
    defaults = {
      file_ignore_patterns = {
        ".git",
        ".idea",
        ".next",
        "node_modules",
        "yarn.lock",
      },
    },
  }

  -- Better vim.ui and vim.notify interfaces
  use {
    'stevearc/dressing.nvim',
    config = function()
      require('dressing').setup()
    end,
  }
  use {
    'rcarriga/nvim-notify',
    config = function()
      vim.notify = require('notify')
    end,
  }

  -- Snazzier statusline
  use {
    'nvim-lualine/lualine.nvim',
    event = 'VimEnter',
    config = function()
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
    end,
  }

  -- File tree explorer
  use {
    'stevearc/oil.nvim',
    config = function()
      local oil = require('oil')
      oil.setup()
      vim.keymap.set('n', '<leader>ft', oil.open_float, { desc = '[f]ile [t]ree' })
    end,
  }

  -- Snazzier bufferline
  use {
    'kyazdani42/nvim-web-devicons',
    event = 'VimEnter',
  }
  use {
    'akinsho/bufferline.nvim',
    branch = 'main',
    requires = 'nvim-tree/nvim-web-devicons',
    config = function()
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
    end,
  }

  -- Autodetect tabstop and shiftwidth
  use { 'tpope/vim-sleuth' }

  -- Golang-specific plugins
  --- use { 'ray-x/guihua.lua' }
  --- use {
  ---   'ray-x/go.nvim',
  ---   after = {
  ---     'guihua.lua',
  ---     'nvim-lspconfig',
  ---     'nvim-treesitter',
  ---   },
  ---   config = function()
  ---     require('go').setup()
  ---   end,
  ---   build = function()
  ---     require('go.install').update_all_sync()
  ---   end,
  ---   event = { 'CmdlineEnter' },
  ---   ft = { 'go', 'gomod' },
  --- }
end

packer.startup {
  init,
  config = {
    compile_path = util.join_paths(vim.fn.stdpath('data'), 'site/lua/packer_compiled.lua'),
  },
}

if first_time then
  packer.sync()
else
  local ok, _ = pcall(require, 'packer_compiled')
  if not ok then
    local msg = 'Could not find packer_compiled.lua; run ":PackerSync"'
    vim.notify(msg, vim.log.levels.ERROR, { title = 'plugins.lua' })
  end
end

vim.api.nvim_create_autocmd({ 'BufWritePost' }, {
  pattern = '*/neovim/config/plugins.lua',
  group = vim.api.nvim_create_augroup('packer_autocompile', { clear = true }),
  callback = function(ctx)
    local cmd = 'source ' .. ctx.file
    vim.cmd(cmd)
    vim.cmd('PackerCompile')
    vim.notify('PackerCompile succeeded', vim.log.levels.INFO, { title = 'plugins.lua' })
  end,
})

return packer
