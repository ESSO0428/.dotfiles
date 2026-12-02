return {
  -- NOTE: The handling of `concealcursor` in LSP hover markdown rendering
  -- was changed after commit 0022a57. The previous behavior allowed
  -- concealed elements to be visible, but the new version hides them
  -- by default.
  -- If you prefer the old behavior in LSP hover windows, check issue #312
  -- for possible workarounds: [#312](https://github.com/MeanderingProgrammer/render-markdown.nvim/issues/312)
  {
    "MeanderingProgrammer/render-markdown.nvim",
    main = "render-markdown",
    opts = {},
    dependencies = { "nvim-tree/nvim-web-devicons" },
    ft = { "markdown", "rmd", "org", "norg" },
    config = function()
      require("user.config.plugins.MarkdownNvim").setup()
    end,
  },
  {
    "iamcco/markdown-preview.nvim",
    build = "cd app && npm install",
    ft = "markdown",
    config = function()
      vim.g.mkdp_auto_start = 1
    end,
  },
  {
    "lukas-reineke/headlines.nvim",
    dependencies = "nvim-treesitter/nvim-treesitter",
    ft = { "markdown", "md", "org", "norg", "rmd" },
    config = function()
      require("user.config.plugins.headline").setup()
    end,
  },
}
