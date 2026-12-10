-- Plugin-free config for Neovim 0.12+. The Vim equivalent is ~/.vimrc.

vim.g.mapleader = ' '

local missing = vim.tbl_filter(function(tool) return vim.fn.executable(tool) == 0 end, {
  'rg', 'git', 'jq',
  'lua-language-server', 'typescript-language-server', 'clangd', 'gopls', 'rust-analyzer',
  vim.fn.expand('~/my-code/dtrace-rs/target/debug/examples/cli'),
})
if #missing > 0 then
  vim.notify('Not found in PATH: ' .. table.concat(missing, ', '), vim.log.levels.WARN)
end

vim.o.autocomplete = true
vim.o.autowrite = true
vim.o.background = 'light'
vim.o.clipboard = 'unnamedplus'
vim.o.cmdheight = 2
vim.o.completeopt = 'menu,menuone,noselect,fuzzy'
vim.o.expandtab = true
vim.o.findfunc = 'v:lua.FindFiles'
vim.o.grepprg = 'rg --vimgrep'
vim.o.ignorecase = true
vim.o.laststatus = 3
vim.opt.matchpairs:append('<:>')
vim.o.modeline = false
vim.o.mouse = 'a'
vim.o.number = true
vim.o.pumheight = 10
vim.o.relativenumber = true
vim.o.scrolloff = 5
vim.o.shiftwidth = 0
vim.opt.shortmess:append('c')
vim.o.smartcase = true
vim.o.splitbelow = true
vim.o.splitright = true
vim.o.statusline = '%#LineNr#%F:%l:%c:%o │ %=%= │ %p%%'
vim.o.swapfile = false
vim.o.tabstop = 2
vim.o.undofile = true
vim.o.updatetime = 50
vim.o.wildmode = 'noselect:lastused,full'
vim.o.wildoptions = 'pum,fuzzy'
vim.o.writebackup = false

vim.cmd.colorscheme('retrobox')
vim.cmd([[
  highlight Comment cterm=italic gui=italic
  highlight clear SignColumn
  highlight WinSeparator cterm=NONE gui=NONE
  highlight LspReferenceRead cterm=bold ctermbg=229 guibg=LightYellow
  highlight! link LspReferenceText LspReferenceRead
  highlight! link LspReferenceWrite LspReferenceRead
]])
vim.cmd.packadd('nvim.undotree')

vim.filetype.add({ extension = { nasm = 'asm', dtrace = 'awk' } })

local group = vim.api.nvim_create_augroup('User', {})
local autocmd = function(event, opts) vim.api.nvim_create_autocmd(event, vim.tbl_extend('force', { group = group }, opts)) end
local function err(msg) vim.notify(msg, vim.log.levels.ERROR) end

---------------------------------------------------------------- Find and grep

-- `:find` matches fuzzily against every file `rg` lists, like a fuzzy finder.
local files_cache
function FindFiles(arg, _)
  if not files_cache then
    files_cache = vim.fn.systemlist({ 'rg', '--files', '--hidden', '--glob', '!.git' })
  end
  return arg == '' and files_cache or vim.fn.matchfuzzy(files_cache, arg)
end
autocmd('CmdlineEnter', {
  pattern = ':',
  callback = function() files_cache = nil end,
})
autocmd('CmdlineChanged', {
  pattern = ':',
  callback = function()
    if vim.fn.getcmdline():match('^%s*fin?d?%s') or vim.fn.getcmdline():match('^%s*b%a*%s') then
      vim.fn.wildtrigger()
    end
  end,
})

vim.api.nvim_create_user_command('Rg', 'silent grep! <args> | copen', { nargs = '+', complete = 'file' })

---------------------------------------------------------------- Mappings

