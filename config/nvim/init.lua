-- Mosaiku: un punto de partida para Neovim. Es tuyo: cámbialo cuanto quieras, las actualizaciones no lo tocan.
vim.g.mapleader = " "
local o = vim.opt
o.number, o.relativenumber, o.cursorline, o.signcolumn = true, true, true, "yes"
o.expandtab, o.shiftwidth, o.tabstop, o.smartindent = true, 4, 4, true
o.ignorecase, o.smartcase = true, true
o.splitright, o.splitbelow, o.scrolloff = true, true, 6
o.undofile, o.confirm = true, true
o.clipboard = "unnamedplus"
o.termguicolors = true

-- los colores salen de tu fondo; al volver a la ventana se ponen al día
pcall(vim.cmd.colorscheme, "mosaiku")
vim.api.nvim_create_autocmd("FocusGained", { callback = function() if vim.g.colors_name == "mosaiku" then vim.cmd.colorscheme("mosaiku") end end })
vim.api.nvim_create_autocmd("TextYankPost", { callback = function() vim.hl.on_yank() end })
vim.keymap.set("n", "<Esc>", "<cmd>nohlsearch<CR>")
vim.keymap.set("n", "<leader>e", "<cmd>Explore<CR>", { desc = "Archivos" })
vim.keymap.set("n", "<leader>w", "<cmd>write<CR>", { desc = "Guardar" })
