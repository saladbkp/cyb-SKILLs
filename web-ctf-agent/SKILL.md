---
name: web-ctf-agent
description: |
  **Web CTF Challenge Solver**: Autonomous agent for analyzing and solving web-based Capture The Flag (CTF) challenges. Performs source code auditing, vulnerability identification, exploit development, and automated testing against Docker or remote targets.

  MANDATORY TRIGGERS: CTF, capture the flag, web challenge, web exploit, find the flag, solve challenge, web vulnerability, hack challenge, CTF writeup, pentest challenge, security challenge, web security, exploit development. Use this skill whenever the user mentions CTF challenges, wants to find vulnerabilities in web applications, needs to write exploits, or wants to test security of web services — even if they don't explicitly say "CTF". Also trigger when the user provides source code for a web app and asks to find bugs, weaknesses, or security issues.
---

# Web CTF Agent

## Overview

This skill turns Claude into a methodical web CTF solver. Given challenge source code (and optionally a running target), it systematically audits the application, identifies vulnerability classes, develops working exploits, and retrieves flags. It follows a structured recon → analysis → exploit → verify pipeline inspired by context engineering: comprehensive knowledge (vulnerability patterns), concrete examples (exploit templates), and validation loops (test against target, iterate on failure).

## Workflow

### Phase 1: Reconnaissance

Before analyzing any code for vulnerabilities, build a complete mental model of the application. This phase matters because vulnerabilities hide in the gaps between components — you can't find them if you don't understand the whole system.

1. **Inventory the challenge files** — Use `find` or `ls -R` to list every file. Note the language, framework (Express, Flask, Django, Go, PHP, etc.), and the entry point.

2. **Read the Dockerfile** (if present) — This reveals runtime environment, flag locations (often `COPY flag.txt /app/flag.txt` or env vars like `FLAG=...`), exposed ports, and user permissions. Pay special attention to what gets copied in and the ENTRYPOINT/CMD.

3. **Read dependency manifests** — `package.json`, `requirements.txt`, `go.mod`, `composer.json`. Check for:
   - Outdated packages with known CVEs (search the web for `<package> <version> CVE`)
   - Unusual or custom packages that hint at attack surface
   - Version pinning (or lack thereof)

4. **Read ALL application source code** — Read every file top to bottom. Do not skim. For each file, note:
   - What routes/endpoints exist
   - What authentication/authorization is enforced
   - What user input is accepted and how it's validated
   - How data flows from request to database/filesystem/response
   - What the "goal state" is (flag is usually an expensive item, a restricted file, or an admin-only resource)

5. **Map the routes** — Create a mental map:
   ```
   POST /register  — Creates user, gives initial balance
   POST /login     — Authenticates, sets session cookie
   GET  /cart      — Returns cart items and balance (needs auth)
   POST /cart/add  — Adds items to cart (needs auth)
   POST /cart/checkout — Pays for items, returns zip of files (needs auth)
   ```

6. **Identify the flag** — Where is it? How do you get it? What's the intended barrier? (too expensive, wrong permissions, hidden path, etc.)

### Phase 2: Vulnerability Analysis

Now systematically check each vulnerability class. The goal is not just to name the vulnerability but to trace exactly how user-controlled input reaches the vulnerable code path.

**Read the vulnerability reference before starting:**
```
Read references/vuln_patterns.md
```

**Check in this order** (highest hit rate for CTFs first):

#### 2.1 Type Juggling / Type Confusion
JavaScript and PHP are especially prone. Look for:
- Using `!+value` to convert to boolean (e.g., `!+product.is_sample`) — what happens if `is_sample` is a string like `"0"` vs the number `0` vs `false` vs `""` vs `null`?
- Loose equality (`==` instead of `===`)
- String/number comparisons where the type matters for business logic
- `parseInt` behavior with mixed strings
- Price stored as string `"10"` vs number `10` — does arithmetic work correctly?

#### 2.2 Business Logic Flaws
The most common CTF web vuln category. Look for:
- **Balance check vs deduction mismatch** — Is the "can you afford this?" check using different logic than the "deduct payment" step? If samples are free and the check excludes them, what happens if you mark an expensive item as a sample in the add-to-cart request but the checkout still gives you the full file?
- **Race conditions (TOCTOU)** — Check balance → add to cart → checkout. Can you add items between the check and deduction?
- **Integer overflow/underflow** — Negative quantities or prices?
- **Cart manipulation** — Can you add items with modified properties (price, is_sample, quantity) that the server trusts without re-validating?

#### 2.3 Path Traversal
- User input concatenated into file paths without sanitization
- `../` sequences, null bytes, URL encoding
- File extension manipulation

#### 2.4 Injection (SQL, NoSQL, Command, Template)
- Raw string interpolation in queries (NOT parameterized/tagged templates)
- Template injection via user-controlled template strings
- Command injection via `exec`, `spawn`, `system` with user input

