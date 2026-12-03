--- Illuminate\Foundation\Inspiring

local Inspiring = {}

Inspiring.quotes = {
    { "Act only according to that maxim whereby you can, at the same time, will that it should become a universal law.", "Immanuel Kant" },
    { "Simplicity is the ultimate sophistication.", "Leonardo da Vinci" },
    { "Well begun is half done.", "Aristotle" },
    { "It is not the man who has too little, but the man who craves more, that is poor.", "Seneca" },
    { "Smile, breathe, and go slowly.", "Thich Nhat Hanh" },
    { "Very little is needed to make a happy life.", "Marcus Aurelius" },
    { "Waste no more time arguing what a good man should be, be one.", "Marcus Aurelius" },
    { "Simplicity is an acquired taste.", "Katharine Gerould" },
    { "Lua indexes start at 1. So does regret.", "Anonymous" },
    { "Just because you can port it does not mean you should. We ported it.", "The Maintainer, who has not read the code" },
    { "The best framework is the one somebody else maintains.", "Every developer, eventually" },
    { "Ship it. The agent wrote it. Nobody read it.", "Modern Proverb" },
    { "There is no ecosystem fragmentation if you only have one package.", "Lua" },
    { "A table is an array. A table is a map. A table is an object. A table is all you get.", "Roberto Ierusalimschy, probably" },
}

function Inspiring.quote()
    local quote = Inspiring.quotes[math.random(#Inspiring.quotes)]
    return ("“%s”\n  — %s"):format(quote[1], quote[2])
end

return Inspiring
