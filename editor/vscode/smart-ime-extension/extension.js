"use strict";

const vscode = require("vscode");
const { spawn, execFile } = require("child_process");
const fs = require("fs");
const path = require("path");

const CODE_STATEMENT_KEYWORDS = new Set([
  "let",
  "set",
  "show",
  "import",
  "include",
  "if",
  "else",
  "for",
  "while",
  "return",
]);

const ENGLISH_STRING_CALLEES = new Set([
  "image",
  "rgb",
  "luma",
  "cmyk",
  "yaml",
  "json",
  "toml",
  "csv",
  "read",
  "label",
]);

function isIdentChar(ch) {
  return ch !== "" && /[A-Za-z0-9_-]/.test(ch);
}

function isLabelChar(ch) {
  return ch !== "" && /[A-Za-z0-9_:-]/.test(ch);
}

function readPrecedingCallee(text, parenIdx) {
  let j = parenIdx - 1;
  while (j >= 0 && (text[j] === " " || text[j] === "\t")) j--;
  const end = j + 1;
  while (j >= 0 && /[A-Za-z0-9_.-]/.test(text[j])) j--;
  const full = text.slice(j + 1, end);
  const parts = full.split(".");
  return parts[parts.length - 1] || "";
}

/**
 * Typst 三模态状态机解析器（严格对照 Typst 官方 Markup / Math / Code 语法）
 * 返回：
 *   {
 *     mode: "markup" | "math" | "code" | "string" | "label" | "ref" | "comment" | "raw",
 *     zone: "text" | "math" | "code",
 *     inMath: boolean,
 *     inMathString: boolean,
 *     mathStartOffset: number,
 *   }
 */
function getTypstCursorContext(document, position) {
  const start = new vscode.Position(0, 0);
  const text = document.getText(new vscode.Range(start, position));
  const len = text.length;

  const stack = [{ kind: "markup", isBracket: false, nestedBrackets: 0 }];
  let inLineComment = false;
  let blockCommentDepth = 0;
  let rawTicks = 0;

  for (let i = 0; i < len; i++) {
    const ch = text[i];
    const next = i + 1 < len ? text[i + 1] : "";

    if (inLineComment) {
      if (ch === "\n") inLineComment = false;
      continue;
    }
    if (blockCommentDepth > 0) {
      if (ch === "/" && next === "*") {
        blockCommentDepth++;
        i++;
      } else if (ch === "*" && next === "/") {
        blockCommentDepth--;
        i++;
      }
      continue;
    }
    if (rawTicks > 0) {
      if (ch === "`") {
        let cnt = 1;
        while (i + cnt < len && text[i + cnt] === "`") cnt++;
        if (cnt >= rawTicks) {
          rawTicks = 0;
          i += cnt - 1;
        } else {
          i += cnt - 1;
        }
      }
      continue;
    }

    const top = stack[stack.length - 1];

    if (top.kind === "string") {
      if (ch === "\\") {
        i++;
        continue;
      }
      if (ch === '"') {
        stack.pop();
      }
      continue;
    }

    if (top.kind === "label") {
      if (ch === ">") {
        stack.pop();
      } else if (!isLabelChar(ch)) {
        stack.pop();
        i--;
      }
      continue;
    }

    if (top.kind === "ref") {
      if (!isLabelChar(ch)) {
        stack.pop();
        i--;
      }
      continue;
    }

    if (top.kind === "code-expr") {
      if (isIdentChar(ch) || ch === ".") {
        top.ident += ch;
        continue;
      }
      if (ch === "(") {
        const parts = top.ident.split(".");
        const callee = parts[parts.length - 1] || "";
        stack[stack.length - 1] = { kind: "code-paren", callee, fromHash: true };
        continue;
      }
      if (ch === "[") {
        stack[stack.length - 1] = { kind: "markup", isBracket: true, nestedBrackets: 0 };
        continue;
      }
      if (ch === "{") {
        stack[stack.length - 1] = { kind: "code-brace" };
        continue;
      }
      if ((ch === " " || ch === "\t" || ch === ":") && CODE_STATEMENT_KEYWORDS.has(top.ident)) {
        stack[stack.length - 1] = { kind: "code-line", keyword: top.ident };
        continue;
      }
      stack.pop();
      i--;
      continue;
    }

    if (top.kind === "math") {
      if (ch === "\\") {
        i++;
        continue;
      }
      if (ch === "/" && next === "/") {
        inLineComment = true;
        i++;
        continue;
      }
      if (ch === "/" && next === "*") {
        blockCommentDepth = 1;
        i++;
        continue;
      }
      if (ch === '"') {
        stack.push({ kind: "string", englishString: false, parentMath: true });
        continue;
      }
      if (ch === "$") {
        stack.pop();
        continue;
      }
      if (ch === "#") {
        if (next === "{") {
          stack.push({ kind: "code-brace" });
          i++;
        } else if (next === "(") {
          stack.push({ kind: "code-paren", callee: "", fromHash: true });
          i++;
        } else if (/[A-Za-z_]/.test(next)) {
          stack.push({ kind: "code-expr", ident: "" });
        }
        continue;
      }
      continue;
    }

    if (top.kind === "markup") {
      if (ch === "\\") {
        i++;
        continue;
      }
      if (ch === "/" && next === "/") {
        inLineComment = true;
        i++;
        continue;
      }
      if (ch === "/" && next === "*") {
        blockCommentDepth = 1;
        i++;
        continue;
      }
      if (ch === "`") {
        let cnt = 1;
        while (i + cnt < len && text[i + cnt] === "`") cnt++;
        rawTicks = cnt;
        i += cnt - 1;
        continue;
      }
      if (ch === "$") {
        stack.push({ kind: "math", startOffset: i });
        continue;
      }
      if (top.isBracket) {
        if (ch === "[") {
          top.nestedBrackets++;
          continue;
        }
        if (ch === "]") {
          if (top.nestedBrackets > 0) {
            top.nestedBrackets--;
          } else {
            stack.pop();
          }
          continue;
        }
      }
      if (ch === "<" && isLabelChar(next)) {
        stack.push({ kind: "label" });
        continue;
      }
      if (ch === "@" && isLabelChar(next)) {
        const prev = i > 0 ? text[i - 1] : "";
        if (!/[A-Za-z0-9._-]/.test(prev)) {
          stack.push({ kind: "ref" });
          continue;
        }
      }
      if (ch === "#") {
        if (next === "{") {
          stack.push({ kind: "code-brace" });
          i++;
        } else if (next === "(") {
          stack.push({ kind: "code-paren", callee: "", fromHash: true });
          i++;
        } else if (/[A-Za-z_]/.test(next)) {
          stack.push({ kind: "code-expr", ident: "" });
        }
        continue;
      }
      continue;
    }

    // code-paren / code-brace / code-line
    if (ch === "/" && next === "/") {
      inLineComment = true;
      i++;
      continue;
    }
    if (ch === "/" && next === "*") {
      blockCommentDepth = 1;
      i++;
      continue;
    }
    if (ch === "`") {
      let cnt = 1;
      while (i + cnt < len && text[i + cnt] === "`") cnt++;
      rawTicks = cnt;
      i += cnt - 1;
      continue;
    }
    if (ch === '"') {
      const englishString =
        (top.kind === "code-line" && (top.keyword === "import" || top.keyword === "include")) ||
        (top.kind === "code-paren" && ENGLISH_STRING_CALLEES.has(top.callee));
      stack.push({ kind: "string", englishString, parentMath: false });
      continue;
    }
    if (ch === "$") {
      stack.push({ kind: "math", startOffset: i });
      continue;
    }
    if (ch === "[") {
      stack.push({ kind: "markup", isBracket: true, nestedBrackets: 0 });
      continue;
    }
    if (ch === "(") {
      const callee = readPrecedingCallee(text, i);
      stack.push({ kind: "code-paren", callee, fromHash: false });
      continue;
    }
    if (ch === "{") {
      stack.push({ kind: "code-brace" });
      continue;
    }
    if (ch === ")" && top.kind === "code-paren") {
      const wasFromHash = Boolean(top.fromHash);
      stack.pop();
      // 支持在数学块内 `#text(fill: red)[中文]` 紧跟内容块 `[...]`
      const parentTop = stack[stack.length - 1];
      if (wasFromHash && parentTop && parentTop.kind === "math" && next === "[") {
        stack.push({ kind: "markup", isBracket: true, nestedBrackets: 0 });
        i++;
      }
      continue;
    }
    if (ch === "}" && top.kind === "code-brace") {
      stack.pop();
      continue;
    }
    if (ch === "\n" && top.kind === "code-line") {
      stack.pop();
      continue;
    }
  }

  let mathStartOffset = -1;
  for (let s = stack.length - 1; s >= 0; s--) {
    if (stack[s].kind === "math") {
      mathStartOffset = stack[s].startOffset;
      break;
    }
  }
  const inMath = mathStartOffset >= 0;

  if (inLineComment || blockCommentDepth > 0) {
    return { mode: "comment", zone: "text", inMath, inMathString: false, mathStartOffset };
  }
  if (rawTicks > 0) {
    return { mode: "raw", zone: "text", inMath: false, inMathString: false, mathStartOffset: -1 };
  }

  const top = stack[stack.length - 1];
  if (top.kind === "math") {
    return { mode: "math", zone: "math", inMath: true, inMathString: false, mathStartOffset };
  }
  if (top.kind === "string") {
    const inMathString = Boolean(top.parentMath);
    const zone = top.englishString ? "code" : "text";
    return { mode: "string", zone, inMath, inMathString, mathStartOffset };
  }
  if (top.kind === "label") {
    return { mode: "label", zone: "code", inMath: false, inMathString: false, mathStartOffset: -1 };
  }
  if (top.kind === "ref") {
    return { mode: "ref", zone: "code", inMath: false, inMathString: false, mathStartOffset: -1 };
  }
  if (
    top.kind === "code-expr" ||
    top.kind === "code-paren" ||
    top.kind === "code-brace" ||
    top.kind === "code-line"
  ) {
    return { mode: "code", zone: "code", inMath, inMathString: false, mathStartOffset };
  }

  return { mode: "markup", zone: "text", inMath: false, inMathString: false, mathStartOffset: -1 };
}

