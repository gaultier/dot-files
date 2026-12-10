" Plugin-free config for Vim 9.1. The Neovim equivalent is ~/.config/nvim/init.lua.
" Vim has no built-in LSP, so formatting uses external tools and navigation
" uses tags, :grep and the quickfix list.

set encoding=utf-8
scriptencoding utf-8

filetype plugin indent on
syntax enable

let g:mapleader = ' '

let s:missing = filter(['rg', 'git', 'jq', 'goimports', 'rustfmt', 'clang-format', has('mac') ? 'open' : 'xdg-open'],
      \ '!executable(v:val)')
if !empty(s:missing)
  autocmd VimEnter * ++once echohl WarningMsg | echomsg 'Not found in PATH: ' .. join(s:missing, ', ') | echohl None
endif

set autocomplete
set autoread
set autowrite
set background=light
set belloff=all
set clipboard^=unnamed,unnamedplus
set cmdheight=2
set complete=.,w,b,u
set completeopt=menu,menuone,noselect,fuzzy
set expandtab
set fillchars=stlnc:-,vert:│
set findfunc=FindFiles
set grepformat=%f:%l:%c:%m
set grepprg=rg\ --vimgrep
set hidden
set history=10000
set hlsearch
set ignorecase
set incsearch
set laststatus=2
set matchpairs+=<:>
set nomodeline
set mouse=a
set noswapfile
set nowritebackup
set number
set pumheight=10
set relativenumber
set scrolloff=5
set shiftwidth=0
set shortmess+=c
set smartcase
set splitbelow
set splitright
set statusline=%#LineNr#%F:%l:%c:%o\ │\ %=%=\ │\ %p%%
set tabstop=2
set termguicolors
set ttimeoutlen=50
set undodir=~/.vim/undo//
set undofile
set wildmode=noselect:lastused,full
set wildoptions=pum,fuzzy

if !isdirectory(expand('~/.vim/undo'))
  call mkdir(expand('~/.vim/undo'), 'p', 0o700)
endif

colorscheme retrobox
highlight Comment cterm=italic gui=italic
highlight clear SignColumn
highlight VertSplit cterm=NONE gui=NONE

packadd! comment
packadd! matchit

augroup user
  autocmd!
  autocmd BufRead,BufNewFile *.nasm setfiletype asm
  autocmd BufRead,BufNewFile *.dtrace setfiletype awk
  autocmd FileType c,d setlocal commentstring=//\ %s
  autocmd CmdlineEnter : let s:files = v:none
  autocmd CmdlineChanged : if getcmdline() =~# '^\s*\%(fin\%[d]\|b\a*\)\s' | call wildtrigger() | endif
  autocmd BufWritePre *.go,*.rs,*.c,*.cpp,*.h call s:Format(s:Formatter())
augroup END

" -------------------------------------------------------------- Find and grep

" `:find` matches fuzzily against every file `rg` lists, like a fuzzy finder.
let s:files = v:none
function! FindFiles(arg, cmdcomplete) abort
  if s:files is v:none
    let s:files = systemlist('rg --files --hidden --glob "!.git"')
  endif
  return a:arg ==# '' ? s:files : matchfuzzy(s:files, a:arg)
endfunction

command! -nargs=+ -complete=file Rg silent grep! <args> | copen | redraw!

" -------------------------------------------------------------- Mappings

nnoremap <leader>el :vsplit $MYVIMRC<CR>
nnoremap <leader>sl :source $MYVIMRC<CR>
nnoremap <c-p> :find<space>
nnoremap <c-g> :silent grep! -w <cword> \| copen \| redraw!<CR>
nnoremap <leader>cp :let @+ = expand("%:p")<CR>
nnoremap <leader>cr :let @+ = expand("%")<CR>
nnoremap <leader>cf :let @+ = expand("%:t")<CR>
nnoremap <leader>m :let @+ = expand("%") . ":" . line(".")<CR>
nnoremap <c-h> <c-w>h
nnoremap <c-j> <c-w>j
nnoremap <c-k> <c-w>k
nnoremap <c-l> <c-w>l
nnoremap <leader>l :nohlsearch \| lclose \| cclose<CR>
nnoremap [q :cprevious<CR>
nnoremap ]q :cnext<CR>
nnoremap [l :lprevious<CR>
nnoremap ]l :lnext<CR>
nnoremap [b :bprevious<CR>
nnoremap ]b :bnext<CR>
nnoremap <leader>f :call <SID>Format(<SID>Formatter())<CR>

