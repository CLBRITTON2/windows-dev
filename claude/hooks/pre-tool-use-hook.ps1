# Explicit UTF-8: the default console input encoding is the OEM code page, which mangles non-ASCII
# payload content such as the em dash the Write/Edit check below looks for.
$reader = [System.IO.StreamReader]::new([Console]::OpenStandardInput(), [System.Text.UTF8Encoding]::new($false))
$rawInput = $reader.ReadToEnd()
$json = $rawInput | ConvertFrom-Json

if ($json.tool_name -eq "Bash") {
    $cmd = $json.tool_input.command
    $quotedString = '''[^'']*''|"(?:[^"\\]|\\.)*"'
    # Quoted text is data such as a search pattern or a message, except a code string after an interpreter's flag.
    # One pass, so quotes nested inside a kept code string are not stripped on their own.
    $dataUnquoted = [regex]::Replace($cmd, "(?<codeFlag>(?<=^|\s)(?:-c|-e|--eval|-[Cc]ommand)\s+)?(?<quoted>$quotedString)", {
            param($quotedMatch)
            if ($quotedMatch.Groups['codeFlag'].Success) {
                $quotedMatch.Value
            }
            else {
                '""'
            }
        })

    $userName = [regex]::Escape((Split-Path $env:USERPROFILE -Leaf))
    # Global options before the subcommand, including those whose value is a separate word ('-c x=y', '-C <path>').
    $gitOptions = '(?:(?:-[cC]|--git-dir|--work-tree|--namespace)\s+\S+\s+|-\S+\s+)*'
    # '--sort' alone does not put 'git tag' in list mode, so it counts only before a listing flag or the end.
    $tagListing = '(?:\s+(?:--sort|--format|--color|--column)=\S+)*(?:\s+(?:-l|--list|--contains|--no-contains|--points-at|--merged|--no-merged|-n\d*)\b|\s*(?:$|[;&|)\n]|\d*>))'

    # Second layer under the settings.json deny list, which misses forms like 'git -c x=y commit'.
    # Bare 'git branch' and the listing forms of 'git tag' stay allowed, so those match only when they mutate.
    # add, commit, fetch, switch and worktree add stay allowed: perusal takes the agent's commits into the laptop's work tree.
    if ($dataUnquoted -match "\bgit\s+$gitOptions(push|pull|checkout|reset|restore|clean|merge|tag(?!$tagListing))(?![\w-])" -or
        $dataUnquoted -match "\bgit\s+$gitOptions" + 'branch\s+(-[dDmMcC]\b|--(delete|move|copy|force|set-upstream|unset-upstream)\b)' -or
        $dataUnquoted -match "\bgit\s+$gitOptions" + 'worktree\s+(remove|prune|move|repair)\b') {
        @{
            decision = "block"
            reason   = "Do not mutate the git repo. Hand the command to the user to run instead."
        } | ConvertTo-Json -Compress
        exit 0
    }

    # A worktree's branch is the agent's own, while a clone's checkout and its branches are the user's.
    foreach ($historyRewrite in [regex]::Matches($dataUnquoted, "\bgit\s+(?<options>$gitOptions)(?:rebase|cherry-pick)(?![\w-])")) {
        $gitPath = [regex]::Match($historyRewrite.Groups['options'].Value, '(?:^|\s)-C\s+(?<path>\S+)').Groups['path'].Value -replace '\\', '/'
        if ($gitPath -notmatch "(?i)^[a-z]:/users/$userName/dev/worktrees/[^/]" -or $gitPath -match '\.\.') {
            @{
                decision = "block"
                reason   = "rebase and cherry-pick run only as 'git -C <unquoted C:/Users/<user>/dev/worktrees/... path> ...', never in a clone's own checkout."
            } | ConvertTo-Json -Compress
            exit 0
        }
    }

    # windows-dev's herdr\focus-file\record-edited-dir.ps1 reads the repo from the command text, so a variable hides it.
    if ($cmd -cmatch "(?:^|[;&|(\n])\s*git\s+(?:[^\s;&|]+\s+)*?-C\s+[""']?\$") {
        @{
            decision = "block"
            reason   = "Write the repo path in 'git -C <path>' literally, never through a shell variable."
        } | ConvertTo-Json -Compress
        exit 0
    }

    # A code commit needs a clean terminus review started after its last edit. 'Review: user approved' in the message
    # passes a change the user accepted after a third review that was not clean.
    foreach ($commit in [regex]::Matches($dataUnquoted, "\bgit\s+(?<options>$gitOptions)commit(?![\w-])")) {
        if ($cmd -match 'Review: user approved') {
            break
        }
        $repoPath = [regex]::Match($commit.Groups['options'].Value, '(?:^|\s)-C\s+(?<path>\S+)').Groups['path'].Value
        if (-not $repoPath) {
            $repoPath = $json.cwd
        }
        [string]$repoRoot = & git -C $repoPath rev-parse --show-toplevel
        [int]$rootExitCode = $LASTEXITCODE
        [string[]]$trackedChanges = & git -C $repoPath diff --name-only --diff-filter=d HEAD
        [int]$diffExitCode = $LASTEXITCODE
        [string[]]$untrackedFiles = & git -C $repoPath ls-files --others --exclude-standard --full-name
        if ($rootExitCode -ne 0 -or $diffExitCode -ne 0 -or $LASTEXITCODE -ne 0) {
            @{
                decision = "block"
                reason   = "The review check before a commit could not read the changes of '$repoPath' with git. Pass the repo as 'git -C <unquoted absolute path> commit'."
            } | ConvertTo-Json -Compress
            exit 0
        }
        # --diff-filter=d leaves out deleted files, so a commit that only deletes code passes unreviewed.
        # Storytime story files are prose and steps, not code, so they pass unreviewed too.
        [System.IO.FileInfo[]]$changedCode = @($trackedChanges) + @($untrackedFiles) |
            Where-Object { $_ -and $_ -notmatch '\.md$|^context/.+/storytime/[^/]+\.yaml$' } |
            ForEach-Object { Get-Item -LiteralPath (Join-Path $repoRoot $_) }
        if (-not $changedCode) {
            continue
        }
        # A worktree at dev/worktrees/<repo path>/<folder> reviews as the project named by the repo path's last part.
        [string]$rootRelative = ($repoRoot -replace '\\', '/') -replace "(?i)^[a-z]:/users/$userName/dev/", ''
        [string]$project = Split-Path -Leaf ($rootRelative -replace '^worktrees/(.+)/[^/]+$', '$1')
        [datetime]$lastEdit = ($changedCode | Measure-Object LastWriteTimeUtc -Maximum).Maximum
        [string]$reviewsDir = Join-Path $env:USERPROFILE ".local/share/terminus/$project"
        $latestReview = Get-ChildItem $reviewsDir -Filter 'result.json' -Recurse -Depth 1 -ErrorAction Ignore |
            Sort-Object LastWriteTimeUtc |
            Select-Object -Last 1
        [bool]$reviewedClean = $false
        if ($latestReview) {
            $reviewStatus = Get-Content (Join-Path $latestReview.DirectoryName 'status.json') -Raw | ConvertFrom-Json
            $reviewResult = Get-Content $latestReview.FullName -Raw | ConvertFrom-Json
            $reviewedClean = $reviewResult.verdict -eq 'clean' -and ([datetime]$reviewStatus.started_at).ToUniversalTime() -gt $lastEdit
        }
        if (-not $reviewedClean) {
            @{
                decision = "block"
                reason   = "Commit a code change only after a clean terminus review started after its last edit (start_review with repo_path $repoRoot, then collect_review). The latest review of project '$project' is not clean or is older than the last edit of a changed file. After the user approves a change past round 3, add 'Review: user approved' to the commit message."
            } | ConvertTo-Json -Compress
            exit 0
        }
    }

    # A cd carries into every later Bash call, so each command's meaning would depend on call history.
    if ($cmd -match '(^|;|\n|&&|\|\|)\s*cd\s') {
        @{
            decision = "block"
            reason   = "Do not cd. Pass absolute paths to every command, or the tool's own directory flag: 'git -C <path>', 'go -C <dir>', 'cmake --build <dir>', 'npm --prefix <dir>'."
        } | ConvertTo-Json -Compress
        exit 0
    }

	# Reaching another repo needs -C because cd is blocked, so only read-only subcommands and the allowed mutations may target one.
	foreach ($git in [regex]::Matches($cmd, "\bgit\s+(?<options>$gitOptions)(?<subcommand>[\w-]+)(?<rest>[^\n;&|]*)")) {
		$subcommand = $git.Groups['subcommand'].Value
		$rest = $git.Groups['rest'].Value
		$operands = @(($rest -replace '\s\d*>.*', '').Trim() -split '\s+' | Where-Object { $_ -and $_ -notlike '-*' })
		# config, remote, branch, reflog, worktree and stash also write, so only their reading forms and worktree add pass.
		$allowedWithPath = $subcommand -cmatch '^(status|log|diff|show|blame|rev-parse|rev-list|merge-base|ls-files|ls-tree|ls-remote|check-ignore|check-attr|grep|describe|shortlog|for-each-ref|cat-file|fsck|add|rm|mv|commit|fetch|switch|rebase|cherry-pick)$' -or
			($subcommand -ceq 'tag' -and $rest -match "^$tagListing") -or
			($subcommand -ceq 'config' -and $rest -notmatch '\s(--unset\S*|--add|--replace-all|--rename-section|--remove-section|--edit|-e)\b' -and
				($rest -match '^\s+(get|list)\b|\s(--get\S*|--list|-l)\b' -or $operands.Count -eq 1)) -or
			($subcommand -ceq 'remote' -and $rest -notmatch '^\s+(add|remove|rm|rename|set-\S+|prune|update)\b') -or
			# A clone made without its origin fails perusal's sync all, and adding one moves no history.
			($subcommand -ceq 'remote' -and $rest -cmatch '^\s+add\s+origin\s+https://github\.com/[\w.-]+/[\w.-]+\s*$') -or
			# git lists when given any of these flags, and refuses a branch name after -a or -r.
			($subcommand -ceq 'branch' -and ($rest -match '\s(--(list|show-current|contains|no-contains|merged|no-merged|points-at|verbose|all|remotes)\b|-[alrv]+\b)' -or $operands.Count -eq 0)) -or
			($subcommand -ceq 'archive' -and ($rest -replace '\\', '/') -notmatch ('(?i)(?:-o\s*|--output[=\s]\s*)["'']?(?:(?:[a-z]:|/[a-z])?/users/' + $userName + '/dev/|~/dev/)')) -or
			($subcommand -ceq 'hash-object' -and $rest -notmatch '\s-w\b') -or
			($subcommand -ceq 'symbolic-ref' -and $rest -notmatch '\s(-d|--delete)\b' -and $operands.Count -le 1) -or
			($subcommand -ceq 'reflog' -and $rest -notmatch '^\s+(expire|delete)\b') -or
			($subcommand -ceq 'worktree' -and $rest -match '^\s+(list|add)\b') -or
			($subcommand -ceq 'stash' -and $rest -match '^\s+(list|show)\b')
		if ($git.Groups['options'].Value -cmatch '(^|\s)(-C\s|--git-dir|--work-tree)' -and -not $allowedWithPath) {
			@{
				decision = "block"
				reason   = "'git -C <path>' and 'git --git-dir=<path>' allow only add, rm, mv, commit, fetch, switch, worktree add, rebase and cherry-pick under C:/Users/<user>/dev/worktrees, the read-only subcommands (status, log, diff, show, blame, rev-parse, rev-list, merge-base, ls-files, ls-tree, ls-remote, check-ignore, check-attr, grep, describe, shortlog, for-each-ref, cat-file, fsck) and the reading forms of tag, config, remote (plus remote add origin with a GitHub https URL), branch, reflog, worktree list, stash list/show, hash-object without -w, symbolic-ref and archive to a path outside ~/dev."
			} | ConvertTo-Json -Compress
			exit 0
		}
	}

	# Docker: forbid inline env-var prefixes; env must be passed via flags
	if ($cmd -match '^\s*([A-Za-z_]\w*=\S+\s+)+docker\b') {
		@{
			decision = "block"
			reason   = "Do not prefix inline env vars before docker (e.g. 'FOO=bar docker ...'). Pass env explicitly: 'docker run -e VAR=val', a compose block, or '--env-file'."
		} | ConvertTo-Json -Compress
		exit 0
	}
	
	# Bash keeps backslashes inside a heredoc body, so a script written through one may hold Windows paths.
	$withoutHeredocBodies = [regex]::Replace($cmd, '(?s)<<-?\s*[''"]?(?<delimiter>\w+)[''"]?[^\n]*\n.*?\n\s*\k<delimiter>[ \t]*(?=\n|$)', '')
	$unquoted = $withoutHeredocBodies -replace $quotedString, '""'

	# Bash strips unquoted backslashes, so 'C:\Users\x\out.png' becomes a junk file named 'C:Usersxout.png' in the cwd.
	if ($unquoted -match '(?<![\w/])[A-Za-z]:\\') {
		@{
			decision = "block"
			reason   = "Write Windows paths with forward slashes (C:/Users/...) or quote them. Bash strips unquoted backslashes."
		} | ConvertTo-Json -Compress
		exit 0
	}

	# MSYS_NO_PATHCONV=1 in settings.json stops Git Bash from turning '/c/...' into 'C:/...', and bash expands '~/' to
	# '/c/Users/...', which git, pwsh, go and the other native programs reject.
	if ($unquoted -match '(?<=\s)(?:~|/[A-Za-z])/') {
		@{
			decision = "block"
			reason   = "Write paths as C:/Users/<user>/... Under MSYS_NO_PATHCONV=1, '~/' and '/c/' reach native programs (git, pwsh, go) as '/c/Users/...', which they reject."
		} | ConvertTo-Json -Compress
		exit 0
	}

	# 'Bash(gh api -X GET:*)' skips the auto mode classifier, and gh uses the last method flag, so a later
	# '-X POST', '-iX POST' or '--method' would send a write through unreviewed.
	foreach ($ghApi in [regex]::Matches($dataUnquoted, '(?:^|[;&|(\n]|\$\()\s*gh\s+api\b(?<rest>[^\n;&|]*)')) {
		$rest = $ghApi.Groups['rest'].Value
		$methodFlags = [regex]::Matches($rest, '(?:^|\s)(?:-[A-Za-z]*X|--method\b)')
		if ($rest -notmatch '^\s+-X\s+GET\b' -or $methodFlags.Count -ne 1) {
			@{
				decision = "block"
				reason   = "gh api calls must start with 'gh api -X GET' and carry no other -X or --method flag."
			} | ConvertTo-Json -Compress
			exit 0
		}
	}
}

if ($json.tool_name -eq "Write" -or $json.tool_name -eq "Edit") {
    $path = ($json.tool_input.file_path -replace '\\', '/')
    $written = "$($json.tool_input.content)$($json.tool_input.new_string)"

    if ($written.Contains([char]0x2014)) {
        @{
            decision = "block"
            reason   = "Never use the em dash character (U+2014). Rewrite the sentence: split it, or use a comma, parentheses, or a colon."
        } | ConvertTo-Json -Compress
        exit 0
    }

    if ($path -match '\.(css|scss|sass|less)$' -and $written -match '!important') {
        @{
            decision = "block"
            reason   = "Never add !important to CSS rules. Rework the selector specificity instead."
        } | ConvertTo-Json -Compress
        exit 0
    }

    $leaf = ($path -split '/')[-1]
    if ($leaf -eq '.env' -or $leaf -like '.env.*') {
        @{
            decision = "block"
            reason   = "Do not write .env files, they hold secrets."
        } | ConvertTo-Json -Compress
        exit 0
    }
}

exit 0