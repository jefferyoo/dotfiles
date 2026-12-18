-- Tabs to spaces
vim.opt.expandtab = true
vim.opt.tabstop = 2
vim.opt.shiftwidth = 2
vim.opt.softtabstop = 2

vim.filetype.add({
  extension = {
    sv = 'systemverilog',
    svh= 'systemverilog',
    v = 'verilog',
  }
})

-- Set leader key to Space
vim.g.mapleader = ' '
vim.g.maplocalleader = ' '

-- Use system clipboard (Wayland)
vim.opt.clipboard = 'unnamedplus'

-- LSP setup using new vim.lsp.config API
local cmp = require('cmp')
local luasnip = require('luasnip')

-- Completion setup
cmp.setup({
  snippet = {
    expand = function(args)
      luasnip.lsp_expand(args.body)
    end,
  },
  mapping = cmp.mapping.preset.insert({
    ['<C-b>'] = cmp.mapping.scroll_docs(-4),
    ['<C-f>'] = cmp.mapping.scroll_docs(4),
    ['<C-Space>'] = cmp.mapping.complete(),
    ['<CR>'] = cmp.mapping.confirm({ select = true }),
    ['<Tab>'] = cmp.mapping(function(fallback)
      if cmp.visible() then
        cmp.select_next_item()
      else
        fallback()
      end
    end, { 'i', 's' }),
  }),
  sources = cmp.config.sources({
    { name = 'nvim_lsp' },
    { name = 'luasnip' },
  }, {
    { name = 'buffer' },
    { name = 'path' },
  })
})

-- LSP capabilities with completion
local capabilities = require('cmp_nvim_lsp').default_capabilities()

-- Common on_attach function (K is global, see below)
local on_attach = function(client, bufnr)
  local opts = { buffer = bufnr, noremap = true, silent = true }
  vim.keymap.set('n', 'gd', vim.lsp.buf.definition, opts)
  vim.keymap.set('n', '<leader>rn', vim.lsp.buf.rename, opts)
  vim.keymap.set('n', '<leader>ca', vim.lsp.buf.code_action, opts)
  vim.keymap.set('n', 'gr', vim.lsp.buf.references, opts)
end

-- K: LSP hover when a server has something to show, otherwise 'keywordprg'
-- (:Man by default, :help in Lua/Vim files, bash `help` in shell scripts)
local function keyword_lookup()
  local ok, err = pcall(vim.cmd, 'normal! K')
  if not ok then
    vim.notify((tostring(err):gsub('^Vim%(normal%):', '')), vim.log.levels.WARN)
  end
end

local function has_content(contents)
  for _, line in ipairs(vim.lsp.util.convert_input_to_markdown_lines(contents)) do
    if line:find('%S') then return true end
  end
  return false
end

vim.keymap.set('n', 'K', function()
  local buf = vim.api.nvim_get_current_buf()
  if #vim.lsp.get_clients({ bufnr = buf, method = 'textDocument/hover' }) == 0 then
    return keyword_lookup()
  end
  vim.lsp.buf_request_all(buf, 'textDocument/hover', function(client)
    return vim.lsp.util.make_position_params(0, client.offset_encoding)
  end, vim.schedule_wrap(function(results)
    for _, res in pairs(results) do
      if res.result and res.result.contents and has_content(res.result.contents) then
        return vim.lsp.buf.hover()
      end
    end
    keyword_lookup()
  end))
end, { desc = 'LSP hover, falling back to keywordprg' })

-- Define LSP configurations
local servers = {
  ['verible-verilog-ls'] = {
    cmd = { 'verible-verilog-ls', '--rules_config_search' },
    filetypes = { 'verilog', 'systemverilog' },
    root_markers = { '.git' },
  },
  vhdl_ls = {},
  asm_lsp = {},
  rust_analyzer = {},
  clangd = {},
  arduino_language_server = {
    -- -cli-config is mandatory; create arduino-cli's default config on first use
    cmd = function(dispatchers, config)
      local cli_config = vim.fn.expand('~/.arduino15/arduino-cli.yaml')
      if vim.fn.filereadable(cli_config) == 0 then
        vim.system({ 'arduino-cli', 'config', 'init', '--dest-file', cli_config }):wait()
      end
      return vim.lsp.rpc.start({
        'arduino-language-server',
        '-cli', vim.fn.exepath('arduino-cli'),
        '-cli-config', cli_config,
        '-clangd', vim.fn.exepath('clangd'),
        '-fqbn', 'arduino:avr:uno', -- sketch.yaml default_fqbn takes over when present
      }, dispatchers, { cwd = config.root_dir })
    end,
  },
  lua_ls = {
    settings = {
      Lua = {
        diagnostics = {
          globals = { 'vim' }
        }
      }
    }
  },
  jdtls = {},
  pyright = {},
  bashls = {},
  yamlls = {},
  jsonls = {},
  tinymist = {},
  nil_ls = {},
}

