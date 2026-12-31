vim.pack.add {
  { src = "https://github.com/nvim-treesitter/nvim-treesitter-textobjects", version = "main" },
  "https://github.com/JoosepAlviste/nvim-ts-context-commentstring",
  "https://github.com/nvim-mini/mini.nvim",
}

local keymap = vim.keymap
local api = vim.api

require("ts_context_commentstring").setup {
  enable_autocmd = false,
  languages = {
    c = "// %s",
  },
}

local ai = require "mini.ai"
local gen_ai_spec = require("mini.extra").gen_ai_spec

local gen_ts_spec = ai.gen_spec.treesitter
ai.setup {
  n_lines = 500,
  custom_textobjects = {
    o = gen_ts_spec {
      a = { "@block.outer", "@conditional.outer", "@loop.outer" },
      i = { "@block.inner", "@conditional.inner", "@loop.inner" },
    },
    f = gen_ts_spec { a = "@function.outer", i = "@function.inner" },
    c = gen_ts_spec { a = "@class.outer", i = "@class.inner" },
    F = gen_ts_spec { a = "@call.outer", i = "@call.inner" },
    t = gen_ts_spec { a = "@tag.outer", i = "@tag.inner" },
    a = gen_ts_spec {
      a = { "@parameter.outer", "@attribute.outer" },
      i = { "@parameter.inner", "@attribute.inner" },
    },

    d = gen_ai_spec.diagnostic(),
    e = gen_ai_spec.indent(),
    i = gen_ai_spec.line(),
    u = gen_ai_spec.number(),
    g = gen_ai_spec.buffer(),
  },
  mappings = {
    goto_left = "g{",
    goto_right = "g}",
  },
}

for _, text_object in ipairs {
  { id = "f", key_goto_left = "f", key_goto_right = "F" },
  { id = "c", key_goto_left = "{", key_goto_right = "}" },
  { id = "o", key_goto_left = "o", key_goto_right = "O" },
  { id = "u", key_goto_left = "u", key_goto_right = "U" },
} do
  keymap.set({ "n", "x", "o" }, ("[%s"):format(text_object.key_goto_left), function()
    local count = vim.v.count1
    MiniAi.move_cursor("left", "a", text_object.id, { n_times = count, search_method = "cover_or_prev" })
  end, { desc = ("cover_or_prev %s"):format(text_object.id) })
  keymap.set({ "n", "x", "o" }, ("[%s"):format(text_object.key_goto_right), function()
    local count = vim.v.count1
    MiniAi.move_cursor("right", "a", text_object.id, { n_times = count, search_method = "prev" })
  end, { desc = ("prev %s"):format(text_object.id) })

  keymap.set({ "n", "x", "o" }, ("]%s"):format(text_object.key_goto_left), function()
    local count = vim.v.count1
    MiniAi.move_cursor("left", "a", text_object.id, { n_times = count, search_method = "next" })
  end, { desc = ("next %s"):format(text_object.id) })
  keymap.set({ "n", "x", "o" }, ("]%s"):format(text_object.key_goto_right), function()
    local count = vim.v.count1
    MiniAi.move_cursor("right", "a", text_object.id, { n_times = count, search_method = "cover_or_next" })
  end, { desc = ("cover_or_next %s"):format(text_object.id) })
end

require("mini.align").setup {
  modifiers = {
    I = function(steps, _)
      local pattern = vim.fn.input { prompt = "Ignore pattern: " }
      if pattern == nil then return end
      table.insert(steps.pre_split, MiniAlign.gen_step.ignore_split { pattern })
    end,
  },
}
require("mini.move").setup {
  mappings = {
    line_right = "",
    line_left = "",
  },
}

---@param ... string|number|table|
---@return string[]
local function inspect_objects(...)
  local objects = {}
  -- Not using `{...}` because it removes `nil` input
  for i = 1, select("#", ...) do
    local v = select(i, ...)
    if type(v) == "table" then
      table.insert(objects, vim.inspect(v))
    else
      table.insert(objects, tostring(v))
    end
  end

  return vim.split(table.concat(objects, "\n"), "\n")
end

---almost equal to default behaviour, but strings are written without quotes around them
---@param lines string[]
---@return string[]
local function eval_lua_lines(lines)
  local lines_copy, n = vim.deepcopy(lines), #lines
  lines_copy[n] = (lines_copy[n]:find "^%s*return%s+" == nil and "return " or "") .. lines_copy[n]

  local str_to_eval = table.concat(lines_copy, "\n")

  return inspect_objects(assert(loadstring(str_to_eval))())
end

require("mini.operators").setup {
  sort = {
    prefix = "",
  },
  replace = {
    prefix = "<leader>r",
  },
  exchange = {
    prefix = "<leader>x",
  },
  evaluate = {
    ---@param content {lines: string[], submode: 'V'|'v'|'\22'}
    func = function(content)
      local lines, submode = content.lines, content.submode

      -- In non-blockwise mode return the result of the last line
      if submode ~= "\22" then return eval_lua_lines(lines) end

      -- In blockwise selection evaluate and return each line separately
      return vim.tbl_map(function(l)
        return eval_lua_lines({ l })[1]
      end, lines)
    end,
  },
}
local mini_misc = require "mini.misc"
mini_misc.setup()
mini_misc.setup_termbg_sync()
mini_misc.setup_auto_root()