inoremap <expr> <CR> pumvisible() && complete_info(['selected']).selected != -1 ? "\<C-y>" : "\<CR>"
inoremap <expr> <Tab> pumvisible() ? "\<C-n>" : "\<Tab>"
inoremap <expr> <S-Tab> pumvisible() ? "\<C-p>" : "\<S-Tab>"

" -------------------------------------------------------------- Formatting

" A popup stays visible after the message that :write prints.
function! s:Error(msg) abort
  echohl ErrorMsg | echomsg a:msg | echohl None
  call popup_notification(split(a:msg, "\n"), #{highlight: 'ErrorMsg', time: 5000})
endfunction

function! s:Formatter() abort
  let file = expand('%:p')
  if &filetype ==# 'go'
    return 'goimports -srcdir ' .. shellescape(file)
  elseif &filetype ==# 'rust'
    let dir = escape(fnamemodify(file, ':h'), ' ,') .. ';'
    let cargo = findfile('Cargo.toml', dir)
    let edition = cargo ==# '' ? '' : matchstr(get(filter(readfile(cargo), 'v:val =~# ''^edition\s*='''), 0, ''), '"\zs\d\+\ze"')
    let config = findfile('rustfmt.toml', dir)
    let config = config !=# '' ? config : findfile('.rustfmt.toml', dir)
    return 'rustfmt --emit stdout --edition ' .. (edition ==# '' ? '2021' : edition)
          \ .. (config ==# '' ? '' : ' --config-path ' .. shellescape(fnamemodify(config, ':p')))
  elseif &filetype ==# 'c' || &filetype ==# 'cpp'
    return 'clang-format --assume-filename=' .. shellescape(file)
  endif
  return ''
endfunction

" Replace the buffer with the output of `cmd`, keeping it intact on failure.
function! s:Format(cmd) abort
  if a:cmd ==# '' || !executable(split(a:cmd)[0])
    return
  endif
  let errfile = tempname()
  let out = systemlist(a:cmd .. ' 2>' .. shellescape(errfile), getline(1, '$') + [''])
  let errors = filereadable(errfile) ? join(readfile(errfile), "\n") : ''
  call delete(errfile)
  if v:shell_error
    call s:Error(errors !=# '' ? errors : join(out, "\n"))
    return
  endif
  if out ==# getline(1, '$')
    return
  endif
  let view = winsaveview()
  silent keepjumps call deletebufline('%', len(out) + 1, '$')
  silent keepjumps call setline(1, out)
  call winrestview(view)
endfunction

" -------------------------------------------------------------- Case coercion

" `crs` snake_case, `crm` MixedCase, `crc` camelCase, `cru` UPPER_CASE,
" `cr-` dash-case, `cr.` dot.case on the word under the cursor.
function! s:Coerce(kind) abort
  if search('\k', 'cW', line('.')) == 0
    return
  endif
  let s = substitute(expand('<cword>'), '\(\l\)\(\u\)', '\1_\2', 'g')
  let s = substitute(s, '\(\u\)\(\u\l\)', '\1_\2', 'g')
  let words = map(split(s, '[_.-]\+'), 'tolower(v:val)')
  if a:kind ==# 's'
    let out = join(words, '_')
  elseif a:kind ==# 'u'
    let out = toupper(join(words, '_'))
  elseif a:kind ==# '-' || a:kind ==# '.'
    let out = join(words, a:kind)
  else
    let out = join(map(words, 'toupper(v:val[0]) .. v:val[1:]'), '')
    if a:kind ==# 'c'
      let out = tolower(out[0]) .. out[1:]
    endif
  endif
  execute 'normal! ciw' .. out
endfunction
for s:k in ['s', 'm', 'c', 'u', '-', '.']
  execute printf('nnoremap <silent> cr%s :call <SID>Coerce(%s)<CR>', s:k, string(s:k))
endfor

" -------------------------------------------------------------- File and git commands

command! -nargs=1 -complete=file Rename call s:Rename(<q-args>)
function! s:Rename(new) abort
  let old = expand('%:p')
  execute 'saveas' fnameescape(a:new)
  if old !=# ''
    call delete(old)
    execute 'bwipeout' fnameescape(old)
  endif
endfunction

command! Remove if expand('%:p') !=# '' | call delete(expand('%:p')) | endif | bdelete!

" Returns [output, ok] for a git command run in the current file's directory.
function! s:Git(...) abort
  let out = trim(system('git -C ' .. shellescape(expand('%:p:h')) .. ' ' .. join(map(copy(a:000), 'shellescape(v:val)'))))
  return [out, !v:shell_error]
endfunction

" Annotate the current file with `git blame` in a scroll-bound split.
command! Blame call s:Blame()
function! s:Blame() abort
  let lnum = line('.')
  let src = win_getid()
  let out = systemlist('git -C ' .. shellescape(expand('%:p:h')) .. ' blame --date=short --contents - -- ' .. shellescape(expand('%:p')), getline(1, '$') + [''])
  if v:shell_error
    call s:Error(join(out, "\n"))
    return
  endif
  setlocal scrollbind cursorbind
  leftabove vnew
  call setline(1, map(out, 'matchstr(v:val, ''^.\{-}\s\d\+)'')'))
  setlocal buftype=nofile bufhidden=wipe nomodifiable scrollbind cursorbind nowrap nonumber norelativenumber
  execute 'autocmd BufWipeout <buffer> ++once if win_id2win(' .. src .. ') | call win_execute(' .. src .. ', "setlocal noscrollbind nocursorbind") | endif'
  execute 'vertical resize' min([60, max(map(getline(1, '$'), 'strdisplaywidth(v:val)')) + 1])
  execute lnum
  syncbind
endfunction

" Copy a git forge link to the current line or visual range, and open it.
command! -range GitWebUiUrlCopy call s:GitWebUiUrl(<line1>, <line2>)
function! s:UrlEncode(str) abort
  return substitute(a:str, '[^A-Za-z0-9_.~/-]',
        \ '\=join(map(range(len(submatch(0))), {i, _ -> printf("%%%02X", char2nr(submatch(0)[i]))}), "")', 'g')
endfunction
function! s:GitWebUiUrl(l1, l2) abort
  let [path, ok] = s:Git('-c', 'core.quotePath=false', 'ls-files', '--full-name', '--', expand('%:p'))
  if !ok || path ==# ''
    return s:Error(ok ? 'File is not tracked by git' : path)
  endif
  let [origin, ok] = s:Git('remote', 'get-url', 'origin')
  if !ok
    return s:Error(origin)
  endif
  let commit = s:Git('rev-parse', 'HEAD')[0]
  let path = s:UrlEncode(path)

  let m = matchlist(origin, '^[[:alnum:]._-]\+@\([^:/]\+\):\(.\+\)$')
  if empty(m)
    let m = matchlist(origin, '^\a\+://\([^/]\+\)/\(.\+\)$')
  endif
  if empty(m)
    return s:Error('Unrecognized remote URL: ' .. origin)
  endif
  let host = substitute(substitute(m[1], '^.*@', '', ''), ':\d\+$', '', '')
  let repo = substitute(substitute(m[2], '/$', '', ''), '\.git$', '', '')

  let az = matchlist(repo, '^v3/\([^/]\+\)/\([^/]\+\)/\([^/]\+\)$')
  if host ==# 'ssh.dev.azure.com' && !empty(az)
    let repo = printf('%s/%s/_git/%s', az[1], az[2], az[3])
    let host = 'dev.azure.com'
  endif
  if host ==# 'dev.azure.com' && repo =~# '/_git/'
    " Azure DevOps treats the end line as exclusive.
    let url = printf('https://%s/%s?lineStartColumn=1&lineStyle=plain&_a=contents&version=GC%s&path=/%s&line=%d&lineEnd=%d',
          \ host, repo, commit, path, a:l1, a:l2 + 1)
  elseif host =~# 'github'
    let url = printf('https://%s/%s/blob/%s/%s#L%d-L%d', host, repo, commit, path, a:l1, a:l2)
  else
    return s:Error('Hosting provider not supported: ' .. origin)
  endif
  let @+ = url
  call system((has('mac') ? 'open ' : 'xdg-open ') .. shellescape(url))
endfunction
nnoremap <leader>x :GitWebUiUrlCopy<CR>
xnoremap <leader>x :GitWebUiUrlCopy<CR>

" Format a JSON snippet in place with `jq`.
command! -range JqFmt call s:JqFmt(<line1>, <line2>)
function! s:JqFmt(l1, l2) abort
  let out = systemlist('jq -M', getline(a:l1, a:l2))
  if v:shell_error
    return s:Error(join(out, "\n"))
  endif
  call append(a:l2, out)
  silent call deletebufline('%', a:l1, a:l2)
endfunction
nnoremap <leader>j :JqFmt<CR>
xnoremap <leader>j :JqFmt<CR>
