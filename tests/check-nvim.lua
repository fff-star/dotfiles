-- Run after lazy.nvim has installed the checkout's plugins. Mason normally
-- skips ensure_installed in a headless session, so request it explicitly.
local data = vim.fn.stdpath("data")
local parsers = {
  "python", "cpp", "rust", "lua", "vim", "c", "zig", "javascript",
  "go", "markdown", "markdown_inline",
}
local servers = {
  "clangd", "lua-language-server", "rust-analyzer", "pyright-langserver",
  "ruff", "texlab", "marksman",
}
local has_go = vim.fn.executable("go") == 1
local requested = require("mason-lspconfig.settings").current.ensure_installed
assert(vim.tbl_contains(requested, "gopls") == has_go, "gopls must follow Go availability")
if has_go then
  table.insert(servers, "gopls")
else
  print("SKIP  gopls requires Go (group 3)")
end
local installing = {}
local function pending()
  local missing = {}
  for _, name in ipairs(parsers) do
    if vim.fn.filereadable(data .. "/site/parser/" .. name .. ".so") == 0 then
      table.insert(missing, name .. ".so")
    end
  end
  for _, name in ipairs(servers) do
    if vim.fn.executable(data .. "/mason/bin/" .. name) == 0 or installing[name] then
      table.insert(missing, name)
    end
  end
  return missing
end

if #pending() > 0 then
  local registry = require("mason-registry")
  -- The bin link can exist while Mason is still finishing the installation.
  registry:on("package:install:handle", function(handle)
    local name = handle.package.name
    if name == "pyright" then name = "pyright-langserver" end
    installing[name] = true
    handle:once("closed", function() installing[name] = nil end)
  end)
  registry.refresh(function()
    require("mason-lspconfig.features.ensure_installed")()
  end)
  local last
  vim.wait(360000, function()
    local missing = pending()
    local names = table.concat(missing, ", ")
    if names ~= last and #missing > 0 then
      print("Waiting for downloads: " .. names)
      last = names
    end
    return #missing == 0
  end, 1000)
end
local missing = pending()
if #missing > 0 then
  io.stderr:write("\nFAIL  Missing downloads: " .. table.concat(missing, ", ") .. "\n")
  vim.cmd("cquit 1")
end
for _, name in ipairs(parsers) do
  local ok, err = vim.treesitter.language.add(name)
  assert(ok, err or ("Cannot load parser " .. name))
end
assert(vim.v.errmsg == "", vim.v.errmsg)
vim.fn.writefile({ "ok" }, vim.env.NVIM_TEST_RESULT)
