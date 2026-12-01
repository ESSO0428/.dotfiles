-- 與 Linux 的 user/keymappings/whichkey.lua 相同結構：Nvim.which_key 由
-- which-key.nvim 的 config 透過 user.builtin.which-key.load() 載入。
-- 目前只收錄 Windows 有安裝的套件；之後從 Linux 版搬項目時直接貼進來即可。
-- NOTE: Linux 的 <leader>gD（DiffviewFileHistory %）在 Windows 已綁給 LSP declaration
-- （user/keymappings/lsp.lua），故不搬。
Nvim.which_key = {
  { "<leader>gm", "<cmd>Flogsplit<cr>", desc = "Flogsplit" },
  { "<leader>ge", "<cmd>DiffviewOpen<cr>", desc = "Diffview Open" },
  { "<leader>gq", "<cmd>DiffviewClose<cr>", desc = "Diffview Close" },
  { "<leader>gv", "<cmd>DiffviewFileHistory<cr>", desc = "Diffview History" },
  { "<leader>gj", "<cmd>Floggit blame<cr>", desc = "Floggit blame" },
}