function isInsideMath(document, position) {
  return getTypstCursorContext(document, position).mode === "math";
}

function findEnclosingMathRange(document, position, mathStartOffset) {
  if (mathStartOffset < 0 || typeof document.positionAt !== "function") {
    return null;
  }
  const startPos = document.positionAt(mathStartOffset);
  const maxLine = Math.min(document.lineCount - 1, position.line + 40);
  let inStr = false;
  for (let ln = position.line; ln <= maxLine; ln++) {
    const txt = document.lineAt(ln).text;
    const startCol = ln === position.line ? position.character : 0;
    for (let c = startCol; c < txt.length; c++) {
      const ch = txt[c];
      if (ch === "\\") {
        c++;
        continue;
      }
      if (inStr) {
        if (ch === '"') inStr = false;
        continue;
      }
      if (ch === '"') {
        inStr = true;
        continue;
      }
      if (ch === "$") {
        return new vscode.Range(startPos, new vscode.Position(ln, c + 1));
      }
    }
  }
  return null;
}

/**
 * 纯函数计算 Smart Tab 跳转动作（对齐 Obsidian LaTeX Suite Tabout + #incfig 图题快速选中）
 */
function computeSmartTabAction(document, selection) {
  const pos = selection.active;
  const lineText = document.lineAt(pos.line).text;

  // 1. #incfig(...) 行智能 Tab：
  //    - 刚插完图（光标在行内任意非图题区，如行首/行尾）-> 直接选中整个 caption: [xxx] 里的图名！
  //    - 改完图题（光标在 caption: [...] 内）-> 直接跳到下方新空行继续写笔记！
  const capMatch = /caption:\s*\[([^\]]*)\]/.exec(lineText);
  if (lineText.includes("#incfig(") && capMatch) {
    const bracketOpen = capMatch.index + capMatch[0].indexOf("[");
    const capStart = bracketOpen + 1;
    const capEnd = capStart + capMatch[1].length;
    const capText = capMatch[1].trim();
    const labelMatch = /<fig:([^>]+)>/.exec(lineText);
    const figSlug = labelMatch ? labelMatch[1].trim() : "";
    const isDefaultCap =
      capText === "" ||
      capText === "图题" ||
      /^fig-\d{8}-\d{6}$/.test(capText) ||
      (figSlug !== "" && capText === figSlug);

    const selStart = selection.start.character;
    const selEnd = selection.end.character;
    const cursorInCaption = pos.character >= capStart && pos.character <= capEnd;
    const wholeCaptionSelected =
      !selection.isEmpty &&
      selection.start.line === pos.line &&
      selection.end.line === pos.line &&
      selStart === capStart &&
      selEnd === capEnd;

    if (wholeCaptionSelected || cursorInCaption) {
      return { action: "nextLine", line: pos.line };
    }
    if (pos.character < capStart || isDefaultCap) {
      return {
        action: "select",
        start: { line: pos.line, character: capStart },
        end: { line: pos.line, character: capEnd },
      };
    }
    return { action: "nextLine", line: pos.line };
  }

  if (!selection.isEmpty) {
    return { action: "fallback" };
  }

  // 2. 数学公式 $...$ 内括号平衡感知 Tabout（对齐 Obsidian LaTeX Suite）
  const ctx = getTypstCursorContext(document, pos);
  if (ctx.inMath && (ctx.mode === "math" || ctx.inMathString)) {
    if (ctx.inMathString) {
      for (let c = pos.character; c < lineText.length; c++) {
        if (lineText[c] === "\\") {
          c++;
          continue;
        }
        if (lineText[c] === '"') {
          return { action: "move", pos: { line: pos.line, character: c + 1 } };
        }
      }
    } else {
      if (pos.character < lineText.length && lineText[pos.character] === "|") {
        return { action: "move", pos: { line: pos.line, character: pos.character + 1 } };
      }
      let parenDepth = 0;
      let bracketDepth = 0;
      let braceDepth = 0;
      let angleDepth = 0;
      let inStr = false;
      const maxLine = Math.min(document.lineCount - 1, pos.line + 30);

      for (let ln = pos.line; ln <= maxLine; ln++) {
        const txt = document.lineAt(ln).text;
        const startCol = ln === pos.line ? pos.character : 0;
        for (let c = startCol; c < txt.length; c++) {
          const ch = txt[c];
          if (ch === "\\") {
            c++;
            continue;
          }
          if (inStr) {
            if (ch === '"') inStr = false;
            continue;
          }
          if (ch === '"') {
            inStr = true;
            continue;
          }
          if (ch === "$") {
            return { action: "move", pos: { line: ln, character: c + 1 } };
          }
          if (ch === "(") parenDepth++;
          else if (ch === ")") {
            if (parenDepth === 0) return { action: "move", pos: { line: ln, character: c + 1 } };
            parenDepth--;
          } else if (ch === "[") bracketDepth++;
          else if (ch === "]") {
            if (bracketDepth === 0) return { action: "move", pos: { line: ln, character: c + 1 } };
            bracketDepth--;
          } else if (ch === "{") braceDepth++;
          else if (ch === "}") {
            if (braceDepth === 0) return { action: "move", pos: { line: ln, character: c + 1 } };
            braceDepth--;
          } else if (ch === "⟨") angleDepth++;
          else if (ch === "⟩") {
            if (angleDepth === 0) return { action: "move", pos: { line: ln, character: c + 1 } };
            angleDepth--;
          }
        }
      }
    }
  }

  // 3. 正文 / 代码区紧贴闭合符号时 Tabout（含标签 `>`）
  const nextCh = pos.character < lineText.length ? lineText[pos.character] : "";
  const textClosers = new Set([")", "]", "}", '"', "`", "*", "）", "】", "」", "》"]);
  if (nextCh && (textClosers.has(nextCh) || ((ctx.mode === "label" || ctx.mode === "code") && nextCh === ">"))) {
    return { action: "move", pos: { line: pos.line, character: pos.character + 1 } };
  }

  return { action: "fallback" };
}

