# Bash tab-completion for `z`. `z shell-init` prints the line that sources it.
#   z <TAB>          -> subcommands           z build <TAB>   -> phases
#   z run <TAB>      -> services              z feature <TAB> -> new | ls | rm | refresh | ...
#   z feature rm|freeze|thaw|refresh <TAB>   -> feature names (the worktrees, less main)
#   z freeze|thaw <TAB>                      -> the same (top-level aliases)
# Feature names for `z feature rm <TAB>` and friends: the worktrees there are, less `main`.
# Read off the directory, as `wt <TAB>` does (lib/z-nav.sh, which shell-init sources too),
# rather than from `z feature ls` -- a keystroke should not cost a JVM start and a docker call.
_z_features() {
    local w
    type _zfin_worktrees >/dev/null 2>&1 || return
    w="$(_zfin_worktrees 2>/dev/null)" || return
    find "$w" -mindepth 1 -maxdepth 1 -type d 2>/dev/null | sed 's#.*/##' | grep -vx main
}

# Seed tags for `z seed push <TAB>`: the seeds directory's entries, less unfinished
# .incoming-* ones. $ZFIN_SEEDS_DIR when it is in the environment, else the dev tree's seeds/,
# beside its worktrees/ (a ZFIN_SEEDS_DIR set only in zfin-dev.env is not seen: no JVM per key).
_z_seeds() {
    local d="$ZFIN_SEEDS_DIR" w
    if [[ -z $d ]]; then
        type _zfin_worktrees >/dev/null 2>&1 || return
        w="$(_zfin_worktrees 2>/dev/null)" || return
        d="${w%/*}/seeds"
    fi
    find "$d/" -mindepth 1 -maxdepth 1 -type d ! -name '.*' 2>/dev/null | sed 's#.*/##'
}