local map = vim.keymap.set
map('n', '<leader>el', ':vsplit $MYVIMRC<CR>')
map('n', '<leader>sl', ':source $MYVIMRC<CR>')
map('n', '<c-p>', ':find ')
map('n', '<c-g>', ':silent grep! -w <cword> | copen<CR>')
map('n', '<leader>cp', ':let @+ = expand("%:p")<CR>')
map('n', '<leader>cr', ':let @+ = expand("%")<CR>')
map('n', '<leader>cf', ':let @+ = expand("%:t")<CR>')
map('n', '<leader>m', ':let @+ = expand("%") . ":" . line(".")<CR>')
map('n', '<c-h>', '<c-w>h')
map('n', '<c-j>', '<c-w>j')
map('n', '<c-k>', '<c-w>k')
map('n', '<c-l>', '<c-w>l')
map('n', '<leader>l', ':nohlsearch | lclose | cclose<CR>')
map('n', '<leader>u', ':Undotree<CR>')
map('n', '<leader>e', vim.diagnostic.open_float)
map('n', '[g', function() vim.diagnostic.jump({ count = -1 }) end)
map('n', ']g', function() vim.diagnostic.jump({ count = 1 }) end)

map('i', '<CR>', function()
  return vim.fn.pumvisible() ~= 0 and vim.fn.complete_info({ 'selected' }).selected ~= -1 and '<C-y>' or '<CR>'
end, { expr = true })
map('i', '<Tab>', function() return vim.fn.pumvisible() ~= 0 and '<C-n>' or '<Tab>' end, { expr = true })
map('i', '<S-Tab>', function() return vim.fn.pumvisible() ~= 0 and '<C-p>' or '<S-Tab>' end, { expr = true })

autocmd('FileType', {
  pattern = { 'c', 'd' },
  callback = function() vim.bo.commentstring = '// %s' end,
})

---------------------------------------------------------------- Case coercion

-- `crs` snake_case, `crm` MixedCase, `crc` camelCase, `cru` UPPER_CASE,
-- `cr-` dash-case, `cr.` dot.case on the word under the cursor.
local function coerce(kind)
  if vim.fn.search([[\k]], 'cW', vim.fn.line('.')) == 0 then return end
  local words = {}
  local s = vim.fn.expand('<cword>'):gsub('(%l)(%u)', '%1_%2'):gsub('(%u)(%u%l)', '%1_%2')
  for w in s:gmatch('[^_%-%.]+') do table.insert(words, w:lower()) end
  local cap = function(w) return w:sub(1, 1):upper() .. w:sub(2) end
  local out
  if kind == 's' then out = table.concat(words, '_')
  elseif kind == 'u' then out = table.concat(words, '_'):upper()
  elseif kind == '-' then out = table.concat(words, '-')
  elseif kind == '.' then out = table.concat(words, '.')
  else
    out = table.concat(vim.tbl_map(cap, words))
    if kind == 'c' then out = out:sub(1, 1):lower() .. out:sub(2) end
  end
  vim.cmd.normal({ 'ciw' .. out, bang = true })
end
for _, k in ipairs({ 's', 'm', 'c', 'u', '-', '.' }) do
  map('n', 'cr' .. k, function() coerce(k) end)
end

---------------------------------------------------------------- File and git commands

vim.api.nvim_create_user_command('Rename', function(arg)
  local old = vim.fn.expand('%:p')
  vim.cmd.saveas(vim.fn.fnameescape(arg.args))
  if old ~= '' then
    vim.fn.delete(old)
    vim.cmd.bwipeout(vim.fn.fnameescape(old))
  end
end, { nargs = 1, complete = 'file' })

vim.api.nvim_create_user_command('Remove', function()
  local file = vim.fn.expand('%:p')
  if file ~= '' then vim.fn.delete(file) end
  vim.cmd('bdelete!')
end, {})

local function git(...)
  local out = vim.fn.systemlist({ 'git', '-C', vim.fn.expand('%:p:h'), ... })
  if vim.v.shell_error ~= 0 then return nil, table.concat(out, '\n') end
  return vim.trim(table.concat(out, '\n'))
end

