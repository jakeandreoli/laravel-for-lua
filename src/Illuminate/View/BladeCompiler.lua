--- Illuminate\View\Compilers\BladeCompiler
--
-- Compiles Blade templates into Lua source. Expressions inside {{ }} and
-- directives are *Lua* expressions:
--
--   @foreach (users as user)
--       <li class="{{ loop.first and 'first' or '' }}">{{ user.name }}</li>
--   @endforeach
--
-- Templates live in `.blade.lua` files. Yes, really.

local class = require("Illuminate.Support.class")

local BladeCompiler = class("BladeCompiler")

local function emit(expression)
    return "__out[#__out + 1] = " .. expression .. "\n"
end

local function parseForeach(expression)
    local list, key, value = expression:match("^%s*(.-)%s+as%s+([%a_][%w_]*)%s*=>%s*([%a_][%w_]*)%s*$")
    if list then return list, key, value end
    list, value = expression:match("^%s*(.-)%s+as%s+([%a_][%w_]*)%s*$")
    if not list then
        error("Malformed @foreach expression: (" .. expression .. ")", 0)
    end
    return list, nil, value
end

local function loopHeader(self, expression)
    local list, key, value = parseForeach(expression)
    self.loopDepth = self.loopDepth + 1
    self.loopCounter = self.loopCounter + 1
    self.loopStack[self.loopDepth] = self.loopCounter
    if key then
        return ("local __list = __items(%s)\nfor %s, %s in __pairs(__list) do\n"):format(list, key, value)
    end
    return ("local __list = __items(%s)\nfor __i, %s in ipairs(__list) do\n"
        .. "local loop = { index = __i - 1, iteration = __i, first = __i == 1, "
        .. "last = __i == #__list, count = #__list, remaining = #__list - __i }\n"):format(list, value)
end

local function openLoop(self, header)
    self.loopDepth = self.loopDepth + 1
    self.loopCounter = self.loopCounter + 1
    self.loopStack[self.loopDepth] = self.loopCounter
    return header
end

local function closeLoop(self, suffix)
    local id = self.loopStack[self.loopDepth]
    if not id then error("Unexpected loop terminator with no open loop.", 0) end
    self.loopDepth = self.loopDepth - 1
    return ("::__continue_%d::\nend\n%s"):format(id, suffix or "")
end

local directives = {}

directives["if"] = function(_, e) return "if " .. e .. " then\n" end
directives["elseif"] = function(_, e) return "elseif " .. e .. " then\n" end
directives["else"] = function() return "else\n" end
directives["endif"] = function() return "end\n" end
directives["unless"] = function(_, e) return "if not (" .. e .. ") then\n" end
directives["endunless"] = directives["endif"]
directives["isset"] = function(_, e) return "if (" .. e .. ") ~= nil then\n" end
directives["endisset"] = directives["endif"]
directives["endempty"] = directives["endif"]

directives["empty"] = function(self, e)
    if e then return "if __empty(" .. e .. ") then\n" end
    -- Bare @empty is the "else" branch of @forelse.
    return closeLoop(self, "else\n")
end

directives["foreach"] = function(self, e) return "do\n" .. loopHeader(self, e) end
directives["endforeach"] = function(self) return closeLoop(self, "end\n") end
directives["forelse"] = function(self, e)
    local list = parseForeach(e)
    return ("if not __empty(%s) then\n"):format(list) .. loopHeader(self, e)
end
directives["endforelse"] = function() return "end\n" end
directives["for"] = function(self, e) return openLoop(self, "for " .. e .. " do\n") end
directives["endfor"] = function(self) return closeLoop(self) end
directives["while"] = function(self, e) return openLoop(self, "while " .. e .. " do\n") end
directives["endwhile"] = function(self) return closeLoop(self) end

directives["break"] = function(_, e)
    if e then return "if " .. e .. " then break end\n" end
    return "do break end\n"
end

directives["continue"] = function(self, e)
    local id = self.loopStack[self.loopDepth]
    if not id then error("@continue used outside of a loop.", 0) end
    if e then return ("if %s then goto __continue_%d end\n"):format(e, id) end
    return ("do goto __continue_%d end\n"):format(id)
end

directives["extends"] = function(_, e) return "__ctx.extends = " .. e .. "\n" end
directives["include"] = function(_, e) return emit("__include(" .. e .. ")") end
directives["includeIf"] = function(_, e) return emit("__includeIf(" .. e .. ")") end
directives["yield"] = function(_, e) return emit("__yield(" .. e .. ")") end
directives["section"] = function(_, e)
    -- @section('title', 'Inline value') has no matching @endsection.
    local depth, inString, inline = 0, nil, false
    local i = 1
    while i <= #e do
        local c = e:sub(i, i)
        if inString then
            if c == "\\" then i = i + 1 elseif c == inString then inString = nil end
        elseif c == '"' or c == "'" then
            inString = c
        elseif c == "(" or c == "{" or c == "[" then
            depth = depth + 1
        elseif c == ")" or c == "}" or c == "]" then
            depth = depth - 1
        elseif c == "," and depth == 0 then
            inline = true
            break
        end
        i = i + 1
    end
    if inline then return "__section(" .. e .. ")\n" end
    return "do local __name, __saved = " .. e .. ", __out\n__out = {}\n"
end
directives["endsection"] = function()
    return "__section(__name, table.concat(__out))\n__out = __saved\nend\n"
end
directives["stop"] = directives["endsection"]
directives["show"] = function()
    return "__section(__name, table.concat(__out))\n__out = __saved\n" .. emit("__yield(__name)") .. "end\n"