/**
 * 平衡括号提取辅助（供课堂待补清单扫描复用）
 */
function extractBalancedText(text, startIdx, openCh, closeCh) {
  if (startIdx >= text.length || text[startIdx] !== openCh) {
    return { inner: "", nextIdx: startIdx };
  }
  let depth = 0;
  let inStr = false;
  let i = startIdx;
  while (i < text.length) {
    const ch = text[i];
    if (ch === "\\") {
      i += 2;
      continue;
    }
    if (inStr) {
      if (ch === '"') inStr = false;
      i++;
      continue;
    }
    if (ch === '"') {
      inStr = true;
      i++;
      continue;
    }
    if (ch === openCh) depth++;
    else if (ch === closeCh) {
      depth--;
      if (depth === 0) {
        return { inner: text.slice(startIdx + 1, i), nextIdx: i + 1 };
      }
    }
    i++;
  }
  return { inner: text.slice(startIdx + 1), nextIdx: text.length };
}

/**
 * 纯函数扫描单个 Typst 文本中的 #doubt / #proof-todo / #exercise / #solution(ex: ...)
 */
function scanReviewItemsFromText(text, relFile, fullPath) {
  const items = [];
  const exercises = [];
  const solvedLabels = new Set();
  const re = /#(doubt|proof-todo|exercise|solution)\b/g;

  let m;
  while ((m = re.exec(text)) !== null) {
    const kind = m[1];
    const lineStart = text.lastIndexOf("\n", m.index - 1) + 1;
    if (text.slice(lineStart, m.index).trimStart().startsWith("//")) {
      continue;
    }
    const line = text.slice(0, m.index).split("\n").length;

    let pos = m.index + m[0].length;
    let argsStr = "";
    if (pos < text.length && text[pos] === "(") {
      const res = extractBalancedText(text, pos, "(", ")");
      argsStr = res.inner;
      pos = res.nextIdx;
    }
    while (pos < text.length && (text[pos] === " " || text[pos] === "\t")) pos++;
    let bodyStr = "";
    if (pos < text.length && text[pos] === "[") {
      const res = extractBalancedText(text, pos, "[", "]");
      bodyStr = res.inner;
      pos = res.nextIdx;
    }

    let summary = bodyStr.replace(/\s+/g, " ").trim();
    if (summary.length > 84) summary = summary.slice(0, 81) + "...";

    if (kind === "solution") {
      const exM = /\bex\s*:\s*(?:<([^>]+)>|"([^"]+)")/.exec(argsStr);
      if (exM) solvedLabels.add((exM[1] || exM[2]).trim());
      continue;
    }

    if (kind === "doubt" || kind === "proof-todo") {
      if (/\bresolved\s*:\s*true\b/.test(argsStr)) continue;
      const topicM = /\btopic\s*:\s*"([^"]+)"/.exec(argsStr);
      items.push({
        kind,
        file: relFile,
        fullPath,
        line,
        topic: topicM ? topicM[1] : "",
        summary,
      });
    } else if (kind === "exercise") {
      const tail = text.slice(pos, pos + 64);
      const lblM = /^\s*<([^>]+)>/.exec(tail);
      if (!lblM) continue;
      const titleM = /\btitle\s*:\s*"([^"]+)"/.exec(argsStr);
      exercises.push({
        kind: "exercise",
        label: lblM[1].trim(),
        topic: titleM ? titleM[1] : "",
        file: relFile,
        fullPath,
        line,
        summary,
      });
    }
  }

  return { items, exercises, solvedLabels };
}