-- Annotate the current file with `git blame` in a scroll-bound split.
vim.api.nvim_create_user_command('Blame', function()
  local file, lnum, src = vim.fn.expand('%:p'), vim.fn.line('.'), vim.api.nvim_get_current_win()
  local out = vim.fn.systemlist({ 'git', '-C', vim.fn.expand('%:p:h'), 'blame', '--date=short', '--contents', '-', '--', file },
    vim.list_extend(vim.api.nvim_buf_get_lines(0, 0, -1, false), { '' }))
  if vim.v.shell_error ~= 0 then return err(table.concat(out, '\n')) end
  vim.wo.scrollbind, vim.wo.cursorbind = true, true
  vim.cmd('leftabove vnew')
  vim.api.nvim_buf_set_lines(0, 0, -1, false, vim.tbl_map(function(l) return l:match('^.-%s%d+%)') or l end, out))
  vim.bo.buftype, vim.bo.bufhidden, vim.bo.modifiable = 'nofile', 'wipe', false
  vim.api.nvim_create_autocmd('BufWipeout', {
    buffer = 0,
    once = true,
    callback = function()
      if vim.api.nvim_win_is_valid(src) then vim.wo[src].scrollbind, vim.wo[src].cursorbind = false, false end
    end,
  })
  vim.wo.scrollbind, vim.wo.cursorbind, vim.wo.wrap, vim.wo.number, vim.wo.relativenumber = true, true, false, false, false
  vim.cmd('vertical resize ' .. math.min(60, vim.fn.max(vim.fn.map(vim.fn.getline(1, '$'), 'strdisplaywidth(v:val)')) + 1))
  vim.cmd(tostring(lnum))
  vim.cmd('syncbind')
end, {})

-- Copy a git forge link to the current line or visual range, and open it.
local function urlencode(str)
  return (str:gsub('[^%w%-._~/]', function(c) return ('%%%02X'):format(c:byte()) end))
end
vim.api.nvim_create_user_command('GitWebUiUrlCopy', function(arg)
  local path, origin, commit, e
  path, e = git('-c', 'core.quotePath=false', 'ls-files', '--full-name', '--', vim.fn.expand('%:p'))
  if not path then return err(e) end
  if path == '' then return err('File is not tracked by git') end
  origin, e = git('remote', 'get-url', 'origin')
  if not origin then return err(e) end
  commit = assert(git('rev-parse', 'HEAD'))
  path = urlencode(path)
  local l1, l2 = arg.line1, arg.line2

  local host, repo = origin:match('^[%w._-]+@([^:/]+):(.+)$')
  if not host then host, repo = origin:match('^%a+://([^/]+)/(.+)$') end
  if not host then return err('Unrecognized remote URL: ' .. origin) end
  host = host:gsub('^.*@', ''):gsub(':%d+$', '')
  repo = repo:gsub('/$', ''):gsub('%.git$', '')

  local url
  local az_org, az_project, az_repo = repo:match('^v3/([^/]+)/([^/]+)/([^/]+)$')
  if host == 'ssh.dev.azure.com' and az_org then
    repo = ('%s/%s/_git/%s'):format(az_org, az_project, az_repo)
    host = 'dev.azure.com'
  end
  if host == 'dev.azure.com' and repo:match('/_git/') then
    -- Azure DevOps treats the end line as exclusive.
    url = ('https://%s/%s?lineStartColumn=1&lineStyle=plain&_a=contents&version=GC%s&path=/%s&line=%d&lineEnd=%d')
      :format(host, repo, commit, path, l1, l2 + 1)
  elseif host:match('github') then
    url = ('https://%s/%s/blob/%s/%s#L%d-L%d'):format(host, repo, commit, path, l1, l2)
  else
    return err('Hosting provider not supported: ' .. origin)
  end
  vim.fn.setreg('+', url)
  vim.ui.open(url)
end, { range = true })
map('n', '<leader>x', ':GitWebUiUrlCopy<CR>')
map('x', '<leader>x', ':GitWebUiUrlCopy<CR>')

-- Format a JSON snippet in place with `jq`.
vim.api.nvim_create_user_command('JqFmt', function(arg)
  local input = vim.api.nvim_buf_get_lines(0, arg.line1 - 1, arg.line2, true)
  local output = vim.fn.systemlist('jq -M', input)
  if vim.v.shell_error ~= 0 then return err(table.concat(output, '\n')) end
  vim.api.nvim_buf_set_lines(0, arg.line1 - 1, arg.line2, true, output)
end, { range = true })
map({ 'n', 'x' }, '<leader>j', ':JqFmt<CR>')

---------------------------------------------------------------- LSP

