# Neovim Opener

When referencing, reviewing, creating, or modifying specific code files and line numbers in your reply, call the `nvim_links` tool on the `nvim-opener_nvim_opener` MCP server with the relevant absolute file paths, 1-based line numbers (`line`, optional `endLine`), and concise `description` notes so the user can jump directly to each location in Neovim with one click.

- Prefer calling `nvim_links` once near the end of your turn with the key locations you want the user to inspect rather than splitting into many separate calls.
- Always pass absolute file paths.
- Use `open_in_nvim` only when the user explicitly asks you to open a file in Neovim immediately.
