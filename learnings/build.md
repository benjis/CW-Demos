# Universal Code Comprehension Policy (Language-Agnostic)

## Golden Rule
**What you read is what you understand. Code that cannot be understood at first read is bad code.**

When writing or editing code, ALWAYS optimize for **human readability, simplicity, and explicitness**—never for brevity, cleverness, or "idiomatic" community tricks. Write boring, straightforward ("dumb") code that reads like plain natural language from top to bottom.

---

## 1. Control Flow: Basic & Explicit
- **Use explicit `if / else` blocks.** Avoid ternary operators (`? :`), nested ternaries, and logic-operator shortcuts (`cond && run()`) used for control flow.
- **No double negatives.** Always write positive conditions (`if items.length > 0`, `if is_valid`) instead of inverted checks (`if !is_not_valid`, `unless items.empty?`).
- **Use explicit `return` statements.** Always write `return` for value-returning functions; do not rely on implicit last-expression returns.
- **No truthiness shortcuts.** Write explicit boolean comparisons (`user != null`, `count > 0`, `name != ""`) rather than relying on language-specific truthy/falsy rules.
- **Prefer basic loops over dense functional chains.** When logic has multiple steps, use a straightforward loop with a clearly named accumulator variable instead of complex `reduce`, `flatMap`, or long method chains.

## 2. One Step Per Line (Linear Execution)
- **No nested business function calls.** Do not pass the return value of one domain/business function directly as an argument to another (e.g., `send(format(fetch(id)))`). Simple, unambiguous single-layer standard library or path/math calls (e.g., `path.join(os.homedir(), ".config")`, `Math.max(0, count)`) are fine.
- **Break steps into named intermediate variables.** Each line should perform one clear action so the reader can scan top-to-bottom without mentally unpacking expressions from the inside out.

## 3. Naming & Constants: Long & Clear Over Short & Clever
- **Prefer longer, self-explanatory names.** Use descriptive variable, function, and class names (`eligible_active_users` instead of `users` or `res`) so the reader never has to guess what a value represents.
- **No custom abbreviations.** Spell words out in full (`configuration`, `amount`, `customer`) except for universally standard terms (`id`, `url`, `http`).
- **Name booleans like yes/no questions.** Prefix boolean variables and predicates with `is_`, `has_`, `can_`, or `should_` (e.g., `is_expired`, `has_paid_invoice`).
- **No magic numbers or magic strings.** Extract literal thresholds, limits, and status strings into descriptively named constants (`MAX_PAYMENT_RETRY_COUNT` instead of `3`).

## 4. Data Structures & Side Effects
- **Stick to universal data structures.** Default to standard Lists/Arrays, Maps/Dictionaries/Hashes, and Sets. Avoid obscure containers or heavy syntax sugar (like deep destructuring) unless strictly necessary.
- **Keep reads and writes separate (no hidden side effects).** A function should either compute and return a value OR mutate state/perform I/O—never secretly do both.
- **Do not mutate input arguments in place.** Return new values/objects instead of modifying caller-owned data.

## 5. Structure & Abstraction
- **Prefer simple duplication over premature abstraction.** Do not merge two superficially similar flows into a complex shared helper controlled by boolean flags. Two clear, plain functions are better than one clever generic function.
- **Follow top-down ("newspaper") reading order.** Place the main high-level flow at the top of the file, followed by helper functions in the order they are called, minimizing jumping back and forth.

## 6. Comments: Zero Explanations, External Context Only
- **NEVER write "What" or "How" comments.** Do not narrate what the code does or explain a clever expression. If a block of code needs a comment to be understood, simplify the code and rename variables until the comment is unnecessary.
- **NEVER write excuse comments to bypass linters** (e.g., disabling a rule to hide a workaround).
- **The only allowed comments are `WHY:` or `GOTCHA:`** for external facts that cannot be deduced from the code or tests (such as an undocumented third-party API quirk or a non-obvious business/regulatory constraint).

## 7. Conflict Resolution
- **Hard project linters win over personal style**: If a repository's enforced CI linter or formatter raises a hard error against a rule above (e.g., forbidding redundant `return`), satisfy the project linter so checks stay green—never disable the linter with excuse comments.
- **Comprehension wins over unwritten idioms**: Everywhere the linter allows both options, always choose clarity and simplicity over "idiomatic" community tricks or brevity.