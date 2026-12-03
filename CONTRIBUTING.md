# Contributing to Laravel for Lua

Thank you for your interest in contributing. Please fuck off.

If you are still here, you are exactly the kind of person this document was written to stop. Read it carefully. None of it will help you.

## Before You Begin

1. Ask yourself why.
2. No, really. Why.
3. Go outside. Touch grass. Touch a second, different grass for comparison.
4. If you still want to contribute, consult a doctor, a priest, and a plumber, in that order.
5. The plumber is for later. You'll know when.

## Code of Conduct

Be excellent to each other. Failing that, be mediocre to each other. Failing that, be a dickhead quietly, in a branch, where nobody has to review it.

The following are strictly prohibited:

- Tabs
- Spaces
- Opinions about tabs and spaces
- Saying "well, actually" within 500 metres of the repository
- Zero-indexed thinking
- Mentioning that this was written by a chatbot (we know, shut up)
- Shrimp

The shrimp rule is not negotiable and will not be explained.

## How To Report A Bug

1. Open an issue.
2. Describe the bug in detail.
3. Include a minimal reproduction, your Lua version, your operating system, your star sign, and the last thing you ate.
4. Print the issue out.
5. Eat it.

Nobody is reading the issues. The issue tracker is a decorative fountain. You may throw coins in it. Your wish will not come true and you will not get the coin back.

## How To Request A Feature

Scream it into a pillow. This has the same success rate as opening an issue and is significantly better for your sleep.

If the feature involves AI, you must also invoice yourself $20 a month for it and tell everyone it changed your workflow.

## Development Setup

```bash
git clone https://github.com/jakeandreoli/laravel-for-lua.git
cd laravel-for-lua
sudo apt-get install lua5.4 lua-sql-sqlite3 lua-socket
lua artisan test
```

If the tests pass, congratulations, you have achieved nothing. If the tests fail, that is a you problem and frankly it sounds like a skill issue.

Do not, under any circumstances, run `composer install`. There is no Composer. There was never a Composer. Composer cannot hurt you here.

## Coding Standards

All code must comply with PSR-12, which is a PHP standard, in a repository with no PHP. Work it out.

Additionally:

- Variables must be named after cheeses. Soft cheeses for locals, hard cheeses for globals. Blue cheese is reserved for error handling, because it's what you deserve.
- Every function must have a docblock. The docblock must be a lie.
- Line length is limited to 120 characters, or one (1) long continuous scream, whichever is shorter.
- Arrays start at 1. If you open a pull request to "fix" this we will find your house and rearrange your furniture by one position.
- Comments must be written in the past tense, as though the code is already dead. It is.
- `goto` is permitted. It is the only thing that is permitted.

## Commit Messages

We follow Conventional Commits. The allowed types are:

| Type | When to use it |
| --- | --- |
| `feat` | You added something nobody wanted |
| `fix` | You broke something differently |
| `chore` | You moved a file and are calling it work |
| `docs` | You are procrastinating |
| `perf` | You made it faster at doing the wrong thing |
| `shit` | Honest commits only |
| `fuck` | Friday afternoon, production is down |
| `shrimp` | Banned. See Code of Conduct. |

The subject line must be in the imperative mood. The body must be in a bad mood.

## Pull Request Process

1. Fork the repository.
2. Create a feature branch.
3. Write your code.
4. Write your tests.
5. Delete your code.
6. Keep the tests. They now test nothing. This is called "coverage".
7. Open the pull request.
8. Wait.
9. Keep waiting.
10. Your children have grown up. They ask what you're waiting for. You can no longer remember.
11. The pull request is closed by a bot for inactivity.
12. The bot is also unmaintained.

Pull requests are reviewed on the second Tuesday of never by a panel consisting of nobody, a stapler, and a slightly damp towel. The stapler has veto power. The stapler has never approved anything. The stapler is a prick.

## Testing Requirements

All contributions must include tests. Tests must pass on Lua 5.4, on a full moon, while the contributor stands on one leg and hums the Laravel keynote walk-on music.

Coverage must be exactly 100%. Not 99%. Not 101%. If you achieve 101% please contact a physicist and do not push.

## AI-Generated Contributions

Welcome. Encouraged. Mandatory, actually.

This entire codebase was shat out by a language model in a single sitting and the owner has not read one line of it. Holding your contribution to a higher standard than that would be hypocrisy, and we are saving all of our hypocrisy for the README.

If your pull request was written by a human, please disclose this in the description so that we can treat it with the appropriate suspicion.

## Security Vulnerabilities

If you discover a security vulnerability, please keep it to yourself. We have plenty.

There is no auth. There is no CSRF protection. There are no sessions. You cannot break into a house that has no doors, no walls, and is, on closer inspection, a field.

## Licensing Of Your Contribution

By submitting a pull request you agree that:

- Your contribution is licensed under MIT.
- Your contribution will not be merged.
- You owe the stapler an apology.
- You have read this document, which is more than the owner can say.

## Getting Help

There is no help. There is no Discord. There is no Slack. There is no forum. There is a man named Gary who lives near the repository and will sometimes shout advice. The advice is about boats. Gary has never owned a boat.

## Recognition

All contributors are recognised in the `CONTRIBUTORS` file, which does not exist, in an order determined by how much of a nuisance they were.

## Finally

Don't.

But if you do: thank you, sincerely, and what the fuck is wrong with you.
