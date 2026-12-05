-- castel-typst 全套 Typst LuaSnip 规则（与 VS Code typst.hsnips 及个人 latex-snippets.md 肌肉记忆完全同步）

local ls = require("luasnip")
local s = ls.snippet
local t = ls.text_node
local i = ls.insert_node
local f = ls.function_node
local fmta = require("luasnip.extras.fmt").fmta

local ok_mz, mathzone = pcall(require, "castel_typst.mathzone")
local ok_ime, ime = pcall(require, "castel_typst.ime")

local function in_math()
  return ok_mz and mathzone.in_mathzone() or false
end

local function in_text()
  return (not ok_mz) or mathzone.in_text()
end

local function switch_en_once()
  if ok_ime then
    ime.switch_to_en()
  end
  return ""
end

local function ms(trig, nodes, opts)
  opts = opts or {}
  return s(
    vim.tbl_extend("force", {
      trig = trig,
      snippetType = opts.manual and "snippet" or "autosnippet",
      wordTrig = opts.wordTrig ~= nil and opts.wordTrig or false,
    }, opts),
    nodes,
    { condition = in_math }
  )
end

local function msw(trig, nodes, opts)
  opts = opts or {}
  opts.wordTrig = true
  return ms(trig, nodes, opts)
end

local function ts(trig, nodes, opts)
  opts = opts or {}
  return s(
    vim.tbl_extend("force", {
      trig = trig,
      snippetType = opts.auto and "autosnippet" or "snippet",
      wordTrig = opts.wordTrig ~= false,
    }, opts),
    nodes,
    { condition = in_text }
  )
end

-- ============================================================
-- 1. 正文区：中文进公式 & 定理环境
-- ============================================================
local text_snippets = {
  s({ trig = "￥", snippetType = "autosnippet", wordTrig = false }, {
    f(switch_en_once, {}),
    t("$"),
    i(1),
    t("$"),
    i(0),
  }, { condition = in_text }),

  ts("mk", {
    f(switch_en_once, {}),
    t("$"),
    i(1),
    t("$"),
    i(0),
  }, { auto = true }),

  ts("dm", fmta(
    [[
$
  <>
$ <>
]],
    { i(1), i(0) }
  ), { auto = true }),

  ts("thm", fmta(
    [[
#theorem(title: "<>")[
  <>
] <<thm:<>>>
<>
]],
    { i(1, "定理名称"), i(2), i(3, "label"), i(0) }
  )),

  ts("def", fmta(
    [[
#definition(title: "<>")[
  <>
] <<def:<>>>
<>
]],
    { i(1, "定义名称"), i(2), i(3, "label"), i(0) }
  )),

  ts("lem", fmta(
    [[
#lemma(title: "<>")[
  <>
] <<lem:<>>>
<>
]],
    { i(1, "引理名称"), i(2), i(3, "label"), i(0) }
  )),

  ts("prop", fmta(
    [[
#proposition(title: "<>")[
  <>
] <<prop:<>>>
<>
]],
    { i(1, "命题名称"), i(2), i(3, "label"), i(0) }
  )),

  ts("cor", fmta(
    [[
#corollary[
  <>
] <<cor:<>>>
<>
]],
    { i(1), i(2, "label"), i(0) }
  )),

  ts("prf", fmta(
    [[
#proof[
  <>
]
<>
]],
    { i(1), i(0) }
  )),

  ts("exm", fmta(
    [[
#example(title: "<>")[
  <>
]
<>
]],
    { i(1, "例题"), i(2), i(0) }
  )),

  ts("rmk", fmta(
    [[
#remark[
  <>
]
<>
]],
    { i(1), i(0) }
  )),

  ts("sol", fmta(
    [[
#solution[
  <>
]
<>
]],
    { i(1), i(0) }
  )),

  s({ trig = "？？", snippetType = "autosnippet", wordTrig = false }, fmta(
    "#doubt[<>]<>",
    { i(1), i(0) }
  ), { condition = in_text }),

  s({ trig = "??", snippetType = "autosnippet", wordTrig = false }, fmta(
    "#doubt[<>]<>",
    { i(1), i(0) }
  ), { condition = in_text }),

  ts("dbt", fmta(
    [[
#doubt(topic: "<>")[
  <>
]
<>
]],
    { i(1, "疑问点"), i(2), i(0) }
  )),

  ts("ptd", fmta(
    [[
#proof-todo(topic: "<>")[
  <>
]
<>
]],
    { i(1, "待补证明"), i(2), i(0) }
  )),

  ts("exr", fmta(
    [[
#exercise(title: "<>")[
  <>
] <<ex:<>>>
<>
]],
    { i(1, "习题"), i(2), i(3, "1.1"), i(0) }
  )),

  ts("solx", fmta(
    [[
#solution(ex: <<ex:<>>>)[
  <>
]
<>
]],
    { i(1, "1.1"), i(2), i(0) }
  )),

  ts("lec", fmta(
    [[
#lecture-header(<>, "<>", "<>")

= <>

<>
]],
    {
      i(1, "1"),
      f(function()
        return os.date("%Y-%m-%d")
      end, {}),
      i(2, "本讲主题"),
      f(function(args)
        return args[1][1]
      end, { 2 }),
      i(0),
    }
  )),
}

