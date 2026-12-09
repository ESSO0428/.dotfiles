let g:clipboard = {
    \   'name': 'win32yank',
    \   'copy': {
    \       '+': 'win32yank.exe -i --crlf',
    \       '*': 'win32yank.exe -i --crlf',
    \   },
    \   'paste': {
    \       '+': 'win32yank.exe -o --lf',
    \       '*': 'win32yank.exe -o --lf',
    \   },
    \   'cache_enabled': 1,
    \ }


" ==================== Auto load for first time uses ====================
let use_custom_statusline = 0
let use_plugins = 1

set hidden
set noswapfile
set mouse=a
set foldmethod=indent
set foldlevel=99
set hlsearch
set clipboard=unnamedplus
autocmd VimLeave * silent !echo -ne "\e[6 q"
" NOTE: 不寫 syntax enable（Neovim 預設已開啟，Linux 也沒有）：在 Neovim 0.12 的 init 期間執行它會對
" 命令列檔案先做 filetype 偵測，之後讀檔不再觸發 BufRead/BufWinEnter，User FileOpened 就不會觸發，
" 導致 bufferline、breadcrumb、render-markdown 等延遲載入的套件都沒載入

inoremap <a-j> <esc>
inoremap <a-i> <c-p>
inoremap <a-k> <c-n>

set nowarn
set number
set cursorline
" format tab to 4 space
set expandtab
set tabstop=2
set shiftwidth=2
" set shiftwidth=4
set softtabstop=2
" set softtabstop=4
set autoindent


set inccommand=split
set laststatus=3
set splitright
set splitbelow
" NOTE: 不設 noequalalways（與 Linux 相同用預設 equalalways）：noequalalways 讓每次 split 只切目前視窗，
" 40 行高連續 4 次 split 就會 E36: Not enough room（equalalways 會重新平均分配，約 18 次）

hi NonText ctermfg=gray guifg=#414348
hi Visual cterm=reverse gui=reverse
augroup YankHighlight
  autocmd!
  autocmd TextYankPost * silent! lua vim.hl.on_yank({higroup="IncSearch", timeout=200})
augroup END


set guifont=Hack\ Nerd\ Font\ Mono:h10
let mapleader=" "

nnoremap <leader>dft :diffthis<cr>
nnoremap <leader>dfw :diffoff<cr>
nnoremap <leader>dfW :diffoff!<cr>
nnoremap <leader>dfs :set scrollbind!<cr>
nnoremap <leader>dfe :windo set noscrollbind<cr>

autocmd FileType markdown inoremap <buffer> ,, <++>
                        \| noremap <buffer><leader><leader> <Esc>/<++><cr>:nohlsearch<cr>"_c4l
                        \| inoremap <buffer> ,c ```<++>```<cr><cr><++><Esc>2ki<cr><Esc>f>a<cr><Esc>2k$a
                        \| inoremap <buffer> ,f <Esc>/<++><cr>:nohlsearch<cr>"_c4l

let g:SetWrapKeymapExcludeArray = ['minifiles']

" Markdown code block text object
vnoremap <silent> hc :<C-U>call <SID>MdCodeBlockTextObj('i')<cr>
vnoremap <silent> ,c :<C-U>call <SID>MdCodeBlockTextObj('i')<cr>
" vnoremap <silent> o :<C-U>call <SID>MdCodeBlockTextObj('i')<cr>
onoremap <silent> hc :<C-U>call <SID>MdCodeBlockTextObj('i')<cr>
onoremap <silent> ,c :<C-U>call <SID>MdCodeBlockTextObj('i')<cr>
"" onoremap <silent> o :<C-U>call <SID>MdCodeBlockTextObj('i')<cr>
nnoremap <silent> yo :<C-U>call <SID>MdCodeBlockTextObj('i')<cr>y

vnoremap <silent> ac :<C-U>call <SID>MdCodeBlockTextObj('a')<cr>
" vnoremap <silent> O :<C-U>call <SID>MdCodeBlockTextObj('a')<cr>
onoremap <silent> ac :<C-U>call <SID>MdCodeBlockTextObj('a')<cr>
"" onoremap <silent> O :<C-U>call <SID>MdCodeBlockTextObj('a')<cr>
nnoremap <silent> yO :<C-U>call <SID>MdCodeBlockTextObj('a')<cr>y