local surround = require "mini.surround"
local ts_input = surround.gen_spec.input.treesitter
surround.setup {
  mappings = {
    add = "<leader>s",
    delete = "<leader>sd",
    find = "",
    find_left = "",
    highlight = "<leader>sh",
    replace = "<leader>sc",
    update_n_lines = "<leader>sn",
  },

  n_lines = 500,

  custom_surroundings = {
    o = {
      input = surround.gen_spec.input.treesitter { outer = "@block.outer", inner = "@block.inner" },
    },
    F = {
      input = ts_input { outer = "@call.outer", inner = "@call.inner" },
      output = function()
        local fun_name = surround.user_input "Function name"
        if fun_name == nil then return end
        return { left = ("%s("):format(fun_name), right = ")" }
      end,
    },
    f = {
      input = ts_input { outer = "@function.outer", inner = "@function.inner" },
      output = function()
        local js_left = "() => {"
        local js_right = "}"
        local left = {
          lua = " function() ",
          javascript = js_left,
          typescript = js_left,
          javascriptreact = js_left,
          typescriptreact = js_left,
        }
        local right = {
          lua = " end ",
          javascript = js_right,
          typescript = js_right,
          javascriptreact = js_right,
          typescriptreact = js_right,
        }
        local ft = vim.bo.filetype
        if not left[ft] or not right[ft] then return end
        return { left = left[ft], right = right[ft] }
      end,
    },
    t = {
      input = ts_input { outer = "@tag.outer", inner = "@tag.inner" },
    },
  },
}

require("mini.comment").setup {
  options = {
    custom_commentstring = function()
      return require("ts_context_commentstring.internal").calculate_commentstring() or vim.bo.commentstring
    end,
  },
}

require("mini.hipatterns").setup {
  highlighters = {
    fixme = { pattern = "%f[%w]()FIXME()%f[%W]", group = "MiniHipatternsFixme" },
    hack = { pattern = "%f[%w]()HACK()%f[%W]", group = "MiniHipatternsHack" },
    todo = { pattern = "%f[%w]()TODO()%f[%W]", group = "MiniHipatternsTodo" },
    note = { pattern = "%f[%w]()NOTE()%f[%W]", group = "MiniHipatternsNote" },
  },
}

require("mini.notify").setup {
  lsp_progress = {
    duration_last = 500,
  },
  window = {
    config = function()
      local has_statusline = vim.o.laststatus > 0
      local pad = vim.o.cmdheight + (has_statusline and 1 or 0)
      return { anchor = "SE", col = vim.o.columns, row = vim.o.lines - pad }
    end,
    max_width_share = 0.25,
  },
}

local map = require "mini.map"
map.setup {
  integrations = {
    map.gen_integration.builtin_search(),
    map.gen_integration.diagnostic(),
    -- map.gen_integration.gitsigns(),
  },
  window = { zindex = 100 }, -- show above nvim-treesitter-context
}

keymap.set("n", "<leader>tm", function()
  map.toggle()
end, { desc = "Toggle mini.map" })
keymap.set("n", "<leader>tM", function()
  map.toggle_side()
end, { desc = "Toggle mini.map side" })

local splitjoin = require "mini.splitjoin"
splitjoin.setup()

vim.o.pumheight = 4
vim.o.pummaxwidth = 25
local cmdline = require "mini.cmdline"
cmdline.setup {
  autocomplete = {
    map_arrows = false,
    predicate = function(data, opts)
      local cmd = vim.fn.getcmdline()
      local pos = vim.fn.getcmdpos()

      return pos == #cmd + 1 and cmdline.default_autocomplete_predicate(data, opts)
    end,
  },
  autopeek = {
    predicate = function(data, opts)
      local cmd = vim.fn.getcmdline()
      if vim.o.filetype == "bigfile" then return false end
      if cmd:match "^%%" or cmd:match "^'<,'>" then return false end
      return cmdline.default_autopeek_predicate(data, opts)
    end,
  },
}
vim.cmd [[set wildchar=<down>]]
local mk = require "mini.keymap"
mk.map_multistep("c", "<up>", {
  {
    condition = function()
      return vim.fn.wildmenumode() == 1
    end,
    action = function()
      return "<c-p>"
    end,
  },
})

require("mini.test").setup()
require("mini.input").setup()