vim.lsp.config('lua_ls', {
  cmd = { 'lua-language-server' },
  filetypes = { 'lua' },
  root_markers = { '.luarc.json', '.git' },
  settings = {
    Lua = {
      runtime = { version = 'LuaJIT' },
      diagnostics = { globals = { 'vim' } },
      workspace = { library = { vim.env.VIMRUNTIME } },
      telemetry = { enable = false },
    },
  },
})
vim.lsp.config('ts_ls', {
  cmd = { 'typescript-language-server', '--stdio' },
  filetypes = { 'javascript', 'javascriptreact', 'typescript', 'typescriptreact' },
  root_markers = { 'tsconfig.json', 'package.json', '.git' },
})
vim.lsp.config('clangd', {
  cmd = { 'clangd' },
  filetypes = { 'c', 'cpp' },
  root_markers = { '.clang-format', 'compile_commands.json', '.git' },
})
vim.lsp.config('gopls', {
  cmd = { 'gopls' },
  filetypes = { 'go', 'gomod' },
  root_markers = { 'go.mod', '.git' },
  settings = { gopls = { buildFlags = { "-tags='sqlite'" }, directoryFilters = { '-**/out' } } },
})
vim.lsp.config('rust_analyzer', {
  cmd = { 'rust-analyzer' },
  filetypes = { 'rust' },
  root_markers = { 'Cargo.toml', '.git' },
  settings = { ['rust-analyzer'] = { cargo = { features = 'all' } } },
})
vim.lsp.config('dtrace', {
  cmd = { vim.fn.expand('~/my-code/dtrace-rs/target/debug/examples/cli'), 'lsp' },
  filetypes = { 'd' },
})
vim.lsp.enable({ 'lua_ls', 'ts_ls', 'clangd', 'gopls', 'rust_analyzer', 'dtrace' })

local format_on_save = { c = true, cpp = true, d = true, go = true, odin = true, rust = true, typescript = true, typescriptreact = true }

local function organize_imports(client, buf)
  local params = vim.lsp.util.make_range_params(0, client.offset_encoding)
  params.context = { only = { 'source.organizeImports' }, diagnostics = {} }
  local res = client:request_sync('textDocument/codeAction', params, 1000, buf)
  for _, action in ipairs(res and res.result or {}) do
    if action.edit then vim.lsp.util.apply_workspace_edit(action.edit, client.offset_encoding) end
  end
end

vim.api.nvim_create_autocmd('LspAttach', {
  group = vim.api.nvim_create_augroup('UserLsp', {}),
  callback = function(ev)
    local client = assert(vim.lsp.get_client_by_id(ev.data.client_id))
    local buf = ev.buf

    if client:supports_method('textDocument/completion') then
      vim.lsp.completion.enable(true, client.id, buf, { autotrigger = true })
    end

    -- Neovim maps K, gra, gri, grn, grr, grt and gO by default.
    local opts = { buffer = buf }
    map('n', 'gD', vim.lsp.buf.declaration, opts)
    map('n', 'gd', vim.lsp.buf.definition, opts)
    map('n', 'gi', vim.lsp.buf.implementation, opts)
    map({ 'n', 'x' }, '<leader>f', vim.lsp.buf.format, opts)

    if format_on_save[vim.bo[buf].filetype] and client:supports_method('textDocument/formatting') then
      vim.api.nvim_create_autocmd('BufWritePre', {
        group = vim.api.nvim_create_augroup(('UserLspFormat_%d_%d'):format(buf, client.id), {}),
        buffer = buf,
        callback = function()
          if client.name == 'gopls' then organize_imports(client, buf) end
          vim.lsp.buf.format({ bufnr = buf, async = false })
        end,
      })
    end

    if client:supports_method('textDocument/documentHighlight') then
      local hl = vim.api.nvim_create_augroup(('UserLspHighlight_%d_%d'):format(buf, client.id), {})
      vim.api.nvim_create_autocmd('CursorHold', { group = hl, buffer = buf, callback = vim.lsp.buf.document_highlight })
      vim.api.nvim_create_autocmd('CursorMoved', { group = hl, buffer = buf, callback = vim.lsp.buf.clear_references })
    end
  end,
})

vim.api.nvim_create_autocmd('LspDetach', {
  group = vim.api.nvim_create_augroup('UserLspDetach', {}),
  callback = function(ev)
    for _, name in ipairs({ 'UserLspFormat_%d_%d', 'UserLspHighlight_%d_%d' }) do
      pcall(vim.api.nvim_del_augroup_by_name, name:format(ev.buf, ev.data.client_id))
    end
  end,
})
