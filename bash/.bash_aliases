alias enable_alert='PS1="\a$PS1"'

alias ls='ls --color=auto --group-directories-first'

alias remake='make clean && make'

alias grep='grep --color=auto'

alias get='enable_alert && sudo pacman -S'
alias uu='enable_alert && sudo pacman -Syu'
alias uuu='enable_alert && sudo pacman -Syyu'

alias oldsoc='while ! ssh oldsoc.net -t tmux a -d; do sleep 0.5; done'

alias clip='xclip -selection c'

alias commits='git log --oneline --decorate --color=always | head'

alias lol='echo "HAHAHA AREN'"'"'T YOU FUCKING HILARIOUS"'

alias dict='sdcv'

alias wip-commit='git commit -m "WIP" --no-gpg-sign --no-verify'

#alias clear_branches='git for-each-ref --format "%(refname:short)" refs/heads | grep -v "$(git rev-parse --abbrev-ref origin/HEAD | sed '"'"'s!origin/!!'"'"')" | grep -v "$(git rev-parse --abbrev-ref HEAD)" | xargs git branch -d'

clear_branches() {
	declare -a failed_branches=()

	for branch in $(git for-each-ref --format "%(refname:short)" refs/heads | grep -v "$(git rev-parse --abbrev-ref origin/HEAD | sed 's!origin/!!')" | grep -v "$(git rev-parse --abbrev-ref HEAD)"); do
		if ! git branch -d "${branch}"; then
			failed_branches+=("${branch}")
		fi
	done

	KILL_DEFAULT=""
	if [[ "${#failed_branches[@]}" -ne 0 ]]; then
		echo ""
		read -r -p "Keep any of: $(echo "${failed_branches[*]}" | tr ' ' '\n') (y/n) " KEEP_ANY

		if [ "${KEEP_ANY}" == "n" ]; then
			KILL_DEFAULT="y"
		fi
	fi

	for branch in "${failed_branches[@]}"; do
		echo ""
		if ! git config --get "branch.${branch}.description" > /dev/null; then
			KILL_BRANCH="${KILL_DEFAULT}"
			while [ "${KILL_BRANCH}" != "y" ] && [ "${KILL_BRANCH}" != "n" ]; do
				read -r -p "Force delete ${branch}? (y/n) " KILL_BRANCH
			done
			if [ "${KILL_BRANCH}" == "y" ]; then
				git branch -D "${branch}"
			elif [ "${KILL_BRANCH}" == "n" ]; then
				git branch --edit-description "${branch}"
			fi
		fi
	done
}

function pr() {
	DOMAIN="$(git remote get-url origin 2> /dev/null | sed 's/git@//' | sed 's!:!/!' | sed 's/.git//')"
	BRANCH="$(git rev-parse --abbrev-ref HEAD 2> /dev/null)"

	if [ -n "${DOMAIN}" ] && [ -n "${BRANCH}" ]
	then
		open "https://${DOMAIN}/compare/${BRANCH}?expand=1"
	else
		echo "Not in a git repo"
	fi
}

_prlink() {
	local pr_json

	if ! pr_json="$(gh pr view --json title,url,additions,deletions,reviewRequests,headRepository "$1" 2>&1)"; then
		if [[ $# -ge 1 ]]
		then
			echo "Error: No PR found for branch $1"
		else
			echo "Error: No PR found for current branch"
		fi
		return 1
	fi

	if ! command -v jq &> /dev/null; then
		echo "Install jq."
		return 1
	fi

	title=$(echo "$pr_json" | jq -r '.title')
	title=$(jq -r -n --argjson pr "${pr_json}" '$pr.title')
	url=$(jq -r -n --argjson pr "${pr_json}" '$pr.url')
	additions=$(jq -r -n --argjson pr "${pr_json}" '$pr.additions')
	deletions=$(jq -r -n --argjson pr "${pr_json}" '$pr.deletions')
	repo=$(jq -r -n --argjson pr "${pr_json}" '$pr.headRepository.name')
	codeowner=$(jq -r -e -n --argjson pr "${pr_json}" '$pr.reviewRequests | any(.slug == "Noryai/unified-data-model")' > /dev/null && echo ":lock: ")

	markdown_link="${codeowner}[${title}](${url}) \`+${additions}\`, \`-${deletions}\`|(${repo})"

	echo "$markdown_link"
}

prlink() {
	prs="$(mktemp)"
	if [ "$1" == "all" ]; then
		for i in ""; do
			for url in $(gh pr list -R "Noryai/${i}" --search "-state:draft -review:approved" -A "@me" --json title,url | jq -r 'map(select(.title | contains("WIP") | not))[].url'); do
				_prlink "$url" | tee -a "${prs}"
			done
		done
	else
		_prlink "$@" >> "${prs}"
	fi

	cat "${prs}" | sed 's/^\(.*\)|\(.*\)$/\2|\1/' | sort | sed 's/^\(.*\)|\(.*\)$/\2 \1/' | pbcopy
	pbpaste
}

alias pushpr='git push && pr'

function silence() {
	$@ > /dev/null 2> /dev/null &
	disown
}

function branch() {
	[ $# -gt 1 ] && echo "branch only accepts one argument" && return 1
	git checkout -b "dta/$1"
}

function worktree() {
	[ -z "${1}" ] && echo "worktree branch name required" && return 1

	branch_name=main
	git show-ref --quiet "refs/heads/${branch_name}" || branch_name=master

	current_dir=${PWD##*/}
	wt_dir="../wt-${current_dir}-$1"
	git fetch origin "${branch_name}"
	git worktree add -b "dta/$1" "${wt_dir}" origin/"${branch_name}"
	cd "${wt_dir}"
}