require("mini.files").setup {
  mappings = {
    close = "<space>q",
    go_in = "<right>",
    go_in_plus = "<cr>",
    go_out = "<left>",
    go_out_plus = "<c-left>",
    synchronize = "<space>w",
  },
}
local files_group = api.nvim_create_augroup("personal-mini.files", { clear = true })
api.nvim_create_autocmd("User", {
  group = files_group,
  pattern = "MiniFilesBufferCreate",
  desc = "Create explorer buffer local keymaps",
  callback = function(args)
    local buf = args.data.buf_id ---@type integer

    keymap.set("n", "<leader>cd", function()
      local path = (MiniFiles.get_fs_entry() or {}).path ---@type string
      if path == nil then return vim.notify "Cursor is not on valid entry" end
      vim.fn.chdir(vim.fs.dirname(vim.fs.normalize(path)))
    end, { buffer = buf, desc = "Set cwd" })

    keymap.set("n", "gx", function()
      local path = MiniFiles.get_fs_entry().path
      vim.ui.open(vim.fs.normalize(path))
    end, { buffer = buf, desc = "OS open" })

    keymap.set("n", "gy", function()
      local path = (MiniFiles.get_fs_entry() or {}).path ---@type string
      if path == nil then return vim.notify "Cursor is not on valid entry" end
      vim.fn.setreg(vim.v.register, vim.fs.normalize(path))
    end, { buffer = buf, desc = "Yank path" })

    keymap.set("n", "g.", function()
      local path = (MiniFiles.get_fs_entry() or {}).path ---@type string
      if path == nil then return vim.notify "Cursor is not on valid entry" end

      api.nvim_input((": %s<c-b>"):format(vim.fs.normalize(path)))
    end, { buffer = buf, desc = "Open cmdline with path" })

    keymap.set("n", "<c-l>", function()
      -- NOTE: dummy filter to force refresh
      MiniFiles.refresh { content = {
        filter = function()
          return true
        end,
      } }
      vim.cmd.nohlsearch()
      vim.cmd.diffupdate()
      require("notify").dismiss { silent = true, pending = true }
      require("personal.util.general").clear_system_notifications()
      vim.cmd.normal { vim.keycode "<c-l>", bang = true }
    end, { buffer = buf, desc = "Refresh and dismiss notifications" })

    keymap.set("n", "-", function()
      MiniFiles.go_out()
    end, { buffer = buf })
  end,
})
keymap.set("n", "-", function()
  MiniFiles.open(api.nvim_buf_get_name(0))
end, { desc = "Open parent directory" })

api.nvim_create_autocmd("User", {
  group = files_group,
  pattern = "MiniFilesExplorerOpen",
  desc = "Create default explorer marks",
  callback = function()
    MiniFiles.set_bookmark("c", vim.fn.stdpath "config", { desc = "Config" })
    MiniFiles.set_bookmark("w", vim.fn.getcwd, { desc = "Working directory" })
    MiniFiles.set_bookmark("h", "~", { desc = "Home directory" })
    if vim.fn.has "win32" == 0 then MiniFiles.set_bookmark("d", "~/Descargas", { desc = "Downloads" }) end
  end,
})

api.nvim_create_autocmd("User", {
  group = files_group,
  pattern = "MiniFilesActionDelete",
  callback = function(args)
    local path = vim.fs.normalize(args.data.from)
    local buf = vim.fn.bufnr(path)
    if buf == -1 then return end

    api.nvim_buf_delete(buf, { force = true })
  end,
})

local statuscolumn = require "mini.statuscolumn"
statuscolumn.setup {
  content = statuscolumn.gen_content.main {
    { fold = "%C", lnum = "%l", sign = "%s" },
    { format = "fs=l", sep = "🭲" },
    { ltype = "virt", lnum = "•" },
    { ltype = "wrap", lnum = "↳" },
  },
}
local statuscolumn_group = api.nvim_create_augroup("personal-mini.statuscolumn", { clear = true })
api.nvim_create_autocmd("WinEnter", {
  group = statuscolumn_group,
  callback = function(args)
    local win = api.nvim_get_current_win()
    local count = api.nvim_buf_line_count(args.buf)
    if count < 1000 then
      vim.wo[win].numberwidth = 4
      return
    end
    vim.wo[win].numberwidth = 5
  end,
})
_G._personal_cmdwin_statuscolumn = function()
  local type = vim.fn.getcmdwintype()
  if vim.v.relnum == 0 then return ("%%#NonText#%s%%#MiniStatuscolumnSepCursor#🭲"):format(type) end
  return ("%%#NonText#%s%%#MiniStatuscolumnSep#🭲"):format(type)
end
api.nvim_create_autocmd("CmdwinEnter", {
  group = statuscolumn_group,
  callback = function()
    local win = vim.api.nvim_get_current_win()
    vim.wo[win].numberwidth = 1
    vim.wo[win].signcolumn = "no"
    vim.wo[win].foldcolumn = "0"
    vim.wo[win].statuscolumn = "%{%v:lua._personal_cmdwin_statuscolumn()%}"
  end,
})
api.nvim_create_autocmd("FileType", {
  pattern = "help",
  group = statuscolumn_group,
  callback = function()
    local win = vim.api.nvim_get_current_win()

    vim.wo[win].numberwidth = 1
    vim.wo[win].signcolumn = "no"
    vim.wo[win].foldcolumn = "1"
  end,
})
