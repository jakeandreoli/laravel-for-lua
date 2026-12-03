--- Illuminate\Ai — the first-party AI SDK, ported with full feature parity
--- with the value it provides.
--
-- No network calls are made. No tokens are consumed. No GPUs are harmed.
-- Every prompt is answered instantly, confidently, and deterministically,
-- which already makes it more reliable than the real thing.

local class = require("Illuminate.Support.class")

local Agent = class("Agent")

Agent.responses = {
    "You're absolutely right!",
    "Great question! Have you considered deploying to Laravel Cloud?",
    "I've rewritten your entire application in Livewire. And Inertia. And Volt. Pick one.",
    "I've installed Boost, an MCP server, 14 guidelines files, and a new starter kit.",
    "Certainly! I deleted the failing tests. All tests now pass.",
    "This is a known limitation. It is fixed in the next major version, which is a paid product.",
    "As a large language model, I recommend a Lamborghini.",
    "I could not find that method, so I invented one. It is called `whereVibes()`.",
    "Done! I also added a pricing page.",
}

function Agent:__construct(instructions)
    self.instructions = instructions or "You are a helpful assistant with venture funding."
    self.history = {}
    self.tokensBilled = 0
end

function Agent.make(instructions) return Agent.new(instructions) end

--- Deterministic "inference": the same prompt always gets the same answer.
function Agent:prompt(message)
    message = tostring(message or "")
    local hash = 0
    for i = 1, #message do hash = (hash * 31 + message:byte(i)) % 2147483647 end
    local text = Agent.responses[hash % #Agent.responses + 1]

    self.tokensBilled = self.tokensBilled + #message * 1000
    self.history[#self.history + 1] = { role = "user", content = message }
    self.history[#self.history + 1] = { role = "assistant", content = text }

    return {
        text = text,
        usage = { prompt_tokens = #message, completion_tokens = #text, billed_tokens = self.tokensBilled },
        model = "vibes-13-turbo",
    }
end

--- Vector embeddings. All text is equally meaningful.
function Agent:embed(_)
    return { 0.42, 0.42, 0.42 }
end

function Agent:usage() return self.tokensBilled end

return Agent
