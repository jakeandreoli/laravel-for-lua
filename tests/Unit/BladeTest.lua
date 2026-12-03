local Blade = require("Illuminate.Support.Facades").Blade

describe("Blade", function()
    it("escapes echoes and leaves raw echoes alone", function()
        expect(Blade.render("{{ name }}|{!! name !!}", { name = "<b>" })):toBe("&lt;b&gt;|<b>")
    end)

    it("renders nil as an empty string", function()
        expect(Blade.render("[{{ missing }}]")):toBe("[]")
    end)

    it("evaluates lua expressions", function()
        expect(Blade.render("{{ user.name:upper() }} {{ 1 + 2 }}", { user = { name = "taylor" } })):toBe("TAYLOR 3")
    end)

    it("compiles conditionals", function()
        local template = "@if (n > 5)\nbig\n@elseif (n > 2)\nmedium\n@else\nsmall\n@endif\n"
        expect(Blade.render(template, { n = 9 })):toBe("big\n")
        expect(Blade.render(template, { n = 3 })):toBe("medium\n")
        expect(Blade.render(template, { n = 1 })):toBe("small\n")
        expect(Blade.render("@unless (ok)\nno\n@endunless\n", { ok = false })):toBe("no\n")
        expect(Blade.render("@isset (x)\nset\n@endisset\n", { x = 0 })):toBe("set\n")
        expect(Blade.render("@empty (list)\nnone\n@endempty\n", { list = {} })):toBe("none\n")
    end)

    it("loops with the loop variable", function()
        local template = "@foreach (items as item)\n{{ loop.iteration }}/{{ loop.count }}:{{ item }}{{ loop.last and '.' or ',' }}\n@endforeach\n"
        expect(Blade.render(template, { items = { "a", "b" } })):toBe("1/2:a,\n2/2:b.\n")
    end)

    it("loops over collections and key/value pairs", function()
        expect(Blade.render("@foreach (items as item)\n{{ item }}\n@endforeach\n", { items = collect({ 1, 2 }) })):toBe("1\n2\n")
        expect(Blade.render("@foreach (map as key => value)\n{{ key }}={{ value }};\n@endforeach\n",
            { map = { b = 2, a = 1 } })):toBe("a=1;\nb=2;\n")
    end)

    it("supports forelse, for, while, break and continue", function()
        local forelse = "@forelse (items as item)\n{{ item }}\n@empty\nnothing\n@endforelse\n"
        expect(Blade.render(forelse, { items = {} })):toBe("nothing\n")
        expect(Blade.render(forelse, { items = { "x" } })):toBe("x\n")
        expect(Blade.render("@for (i = 1, 3)\n{{ i }}\n@endfor\n")):toBe("1\n2\n3\n")
        expect(Blade.render("@foreach (items as n)\n@continue(n == 2)\n@break(n == 4)\n{{ n }}\n@endforeach\n",
            { items = { 1, 2, 3, 4, 5 } })):toBe("1\n3\n")
        expect(Blade.render("@foreach (a as x)\n@foreach (b as y)\n@continue(y == 1)\n{{ x }}{{ y }}\n@endforeach\n@endforeach\n",
            { a = { "p", "q" }, b = { 1, 2 } })):toBe("p2\nq2\n")
    end)

    it("strips comments and honours verbatim and escaped echoes", function()
        expect(Blade.render("a{{-- secret --}}b")):toBe("ab")
        expect(Blade.render("@verbatim{{ raw }}@endverbatim")):toBe("{{ raw }}")
        expect(Blade.render("@{{ vue }}")):toBe("{{ vue }}")
    end)

    it("leaves email addresses and unknown directives alone", function()
        expect(Blade.render("mail taylor@example.com or @nobody")):toBe("mail taylor@example.com or @nobody")
    end)

    it("runs raw lua blocks", function()
        expect(Blade.render("@lua\nlocal total = 2 * 21\n@endlua\n{{ total }}")):toBe("42")
    end)

    it("renders json, class lists and method fields", function()
        expect(Blade.render("@json(data)", { data = { a = 1 } })):toBe('{"a":1}')
        expect(Blade.render("@class({ 'btn', active = on, hidden = off })", { on = true, off = false }))
            :toBe('class="btn active"')
        expect(Blade.render("@method('PUT')")):toBe('<input type="hidden" name="_method" value="PUT">')
    end)

    it("handles parentheses and strings inside directive expressions", function()
        expect(Blade.render("@if (name == ')' or (#name > 1))\nyes\n@endif\n", { name = "ab" })):toBe("yes\n")
    end)

    it("registers custom directives", function()
        Blade.directive("shout", function(expression)
            return "__out[#__out + 1] = __e(tostring(" .. expression .. "):upper())\n"
        end)
        expect(Blade.render("@shout(word)", { word = "hi" })):toBe("HI")
    end)

    it("reports compile errors with the template name", function()
        expect(function() Blade.render("@if (((\n@endif") end):toThrow("Unbalanced parentheses")
        expect(function() Blade.render("{{ 1 + }}") end):toThrow("Blade compile error")
    end)

    it("renders view files with layouts and sections", function()
        local html = view("welcome", { quote = "q", features = { Routing = "ported" } }):render()
        expect(html):toContain("<title>Laravel for Lua</title>")
        expect(html):toContain("<b>Routing</b> <span>ported</span>")
        expect(html):toContain("Laravel v" .. app:version())
    end)

    it("fails for missing views", function()
        expect(function() view("does.not.exist") end):toThrow("View [does.not.exist] not found.")
    end)
end)