-- Setup all servers
for server_name, config in pairs(servers) do
  vim.lsp.config(server_name, vim.tbl_deep_extend('force', {
    capabilities = capabilities,
    on_attach = on_attach,
  }, config))

  vim.lsp.enable(server_name)
end

-- Typst preview setup
require('typst-preview').setup({
  -- Auto-open preview when opening .typ files
  open_cmd = nil,  -- Uses default browser
})

-- Keybinding to toggle preview
vim.keymap.set('n', '<leader>tp', ':TypstPreview<CR>', 
  { desc = "Toggle Typst preview" })

-- AI on a selection, backed by nvim-ai (omp + sympy, see neovim.nix).
-- Visual <leader>a: ask for an instruction (empty = solve/simplify the math), insert
-- the result below the selection; <leader>A replaces the selection instead.
-- :[range]AI[!] [instruction] does the same on whole lines (! replaces).
local ai_ns = vim.api.nvim_create_namespace('nvim-ai')

-- Rows/cols are 0-based, end col exclusive, like nvim_buf_set_text
local function ai_run(buf, srow, scol, erow, ecol, instruction, replace)
  local ft = vim.bo[buf].filetype
  local context = vim.api.nvim_buf_get_lines(buf, math.max(0, srow - 200), srow, false)
  local selection = vim.api.nvim_buf_get_text(buf, srow, scol, erow, ecol, {})
  local prompt = table.concat({
    'File type: ' .. (ft ~= '' and ft or 'plain text'),
    '<context>', table.concat(context, '\n'), '</context>',
    '<selection>', table.concat(selection, '\n'), '</selection>',
    'Instruction: ' .. (instruction ~= '' and instruction or 'Work it out.'),
  }, '\n')

  -- the request takes seconds; the extmark follows the selection through edits
  local mark = vim.api.nvim_buf_set_extmark(buf, ai_ns, srow, scol, { end_row = erow, end_col = ecol })
  vim.notify('AI: working…')
  vim.system({ 'nvim-ai' }, { stdin = prompt, text = true, timeout = 300000 }, vim.schedule_wrap(function(res)
    if not vim.api.nvim_buf_is_valid(buf) then return end
    local pos = vim.api.nvim_buf_get_extmark_by_id(buf, ai_ns, mark, { details = true })
    vim.api.nvim_buf_del_extmark(buf, ai_ns, mark)
    local out = vim.trim(res.stdout or '')
    if res.code ~= 0 or out == '' or not pos[1] then
      vim.notify('AI failed: ' .. vim.trim(res.stderr or ''), vim.log.levels.ERROR)
      return
    end
    local lines = vim.split(out, '\n')
    if replace then
      vim.api.nvim_buf_set_text(buf, pos[1], pos[2], pos[3].end_row, pos[3].end_col, lines)
    else
      vim.api.nvim_buf_set_lines(buf, pos[3].end_row + 1, pos[3].end_row + 1, false, lines)
    end
    vim.notify('AI: done')
  end))
end

local function ai_line_range(buf, line1, line2)
  local last = vim.api.nvim_buf_get_lines(buf, line2 - 1, line2, false)[1]
  return line1 - 1, 0, line2 - 1, #last
end

vim.api.nvim_create_user_command('AI', function(o)
  local buf = vim.api.nvim_get_current_buf()
  local srow, scol, erow, ecol = ai_line_range(buf, o.line1, o.line2)
  ai_run(buf, srow, scol, erow, ecol, o.args, o.bang)
end, { range = true, bang = true, nargs = '*', desc = 'AI on lines: insert result below (! replaces)' })

local function ai_visual(replace)
  return function()
    local buf = vim.api.nvim_get_current_buf()
    local mode = vim.fn.mode()
    local region = vim.fn.getregionpos(vim.fn.getpos('v'), vim.fn.getpos('.'), { type = mode })
    local s, e = region[1][1], region[#region][2]
    local srow, scol, erow, ecol
    if mode == 'v' then
      -- getregionpos end col is 1-based inclusive and may land on a multibyte char
      local line = vim.api.nvim_buf_get_lines(buf, e[2] - 1, e[2], false)[1]
      local last = math.min(e[3], #line)
      srow, scol, erow = s[2] - 1, s[3] - 1, e[2] - 1
      ecol = last > 0 and last + vim.str_utf_end(line, last) or 0
    else -- linewise and blockwise act on whole lines
      srow, scol, erow, ecol = ai_line_range(buf, s[2], e[2])
    end
    vim.api.nvim_feedkeys(vim.keycode('<Esc>'), 'nx', false)
    vim.ui.input({ prompt = 'AI (empty = work it out): ' }, function(instruction)
      if instruction then ai_run(buf, srow, scol, erow, ecol, instruction, replace) end
    end)
  end
end

vim.keymap.set('x', '<leader>a', ai_visual(false), { desc = 'AI on selection, insert result below' })
vim.keymap.set('x', '<leader>A', ai_visual(true), { desc = 'AI on selection, replace it' })
