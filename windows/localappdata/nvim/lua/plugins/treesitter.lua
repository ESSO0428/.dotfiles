return {
  {
    -- Highlight, edit, and navigate code
    -- 與 Linux 相同用 main 分支（master 已凍結，不支援 Neovim 0.12）；main 不支援 lazy-load，
    -- 安裝 parser 需要 tree-sitter CLI 與 C 編譯器（見 user/treesitter.lua）
    "nvim-treesitter/nvim-treesitter",
    lazy = false,
    branch = "main",
    version = false,
    build = ":TSUpdate",
    opts = {
      ensure_installed = {
        "bash",
        "c",
        "diff",
        "html",
        "lua",
        "luadoc",
        "markdown",
        "markdown_inline",
        "query",
        "vim",
        "vimdoc",
      },
      -- Autoinstall languages that are not installed
      auto_install = true,
      highlight = {
        enable = true,
        -- Some languages depend on vim's regex highlighting system (such as Ruby) for indent rules.
        additional_vim_regex_highlighting = { "ruby" },
      },
      indent = { enable = true, disable = { "ruby" } },
    },
    config = function(_, opts)
      require("user.treesitter").setup_plugin(opts)
    end,
  },
  {
    "HiPhish/rainbow-delimiters.nvim",
    -- lazy = false,
    event = "User FileOpened",
  },
  {
    "nvim-treesitter/nvim-treesitter-context",
    -- event = { "BufReadPre", "BufNewFile" },
    event = "User FileOpened",
    config = function()
      vim.keymap.set("n", "[a", function()
        require("treesitter-context").go_to_context()
      end, { silent = true, nowait = true })
      require("treesitter-context").setup {
        enable = true, -- Enable this plugin (Can be enabled/disabled later via commands)
        max_lines = 0, -- How many lines the window should span. Values <= 0 mean no limit.
        min_window_height = 0, -- Minimum editor window height to enable context. Values <= 0 mean no limit.
        line_numbers = true,
        multiline_threshold = 20, -- Maximum number of lines to show for a single context
        trim_scope = "outer", -- Which context lines to discard if `max_lines` is exceeded. Choices: 'inner', 'outer'
        mode = "cursor", -- Line used to calculate context. Choices: 'cursor', 'topline'
        -- Separator between context and content. Should be a single character string, like '-'.
        -- When separator is set, the context will only show up when there are at least 2 lines above cursorline.
        separator = nil,
        zindex = 20, -- The Z-index of the context window
        on_attach = nil, -- (fun(buf: integer): boolean) return false to disable attaching
      }
    end,
  },
}
