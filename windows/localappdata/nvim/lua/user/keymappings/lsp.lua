-- NOTE: opts 必須包在第二個 table（{ rhs, { desc = ... } }），
-- user.builtin.keymappings.set_keymaps 只讀 val[2]，平鋪的 desc/silent/nowait 會被忽略。

-- LSP
Nvim.keys.normal_mode["<leader>gD"] = { vim.lsp.buf.declaration, { desc = "LSP: [G]oto [D]eclaration" } }
Nvim.keys.normal_mode["gh"] = { vim.lsp.buf.hover, { desc = "LSP: documentation hover" } }

-- Nvim.keys.normal_mode["gm"] = { vim.lsp.buf.signature_help, { desc = "LSP: signature help" } }

Nvim.keys.normal_mode["gm"] =
  { "<cmd>lua require('lsp_signature').toggle_float_win()<cr>", { desc = "LSP: signature help" } }
Nvim.keys.normal_mode["g;"] =
  { "<cmd>lua vim.lsp.buf.type_definition()<cr>", { desc = "LSP: Goto type definition" } }
Nvim.keys.normal_mode["gp"] = {
  "<cmd>lua require('goto-preview').goto_preview_type_definition()<cr>",
  { desc = "LSP: Goto type definition (preview)" },
}
Nvim.keys.normal_mode["<leader><a-o>"] = {
  "<cmd>lua require('goto-preview').goto_preview_definition()<cr>",
  { desc = "LSP: [G]oto [D]efinition (preview)" },
}
Nvim.keys.normal_mode["<leader>ua"] =
  { "<cmd>lua require('actions-preview').code_actions()<cr>", { desc = "LSP: Code Action" } }
Nvim.keys.normal_mode["gl"] = {
  function()
    local float = vim.diagnostic.config().float

    if float then
      local config = type(float) == "table" and float or {}
      config.scope = "line"

      vim.diagnostic.open_float(config)
    end
  end,
  { desc = "LSP: Show line diagnostics" },
}

-- Diagnostics
-- TODO: 遷移到 Neovim 0.11 後改用下方 vim.diagnostic.jump 版本（與 Linux 相同），
-- goto_prev / goto_next 在 0.11 已棄用。
Nvim.keys.normal_mode["<"] =
  { vim.diagnostic.goto_prev, { desc = "goto prev diagnostic", silent = true, nowait = true } }
Nvim.keys.normal_mode[">"] =
  { vim.diagnostic.goto_next, { desc = "goto next diagnostic", silent = true, nowait = true } }
-- local function diagnostic_jump(count)
--   vim.diagnostic.jump { count = count, float = true }
-- end
-- Nvim.keys.normal_mode["<"] = {
--   function()
--     diagnostic_jump(-1)
--   end,
--   { desc = "goto prev diagnostic", nowait = true },
-- }
-- Nvim.keys.normal_mode[">"] = {
--   function()
--     diagnostic_jump(1)
--   end,
--   { desc = "goto next diagnostic", nowait = true },
-- }

Nvim.keys.normal_mode["<leader>="] =
  { vim.lsp.buf.format, { desc = "Lsp Buffer Format", silent = true, nowait = true } }
