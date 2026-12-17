return {
  -- Telescope
  { "nvim-telescope/telescope-fzf-native.nvim", build = "make", lazy = true },
  -- Autopairs
  {
    "windwp/nvim-autopairs",
    event = "InsertEnter",
    config = function()
      require("nvim-autopairs").setup {}
    end,
    dependencies = { "nvim-treesitter/nvim-treesitter", "saghen/blink.cmp" },
  },
  {
    -- Lazy loaded by Comment.nvim pre_hook
    "JoosepAlviste/nvim-ts-context-commentstring",
    lazy = true,
  },
  -- SchemaStore
  {
    "b0o/schemastore.nvim",
    lazy = true,
  },
  {
    "RRethy/vim-illuminate",
    event = "User FileOpened",
  },
}