-- ============================================================
-- 2. 数学区：对齐个人 latex-snippets.md 全部习惯
-- ============================================================
local math_snippets = {
  -- 希腊字母
  msw("aa", { t("alpha") }),
  msw("bb", { t("beta") }),
  msw("cc", { t("chi") }),
  msw("gg", { t("gamma") }),
  msw("GG", { t("Gamma") }),
  msw("dd", { t("delta") }),
  msw("DD", { t("Delta") }),
  ms("@e", { t("epsilon") }),
  ms("@E", { t("epsilon") }),
  ms(":e", { t("eps") }),
  ms(":E", { t("eps") }),
  ms("@z", { t("zeta") }),
  ms("@Z", { t("zeta") }),
  ms("@t", { t("theta") }),
  ms("@T", { t("Theta") }),
  ms("@k", { t("kappa") }),
  ms("@K", { t("kappa") }),
  ms("@l", { t("lambda") }),
  ms("@L", { t("Lambda") }),
  ms("@m", { t("mu") }),
  ms("@M", { t("mu") }),
  ms("@r", { t("rho") }),
  ms("@R", { t("rho") }),
  ms("@s", { t("sigma") }),
  ms("@S", { t("Sigma") }),
  msw("ome", { t("omega") }),
  ms("@o", { t("omega") }),
  ms("@O", { t("Omega") }),
  ms("@p", { t("pi") }),
  ms("@x", { t("xi") }),
  ms("@f", { t("phi.alt") }),
  ms("@F", { t("Phi") }),
  ms("@y", { t("psi") }),
  ms("@Y", { t("Psi") }),

  -- 幂次、上下标、字体、分式
  msw("dsp", fmta("display(<>)", { i(1) })),
  msw("te", fmta('"<>\"', { i(1) }), { manual = true }),
  msw("text", fmta('"<>"', { i(1) })),
  msw("tt", fmta('"<>"', { i(1) })),
  msw("bf", fmta("bold(<>)", { i(1) })),
  msw("rm", fmta("upright(<>)", { i(1) })),
  msw("mcal", fmta("cal(<>)", { i(1) })),
  msw("mbb", fmta("bb(<>)", { i(1) })),
  ms("sr", { t("^2") }),
  ms("cb", { t("^3") }),
  ms("rd", fmta("^(<>)", { i(1) })),
  ms("invs", { t("^(-1)") }),
  ms("conj", { t("^*") }),
  ms("__", fmta("_(<>)", { i(1) })),
  ms("sts", fmta('_("<>")', { i(1) })),
  msw("ee", fmta("e^(<>)", { i(1) })),
  msw("sq", fmta("sqrt(<>)", { i(1) })),
  ms("//", fmta("(<>)/(<>)", { i(1), i(2) })),
  msw("trace", { t("tr") }),
  msw("re", { t("Re") }),
  msw("im", { t("Img") }),

  -- 向量加粗 x,. / x.,
  ms("([A-Za-z]),%.", {
    f(function(_, snip)
      return "bold(" .. snip.captures[1] .. ")"
    end),
  }, { regTrig = true }),
  ms("([A-Za-z])%.,", {
    f(function(_, snip)
      return "bold(" .. snip.captures[1] .. ")"
    end),
  }, { regTrig = true }),

  -- 自动数字下标与索引下标
  ms("([A-Za-z])(%d)", {
    f(function(_, snip)
      return snip.captures[1] .. "_" .. snip.captures[2]
    end),
  }, { regTrig = true, priority = 500 }),
  ms("([A-Za-z])_(%d%d)", {
    f(function(_, snip)
      return snip.captures[1] .. "_(" .. snip.captures[2] .. ")"
    end),
  }, { regTrig = true }),
  ms("([A-Za-z0-9%)%]])ii", {
    f(function(_, snip)
      return snip.captures[1] .. "_i"
    end),
  }, { regTrig = true }),
  ms("([A-Za-z0-9%)%]])jj", {
    f(function(_, snip)
      return snip.captures[1] .. "_j"
    end),
  }, { regTrig = true }),
  ms("([A-Za-z0-9%)%]])nn", {
    f(function(_, snip)
      return snip.captures[1] .. "_n"
    end),
  }, { regTrig = true }),
  ms("npp", { t("_(n+1)") }),
  ms("ipp", { t("_(i+1)") }),
  ms("jpp", { t("_(j+1)") }),

  -- 后缀修饰
  ms("([A-Za-z])ddot", {
    f(function(_, snip)
      return "dot.double(" .. snip.captures[1] .. ")"
    end),
  }, { regTrig = true, priority = 1200 }),
  ms("([A-Za-z])dot", {
    f(function(_, snip)
      return "dot(" .. snip.captures[1] .. ")"
    end),
  }, { regTrig = true, priority = 1100 }),
  ms("([A-Za-z])bar", {
    f(function(_, snip)
      return "overline(" .. snip.captures[1] .. ")"
    end),
  }, { regTrig = true }),
  ms("([A-Za-z])hat", {
    f(function(_, snip)
      return "hat(" .. snip.captures[1] .. ")"
    end),
  }, { regTrig = true }),
  ms("([A-Za-z])vec", {
    f(function(_, snip)
      return "arrow(" .. snip.captures[1] .. ")"
    end),
  }, { regTrig = true }),
  ms("([A-Za-z])tilde", {
    f(function(_, snip)
      return "tilde(" .. snip.captures[1] .. ")"
    end),
  }, { regTrig = true }),
  ms("([A-Za-z])und", {
    f(function(_, snip)
      return "underline(" .. snip.captures[1] .. ")"
    end),
  }, { regTrig = true }),

  -- 符号、集合、逻辑
  ms("ooo", { t("infinity") }),
  msw("lim", fmta("lim_(<> ->> <>) <>", { i(1, "n"), i(2, "infinity"), i(0) })),
  ms("+-", { t("plus.minus ") }),
  ms("-+", { t("minus.plus ") }),
  ms("...", { t("dots.c ") }),
  ms("<->", { t("arrow.l.r ") }),
  ms("!>", { t("mapsto ") }),
  ms("\\\\\\", { t("without ") }),
  ms("||", { t("mid(|) ") }),
  msw("and", { t("sect ") }),
  msw("orr", { t("union ") }),
  msw("inn", { t("in ") }),
  msw("set", fmta("lr({ <> })", { i(1) })),
  ms("=>", { t("implies ") }),
  ms("=<", { t("arrow.l.double ") }),
  msw("iff", { t("iff ") }),
  ms("===", { t("equiv ") }),
  msw("Sq", { t("square") }),
  ms(">>", { t("gt.double ") }),
  ms("<<", { t("lt.double ") }),
  ms("~~", { t("tilde.op ") }),
  ms("~=", { t("approx ") }),
  msw("prop", { t("prop ") }),
  msw("nabl", { t("nabla") }),
  msw("del", { t("nabla") }),
  msw("xx", { t("times ") }),
  ms("**", { t("dot.c ") }),
  msw("para", { t("parallel ") }),
  ms("lll", { t("ell") }),
  msw("LL", { t("cal(L)") }),
  msw("HH", { t("cal(H)") }),
  msw("AA", { t("cal(A)") }),
  msw("BB", { t("bold(B)") }),
  msw("II", { t("bb(1)") }),

  -- 单位矢量
  ms(":i", { t("bold(i)") }),
  ms(":j", { t("bold(j)") }),
  ms(":k", { t("bold(k)") }),
  ms(":x", { t("hat(bold(x))") }),
  ms(":y", { t("hat(bold(y))") }),
  ms(":z", { t("hat(bold(z))") }),

  -- 导数与积分
  msw("par", fmta("(partial <>)/(partial <>)", { i(1, "y"), i(2, "x") }), { manual = true }),
  msw("pa2", fmta("(partial^2 <>)/(partial <>^2)", { i(1, "y"), i(2, "x") })),
  msw("pa3", fmta("(partial^3 <>)/(partial <>^3)", { i(1, "y"), i(2, "x") })),
  ms("pa([A-Za-z])([A-Za-z])2", {
    f(function(_, snip)
      return "(partial^2 " .. snip.captures[1] .. ")/(partial " .. snip.captures[2] .. "^2) "
    end),
  }, { regTrig = true, priority = 1200 }),
  ms("de([A-Za-z])([A-Za-z])2", {
    f(function(_, snip)
      return "(dif^2 " .. snip.captures[1] .. ")/(dif " .. snip.captures[2] .. "^2) "
    end),
  }, { regTrig = true, priority = 1200 }),
  msw("ddt", { t("(dif)/(dif t) ") }),
  msw("oinf", fmta("integral_0^infinity <> dd <>", { i(1), i(2, "x") })),
  msw("infi", fmta("integral_(-infinity)^infinity <> dd <>", { i(1), i(2, "x") })),
  msw("dint", fmta("integral_(<>)^(<>) <> dd <>", { i(1, "0"), i(2, "infinity"), i(3), i(4, "x") })),
  msw("oint", { t("integral.cont ") }),
  msw("iiint", { t("integral.triple ") }, { priority = 1200 }),
  msw("iint", { t("integral.double ") }, { priority = 1100 }),
  msw("int", fmta("integral <> dd <>", { i(1), i(2, "x") })),

  -- 物理、矩阵与括号
  msw("kbt", { t("k_B T") }),
  msw("hba", { t("planck.reduce") }),
  ms("dag", { t("^dagger") }),
  ms("o+", { t("plus.circle ") }),
  msw("ox", { t("times.circle ") }),
  msw("bra", fmta("lr(⟨ <> |)", { i(1) })),
  msw("ket", fmta("lr(| <> ⟩)", { i(1) })),
  msw("brk", fmta("lr(⟨ <> | <> ⟩)", { i(1), i(2) })),
  msw("pmat", fmta('mat(delim: "(", <>)', { i(1) })),
  msw("bmat", fmta('mat(delim: "[", <>)', { i(1) })),
  msw("Bmat", fmta('mat(delim: "{", <>)', { i(1) })),
  msw("vmat", fmta('mat(delim: "|", <>)', { i(1) })),
  msw("Vmat", fmta('mat(delim: "||", <>)', { i(1) })),
  msw("case", fmta(
    [[
cases(
  <> & quad "若" space <>,
  <> & quad "否则"
)
]],
    { i(1), i(2), i(3) }
  )),
  msw("avg", fmta("lr(⟨ <> ⟩)", { i(1) })),
  msw("norm", fmta("norm(<>)", { i(1) })),
  msw("mod", fmta("abs(<>)", { i(1) })),
  ms("lr(", fmta("lr(( <> ))", { i(1) })),
  ms("lr[", fmta("lr([ <> ])", { i(1) })),
  ms("lr{", fmta("lr({ <> })", { i(1) })),
  ms("lr|", fmta("lr(| <> |)", { i(1) })),
  ms("lra", fmta("lr(⟨ <> ⟩)", { i(1) })),
  msw("tayl", { t("f(x + h) = f(x) + f'(x) h + f''(x) (h^2)/(2!) + dots.c") }),
  ms("iden(%d)", {
    f(function(_, snip)
      local n = tonumber(snip.captures[1]) or 2
      local rows = {}
      for r = 1, n do
        local cols = {}
        for c = 1, n do
          table.insert(cols, r == c and "1" or "0")
        end
        table.insert(rows, "  " .. table.concat(cols, ", "))
      end
      return 'mat(delim: "(",\n' .. table.concat(rows, ";\n") .. "\n)"
    end),
  }, { regTrig = true }),
}

return vim.list_extend(text_snippets, math_snippets)
