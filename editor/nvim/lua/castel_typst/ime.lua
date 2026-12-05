-- castel_typst 中文输入法智能切换模块
-- 解决 Gilles Castel 工作流落地中文的最大痛点：
--   1. Normal 模式自动切英文
--   2. Insert 模式进入 Typst 数学区自动切英文（让所有 auto-snippets 丝滑触发）
--   3. Insert 模式离开数学区回到中文正文（或进入公式内 `"中文"` 字符串）自动恢复中文
local mathzone = require("castel_typst.mathzone")

local M = {
  enabled = true,
  switch_in_math = true,
  backend = nil,
  en_id = nil,
  zh_id = nil,
  last_text_im = nil, -- 记住用户在正文里使用的输入法状态
  last_zone = nil,    -- 缓存上一次区域，避免每次击键重复调用外部进程
}

local function detect_backend(opts)
  local sys = vim.uv.os_uname().sysname
  if sys:match("Windows") then
    local cmd = opts.cmd or "im-select.exe"
    if vim.fn.executable(cmd) == 1 then
      return {
        kind = "im-select",
        cmd = cmd,
        en = opts.en or "1033",
        zh = opts.zh or "2052",
      }
    end
    -- 自动回退到仓库自带的零依赖 Win32 IMM32 脚本（支持单语言微软拼音直接切换中英态）
    if opts.win_script and vim.fn.filereadable(opts.win_script) == 1 and vim.fn.executable("python") == 1 then
      return {
        kind = "win-imm32",
        cmd = "python",
        script = opts.win_script,
        en = "en",
        zh = "zh",
      }
    end
  elseif sys == "Darwin" then
    local cmd = opts.cmd or (vim.fn.executable("macism") == 1 and "macism" or "im-select")
    if vim.fn.executable(cmd) == 1 then
      return {
        kind = "im-select",
        cmd = cmd,
        en = opts.en or "com.apple.keylayout.ABC",
        zh = opts.zh or "com.apple.inputmethod.SCIM.ITABC",
      }
    end
  else
    local cmd = opts.cmd or "fcitx5-remote"
    if vim.fn.executable(cmd) == 1 then
      return {
        kind = "fcitx5",
        cmd = cmd,
        en = "1",
        zh = "2",
      }
    end
  end
  return nil
end

local function run_async(argv, on_stdout)
  if vim.system then
    vim.system(argv, { text = true }, function(res)
      if on_stdout and res.code == 0 and res.stdout then
        vim.schedule(function()
          on_stdout(vim.trim(res.stdout))
        end)
      end
    end)
  else
    local out = vim.fn.system(argv)
    if on_stdout and vim.v.shell_error == 0 then
      on_stdout(vim.trim(out))
    end
  end
end

function M.query_current_im(cb)
  if not M.backend then
    return
  end
  if M.backend.kind == "win-imm32" then
    run_async({ M.backend.cmd, M.backend.script, "get" }, cb)
  else
    run_async({ M.backend.cmd }, cb)
  end
end

function M.switch_to_en()
  if not M.enabled or not M.backend then
    return
  end
  if M.backend.kind == "fcitx5" then
    run_async({ M.backend.cmd, "-c" })
  elseif M.backend.kind == "win-imm32" then
    run_async({ M.backend.cmd, M.backend.script, "en" })
  else
    run_async({ M.backend.cmd, M.backend.en })
  end
end

function M.switch_to_zh()
  if not M.enabled or not M.backend then
    return
  end
  if M.backend.kind == "fcitx5" then
    run_async({ M.backend.cmd, "-o" })
  elseif M.backend.kind == "win-imm32" then
    run_async({ M.backend.cmd, M.backend.script, "zh" })
  else
    local target = M.last_text_im or M.backend.zh
    if target and target ~= "" then
      run_async({ M.backend.cmd, target })
    end
  end
end

function M.toggle()
  M.enabled = not M.enabled
  vim.notify("castel-typst 智能输入法切换: " .. (M.enabled and "已开启" or "已关闭"), vim.log.levels.INFO)
end

local function sync_zone_im()
  if not M.enabled or not M.switch_in_math or not M.backend then
    return
  end
  if vim.bo.filetype ~= "typst" then
    return
  end

  local in_math = mathzone.in_mathzone()
  local zone = in_math and "math" or "text"
  if zone == M.last_zone then
    return
  end
  M.last_zone = zone

  if zone == "math" then
    -- 从正文进入数学区前先异步记录正文输入法，再切英文
    M.query_current_im(function(cur)
      if cur and cur ~= "" and cur ~= M.backend.en then
        M.last_text_im = cur
      end
      M.switch_to_en()
    end)
  else
    -- 离开数学区回到中文正文（或进入 `$ "中文" $`），恢复中文
    M.switch_to_zh()
  end
end

function M.setup(opts)
  M.enabled = opts.enabled ~= false
  M.switch_in_math = opts.switch_in_math ~= false
  M.backend = detect_backend(opts)

  if not M.backend then
    return
  end
  M.last_text_im = M.backend.zh

  local group = vim.api.nvim_create_augroup("CastelTypstIME", { clear = true })

  -- 离开 Insert 模式进入 Normal 模式：记住当前正文输入法并切英文
  vim.api.nvim_create_autocmd("InsertLeave", {
    group = group,
    pattern = "*.typ",
    callback = function()
      if not M.enabled then
        return
      end
      if M.last_zone ~= "math" then
        M.query_current_im(function(cur)
          if cur and cur ~= "" then
            M.last_text_im = cur
          end
          M.switch_to_en()
        end)
      else
        M.switch_to_en()
      end
      M.last_zone = nil
    end,
  })

  -- 重新进入 Insert 模式：按所在区域恢复中文或保持英文
  vim.api.nvim_create_autocmd("InsertEnter", {
    group = group,
    pattern = "*.typ",
    callback = function()
      if not M.enabled then
        return
      end
      M.last_zone = nil
      sync_zone_im()
    end,
  })

  -- 在 Insert 模式中跨越 `$` 边界时自动切换输入法
  vim.api.nvim_create_autocmd({ "CursorMovedI", "TextChangedI" }, {
    group = group,
    pattern = "*.typ",
    callback = sync_zone_im,
  })
end

return M
