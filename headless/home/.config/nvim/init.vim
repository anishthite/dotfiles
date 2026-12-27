" Headless Macs. install.sh --headless puts the plugins in
" ~/.local/share/nvim/site/pack/headless/start, so there is no plugin manager.
filetype plugin indent on
syntax on
set termguicolors
set background=dark
set autoindent hlsearch ruler number cursorline
set tabstop=4 shiftwidth=4 expandtab
set mouse=a
set clipboard+=unnamedplus
silent! colorscheme base16-synth-midnight-dark

let mapleader = ","
nmap <leader>nt :NERDTree<cr>

" coc needs node; without it, stay quiet
if !executable('node')
  let g:did_coc_loaded = 1
else
  function! s:check_back_space() abort
    let col = col('.') - 1
    return !col || getline('.')[col - 1] =~ '\s'
  endfunction
  inoremap <silent><expr> <Tab>
        \ coc#pum#visible() ? coc#pum#next(1) :
        \ <SID>check_back_space() ? "\<Tab>" :
        \ coc#refresh()
endif
