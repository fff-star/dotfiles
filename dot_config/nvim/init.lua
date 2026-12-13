-- set options
require('config.options')
-- set bindings
require('config.bindings')
-- Keep the parser directory on Neovim's runtime path during the first install.
vim.fn.mkdir(vim.fn.stdpath("data") .. "/site", "p")
-- Auto-install lazy.nvim if not installed and setup plugin manager
require('config.lazy')