_z_complete() {
    local cur sub argstart=2
    cur="${COMP_WORDS[COMP_CWORD]}"
    if (( COMP_CWORD == 1 )); then
        COMPREPLY=( $(compgen -W "run exec up recreate stop down pull log restart status freeze thaw resetwal build feature seed shared scaffold fresh-install shell-init env config cert proxy web help" -- "$cur") )
        return
    fi
    sub="${COMP_WORDS[1]}"

    local services="base compile claude db solr httpd tomcat tomcatdebug blast mailpit jenkins ncbiload fail2ban certbot elasticsearch filebeat metricbeat kibana jbrowse processgff"
    case "$sub" in
        run|exec)                  COMPREPLY=( $(compgen -W "$services -u" -- "$cur") ) ;;
        up|recreate)               if [[ "${COMP_WORDS[COMP_CWORD-1]}" == --arch ]]; then COMPREPLY=( $(compgen -W "amd64 arm64" -- "$cur") )
                                   else COMPREPLY=( $(compgen -W "$services --arch" -- "$cur") ); fi ;;
        stop|pull|log|restart)     COMPREPLY=( $(compgen -W "$services" -- "$cur") ) ;;
        status)                    COMPREPLY=( $(compgen -W "-v --verbose --json" -- "$cur") ) ;;
        freeze)                    COMPREPLY=( $(compgen -W "$(_z_features) --caches --compress --no-compress --to --force" -- "$cur") ) ;;
        thaw)                      COMPREPLY=( $(compgen -W "$(_z_features) --from --no-up --no-caches --force" -- "$cur") ) ;;
        resetwal)                  COMPREPLY=( $(compgen -W "$(_z_features) -y --yes" -- "$cur") ) ;;
        down)                      COMPREPLY=( $(compgen -W "$services -v" -- "$cur") ) ;;
        build)                     COMPREPLY=( $(compgen -W "configure load-db load-solr deploy-jenkins deploy all --build --pull-missing --test" -- "$cur") ) ;;
        shared)                    COMPREPLY=( $(compgen -W "up down status freeze thaw --tag --rm-data --stop-sharers --compress --no-compress --to --from" -- "$cur") ) ;;
        seed)
            if (( COMP_CWORD == argstart )); then
                COMPREPLY=( $(compgen -W "new push pull restore add-volumes verify ls rm" -- "$cur") )
            else
                case "${COMP_WORDS[argstart]}" in
                    new|build)   if [[ " ${COMP_WORDS[*]} " == *" --from "* ]]; then
                                     COMPREPLY=( $(compgen -W "--tag --no-app --caches --base-branch --with-shared --stop-sharers --copy" -- "$cur") )
                                 else
                                     COMPREPLY=( $(compgen -W "--from --db --solr --tag --ref --base-branch --db-platform --caches --build --pull --keep --tmux --resume --clean" -- "$cur") )
                                 fi ;;
                    create)      COMPREPLY=( $(compgen -W "--from --tag --no-app --caches" -- "$cur") ) ;;
                    push|pull)   COMPREPLY=( $(compgen -W "$(_z_seeds) --remote-dir --force" -- "$cur") ) ;;
                    restore)     COMPREPLY=( $(compgen -W "--app --caches --force" -- "$cur") ) ;;
                    rm)          COMPREPLY=( $(compgen -W "--force" -- "$cur") ) ;;
                    add-volumes) COMPREPLY=( $(compgen -W "--from --force gradle_cache maven_cache npm_cache jenkins_data static_data" -- "$cur") ) ;;
                esac
            fi ;;
        scaffold)                  COMPREPLY=( $(compgen -W "--root --no-mounts --dry-run" -- "$cur") ) ;;
        shell-init)                COMPREPLY=( $(compgen -W "bash zsh --auto --install" -- "$cur") ) ;;
        cert)                      COMPREPLY=( $(compgen -W "show install" -- "$cur") ) ;;
        proxy)                     COMPREPLY=( $(compgen -W "up down status attach --all" -- "$cur") ) ;;
        env)
            if (( COMP_CWORD == argstart )); then
                COMPREPLY=( $(compgen -W "show init get set" -- "$cur") )
            elif [[ "${COMP_WORDS[argstart]}" == init ]]; then
                COMPREPLY=( $(compgen -W "--from --op --no-mounts --force --dry-run mac linux" -- "$cur") )
            fi ;;
        config)
            if (( COMP_CWORD == argstart )); then
                COMPREPLY=( $(compgen -W "ls get set unset path" -- "$cur") )
            else
                COMPREPLY=( $(compgen -W "ZFIN_DEV_ROOT ZFIN_WORKTREES_DIR ZFIN_SEEDS_DIR ZFIN_ARCHIVE_DIR ZFIN_CACHE_DIR ZFIN_SEED ZFIN_FEATURE_BIND ZFIN_FEATURE_DOMAIN ZFIN_PROXY_NETWORK ZFIN_PROXY_HTTP_PORT ZFIN_PROXY_HTTPS_PORT ZFIN_SHARED_PROJECT ZFIN_CLAUDE_TOKEN_FILE ZFIN_TAR_IMAGE" -- "$cur") )
            fi ;;
        feature)
            if (( COMP_CWORD == argstart )); then
                COMPREPLY=( $(compgen -W "new ls rm refresh freeze thaw session share unshare" -- "$cur") )
            else
                case "${COMP_WORDS[argstart]}" in
                    ls|list)         COMPREPLY=( $(compgen -W "--all -v --frozen" -- "$cur") ) ;;
                    new)             COMPREPLY=( $(compgen -W "-y --yes --desc --description --base --branch --existing-branch --no-existing-branch --seed --no-seed --port-offset --up --no-up --no-app --no-caches --shared-db --no-shared-db --node --no-node --deploy --no-deploy --liquibase --no-liquibase --tmux --no-tmux" -- "$cur") ) ;;
                    rm)              COMPREPLY=( $(compgen -W "$(_z_features) --force --keep-archive --no-session" -- "$cur") ) ;;
                    session)         if (( COMP_CWORD == argstart + 1 )); then
                                         COMPREPLY=( $(compgen -W "export ls" -- "$cur") )
                                     elif [[ "${COMP_WORDS[argstart+1]}" == export ]]; then
                                         COMPREPLY=( $(compgen -W "$(_z_features)" -- "$cur") )
                                     fi ;;
                    freeze)          COMPREPLY=( $(compgen -W "$(_z_features) --caches --compress --no-compress --to --force" -- "$cur") ) ;;
                    thaw)            COMPREPLY=( $(compgen -W "$(_z_features) --from --no-up --no-caches --force" -- "$cur") ) ;;
                    refresh)         COMPREPLY=( $(compgen -W "$(_z_features) --all --dry-run" -- "$cur") ) ;;
                    share)           COMPREPLY=( $(compgen -W "$(_z_features) -y --yes --seed" -- "$cur") ) ;;
                    unshare)         COMPREPLY=( $(compgen -W "$(_z_features) --seed" -- "$cur") ) ;;
                esac
            fi ;;
    esac
}
complete -F _z_complete z

# zrun / zexec (lib/z-nav.sh) complete as `z run` / `z exec`: splice the subcommand back in.
_z_shortcut_complete() {
    local sub="${COMP_WORDS[0]#z}"
    COMP_WORDS=(z "$sub" "${COMP_WORDS[@]:1}")
    (( COMP_CWORD++ ))
    _z_complete
}
complete -F _z_shortcut_complete zrun zexec