class ImeDaemon {
  constructor(extensionPath) {
    this.extensionPath = extensionPath;
    this.proc = null;
    this.buffer = "";
    this.pending = [];
  }

  ensureStarted() {
    if (process.platform !== "win32") {
      return false;
    }
    if (this.proc && !this.proc.killed) {
      return true;
    }
    const cfg = vscode.workspace.getConfiguration("castelSmartIme");
    const pythonBin = cfg.get("pythonPath", "python");
    const scriptPath = path.join(this.extensionPath, "win_ime_switch.py");

    try {
      this.proc = spawn(pythonBin, [scriptPath, "--daemon"], {
        stdio: ["pipe", "pipe", "ignore"],
        windowsHide: true,
      });
      this.proc.stdout.setEncoding("utf8");
      this.proc.stdout.on("data", (chunk) => {
        this.buffer += chunk;
        let idx;
        while ((idx = this.buffer.indexOf("\n")) !== -1) {
          const line = this.buffer.slice(0, idx).trim();
          this.buffer = this.buffer.slice(idx + 1);
          const resolver = this.pending.shift();
          if (resolver) resolver(line);
        }
      });
      this.proc.on("exit", () => {
        this.proc = null;
        while (this.pending.length) {
          const r = this.pending.shift();
          if (r) r("");
        }
      });
      return true;
    } catch (_) {
      this.proc = null;
      return false;
    }
  }

  send(cmd) {
    if (!this.ensureStarted()) {
      return Promise.resolve("");
    }
    return new Promise((resolve) => {
      const timer = setTimeout(() => resolve(""), 800);
      this.pending.push((val) => {
        clearTimeout(timer);
        resolve(val);
      });
      try {
        this.proc.stdin.write(cmd + "\n");
      } catch (_) {
        clearTimeout(timer);
        resolve("");
      }
    });
  }

  dispose() {
    if (this.proc && !this.proc.killed) {
      try {
        this.proc.stdin.write("quit\n");
        this.proc.stdin.end();
      } catch (_) {}
      setTimeout(() => {
        if (this.proc && !this.proc.killed) {
          try {
            this.proc.kill();
          } catch (_) {}
        }
      }, 200);
    }
    this.proc = null;
  }
}

function findFigHelper(docFsPath) {
  const cfg = vscode.workspace.getConfiguration("castelSmartIme");
  const candidates = [];
  const cfgRoot = (cfg.get("repoRoot", "") || "").trim();
  if (cfgRoot) {
    candidates.push(path.join(cfgRoot, "scripts", "fig_helper.py"));
  }
  if (process.env.CASTEL_TYPST_ROOT) {
    candidates.push(path.join(process.env.CASTEL_TYPST_ROOT, "scripts", "fig_helper.py"));
  }
  const folders = vscode.workspace.workspaceFolders || [];
  for (const f of folders) {
    candidates.push(path.join(f.uri.fsPath, "scripts", "fig_helper.py"));
  }
  let cur = docFsPath ? path.dirname(docFsPath) : "";
  for (let depth = 0; depth < 7 && cur; depth++) {
    candidates.push(path.join(cur, "scripts", "fig_helper.py"));
    const parent = path.dirname(cur);
    if (parent === cur) break;
    cur = parent;
  }
  for (const c of candidates) {
    if (c && fs.existsSync(c)) return c;
  }
  return "";
}

function resolveFiguresDir(docFsPath) {
  const parent = path.dirname(docFsPath);
  const grandParent = path.dirname(parent);
  if (
    path.basename(parent).toLowerCase() === "lectures" ||
    fs.existsSync(path.join(grandParent, "master.typ"))
  ) {
    return path.join(grandParent, "figures");
  }
  return path.join(parent, "figures");
}

function collectCourseTypstFiles(docFsPath) {
  const parent = path.dirname(docFsPath);
  const grandParent = path.dirname(parent);
  let courseDir = "";
  if (path.basename(parent).toLowerCase() === "lectures" && fs.existsSync(path.join(grandParent, "master.typ"))) {
    courseDir = grandParent;
  } else if (fs.existsSync(path.join(parent, "lectures")) && fs.existsSync(path.join(parent, "master.typ"))) {
    courseDir = parent;
  }
  if (courseDir) {
    const lecDir = path.join(courseDir, "lectures");
    if (fs.existsSync(lecDir)) {
      const files = fs
        .readdirSync(lecDir)
        .filter((f) => f.toLowerCase().endsWith(".typ"))
        .sort((a, b) => {
          const na = parseInt((a.match(/\d+/) || ["999999"])[0], 10);
          const nb = parseInt((b.match(/\d+/) || ["999999"])[0], 10);
          return na !== nb ? na - nb : a.localeCompare(b);
        })
        .map((f) => ({
          rel: `lectures/${f}`,
          fullPath: path.join(lecDir, f),
        }));
      if (files.length > 0) return files;
    }
  }
  return [{ rel: path.basename(docFsPath), fullPath: docFsPath }];
}