function! s:MdCodeBlockTextObj(type) abort
  " the parameter type specify whether it is inner text objects or arround
  " text objects.
  let start_row = searchpos('\s*```', 'bn')[0]
  let end_row = searchpos('\s*```', 'n')[0]

  " Check if valid positions are found
  if start_row == 0 || end_row == 0 || start_row >= end_row
    return
  endif

  if a:type ==# 'i'
    let start_row += 1
    let end_row -= 1
  endif
  " echo a:type start_row end_row

  call setpos("'<", [0, start_row, 1, 0])
  call setpos("'>", [0, end_row, 1, 0])
  execute 'normal! `<V`>'
endfunction
nnoremap Q :qa<CR>
nnoremap S :w<CR>
nnoremap sa :wa<CR>
" Open the vimrc file anytime

" Undo operations
" colemak keyboard
" noremap l u
" normal keyboard
nmap u <Nop>
nnoremap z u
" Insert Key
noremap h i
noremap H I

" remap z relationship keymaps
nnoremap <leader>z z

" Copy to system clipboard
vnoremap Y "+y
nnoremap Y y$
nnoremap <silent>gy :let @+ = expand('%:p')<CR>

" H M L
nnoremap g{ H
nnoremap g} L
vnoremap g{ H
vnoremap g} L

" Search
nnoremap <leader><cr> :nohlsearch<CR>

" Folding
nnoremap <silent> <LEADER>o za
nnoremap <silent> <LEADER>Oa zM
nnoremap <silent> <LEADER>Od zR

vnoremap <silent> <LEADER>o za
vnoremap <silent> <LEADER>Oa zC
vnoremap <silent> <LEADER>Od zO

nnoremap <silent> [{ zk
nnoremap <silent> ]} zj
nnoremap <silent> <c-HOME> zk
nnoremap <silent> <c-END> zj
nnoremap <silent> <a-[> zk
nnoremap <silent> <a-]> zj

" move line
nnoremap <silent><a-Up> :m -2<CR>
nnoremap <silent><a-Down> :m +1<CR>
vnoremap <silent><a-Up> :m '<-2<CR>gv=gv
vnoremap <silent><a-Down> :m '>+1<CR>gv=gv

" remap undo, insert new line
nnoremap o o<ESC>
nnoremap u O<ESC>
nnoremap O <Nop>
nnoremap O dd

nnoremap u O<ESC>
nnoremap U "_ddk
" noremap <c-y> yyp
nnoremap <a-i> <c-u>
nnoremap <a-k> <c-d>
nnoremap <a--> <c-o>
nnoremap <a-=> <c-i>
nnoremap <c-d> yyp
" nmap < <<CR>
" nmap > ><CR>
nnoremap x "_x
nnoremap <leader>d "_d
nnoremap <leader>D "_D
nnoremap <leader>c "_c
nnoremap <leader>C "_C
vnoremap <leader>d "_d
nnoremap <leader>dD "_dd
vnoremap <leader>D "_D
vnoremap <leader>c "_c
vnoremap <leader>C "_C

" nnoremap <c-n> <tab>
nnoremap <Tab> >>_
nnoremap <S-Tab> <<_
inoremap <S-Tab> <C-D>
" inoremap <S-Tab> <CD>
vnoremap <Tab> >gv
vnoremap < <gv
vnoremap > >gv
vnoremap <S-Tab> <gv
vnoremap <leader><c-c> "+y
vnoremap <leader><c-x> "+d
nnoremap gj J
vnoremap gj J
nnoremap <a-a> <c-x>
nnoremap <a-d> <c-a>
" ==================== spell ====================
nnoremap s,G zG
nnoremap s,g zg
nnoremap s,w zw
nnoremap s,W zW
nnoremap s,uw zuw
nnoremap s,ug zug
nnoremap s,uW zuW
nnoremap s,uG zuG
nnoremap s,= z=
vnoremap s,G zG
vnoremap s,g zg
vnoremap s,w zw
vnoremap s,W zW
vnoremap s,uw zuw
vnoremap s,ug zug
vnoremap s,uW zuW
vnoremap s,uG zuG
vnoremap s,= z=
" ===
nnoremap <silent> <a-m> :set list!<cr>

