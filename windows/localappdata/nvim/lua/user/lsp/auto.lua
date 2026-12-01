local M = {}

local ft_map = require("user.lsp.lvim_ft_map")
local ft_overrides = require("user.lsp.lvim_ft_overrides")

local configured_servers = {}
local enabled_servers = {}
local pending_installs = {}
local unsupported_servers = {}

local function is_session_loading()
  if vim.g.session_loading == true then
    return true
  end

  local ok_session_utils, session_utils = pcall(require, "session_manager.utils")
  return ok_session_utils and session_utils.session_loading == true
end

local function is_lsp_bootstrap_ready()
  return vim.g.lsp_bootstrap_ready == true
end

local function resolve_servers_for_filetype(filetype)
  local servers = ft_overrides[filetype] or ft_map[filetype] or {}
  local out = {}
  local seen = {}

  for _, server_name in ipairs(servers) do
    if not seen[server_name] then
      seen[server_name] = true
      table.insert(out, server_name)
    end
  end

  return out
end

local function build_server_filetype_map()
  local known_filetypes = {}
  local out = {}

  for filetype in pairs(ft_map) do
    known_filetypes[filetype] = true
  end
  for filetype in pairs(ft_overrides) do
    known_filetypes[filetype] = true
  end

  for filetype in pairs(known_filetypes) do
    for _, server_name in ipairs(resolve_servers_for_filetype(filetype)) do
      out[server_name] = out[server_name] or {}
      table.insert(out[server_name], filetype)
    end
  end

  return out
end

local server_filetypes = build_server_filetype_map()

local function get_server_config(server_name)
  local get = Nvim.builtin.lsp.get_server_config
  local config = type(get) == "function" and get(server_name) or {}

  if server_filetypes[server_name] and config.filetypes == nil then
    config.filetypes = vim.deepcopy(server_filetypes[server_name])
  end

  return config
end

-- HACK: [261201] Windows 仍在 Neovim 0.10 + mason-lspconfig v1 + 舊版 nvim-lspconfig，
-- 沒有 vim.lsp.config / vim.lsp.enable。以下 legacy_* 用 require("lspconfig")[name].setup()
-- 代替；遷移到 0.11（並更新 mason-lspconfig 至 v2）後，直接用 Linux 版 auto.lua 覆蓋本檔。
local use_native_lsp = vim.fn.has "nvim-0.11" == 1 and type(vim.lsp.enable) == "function"
local legacy_configs = {}

-- 0.11 的 vim.lsp.config 會自動合併 runtimepath 上的 lsp/<name>.lua（含 after/lsp/）；
-- 0.10 只能手動合併設定目錄下的檔案。root_dir 在 after/lsp/ 內是 0.11 的
-- (bufnr, on_dir) 簽名，舊版 lspconfig 不相容，因此捨棄，改用 lspconfig 預設值。
local function legacy_runtime_config(server_name)
  local merged = {}
  local config_dir = vim.fs.normalize(vim.fn.stdpath "config"):lower()
  for _, file in ipairs(vim.api.nvim_get_runtime_file("lsp/" .. server_name .. ".lua", true)) do
    if vim.startswith(vim.fs.normalize(file):lower(), config_dir) then
      local ok, cfg = pcall(dofile, file)
      if ok and type(cfg) == "table" then
        merged = vim.tbl_deep_extend("force", merged, cfg)
      end
    end
  end
  merged.root_dir = nil
  return merged
end

local function legacy_configure(server_name, config)
  local ok_lspconfig, lspconfig = pcall(require, "lspconfig")
  if not ok_lspconfig then
    return false, "nvim-lspconfig not available"
  end
  local ok_server, server = pcall(function()
    return lspconfig[server_name]
  end)
  if not ok_server or type(server) ~= "table" or type(server.setup) ~= "function" then
    return false, "unknown lspconfig server"
  end

  legacy_configs[server_name] = vim.tbl_deep_extend("force", legacy_runtime_config(server_name), config)
  return true
end

local function legacy_cmd(server_name)
  local cmd = vim.tbl_get(legacy_configs, server_name, "cmd")
  if cmd ~= nil then
    return cmd
  end
  local ok, server = pcall(function()
    return require("lspconfig")[server_name]
  end)
  return ok and vim.tbl_get(server, "document_config", "default_config", "cmd") or nil
end

local function legacy_enable(server_name)
  local lspconfig = require "lspconfig"
  local config = legacy_configs[server_name] or {}
  lspconfig[server_name].setup(config)

  -- setup() 只會為「之後」的 FileType 建 autocmd，已開啟的 buffer 要手動 launch
  -- （對應 0.11 vim.lsp.enable 會掛上既有 buffer 的行為）。
  local filetypes = config.filetypes or lspconfig[server_name].filetypes or {}
  for _, bufnr in ipairs(vim.api.nvim_list_bufs()) do
    if
      vim.api.nvim_buf_is_loaded(bufnr)
      and vim.bo[bufnr].buftype == ""
      and vim.tbl_contains(filetypes, vim.bo[bufnr].filetype)
    then
      lspconfig[server_name].launch(bufnr)
    end
  end
