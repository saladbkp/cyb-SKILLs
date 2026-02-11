# Common Web Framework Quirks for CTF

Quick reference for framework-specific behaviors that lead to vulnerabilities.

## Express.js (Node.js)

### Body Parsing
- `express.json()` parses JSON bodies — values maintain their JSON types
- `express.urlencoded({ extended: true })` with `extended: true` uses `qs` library, which can parse nested objects and arrays from URL-encoded forms: `a[b]=c` → `{a: {b: 'c'}}`
- With `extended: false`, uses `querystring` which only does flat key-value pairs

### Middleware Order Matters
- Middleware runs in the order it's registered
- Static file serving (`express.static`) before auth middleware = unprotected files
- Auth check after route handler = no auth

### Response Methods
- `res.send()` sets Content-Type based on argument type
- `res.json()` always sets application/json

## Bun Runtime

### SQL Tagged Templates
- `db\`SELECT * FROM users WHERE id=${value}\`` — This IS parameterized (safe from SQLi)
- Bun's SQL tagged template handles escaping internally
- BUT: `db(object)` for INSERT uses the object keys as column names — if user controls keys, that's column injection

### Bun.password
- Uses bcrypt by default
- `Bun.password.hash(password)` and `Bun.password.verify(password, hash)` are async

### File API
- `Bun.file(path).bytes()` returns Uint8Array
- Path traversal is possible if `path` includes user input

## Flask (Python)

### Request Parsing
- `request.form` — URL-encoded body
- `request.json` — JSON body (needs Content-Type: application/json)
- `request.args` — Query parameters
- All return strings by default from form/args

### Jinja2 Templates
- `render_template()` is safe (auto-escapes)
- `render_template_string(user_input)` is SSTI-vulnerable
- `Markup()` marks string as safe (no escaping) — dangerous with user input

### Debug Mode
- `app.run(debug=True)` exposes the Werkzeug debugger
- If PIN is predictable (based on machine-id, MAC address), it's RCE

## Django (Python)

### ORM
- QuerySet methods are generally safe from SQLi
- `extra()` and `raw()` are dangerous with user input
- `__contains`, `__regex` lookups can leak info via timing

### Settings
- `DEBUG=True` in production leaks settings, paths, code
- `SECRET_KEY` exposure = session forgery, CSRF bypass

## PHP

### Type Juggling (The Classic)
- `==` does type coercion, `===` does not
- `"0e1234" == "0e5678"` is TRUE (both are 0 in scientific notation)
- `strcmp(array, string)` returns NULL which `== 0` is true

### Deserialization
- `unserialize(user_input)` = code execution via magic methods (`__wakeup`, `__destruct`)
- POP chains: chain magic methods across classes for RCE

### File Inclusion
- `include($user_input)` — LFI/RFI
- `php://filter/convert.base64-encode/resource=index.php` — read source code

## Go

### Integer Handling
- Go has strict typing but `strconv.Atoi` can fail silently
- Check if error return is actually handled

### Template Injection
- `template.HTML()` marks content as safe — dangerous with user input
- `text/template` doesn't escape; `html/template` does

## SQLite Specifics

### Type Affinity
- SQLite is loosely typed — you can store a string in an INT column
- `INTEGER` column stores whatever you give it as-is (no validation)
- This means: if you INSERT a boolean `true` into an INT column, it becomes `1`
- If you INSERT the string `"true"`, it might store as text depending on affinity

### No Boolean Type
- SQLite has no native boolean — uses 0 and 1
- Comparing column to boolean `true` in JS reads back whatever was stored

### VACUUM / WAL
- In-memory databases (`:memory:`) reset on restart — no persistence exploits needed