nnoremap <a-v> <c-v>

" inoremap <c-v> <c-r>+
" cnoremap <c-v> <c-r>+
" nnoremap <c-v> p
function! PasteWithoutTrailingNewline(mode) abort
  let l:original = @+
  let @+ = substitute(@+, '\n$', '', 'g')

  if a:mode ==# 'i'
    let l:clean = @+
    call setreg('+', l:clean)
    call feedkeys("\<c-\>\<c-o>\"+gP", 'i')
    call setreg('+', l:clean)
    return ""
  else
    normal! p
  endif

  let @+ = l:original
endfunction
if has('gui_running')
  " Ref: $VIMRUNTIME/mswin.vim
  if has("clipboard")
    map <silent><C-V> :<C-U>call PasteWithoutTrailingNewline("n")<CR>
    cmap <C-V> <C-R>+
    " exe 'inoremap <script> <C-V> <C-G>u' . paste#paste_cmd['i']
    inoremap <expr> <C-V> PasteWithoutTrailingNewline("i")
    " exe 'vnoremap <script> <C-V> ' . paste#paste_cmd['v']
    vnoremap <script> <C-V> p
  else
    noremap <C-V> gP
    inoremap <C-V> <C-R>"
  endif
endif
" nnoremap <c-o> <c-e>
" nnoremap <c-u> <c-y>
nnoremap <c-o> <c-f>
nnoremap <c-u> <c-b>
" ==================== Cursor Movement ====================
" New cursor movement (the default arrow keys are used for resizing windows)
"     ^
"     i
" < j   l >
"     k
"     v
" normal keyborad
nnoremap <silent> i k
nnoremap <silent> j h
nnoremap <silent> k j
" visual keyborad
" nowait (solution for the delay problem when plugin conflict)
vnoremap <silent><nowait> i k
vnoremap <silent><nowait> j h
vnoremap <silent><nowait> k j

" normal keyborad
noremap <silent> gi gk
noremap <silent> gk gj
" visual keyborad
vnoremap <silent> gi gk
vnoremap <silent> gk gj

" remap gi (go to last insert position)
noremap <silent> ss gi

" 覆蓋 i, k 成 gk, gj 
" noremap <silent> i gk
" noremap <silent> k gj

" U/E keys for 5 times u/e (faster navigation)
" colemak keyborad
" noremap <silent> U 5k
" noremap <silent> E 5j

" normal keyborad
noremap <silent> I 5k
noremap <silent> K 5j
" visual keyborad
vnoremap <silent> I 5k
vnoremap <silent> K 5j

" 覆蓋 I, K 成 5gk, 5gj 
" noremap <silent> I 5gk
" noremap <silent> K 5gj

" N key: go to the start of the line
" colemak keyborad
" noremap <silent> N 0

" normal keyborad
nnoremap <silent> J 0
" visual keyborad
vnoremap <silent> J 0

" I key: go to the end of the line
" colemak keyborad
" noremap <silent> I $

" normal keyborad
nnoremap <silent> L $
" visual keyborad
vnoremap <silent> L $

" noremap <silent> J g0
" noremap <silent> L g$

" Faster insert to normal mode
" inoremap <a-j> <esc>
inoremap <a-J> <esc>
nnoremap <a-J> <nop>
" ==================== Insert Mode Cursor Movement ====================
inoremap <a-n> <Up>
inoremap <a-m> <Down>
inoremap <a-,> <Left>
inoremap <a-.> <Right>

" ==================== buffer control =======================
nnoremap <c-j> :bprevious<CR>
nnoremap <c-l> :bnext<CR>
nnoremap <c-w> :bd<CR>
nnoremap <LEADER><c-w> :bd!<CR>
nnoremap <LEADER>d<c-w> :bd!<CR>


" ==================== Window management ====================
" Use <space> + new arrow keys for moving the cursor around windows
" colemak keyboard
" noremap <LEADER>w <C-w>w
" if version >= 801
"   tnoremap <c-n> <C-w>N
" endif  

