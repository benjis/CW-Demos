> Note: This is an optional, highly opinionated personal coding policy (loaded via cw-learn / ~/.config/cw/learnings/build.md). Comprehension Workflow does not enforce these rules by default—this file is included to show how strictly cw-build follows your own readability preferences.

# If I Don't Understand It, It's Bad Code: Why an Opinionated, Language-Agnostic Policy Beats Community Style Guides in the Agentic Era

*[English](#english) · [简体中文](#简体中文)*

---

## English

For thirty years, community style guides and default linters have been a compromise between two competing costs: **the cost of writing code** and **the cost of reading it**.

When humans typed every character by hand, compact idioms made sense. Clever one-liners, shorthand syntax, implicit returns, and language-specific sugar saved keystrokes and vertical space. We called it "idiomatic." We called it "elegant."

In the agentic era, that economic equation has flipped completely.

**Code generation is now effectively free. Human comprehension is the only bottleneck.**

An AI coding agent can write working code faster than any human, but once that code ships, *you* are the one who reviews it, debugs it, and takes responsibility for it. Saving three lines of indentation buys you nothing if it forces you to pause for five seconds to mentally unpack what a line actually does.

That leads to a single Golden Rule for the agentic era:

> **What you read is what you understand. If I don't understand it at first read, it's bad code.**

### 1. Why "Dumb", Language-Agnostic Code Wins

Community style guides optimize for **language proficiency**—showing off how concisely a specific language can express an idea. When you are reviewing five times more code per day across multiple projects or languages, you don't want poetry. You want boring, explicit, top-to-bottom "dumb" code that reads like plain natural language.

An opinionated, language-agnostic comprehension policy strips away language tricks and sticks to universal basics that any engineer can parse instantly:

* **Basic, explicit control flow:** Plain `if / else` blocks, explicit `return` statements, positive conditions (no double negatives), explicit boolean comparisons (no truthiness traps), and straightforward loops over dense functional chains.
* **One step per line:** No nested function calls. Break intermediate steps into clearly named local variables so the reader scans top-to-bottom without unpacking expressions from the inside out.
* **Long, obvious names over short, clever ones:** Spell words out. Name booleans like yes/no questions (`is_expired`, `has_paid_invoice`). Extract magic numbers and strings into named constants.
* **Universal data structures & clear boundaries:** Default to standard lists, maps/dictionaries, and sets. Keep reads and writes separate, and avoid mutating input arguments in place.
* **Simple duplication over premature abstraction:** Two plain, readable functions are better than one "clever" generic helper controlled by boolean flags.
* **Zero explanatory comments:** Never write comments explaining *what* or *how* the code works—if code needs a comment to be understood, simplify the code and delete the comment. Only allow `WHY:` or `GOTCHA:` comments for external facts that cannot be deduced from the codebase itself.

### 2. Why Community Defaults Work Against You

Large language models are trained on massive amounts of community-style code. Left unguided, an agent's default instinct is to write "idiomatic, clever" code—and to over-engineer abstractions because that looks like "senior" code in its training data.

Worse, default linters are built to reinforce those same community habits. They will happily nag you to make code *more* compact, even when the compact version is harder to read. If a generic style rule conflicts with clarity, **comprehension must win**—even if it means relaxing or overriding the default linter.

### 3. What About Team Collaboration?

The most common pushback to an opinionated personal policy is: *"Style guides exist for team consistency—ten developers with ten policies would wreck our diffs."*

That is completely fair. On a solo project, a personalized comprehension policy is a superpower. On a multi-engineer team, the goal isn't ten competing policies—it is shifting the team's shared standard from **"community cleverness"** to a **"shared explicitness baseline."** Engineers will argue forever about what looks "elegant." They agree very quickly on what is plain, direct, and unambiguous.

---

When humans wrote code, we rewarded brevity and mastery of language tricks.  
When agents write code, **the only metric that matters is how fast a human can read it, verify it, and safely take responsibility for it.**

---

## 简体中文

# 我读不懂的，就是坏代码：为什么在 Agent 时代，个人理解策略胜过社区默认规范

过去三十年，所有编程语言的社区风格指南（Community Style Guide）和默认 Linter，本质上都是在做一件事：**在“写代码的成本”和“读代码的成本”之间找折中。**

在人类手敲每一行代码的时代，这种折中很合理。紧凑的一行写法、各种语法糖、隐式返回和缩写技巧，既少敲键盘，看起来又“地道（idiomatic）”、优雅。

但在 AI Coding Agent 时代，这个经济学前提已经彻底反转了。

**代码生成的成本趋近于零，人类“读懂并验证代码”的精力，成了唯一的交付瓶颈。**

AI 写能跑的代码已经比人快得多，但代码一旦上线，负责 Review、排障、兜底和背锅的依然是人。如果一段所谓的“优雅代码”省了三行缩进，却让你多停顿五秒钟去人肉展开它的逻辑，那它在今天就是坏代码。

因此，Agent 时代的新黄金法则只有一句话：

> **所见即所懂（What you read is what you understand）。我第一眼读不懂的代码，就是坏代码。**

### 1. 为什么“傻、直白、跨语言通用”的代码赢了

社区规范很多时候优化的是**语言熟练度**——展示这门语言能把一段逻辑写得多精炼。但当你每天要 Review 比以前多几倍的 AI 生成代码，甚至跨越多门语言时，你不需要读诗。你需要的是**无聊、显式、从上往下像自然语言一样直白**的“傻代码”。

一套有明确立场、与具体语言无关的理解策略（Language-Agnostic Comprehension Policy），核心就是抛弃语言黑魔法，回归所有工程师一眼就能看穿的基本盘：

* **最基础、显式的控制流：** 用直白的 `if / else` 代替三元运算符和短路技巧；写显式 `return`；永远写正向判断（拒绝双重否定）；写明确的布尔比较（拒绝不同语言各打各的真值陷阱）；宁可用直白的循环，也不要写让人头晕的高阶函数长链。
* **一行只做一件事：** 禁止嵌套函数调用。把每一步拆成命名清晰的中间变量，像流水账一样从上往下排开，不需要人脑由内向外拆括号。
* **长而直观的命名胜过简短聪明：** 拒绝自创缩写，变量名和方法名宁可写长也不要让人猜；布尔值像一般疑问句一样命名（如 `is_expired`、`has_paid_invoice`）；消除魔法数字和魔法字符串。
* **通用数据结构与清晰边界：** 优先使用列表、字典/映射、集合这三大通用结构；读写分离，不隐藏副作用，不原地修改入参。
* **宁可适度重复，不要过早抽象：** 两份直白易懂的函数，远胜于一个靠一堆布尔开关硬凑出来的“通用抽象”。
* **零解释性注释：** 禁止写解释“代码在干嘛”的注释——如果一段代码需要注释才能看懂，说明代码不够傻，应该拆分重命名后把注释删掉。唯一允许的只有 `WHY:` 或 `GOTCHA:`，用来记录代码本身推不出来的外部事实。

### 2. 为什么社区默认规范反而会拖后腿

大模型是在海量社区风格代码上训练出来的，它的默认惯性就是写“聪明、地道”的代码，甚至倾向于过度抽象，因为这在训练数据里看起来更像“资深工程师”。

更麻烦的是，默认 Linter 往往也在强化这套社区习惯，不断催促你把代码改得更紧凑，哪怕紧凑之后更难读。当通用风格规范和可读性发生冲突时，**理解优先**——哪怕这意味着放宽或覆盖默认的 Linter 规则。

### 3. 那团队协作怎么办？

对“个人化强立场策略”最常见的质疑是：“规范是为了团队统一，十个人十套策略，Git Diff 岂不是会乱套？”

这个质疑完全成立。在个人主导的项目里，个人理解策略是最高效的武器；而在多人团队里，目标并不是每人维护一套规范，而是**把团队的统一标准，从“追求社区式的聪明优雅”，切换成“最大公约数的直白基线”**。工程师对什么叫“优雅”永远争论不休，但对什么叫“直白、显式、不绕弯子”，其实极容易达成共识。

---

在人类写代码的时代，我们赞美精炼、巧妙和对语言技巧的掌控。  
在 Agent 写代码的时代，**好代码的唯一标准，是人类能不能在零摩擦的情况下一眼看懂它、验证它、并放心地对它负责。**