end

local function lspconfig_to_package()
  -- mason-lspconfig v2
  local ok_v2, mappings = pcall(require, "mason-lspconfig.mappings")
  if ok_v2 and type(mappings.get_mason_map) == "function" then
    return mappings.get_mason_map().lspconfig_to_package
  end
  -- mason-lspconfig v1
  return require("mason-lspconfig.mappings.server").lspconfig_to_package
end

local function auto_install_excluded(server_name)
  local exclude = vim.tbl_get(Nvim, "builtin", "lsp", "automatic_installation", "exclude") or {}
  return vim.tbl_contains(exclude, server_name)
end

local function notify_once(msg, level)
  if vim.in_fast_event() then
    vim.schedule(function()
      vim.notify_once(msg, level)
    end)
    return
  end

  vim.notify_once(msg, level)
end

function M.get_servers_for_filetype(filetype)
  return resolve_servers_for_filetype(filetype)
end

function M.configure_server(server_name)
  if configured_servers[server_name] or unsupported_servers[server_name] then
    return not unsupported_servers[server_name]
  end

  local ok, err
  if use_native_lsp then
    ok, err = pcall(vim.lsp.config, server_name, get_server_config(server_name))
  else
    ok, err = legacy_configure(server_name, get_server_config(server_name))
  end
  if not ok then
    unsupported_servers[server_name] = err or true
    notify_once(("Skipping unsupported LSP server: %s"):format(server_name), vim.log.levels.WARN)
    return false
  end

  configured_servers[server_name] = true
  return true
end

function M.enable_server(server_name)
  if enabled_servers[server_name] then
    return true
  end

  if not M.configure_server(server_name) then
    return false
  end

  local cmd
  if use_native_lsp then
    local config = vim.lsp.config[server_name]
    cmd = config and config.cmd or nil
  else
    cmd = legacy_cmd(server_name)
  end
  if type(cmd) == "string" and vim.fn.executable(cmd) ~= 1 then
    return false
  end
  if type(cmd) == "table" and type(cmd[1]) == "string" and vim.fn.executable(cmd[1]) ~= 1 then
    return false
  end

  if use_native_lsp then
    vim.lsp.enable(server_name)
  else
    legacy_enable(server_name)
  end
  enabled_servers[server_name] = true
  return true
end

function M.ensure_server(server_name)
  if enabled_servers[server_name] or pending_installs[server_name] or unsupported_servers[server_name] then
    return
  end

  local pkg_name = lspconfig_to_package()[server_name]
  if not pkg_name then
    M.enable_server(server_name)
    return
  end

  local registry = require("mason-registry")
  if registry.is_installed(pkg_name) then
    M.enable_server(server_name)
    return
  end

  if auto_install_excluded(server_name) then
    M.enable_server(server_name)
    return
  end

  local ok_pkg, pkg = pcall(registry.get_package, pkg_name)
  if not ok_pkg then
    M.enable_server(server_name)
    return
  end

  pending_installs[server_name] = true
  notify_once(("Installation in progress for [%s]"):format(server_name), vim.log.levels.INFO)
  pkg:install():once("closed", function()
    pending_installs[server_name] = nil
    if pkg:is_installed() then
      vim.schedule(function()
        if M.enable_server(server_name) then
          notify_once(("Installation complete for [%s]"):format(server_name), vim.log.levels.INFO)
        end
      end)
    end
  end)
end

function M.maybe_enable_for_filetype(filetype)
  if not filetype or filetype == "" then
    return
  end

  for _, server_name in ipairs(M.get_servers_for_filetype(filetype)) do
    M.ensure_server(server_name)
  end
end

function M.maybe_enable_for_buffer(bufnr)
  bufnr = bufnr or vim.api.nvim_get_current_buf()
  if not vim.api.nvim_buf_is_valid(bufnr) then
    return
  end

  if not is_lsp_bootstrap_ready() or is_session_loading() then
    return
  end

  if vim.bo[bufnr].buftype ~= "" then
    return
  end

  M.maybe_enable_for_filetype(vim.bo[bufnr].filetype)
end

function M.bootstrap_existing_buffers()
  for _, bufnr in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_loaded(bufnr) then
      M.maybe_enable_for_buffer(bufnr)
    end
  end
end

function M.setup()
  local group = vim.api.nvim_create_augroup("user_lsp_lvim_auto_enable", { clear = true })
  vim.api.nvim_create_autocmd("FileType", {
    group = group,
    callback = function(args)
      M.maybe_enable_for_buffer(args.buf)
    end,
  })
end

return M
