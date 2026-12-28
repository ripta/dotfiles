-- Moves packer's leftover plugins aside on machines that still have them, since
-- they would load alongside the ones managed by vim.pack. This can be deleted
-- once every machine has started nvim with it.

local Module = {}

-- The parser queries are symlinks into packer's directory, so the parsers must
-- move with it. They are reinstalled afterwards. Packer moves last, because its
-- presence is what triggers the migration.
local DIRS = { 'site/queries', 'site/parser-info', 'site/parser', 'site/pack/packer' }

-- Returns why it isn't safe to move `dirs` into `backup`, or nil if it is
local function find_problem(data, backup, dirs)
  if vim.uv.fs_lstat(backup) then
    return backup .. ' already exists'
  end
  local device = assert(vim.uv.fs_stat(data)).dev
  for _, dir in ipairs(dirs) do
    local path = data .. '/' .. dir
    local stat = vim.uv.fs_lstat(path)
    if stat.type ~= 'directory' then
      return path .. ' is not a plain directory'
    elseif stat.dev ~= device then
      return path .. ' is on another filesystem'
    end
  end
  for _, dir in ipairs({ data, data .. '/site', data .. '/site/pack' }) do
    if not vim.uv.fs_access(dir, 'W') then
      return dir .. ' is not writable'
    end
  end
end

-- Moves all of `dirs`, or none of them. Returns an error message on failure.
local function move(data, backup, dirs)
  local ok, err = vim.uv.fs_mkdir(backup, tonumber('755', 8))
  if not ok then
    return err
  end
  local moved = {}
  for _, dir in ipairs(dirs) do
    local from, to = data .. '/' .. dir, backup .. '/' .. vim.fs.basename(dir)
    ok, err = vim.uv.fs_rename(from, to)
    if not ok then
      for _, pair in ipairs(moved) do
        local undone, undo_err = vim.uv.fs_rename(pair.to, pair.from)
        if not undone then
          err = err .. '; could not undo: ' .. undo_err
        end
      end
      vim.uv.fs_rmdir(backup) -- only succeeds when empty
      return err
    end
    table.insert(moved, { from = from, to = to })
  end
end

local function manual_commands(data, dirs)
  local name = 'packer.bak'
  local n = 1
  while vim.uv.fs_lstat(data .. '/' .. name) do
    n = n + 1
    name = 'packer.bak.' .. n
  end
  return {
    '  cd ' .. vim.fn.shellescape(data),
    '  mkdir ' .. name,
    '  mv ' .. table.concat(dirs, ' ') .. ' ' .. name .. '/',
  }
end

function Module.run(data)
  if not vim.uv.fs_lstat(data .. '/site/pack/packer') then
    return
  end

  local function existing()
    return vim.tbl_filter(function(dir)
      return vim.uv.fs_lstat(data .. '/' .. dir) ~= nil
    end, DIRS)
  end

  local backup = data .. '/packer.bak'
  local dirs = existing()
  local problem = find_problem(data, backup, dirs) or move(data, backup, dirs)
  if not problem then
    vim.notify('Moved old packer plugins to ' .. backup, vim.log.levels.INFO)
    return
  end

  local lines = {
    'Old packer plugins were not moved: ' .. problem,
    'Fix that if needed, quit nvim, and run:',
  }
  vim.list_extend(lines, manual_commands(data, existing()))
  vim.notify(table.concat(lines, '\n'), vim.log.levels.WARN)
end

return Module
