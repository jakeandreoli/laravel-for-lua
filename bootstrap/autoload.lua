--- vendor/autoload.php, except there is no vendor directory and no Composer.
--- The framework lives in src/ and is found through package.path.

local base = ...

package.path = table.concat({
    base .. "/src/?.lua",
    base .. "/src/?/init.lua",
    package.path,
}, ";")

return base
