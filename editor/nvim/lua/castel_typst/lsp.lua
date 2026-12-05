-- Tinymist LSP 配置（兼容 Neovim 0.11 原生 vim.lsp.config 与 Neovim 0.10 lspconfig）
local M = {}

--- 查找当前缓冲区所属课程的 master.typ（若无则返回当前文件路径）
local function find_master_typ(bufnr)
  local current = vim.api.nvim_buf_get_name(bufnr)
  if current == "" then
    return nil
  end
  local found = vim.fs.find("master.typ", {
    path = vim.fs.dirname(current),
    upward = true,
    type = "file",
  })
  if found and #found > 0 then
    return found[1]
  end
  return current
end

local function pin_main_file(path)
  local clients = vim.lsp.get_clients({ bufnr = 0, name = "tinymist" })
  if #clients == 0 then
    vim.notify("未找到运行中的 Tinymist LSP 客户端", vim.log.levels.WARN)
    return
  end
  local client = clients[1]
  client:exec_cmd({
    title = "Pin Tinymist Main File",
    command = "tinymist.pinMain",
    arguments = { path },
  }, { bufnr = 0 })

  if path then
    vim.notify("Tinymist 已锁定主文件: " .. path, vim.log.levels.INFO)
  else
    vim.notify("Tinymist 已取消锁定主文件", vim.log.levels.INFO)
  end
end

function M.pin_course_master()
  local target = find_master_typ(0)
  if target then
    pin_main_file(target)
  end
end

function M.unpin_main()
  pin_main_file(vim.v.null)
end

function M.setup(opts)
  local cmd_bin = opts.cmd or "tinymist"
  local function resolve_root(bufnr)
    local fname = vim.api.nvim_buf_get_name(bufnr)
    local dir = fname ~= "" and vim.fs.dirname(fname) or vim.fn.getcwd()
    local tpl = vim.fs.find("templates", { path = dir, upward = true, type = "directory" })
    if tpl and #tpl > 0 then
      return vim.fs.dirname(tpl[1])
    end
    local marker = vim.fs.find({ ".git", "typst.toml", "master.typ" }, { path = dir, upward = true })
    if marker and #marker > 0 then
      return vim.fs.dirname(marker[1])
    end
    return dir
  end

  local config = {
    cmd = type(cmd_bin) == "table" and cmd_bin or { cmd_bin },
    filetypes = { "typst" },
    root_dir = function(bufnr, on_dir)
      on_dir(resolve_root(bufnr))
    end,
    before_init = function(_, cfg)
      if cfg.root_dir and cfg.root_dir ~= "" then
        cfg.settings = cfg.settings or {}
        cfg.settings.rootPath = cfg.root_dir
      end
    end,
    settings = {
      formatterMode = opts.formatter_mode or "typstyle",
      exportPdf = opts.export_pdf or "never",
      semanticTokens = "disable",
      projectResolution = "lockDatabase",
    },
  }

  -- Neovim 0.11+ 原生 LSP API
  if vim.lsp.config and vim.lsp.enable then
    vim.lsp.config("tinymist", config)
    vim.lsp.enable("tinymist")
  else
    local ok, lspconfig = pcall(require, "lspconfig")
    if ok and lspconfig.tinymist then
      lspconfig.tinymist.setup({
        settings = config.settings,
      })
    end
  end

  vim.api.nvim_create_user_command("TypstPinMain", function(cmd_opts)
    if cmd_opts.args ~= "" then
      pin_main_file(vim.fn.fnamemodify(cmd_opts.args, ":p"))
    else
      M.pin_course_master()
    end
  end, { nargs = "?", complete = "file", desc = "锁定 Tinymist 主文件（默认自动寻找 master.typ）" })

  vim.api.nvim_create_user_command("TypstUnpinMain", function()
    M.unpin_main()
  end, { desc = "取消 Tinymist 主文件锁定" })
end

return M