end

directives["csrf"] = function()
    return emit([['<input type="hidden" name="_token" value="' .. __e(csrf_token and csrf_token() or "") .. '">']])
end
directives["method"] = function(_, e)
    return emit([['<input type="hidden" name="_method" value="' .. __e(]] .. e .. [[) .. '">']])
end
directives["json"] = function(_, e) return emit("__json(" .. e .. ")") end
directives["class"] = function(_, e) return emit("__class(" .. e .. ")") end
directives["dump"] = function(_, e) return emit("'<pre>' .. __e(__json(" .. e .. ", true)) .. '</pre>'") end
directives["lua"] = function(_, e) return e and (e .. "\n") or nil end
directives["php"] = directives["lua"]

-- Directives that open a raw block of Lua code.
local rawBlocks = { lua = "endlua", php = "endphp" }

BladeCompiler.customDirectives = {}

--- Register a custom directive. The handler receives the raw expression (or
--- nil) and returns Lua source code.
function BladeCompiler.directive(name, handler)
    BladeCompiler.customDirectives[name] = handler
end

--- Find the closing parenthesis matching the one at `start`.
local function balanced(template, start)
    local depth, inString = 0, nil
    local i = start
    while i <= #template do
        local c = template:sub(i, i)
        if inString then
            if c == "\\" then
                i = i + 1
            elseif c == inString then
                inString = nil
            end
        elseif c == '"' or c == "'" then
            inString = c
        elseif c == "(" then
            depth = depth + 1
        elseif c == ")" then
            depth = depth - 1
            if depth == 0 then return i end
        end
        i = i + 1
    end
    error("Unbalanced parentheses in Blade directive.", 0)
end

function BladeCompiler:__construct()
    self.loopDepth = 0
    self.loopCounter = 0
    self.loopStack = {}
end

function BladeCompiler:compileString(template)
    self.loopDepth, self.loopCounter, self.loopStack = 0, 0, {}

    local code = {}
    local pos, length = 1, #template

    local function text(value)
        if value ~= "" then code[#code + 1] = emit(("%q"):format(value)) end
    end

    while pos <= length do
        local start = template:find("[{@]", pos)
        if not start then
            text(template:sub(pos))
            break
        end
        text(template:sub(pos, start - 1))
        pos = start

        if template:sub(pos, pos + 3) == "{{--" then
            local _, stop = template:find("--}}", pos + 4, true)
            if not stop then error("Unterminated Blade comment.", 0) end
            pos = stop + 1
            if template:sub(pos, pos) == "\n" then pos = pos + 1 end
        elseif template:sub(pos, pos + 2) == "{!!" then
            local _, stop = template:find("!!}", pos + 3, true)
            if not stop then error("Unterminated {!! !!} echo.", 0) end
            code[#code + 1] = emit("__raw(" .. template:sub(pos + 3, stop - 3) .. ")")
            pos = stop + 1
        elseif template:sub(pos, pos + 1) == "{{" then
            local _, stop = template:find("}}", pos + 2, true)
            if not stop then error("Unterminated {{ }} echo.", 0) end
            code[#code + 1] = emit("__e(" .. template:sub(pos + 2, stop - 2) .. ")")
            pos = stop + 1
        elseif template:sub(pos, pos + 2) == "@{{" then
            -- Escaped echo for your JavaScript framework of the month.
            local _, stop = template:find("}}", pos + 3, true)
            stop = stop or length
            text(template:sub(pos + 1, stop))
            pos = stop + 1
        elseif template:sub(pos, pos) == "@" then
            local name = template:match("^@(%a+)", pos)
            local handler = name and (directives[name] or BladeCompiler.customDirectives[name])
            local previous = pos > 1 and template:sub(pos - 1, pos - 1) or ""

            if name == "verbatim" then
                local stopStart, stopEnd = template:find("@endverbatim", pos, true)
                if not stopStart then error("Unterminated @verbatim block.", 0) end
                text(template:sub(pos + #"@verbatim", stopStart - 1))
                pos = stopEnd + 1
            elseif not handler or previous:match("[%w@]") then
                -- Not a directive (an email address, probably). Emit literally.
                text("@")
                pos = pos + 1
            else
                local after = pos + 1 + #name
                local expression
                local open = template:match("^[ \t]*()%(", after)
                if open then
                    local close = balanced(template, open)
                    expression = template:sub(open + 1, close - 1)
                    after = close + 1
                end

                if rawBlocks[name] and not expression then
                    local terminator = "@" .. rawBlocks[name]
                    local stopStart, stopEnd = template:find(terminator, after, true)
                    if not stopStart then error("Unterminated @" .. name .. " block.", 0) end
                    code[#code + 1] = template:sub(after, stopStart - 1) .. "\n"
                    after = stopEnd + 1
                else
                    if directives[name] then
                        code[#code + 1] = handler(self, expression) or ""
                    else
                        code[#code + 1] = handler(expression) or ""
                    end
                end

                -- Like PHP's closing tag, swallow a single trailing newline.
                if template:sub(after, after) == "\n" then after = after + 1 end
                pos = after
            end
        else
            text("{")
            pos = pos + 1
        end
    end

    return "local __out, __ctx, __e, __raw, __items, __pairs, __empty, __include, __includeIf, "
        .. "__yield, __section, __json, __class = {}, ...\n"
        .. table.concat(code)
        .. "return table.concat(__out)\n"
end

return BladeCompiler
