---
name: nvim-opener
description: Use when a response references concrete local code files or line numbers so the user can inspect them through clickable Neovim links, or when the user asks to open a file in Neovim.
---

# Neovim Opener

When referencing, reviewing, creating, or modifying specific code files and line numbers, call the bundled `nvim_opener` MCP server's `nvim_links` tool with the key locations before the final response.

- Pass absolute file paths and 1-based line numbers.
- Add `endLine` only for a meaningful range.
- Add a concise `description` that explains why the location matters.
- Prefer one `nvim_links` call containing the important locations over several small calls.
- Call `open_in_nvim` only when the user explicitly asks to open a file immediately.