" noremap <LEADER>u <C-w>k
" noremap <LEADER>e <C-w>j
" noremap <LEADER>n <C-w>h
" noremap <LEADER>i <C-w>l
nnoremap qf <C-w>o
" normal keyboard
nnoremap <LEADER>i <C-w>k
nnoremap <LEADER>k <C-w>j
nnoremap <LEADER>j <C-w>h
nnoremap <LEADER>l <C-w>l

nnoremap <LEADER>J <C-w>t
nnoremap <LEADER>n <C-w><C-p>

" Disable the default s key
nnoremap s <nop>
" split the screens to up (horizontal), down (horizontal), left (vertical), right (vertical)
" colemak keyboard
" noremap su :set nosplitbelow<CR>:split<CR>:set splitbelow<CR>
" noremap se :set splitbelow<CR>:split<CR>
" noremap sn :set nosplitright<CR>:vsplit<CR>:set splitright<CR>
" noremap si :set splitright<CR>:vsplit<CR>

" normal keyboard
nnoremap <silent> si :set nosplitbelow<CR>:split<CR>:set splitbelow<CR>
nnoremap <silent> sk :set splitbelow<CR>:split<CR>
nnoremap <silent> sj :set nosplitright<CR>:vsplit<CR>:set splitright<CR>
nnoremap <silent> sl :set splitright<CR>:vsplit<CR>

" Resize splits with arrow keys
nnoremap <up> :res -5<CR>
nnoremap <down> :res +5<CR>
nnoremap <left> :vertical resize-5<CR>
nnoremap <right> :vertical resize+5<CR>
" Place the two screens up and down
nnoremap sh <C-w>t<C-w>K
" Place the two screens side by side
nnoremap sv <C-w>t<C-w>H
" Rotate screens
nnoremap srh <C-w>b<C-w>K
nnoremap srv <C-w>b<C-w>H
" Press <SPACE> + q to close the window below the current window
nnoremap <silent> <leader>q :q<CR>


" ==================== Tab management ====================
" Create a new tab with tu
nnoremap <a-'> :tab split<CR>
nnoremap <a-,> :tabprevious<CR>
nnoremap <a-.> :tabnext<CR>
nnoremap <C-Left> :-tabmove<CR>
nnoremap <C-Right> :+tabmove<CR>
nnoremap <a-\> :tabclose<CR>