#### 2.5 Authentication & Session Issues
- Missing auth middleware on sensitive routes
- Predictable session tokens
- Session fixation

#### 2.6 Prototype Pollution (JS)
- `Object.assign({}, userInput)` or spread `{...userInput}`
- `__proto__` or `constructor.prototype` in user-controlled JSON

#### 2.7 Server-Side Request Forgery (SSRF)
- Server fetches user-provided URLs

#### 2.8 Deserialization
- Trusting structure of parsed JSON/YAML without schema validation

#### 2.9 Race Conditions
- TOCTOU between balance check and balance deduction
- Concurrent request handling without locking/transactions

### Phase 3: Exploit Development

Once you've identified the vulnerability, write a self-contained Python exploit.

**Use the template:**
```
Read scripts/exploit_template.py
```

**Exploit requirements:**
- Accept target URL as CLI argument (default: `http://localhost:3000`)
- Register a fresh account with a random username
- Maintain session cookies across requests
- Execute the exploit with clear step-by-step progress output
- Print the flag on success, or a clear error message on failure
- Include comments explaining WHY each step works (the vulnerability theory)

**For race conditions**, use the async template:
```
Read scripts/race_condition.py
```

**IMPORTANT — Save location:** All exploit scripts MUST be saved under the challenge directory:
```
<challenge_dir>/scripts/solve.py          # main exploit
<challenge_dir>/scripts/race_solve.py     # if race condition variant needed
<challenge_dir>/scripts/enum.py           # if enumeration script needed
```
Create the `scripts/` subdirectory inside the challenge folder if it doesn't exist. Never save exploits outside the challenge directory — keeping everything together makes challenges self-contained and reproducible.

### Phase 4: Testing & Verification

1. **Build and start the Docker container:**
   ```bash
   cd /path/to/challenge
   docker build -t ctf-challenge .
   docker run -d -p 3000:3000 --name ctf-test ctf-challenge
   sleep 2  # Wait for server to start
   ```

2. **Run the exploit:**
   ```bash
   python3 /path/to/exploit.py http://localhost:3000
   ```

3. **Check the output:**
   - Does it contain the flag format? (e.g., `lactf{...}`, `flag{...}`, `CTF{...}`)
   - If not, read the error output carefully

4. **If it fails — iterate:**
   - Check Docker logs: `docker logs ctf-test`
   - Verify the server is running: `curl http://localhost:3000`
   - Re-read the vulnerable code path — did you misunderstand the types? the flow?
   - Try a simpler version of the exploit first (single curl command)
   - Check if the vulnerability requires specific ordering or timing

5. **Clean up:**
   ```bash
   docker stop ctf-test && docker rm ctf-test
   ```

### Phase 5: Writeup (MANDATORY)

After solving a challenge, you MUST produce a detailed writeup markdown file. This is not optional — every solved challenge needs a writeup for documentation, learning, and future reference.

**Save location:** The writeup MUST be saved directly inside the challenge directory:
```
<challenge_dir>/writeup.md
```

For example, if the challenge is at `/ctf/lactf2026/web1/`, save the writeup as `/ctf/lactf2026/web1/writeup.md`.

**Required sections in the writeup:**

1. **Title & metadata** — Challenge name, CTF event, category, difficulty/points if known
2. **Challenge description** — What the app does, what routes exist, what the goal is (1-2 paragraphs)
3. **Vulnerability** — The specific vulnerability identified, with CWE number. Name it clearly (e.g., "CWE-843: Type Confusion in price calculation")
4. **Analysis** — Step-by-step walkthrough of how you found the bug. Include the vulnerable code snippets with line-by-line explanation of why it's broken. Show the exact data flow from user input → vulnerable code → exploitable behavior. This is the most important section — be thorough.
5. **Exploit** — The complete working exploit code, inline in the writeup. Add comments explaining each step. Also reference the script file location: `See scripts/solve.py`
6. **Test output** — Copy-paste the actual terminal output from running the exploit (showing flag captured)
7. **Flag** — The captured flag, clearly displayed
8. **Takeaways** — What developers should do to prevent this vulnerability. What CTF players should learn from this challenge.

**Final directory structure after solving a challenge:**
```
<challenge_dir>/
├── [original challenge files...]
├── writeup.md                  # Detailed writeup (MANDATORY)
└── scripts/
    └── solve.py                # Working exploit script (MANDATORY)
```

## Worked Example: E-Commerce Balance Bypass

Here's how the workflow applies to a typical "online bookstore" challenge where the flag costs $1,000,000 but you only have $1,000:

**Recon:** The app is Express/Bun with SQLite. Users register (get $1000), browse books, add to cart, checkout (get a zip of purchased book files). The "Flag" book costs $1,000,000.

**Analysis:** In `/cart/add`, the server checks if you can afford items. It filters out samples using `!+product.is_sample`. But what if you send `is_sample` as a truthy-looking value during the add phase (so it passes the balance check as "free"), while the checkout phase's `!+item.is_sample` evaluates differently?

