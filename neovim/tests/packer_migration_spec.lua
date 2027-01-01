-- Old packer data must be moved as a whole, or left alone with instructions.

local migration = require('packer_migration')
local uv = vim.uv

local message
vim.notify = function(msg) message = msg end

local function exists(path) return uv.fs_lstat(path) ~= nil end

local function setup(dirs)
  message = nil
  local data = vim.fn.tempname()
  vim.fn.mkdir(data .. '/site/pack', 'p')
  for _, dir in ipairs(dirs) do
    vim.fn.mkdir(data .. '/' .. dir, 'p')
  end
  return data
end

local ALL = { 'site/pack/packer/start', 'site/queries', 'site/parser', 'site/parser-info' }

local function assert_untouched(data)
  for _, dir in ipairs(ALL) do
    assert(exists(data .. '/' .. dir), dir .. ' was moved')
  end
end

-- Without packer, nothing happens
local data = setup({ 'site/queries', 'site/parser' })
migration.run(data)
assert(message == nil and exists(data .. '/site/queries') and not exists(data .. '/packer.bak'))

-- Everything moves, and a second run does nothing
data = setup(ALL)
migration.run(data)
for _, name in ipairs({ 'packer/start', 'queries', 'parser', 'parser-info' }) do
  assert(exists(data .. '/packer.bak/' .. name), name .. ' is not in the backup')
end
assert(not exists(data .. '/site/pack/packer') and not exists(data .. '/site/queries'))
message = nil
migration.run(data)
assert(message == nil)

-- Parsers are optional
data = setup({ 'site/pack/packer' })
migration.run(data)
assert(exists(data .. '/packer.bak/packer'))

-- An existing backup is left alone, and the printed commands work
data = setup(ALL)
vim.fn.mkdir(data .. '/packer.bak/keep', 'p')
migration.run(data)
assert_untouched(data)
assert(#vim.fn.readdir(data .. '/packer.bak') == 1)
assert(message:find('already exists', 1, true), message)
local commands = {}
for line in message:gmatch('\n  ([^\n]+)') do table.insert(commands, line) end
assert(#commands == 3, message)
local result = vim.system({ 'sh', '-ec', table.concat(commands, '\n') }):wait()
assert(result.code == 0, result.stderr)
assert(exists(data .. '/packer.bak.2/packer/start') and not exists(data .. '/site/pack/packer'))

-- A symlinked packer directory is not moved
data = setup({ 'elsewhere' })
assert(uv.fs_symlink(data .. '/elsewhere', data .. '/site/pack/packer'))
migration.run(data)
assert(exists(data .. '/site/pack/packer') and message:find('not a plain directory', 1, true))

-- A failure halfway is undone
data = setup(ALL)
local rename = uv.fs_rename
uv.fs_rename = function(from, to)
  if from:find('/pack/packer', 1, true) then return nil, 'EBUSY: test' end
  return rename(from, to)
end
migration.run(data)
uv.fs_rename = rename
assert_untouched(data)
assert(not exists(data .. '/packer.bak') and message:find('EBUSY: test', 1, true))