function runFigHelperAsync(args) {
  const cfg = vscode.workspace.getConfiguration("castelSmartIme");
  const pythonBin = cfg.get("pythonPath", "python");
  return new Promise((resolve, reject) => {
    execFile(
      pythonBin,
      args,
      {
        encoding: "utf8",
        timeout: 10000,
        windowsHide: true,
        env: Object.assign({}, process.env, { PYTHONUTF8: "1", PYTHONIOENCODING: "utf-8" }),
      },
      (err, stdout, stderr) => {
        if (err) {
          reject(new Error((stderr || err.message || "").trim()));
        } else {
          resolve((stdout || "").trim());
        }
      }
    );
  });
}

function makeSlugFromCaption(caption) {
  const ascii = (caption || "")
    .toLowerCase()
    .replace(/\s+/g, "-")
    .replace(/[^a-z0-9_-]/g, "")
    .replace(/^-+|-+$/g, "");
  if (ascii.length >= 2) {
    return ascii;
  }
  const now = new Date();
  const pad = (n) => String(n).padStart(2, "0");
  return `fig-${now.getFullYear()}${pad(now.getMonth() + 1)}${pad(now.getDate())}-${pad(now.getHours())}${pad(now.getMinutes())}${pad(now.getSeconds())}`;
}

function activate(context) {
  const daemon = new ImeDaemon(context.extensionPath);
  const statusBar = vscode.window.createStatusBarItem(vscode.StatusBarAlignment.Right, 100);
  statusBar.command = "castelSmartIme.toggle";

  const mathDecoration = vscode.window.createTextEditorDecorationType({
    backgroundColor: "rgba(59, 130, 246, 0.08)",
    border: "1px solid rgba(59, 130, 246, 0.30)",
    borderRadius: "3px",
  });

  // appliedImeZone 记录系统输入法实际已切换到的逻辑态（"en" | "text" | null）
  let appliedImeZone = null;
  let lastVisualZone = null;
  let savedTextMode = "zh";
  let lastSwitchMethod = "";
  let switchQueue = Promise.resolve();
  let debounceTimer = null;
  let lastDocEditTime = 0;

  function getConfig() {
    const cfg = vscode.workspace.getConfiguration("castelSmartIme");
    return {
      enabled: cfg.get("enabled", true),
      languages: cfg.get("languages", ["typst"]),
      switchInCode: cfg.get("switchInCode", true),
      restoreChinese: cfg.get("restoreChineseOnLeave", true),
      debounceMs: Math.max(0, Number(cfg.get("cursorSwitchDebounceMs", 120)) || 0),
      highlightMathZone: cfg.get("highlightMathZone", true),
    };
  }

  function clearDebounce() {
    if (debounceTimer) {
      clearTimeout(debounceTimer);
      debounceTimer = null;
    }
  }

  function updateStatusBar(editor, visualZone) {
    const { enabled, languages } = getConfig();
    if (!editor || !languages.includes(editor.document.languageId)) {
      statusBar.hide();
      return;
    }
    if (!enabled) {
      statusBar.text = "$(circle-slash) Typst IME: 关";
      statusBar.tooltip = "点击重新开启数学/代码区自动英文输入法";
      statusBar.show();
      return;
    }
    const suffix = lastSwitchMethod ? ` (${lastSwitchMethod})` : "";
    if (visualZone === "math") {
      statusBar.text = "$(symbol-operator) Typst: 数学 [EN]";
      statusBar.tooltip = `当前位于公式 $...$ 内，已切英文${suffix}（点击可开关）`;
    } else if (visualZone === "code") {
      statusBar.text = "$(code) Typst: 代码 [EN]";
      statusBar.tooltip = `当前位于 Typst 代码/标签区，已切英文${suffix}（字符串与 [...] 内自动保持中文）`;
    } else {
      statusBar.text = "$(globe) Typst: 正文 [中文]";
      statusBar.tooltip = `当前位于中文正文区${suffix}（点击可开关）`;
    }
    statusBar.show();
  }

  function updateMathHighlight(editor, ctx, cfg) {
    if (!editor) return;
    if (!cfg.highlightMathZone || !cfg.languages.includes(editor.document.languageId) || ctx.mode !== "math") {
      editor.setDecorations(mathDecoration, []);
      return;
    }
    const rng = findEnclosingMathRange(editor.document, editor.selection.active, ctx.mathStartOffset);
    editor.setDecorations(mathDecoration, rng ? [rng] : []);
  }

  function enqueueSwitch(target, recordPrev) {
    switchQueue = switchQueue.then(async () => {
      if (target === "en") {
        if (recordPrev) {
          const cur = await daemon.send("get");
          if (cur === "zh" || cur === "en") {
            savedTextMode = cur;
          }
        }
        lastSwitchMethod = await daemon.send("en");
      } else if (target === "zh") {
        lastSwitchMethod = await daemon.send("zh");
      }
      if (vscode.window.activeTextEditor) {
        updateStatusBar(vscode.window.activeTextEditor, lastVisualZone);
      }
    });
  }

  function applyImeTransition(desiredImeZone, cfg) {
    if (!cfg.enabled) {
      appliedImeZone = desiredImeZone;
      return;
    }
    if (desiredImeZone === appliedImeZone) {
      return;
    }
    const prev = appliedImeZone;
    appliedImeZone = desiredImeZone;

    if (desiredImeZone === "en") {
      enqueueSwitch("en", prev === "text" || prev === null);
    } else if (prev === "en" && cfg.restoreChinese && savedTextMode === "zh") {
      enqueueSwitch("zh", false);
    }
  }

  function handleEditorState(editor, opts = {}) {
    const cfg = getConfig();
    if (!editor || !cfg.languages.includes(editor.document.languageId)) {
      clearDebounce();
      appliedImeZone = null;
      lastVisualZone = null;
      statusBar.hide();
      return;
    }

    const ctx = getTypstCursorContext(editor.document, editor.selection.active);
    const visualZone = ctx.zone === "code" && !cfg.switchInCode ? "text" : ctx.zone;
    lastVisualZone = visualZone;

    // 状态栏与数学区微高亮 0ms 实时反馈
    updateStatusBar(editor, visualZone);
    updateMathHighlight(editor, ctx, cfg);

    if (!cfg.enabled) {
      clearDebounce();
      appliedImeZone = visualZone === "text" ? "text" : "en";
      return;
    }

    const desiredImeZone = visualZone === "text" ? "text" : "en";
    if (desiredImeZone === appliedImeZone) {
      clearDebounce();
      return;
    }

    const recentlyEdited = Date.now() - lastDocEditTime < 90;
    const immediate = Boolean(opts.immediate) || recentlyEdited || cfg.debounceMs === 0;

    if (immediate) {
      clearDebounce();
      applyImeTransition(desiredImeZone, cfg);
    } else {
      // 纯方向键/鼠标扫过公式或代码区：防抖 120ms，路过不乱闪切，停住再平滑切换
      clearDebounce();
      debounceTimer = setTimeout(() => {
        debounceTimer = null;
        const active = vscode.window.activeTextEditor;
        if (!active || active !== editor) return;
        const latestCfg = getConfig();
        const latestCtx = getTypstCursorContext(active.document, active.selection.active);
        const latestVisual = latestCtx.zone === "code" && !latestCfg.switchInCode ? "text" : latestCtx.zone;
        const latestDesired = latestVisual === "text" ? "text" : "en";
        applyImeTransition(latestDesired, latestCfg);
      }, cfg.debounceMs);
    }
  }

  // 智能 Ctrl+m：一次行内 `$|$`，空 `$|$` 内再按一次自动升级为 Typst 行间块 `$\n  |\n$`
  const smartMathCmd = vscode.commands.registerCommand("castelSmartIme.smartMath", async () => {
    const editor = vscode.window.activeTextEditor;
    if (!editor) return;
    const doc = editor.document;
    const pos = editor.selection.active;
    const lineText = doc.lineAt(pos.line).text;

    const charBefore = pos.character > 0 ? lineText[pos.character - 1] : "";
    const charAfter = pos.character < lineText.length ? lineText[pos.character] : "";

    if (charBefore === "$" && charAfter === "$") {
      const replaceRange = new vscode.Range(
        new vscode.Position(pos.line, pos.character - 1),
        new vscode.Position(pos.line, pos.character + 1)
      );
      await editor.insertSnippet(new vscode.SnippetString("\\$\n  $1\n\\$$0"), replaceRange);
      clearDebounce();
      appliedImeZone = "en";
      lastVisualZone = "math";
      enqueueSwitch("en", false);
      updateStatusBar(editor, "math");
      return;
    }

    if (isInsideMath(doc, pos)) {
      const maxLine = Math.min(doc.lineCount - 1, pos.line + 30);
      for (let ln = pos.line; ln <= maxLine; ln++) {
        const txt = doc.lineAt(ln).text;
        const startCol = ln === pos.line ? pos.character : 0;
        for (let c = startCol; c < txt.length; c++) {
          if (txt[c] === "\\") {
            c++;
            continue;
          }
          if (txt[c] === "$") {
            const nextPos = new vscode.Position(ln, c + 1);
            editor.selection = new vscode.Selection(nextPos, nextPos);
            handleEditorState(editor, { immediate: true });
            return;
          }
        }
      }
    }

    const wasText = appliedImeZone !== "en";
    await editor.insertSnippet(new vscode.SnippetString("\\$$1\\$$0"));
    clearDebounce();
    appliedImeZone = "en";
    lastVisualZone = "math";
    enqueueSwitch("en", wasText);
    updateStatusBar(editor, "math");
  });

  const displayMathCmd = vscode.commands.registerCommand("castelSmartIme.displayMath", async () => {
    const editor = vscode.window.activeTextEditor;
    if (!editor) return;
    const wasText = appliedImeZone !== "en";
    await editor.insertSnippet(new vscode.SnippetString("\n\\$\n  $1\n\\$\n$0"));
    clearDebounce();
    appliedImeZone = "en";
    lastVisualZone = "math";
    enqueueSwitch("en", wasText);
    updateStatusBar(editor, "math");
  });

  // Castel 原版同款 Alt+D：插完图画完回来按 Tab 选中整个图名改名，再按 Tab 跳下一行
  const createFigureCmd = vscode.commands.registerCommand("castelSmartIme.createFigure", async () => {
    const editor = vscode.window.activeTextEditor;
    if (!editor) return;
    const docFs = editor.document.uri.fsPath;
    const helper = findFigHelper(docFs);
    if (!helper) {
      vscode.window.showWarningMessage("未找到 scripts/fig_helper.py，请先打开 castel-typst 仓库目录。");
      return;
    }

    const line = editor.document.lineAt(editor.selection.active.line);
    const rawTitle = line.text.trim();
    const isCommentOrCode = rawTitle.startsWith("#") || rawTitle.startsWith("//");
    const caption = !isCommentOrCode && rawTitle ? rawTitle : "";
    const slug = makeSlugFromCaption(caption);

    const args = [helper, "create", slug, "--source-file", docFs, "--open", "--snippet-only"];
    if (caption) {
      args.push("--caption", caption);
    }

    try {
      const snippetLine = await runFigHelperAsync(args);
      const m = snippetLine.match(/image\("([^"]+)"/);
      const relPath = m ? m[1] : `figures/${slug}.svg`;
      const finalCap = caption || slug;
      const inserted = `#incfig(image("${relPath}", width: 78%), caption: [${finalCap}]) <fig:${slug}>`;

      await editor.edit((eb) => {
        if (caption) {
          eb.replace(line.range, inserted);
        } else {
          eb.insert(editor.selection.active, inserted);
        }
      });
      const endPos = new vscode.Position(line.lineNumber, editor.document.lineAt(line.lineNumber).text.length);
      editor.selection = new vscode.Selection(endPos, endPos);
      handleEditorState(editor, { immediate: true });
      vscode.window.setStatusBarMessage(
        `已新建 ${slug}.svg 并打开 Inkscape（画完 Ctrl+S -> Ctrl+W，回 VS Code 按 Tab 直接改图名）`,
        4500
      );
    } catch (err) {
      vscode.window.showErrorMessage(`新建 Inkscape 矢量图失败：${err.message}`);
    }
  });

  // PixPin 一键插图 Alt+I：插完直接按 Tab 选中整个图名改名，再按 Tab 跳下一行
  const pasteFigureCmd = vscode.commands.registerCommand("castelSmartIme.pasteFigure", async () => {
    const editor = vscode.window.activeTextEditor;
    if (!editor) return;
    const docFs = editor.document.uri.fsPath;
    const helper = findFigHelper(docFs);
    if (!helper) {
      vscode.window.showWarningMessage("未找到 scripts/fig_helper.py，请先打开 castel-typst 仓库目录。");
      return;
    }

    const line = editor.document.lineAt(editor.selection.active.line);
    const rawTitle = line.text.trim();
    const isCommentOrCode = rawTitle.startsWith("#") || rawTitle.startsWith("//");
    const caption = !isCommentOrCode && rawTitle ? rawTitle : "";

    const args = [helper, "paste", "--source-file", docFs, "--snippet-only"];
    let slug = "";
    if (caption) {
      args.push("--caption", caption);
      slug = makeSlugFromCaption(caption);
      args.push("--name", slug);
    }

    try {
      const snippetLine = await runFigHelperAsync(args);
      const m = snippetLine.match(/image\("([^"]+)"[\s\S]*<fig:([^>]+)>/);
      const relPath = m ? m[1] : `figures/${slug || "fig"}.png`;
      const finalSlug = m ? m[2] : (slug || "fig");
      const finalCap = caption || finalSlug;
      const inserted = `#incfig(image("${relPath}", width: 78%), caption: [${finalCap}]) <fig:${finalSlug}>`;

      await editor.edit((eb) => {
        if (caption) {
          eb.replace(line.range, inserted);
        } else {
          eb.insert(editor.selection.active, inserted);
        }
      });
      const endPos = new vscode.Position(line.lineNumber, editor.document.lineAt(line.lineNumber).text.length);
      editor.selection = new vscode.Selection(endPos, endPos);
      handleEditorState(editor, { immediate: true });
      vscode.window.setStatusBarMessage("已保存截图：按 Tab 选中整个图名改名，再按 Tab 跳下一行", 3500);
    } catch (err) {
      vscode.window.showWarningMessage(`剪贴板插图提示：${err.message}`);
    }
  });

  // Obsidian LaTeX Suite 同款 Smart Tab（平衡感知 Tabout + #incfig 图名选中）
  const smartTabCmd = vscode.commands.registerCommand("castelSmartIme.smartTab", async () => {
    const editor = vscode.window.activeTextEditor;
    if (!editor) return;

    const act = computeSmartTabAction(editor.document, editor.selection);
    if (act.action === "select") {
      editor.selection = new vscode.Selection(
        new vscode.Position(act.start.line, act.start.character),
        new vscode.Position(act.end.line, act.end.character)
      );
      handleEditorState(editor, { immediate: true });
      return;
    }
    if (act.action === "move") {
      const target = new vscode.Position(act.pos.line, act.pos.character);
      editor.selection = new vscode.Selection(target, target);
      handleEditorState(editor, { immediate: true });
      return;
    }
    if (act.action === "nextLine") {
      const ln = act.line;
      const doc = editor.document;
      const eol = new vscode.Position(ln, doc.lineAt(ln).text.length);
      if (ln + 1 < doc.lineCount && doc.lineAt(ln + 1).text.trim() === "") {
        const nextPos = new vscode.Position(ln + 1, 0);
        editor.selection = new vscode.Selection(nextPos, nextPos);
      } else {
        await editor.edit((eb) => {
          eb.insert(eol, "\n");
        });
        const nextPos = new vscode.Position(ln + 1, 0);
        editor.selection = new vscode.Selection(nextPos, nextPos);
      }
      handleEditorState(editor, { immediate: true });
      return;
    }

    await vscode.commands.executeCommand("tab");
  });

  // 课后整理一键跳转 Alt+R：扫描全课程所有未处理的 #doubt、#proof-todo 与未配对解答的 #exercise
  const reviewItemsCmd = vscode.commands.registerCommand("castelSmartIme.reviewItems", async () => {
    const editor = vscode.window.activeTextEditor;
    if (!editor) return;
    const docFs = editor.document.uri.fsPath;
    const targets = collectCourseTypstFiles(docFs);

    const openDocsByPath = new Map();
    for (const d of vscode.workspace.textDocuments) {
      openDocsByPath.set(path.resolve(d.uri.fsPath).toLowerCase(), d.getText());
    }

    const allDoubts = [];
    const allTodos = [];
    const allExercises = [];
    const allSolved = new Set();

    for (const t of targets) {
      const key = path.resolve(t.fullPath).toLowerCase();
      let text = openDocsByPath.get(key);
      if (text === undefined) {
        try {
          text = fs.readFileSync(t.fullPath, "utf8");
        } catch (_) {
          continue;
        }
      }
      const res = scanReviewItemsFromText(text, t.rel, t.fullPath);
      for (const it of res.items) {
        if (it.kind === "doubt") allDoubts.push(it);
        else allTodos.push(it);
      }
      for (const ex of res.exercises) allExercises.push(ex);
      for (const lbl of res.solvedLabels) allSolved.add(lbl);
    }

    const unsolved = allExercises.filter((ex) => !allSolved.has(ex.label));
    const picks = [];

    for (const it of allDoubts) {
      picks.push({
        label: `$(question) 存疑${it.topic ? `：${it.topic}` : ""}`,
        description: `${it.file}:${it.line}`,
        detail: it.summary || "（无正文）",
        fullPath: it.fullPath,
        line: it.line,
      });
    }
    for (const it of allTodos) {
      picks.push({
        label: `$(edit) 证明待补${it.topic ? `：${it.topic}` : ""}`,
        description: `${it.file}:${it.line}`,
        detail: it.summary || "（无正文）",
        fullPath: it.fullPath,
        line: it.line,
      });
    }
    for (const ex of unsolved) {
      picks.push({
        label: `$(checklist) 未解习题 <${ex.label}>${ex.topic ? `：${ex.topic}` : ""}`,
        description: `${ex.file}:${ex.line}`,
        detail: ex.summary || "（无题干）",
        fullPath: ex.fullPath,
        line: ex.line,
      });
    }

    if (picks.length === 0) {
      vscode.window.showInformationMessage("本课程当前暂无未处理的课堂存疑、待补证明或未解习题。");
      return;
    }

    const picked = await vscode.window.showQuickPick(picks, {
      matchOnDescription: true,
      matchOnDetail: true,
      placeHolder: `共 ${allDoubts.length} 条存疑 · ${allTodos.length} 条证明待补 · ${unsolved.length} 道未解习题（回车直接跳转补全）`,
    });
    if (!picked) return;

    const targetDoc = await vscode.workspace.openTextDocument(picked.fullPath);
    const targetEditor = await vscode.window.showTextDocument(targetDoc);
    const ln = Math.max(0, Math.min(picked.line - 1, targetDoc.lineCount - 1));
    const pos = new vscode.Position(ln, 0);
    targetEditor.selection = new vscode.Selection(pos, pos);
    targetEditor.revealRange(new vscode.Range(pos, pos), vscode.TextEditorRevealType.InCenter);
  });

  // Castel Rofi 同款二次编辑 Alt+U
  const editFigureCmd = vscode.commands.registerCommand("castelSmartIme.editFigure", async () => {
    const editor = vscode.window.activeTextEditor;
    if (!editor) return;
    const docFs = editor.document.uri.fsPath;
    const helper = findFigHelper(docFs);
    if (!helper) {
      vscode.window.showWarningMessage("未找到 scripts/fig_helper.py，请先打开 castel-typst 仓库目录。");
      return;
    }

    const lineText = editor.document.lineAt(editor.selection.active.line).text;
    const match = lineText.match(/image\(\s*"([^"]+\.svg)"/);
    if (match) {
      try {
        await runFigHelperAsync([helper, "edit", "--source-file", docFs, "--line", lineText]);
        vscode.window.setStatusBarMessage(`已在 Inkscape 中打开 ${match[1]}`, 3000);
        return;
      } catch (err) {
        vscode.window.showErrorMessage(`打开 SVG 失败：${err.message}`);
        return;
      }
    }

    const figDir = resolveFiguresDir(docFs);
    if (!fs.existsSync(figDir)) {
      vscode.window.showInformationMessage("当前目录尚无 figures/ 文件夹，按 Alt+D 可新建矢量图。");
      return;
    }
    const svgs = fs
      .readdirSync(figDir)
      .filter((f) => f.toLowerCase().endsWith(".svg"))
      .map((f) => ({
        label: f,
        mtime: fs.statSync(path.join(figDir, f)).mtimeMs,
      }))
      .sort((a, b) => b.mtime - a.mtime);

    if (svgs.length === 0) {
      vscode.window.showInformationMessage("figures/ 目录中尚无 .svg 矢量图，按 Alt+D 可新建。");
      return;
    }

    const picked = await vscode.window.showQuickPick(
      svgs.map((s) => ({ label: s.label, description: "在 Inkscape 中二次编辑" })),
      { placeHolder: "选择要二次编辑的 SVG 矢量图（按最近修改排序）" }
    );
    if (!picked) return;

    try {
      await runFigHelperAsync([helper, "edit", picked.label, "--source-file", docFs]);
      vscode.window.setStatusBarMessage(`已在 Inkscape 中打开 ${picked.label}`, 3000);
    } catch (err) {
      vscode.window.showErrorMessage(`打开 SVG 失败：${err.message}`);
    }
  });

  const toggleCmd = vscode.commands.registerCommand("castelSmartIme.toggle", async () => {
    const cfg = vscode.workspace.getConfiguration("castelSmartIme");
    const next = !cfg.get("enabled", true);
    await cfg.update("enabled", next, vscode.ConfigurationTarget.Global);
    vscode.window.setStatusBarMessage(
      `Castel Typst 数学/代码区自动英文输入法：${next ? "已开启" : "已关闭"}`,
      2500
    );
    handleEditorState(vscode.window.activeTextEditor, { immediate: true });
  });

  context.subscriptions.push(
    daemon,
    statusBar,
    mathDecoration,
    toggleCmd,
    smartMathCmd,
    displayMathCmd,
    createFigureCmd,
    pasteFigureCmd,
    editFigureCmd,
    smartTabCmd,
    reviewItemsCmd,
    { dispose: clearDebounce },
    vscode.workspace.onDidChangeTextDocument((e) => {
      if (e.contentChanges && e.contentChanges.length > 0) {
        lastDocEditTime = Date.now();
      }
    }),
    vscode.window.onDidChangeTextEditorSelection((e) => handleEditorState(e.textEditor)),
    vscode.window.onDidChangeActiveTextEditor((editor) => {
      clearDebounce();
      appliedImeZone = null;
      handleEditorState(editor, { immediate: true });
    }),
    vscode.workspace.onDidChangeConfiguration((e) => {
      if (e.affectsConfiguration("castelSmartIme")) {
        handleEditorState(vscode.window.activeTextEditor, { immediate: true });
      }
    })
  );

  if (vscode.window.activeTextEditor) {
    handleEditorState(vscode.window.activeTextEditor, { immediate: true });
  }
}

function deactivate() {}

module.exports = {
  activate,
  deactivate,
  getTypstCursorContext,
  isInsideMath,
  computeSmartTabAction,
  scanReviewItemsFromText,
};
