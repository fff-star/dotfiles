-- Mason installs language servers during interactive use. Only wait for parsers here.
local data = vim.fn.stdpath("data")
local parsers = {
  "python", "cpp", "rust", "lua", "vim", "c", "zig", "javascript",
  "go", "markdown", "markdown_inline",
}
local function pending()
  local missing = {}
  for _, name in ipairs(parsers) do
    if vim.fn.filereadable(data .. "/site/parser/" .. name .. ".so") == 0 then
      table.insert(missing, name .. ".so")
    end
  end
  return missing
end

if #pending() > 0 then
  local last
  vim.wait(360000, function()
    local missing = pending()
    local names = table.concat(missing, ", ")
    if names ~= last and #missing > 0 then
      print("Waiting for Tree-sitter parsers: " .. names)
      last = names
    end
    return #missing == 0
  end, 1000)
end
local missing = pending()
if #missing > 0 then
  io.stderr:write("\nFAIL  Missing Tree-sitter parsers: " .. table.concat(missing, ", ") .. "\n")
  vim.cmd("cquit 1")
end
for _, name in ipairs(parsers) do
  local ok, err = vim.treesitter.language.add(name)
  assert(ok, err or ("Cannot load parser " .. name))
end
assert(vim.v.errmsg == "", vim.v.errmsg)
vim.fn.writefile({ "ok" }, vim.env.NVIM_TEST_RESULT)
