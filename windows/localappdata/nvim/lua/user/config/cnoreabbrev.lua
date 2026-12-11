vim.api.nvim_create_user_command('Code', 'silent! lua code(<q-args>)', { nargs = "*" })
vim.api.nvim_create_user_command('Rcode', 'silent! lua rcode(<q-args>)', { nargs = "*" })