" ==================== Other useful stuff ====================
" Open a new instance of st with the cwd
" nnoremap \t :tabe<CR>:-tabmove<CR>:term sh -c 'st'<CR><C-\><C-N>:q<CR>
" Opening a terminal window
nnoremap <silent> <c-\> :split \| term<CR>
tnoremap <c-n> <c-\><c-n>
" nnoremap <LEADER>b- :b#<CR>
nnoremap <a-`> :b#<CR>


" set wrap
set nowrap


function! SetWrapKeymaps()
  if index(g:SetWrapKeymapExcludeArray, &ft) >= 0
    return
  endif
  if exists('b:venn_enabled') && b:venn_enabled
    return
  endif
  if &wrap
    " 如果 wrap 為 true
    nnoremap <buffer><silent> i gk
    nnoremap <buffer><silent> k gj
    nnoremap <buffer><silent> I 5gk
    nnoremap <buffer><silent> K 5gj
    nnoremap <buffer><silent> J g0
    nnoremap <buffer><silent> L g$

    " vnoremap <buffer><silent> i gk
    " vnoremap <buffer><silent> k gj
    " vnoremap <buffer><silent> I 5gk
    " vnoremap <buffer><silent> K 5gj
    " vnoremap <buffer><silent> J g0
    " vnoremap <buffer><silent> L g$
    " nowait (solution for the delay problem when plugin conflict)
    vnoremap <buffer><silent><nowait> i gk
    vnoremap <buffer><silent><nowait> k gj
    vnoremap <buffer><silent><nowait> I 5gk
    vnoremap <buffer><silent><nowait> K 5gj
    vnoremap <buffer><silent><nowait> J g0
    vnoremap <buffer><silent><nowait> L g$
  else
    " 如果 wrap 為 false
    nnoremap <buffer><silent> i k
    nnoremap <buffer><silent> k j
    nnoremap <buffer><silent> I 5k
    nnoremap <buffer><silent> K 5j
    nnoremap <buffer><silent> J 0
    nnoremap <buffer><silent> L $

    " vnoremap <buffer><silent> i k
    " vnoremap <buffer><silent> k j
    " vnoremap <buffer><silent> I 5k
    " vnoremap <buffer><silent> K 5j
    " vnoremap <buffer><silent> J 0
    " vnoremap <buffer><silent> L $
    " nowait (solution for the delay problem when plugin conflict)
    vnoremap <buffer><silent><nowait> i k
    vnoremap <buffer><silent><nowait> k j
    vnoremap <buffer><silent><nowait> I 5k
    vnoremap <buffer><silent><nowait> K 5j
    vnoremap <buffer><silent><nowait> J 0
    vnoremap <buffer><silent><nowait> L $
  endif
endfunction

" 每次切換緩衝區或打開新文件時執行 SetWrapKeymaps 函數
autocmd BufEnter * call SetWrapKeymaps()
autocmd OptionSet wrap call SetWrapKeymaps()

function! SendInputMethodCommandToLocal(mode)
  " NOTE: 這裡引入 exclude filetpe 排除 im-select 在 nvimtree 和 telescope 交互時的會造成的 window-picker 的開檔錯誤
  if &ft == 'TelescopePrompt'
    return
  endif
  " 根據模式構建命令
  if a:mode == "insert"
    let command = ["im-select.exe", "com.apple.keylayout.ABC"]
  else
    let command = ["im-select.exe", "1033"]
  endif
  " NOTE: 修改原先的 system 成 jobstart，以避免阻塞 vim (這樣即使是 1 秒的 nc 也不會影響 vim 的使用體驗
  call jobstart(command, {'detach': v:true})
endfunction

autocmd InsertEnter * call SendInputMethodCommandToLocal("insert")
autocmd InsertLeave * call SendInputMethodCommandToLocal("normal")
autocmd FocusGained * call SendInputMethodCommandToLocal("normal")

" === window move ===
nnoremap <a-e>l :wincmd r<CR>
nnoremap <a-e><Right> :wincmd r<CR>
nnoremap <a-e>j :wincmd H<CR>
nnoremap <a-e><Left> :wincmd H<CR>
nnoremap <a-e>i :wincmd K<CR>
nnoremap <a-e><Up> :wincmd K<CR>
nnoremap <a-e>k :wincmd j<CR>
nnoremap <a-e><Down> :wincmd j<CR>

" === gf control ===
autocmd BufEnter * if expand('%') != '' | set path=.,%:h | endif
nnoremap sF <c-w>F
nnoremap sf <c-w>f
nnoremap sgk <c-w>f
nnoremap sgl <c-w>vgf
nnoremap sgF <c-w>gF
nnoremap sgf <c-w>gf

" === change path ===
let g:WorkDirectoryPath = getcwd()
nnoremap <silent> <a-BS> :cd ../<CR>
nnoremap <silent> <leader><a-BS> :cd %:p:h<cr>
nnoremap <silent> <leader>r<a-BS> :execute ':cd ' . g:WorkDirectoryPath<cr>

function DeleteHiddenBuffers() " Vim with the 'hidden' option
  let tpbl=[]
  call map(range(1, tabpagenr('$')), 'extend(tpbl, tabpagebuflist(v:val))')
  for buf in filter(range(1, bufnr('$')), 'bufexists(v:val) && index(tpbl, v:val)==-1')
    silent execute 'bwipeout' buf
  endfor
endfunction
command! DeleteHiddenBuffers call DeleteHiddenBuffers()
nnoremap <leader>bc :DeleteHiddenBuffers<cr>

if exists('$TMUX')
  let &t_SI = "\<Esc>Ptmux;\<Esc>\e[5 q\<Esc>\\"
  let &t_EI = "\<Esc>Ptmux;\<Esc>\e[2 q\<Esc>\\"
else
  let &t_SI = "\e[5 q"
  let &t_EI = "\e[2 q"
endif


" nnoremap <leader>rc :e $HOME/AppData/Local/nvim/init.vim<CR>

source $HOME/AppData/Local/nvim/.vim/vim/explorer.vim
" source $HOME/AppData/Local/nvim/.vim/vim/buffer.vim
