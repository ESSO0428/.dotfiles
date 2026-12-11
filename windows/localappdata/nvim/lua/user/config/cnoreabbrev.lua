vim.api.nvim_create_user_command('Code', 'silent! lua code(<q-args>, "<bang>" == "!")', { nargs = "*", bang = true })
vim.api.nvim_create_user_command('Rcode', 'silent! lua rcode(<q-args>, "<bang>" == "!")', { nargs = "*", bang = true })