Look at the filter: `.filter((product) => !+product.is_sample)` — this converts `is_sample` to a number with unary `+`, then negates. So:
- `!+0` = `!0` = `true` (not a sample → costs money)
- `!+1` = `!1` = `false` (is a sample → free)
- `!+"0"` = `!0` = `true` (string "0" → 0 → not a sample!)
- `!+true` = `!1` = `false` (boolean true → 1 → is a sample → free)

But at checkout, the same filter is applied to the DATABASE value. If the DB stores the value as-is (not cast to int), the behavior might differ. Or: the add endpoint stores whatever you send in `is_sample`, and the checkout reads it back and applies the same filter — but the file path selection uses `item.is_sample` directly (truthy/falsy), not `!+item.is_sample`.

The key insight: in the checkout, the path selection does:
```js
const path = item.is_sample ? book.file.replace(/\.([^.]+)$/, '_sample.$1') : book.file;
```
This checks truthiness of `is_sample` directly. Meanwhile the price calculation filters with `!+item.is_sample`.

So if `is_sample` is the string `"0"`:
- Price calc: `!+"0"` = `!0` = `true` → included in price sum → costs money. No good.

If `is_sample` is `true` (boolean) or `1`:
- Add phase: `!+true` = `false` → excluded from price → free!
- Checkout price: `!+1` = `false` → excluded from sum → free!
- But checkout path: `1` is truthy → gives sample file!

If `is_sample` is the string `"00"`:
- `!+"00"` = `!0` = `true` → NOT free (treated as not-sample for pricing).

If `is_sample` is `0` (number):
- Price: `!+0` = `true` → costs money.
- Path: `0` is falsy → gives full file!

Wait — what about at the database level? SQLite stores the value. When we INSERT `is_sample: 0`, SQLite stores integer 0. At checkout, `!+0 = true`, so it's included in the price sum, and `0` is falsy so we get the full file. But it counts toward the price.

The real trick: what if `is_sample` is a **non-numeric truthy string** like `"a"`?
- Add phase price filter: `!+"a"` = `!NaN` = `true` → INCLUDED in price → wait, that means it costs money.

Actually, re-read: the add endpoint filter for pricing is:
```js
.filter((product) => !+product.is_sample)
.map((product) => booksLookup.get(product.book_id).price ?? 99999999)
```
Items where `!+product.is_sample` is TRUE are the ones that cost money. Items where it's FALSE are "samples" (free).

And checkout:
```js
.filter((item) => !+item.is_sample)
.map((item) => booksLookup.get(item.book_id).price)
```
Same filter for pricing.

But the file path:
```js
const path = item.is_sample ? book.file.replace(..., '_sample.$1') : book.file;
```
This just checks truthiness of `is_sample`.

So we need: `!+X` is `false` (so it's treated as free in pricing) AND `X` is falsy (so we get the full file, not sample).

- `!+0` = `true` (costs money) ✗
- `!+1` = `false` (free) ✓ — but `1` is truthy → sample file ✗
- `!+""` = `true` ✗
- `!+null` = `true` ✗
- `!+undefined` = `false` ✓ — but `undefined` is falsy ✓ → BOTH conditions met!

But can we send `undefined` via JSON? No, JSON doesn't have undefined. But if the field is simply missing from the object, accessing `item.is_sample` returns `undefined`. However, the DB might store NULL if the column allows it.

Wait — what about the SQLite `is_sample INT` column? If we send `is_sample: 0`, it stores as integer 0. If we send `is_sample: true`, SQLite stores 1. What if we omit `is_sample` entirely from our cart entry? Then it'd be NULL in the DB.

`!+null` = `!0` = `true` → costs money. Not helpful.

Back to basics: the critical line is the PRICE in books.json. Look: `"price": "10"` — the first book's price is a STRING `"10"`, not a number! What does `booksLookup.get(product.book_id).price ?? 99999999` do with that? The `??` only catches null/undefined. And the `.reduce((l, r) => l + r, 0)` — if `l` is 0 (number) and `r` is `"10"` (string), JavaScript does `0 + "10"` = `"010"` (string concatenation!). Then subsequent additions concatenate too. The final `additionalSum` becomes a string, and `string + number > number` depends on the string.

This is a type coercion bug in the price calculation! The exploit involves manipulating the order of items to cause string concatenation instead of numeric addition, resulting in the balance check passing.

This kind of detailed analysis is what the skill enables.

## Resources

### scripts/
- `exploit_template.py` — Base exploit with session handling and argument parsing
- `race_condition.py` — Async exploit template for TOCTOU bugs
- `docker_helper.sh` — Build, run, and clean up Docker containers

### references/
- `vuln_patterns.md` — Web vulnerability patterns with code examples and detection heuristics
- `common_frameworks.md` — Framework-specific quirks (Express, Flask, Django, Go, PHP)
