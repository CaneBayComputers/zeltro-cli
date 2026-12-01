#!/bin/bash

set -e


ORIG_DIR=$(pwd)

cd "$(cd "$(dirname "$0")" 2>/dev/null && pwd -P)"

cd ..

DEV_DIR=$(pwd)

source scripts/pre_check.sh

# Initialize variables
JSON_OUTPUT="${JSON_OUTPUT:-}"
NO_COLOR="${NO_COLOR:-}"
CLONE_MODE=""
REPOSITORY=""
PROJECT_NAME=""
OVERWRITE_DOCKER_COMPOSE=""
DATABASE_ENGINE=""
CREATE_GITHUB=""
ORGANIZATION=""
NO_STORAGE_SYMLINK=0
NO_STARTUP=0
REQUEST_FORK=0
FORK_USED=0
SKIP_INTERACTIVE=0
GITHUB_VISIBILITY=""
DB_NAME_OVERRIDE=""
OVERWRITE_ENV=0
RUN_MIGRATIONS=1
GIT_CLONE_ARGS=()
# Fold = hand the cloned repo to the AI agent to adapt for Zeltro instead of
# running it through framework classification and the regex compose adapter.
# Default on when an agent is configured; falls back automatically when not.
FOLD=""
SKIP_PREFLIGHT=0

# Function to display usage
usage() {
    echo-white "Usage: ${ZELTRO_CMD:-$0} <mode> <repository> [project_name] [OPTIONS]"
    echo-white "Clone a Git repository and set it up as a Zeltro project"
    echo-white ""
    echo-white "Arguments:"
    echo-white "  mode              Required. How to handle the repo (git-remote style):"
    echo-white "                      work-directly  Clone and work on the original repo directly"
    echo-white "                      fork           Fork to your GitHub account, work from the fork"
    echo-white "                      new-repo       Create a new GitHub repo for this project"
    echo-white "  repository        Git repository URL to clone"
    echo-white "  project_name      Optional: Local project name (defaults to repo name)"
    echo-white ""
    echo-white "Examples:"
    echo-white "  ${ZELTRO_CMD:-$0} work-directly https://github.com/user/app"
    echo-white "  ${ZELTRO_CMD:-$0} fork https://github.com/user/app"
    echo-white "  ${ZELTRO_CMD:-$0} new-repo https://github.com/user/app my-app"
    echo-white ""
    echo-white "Options:"
    echo-white "  --json-output                Output results in JSON format"
    echo-white "  --no-colors                  Disable colored output"
    echo-white "  --debug                      Enable debug logging to /tmp/zeltro-cli-debug.log"
    echo-white "  --overwrite-docker-compose   Overwrite existing docker-compose.yaml without prompting"
    echo-white "  --database ENGINE            Database type: mysql, postgres, mongo, sqlite (default: mysql)"
    echo-white "  --db-name NAME               Database name (default: project name with dashes as underscores)"
    echo-white "  --overwrite-env              Regenerate the project's .env even if one already exists"
    echo-white "  --no-migration               Skip database migrations (they run by default)"
    echo-white "  --github-org ORG             For new-repo mode: create the repo in this organization"
    echo-white "  --public                     Make the new GitHub repository public (default: private)"
    echo-white "  --private                    Make the new GitHub repository private"
    echo-white "  --no-storage-symlink         Skip creating public/storage symlink (Laravel)"
    echo-white "  --framework FRAMEWORK        Force framework detection (laravel, kavera, wordpress, octobercms, drupal, php, django, flask, fastapi, python, express, nestjs, fastify, node, nextjs, nuxt, sveltekit, astro, hono, react, vue)"
    echo-white "  --no-startup                 Clone and register project but do not start the container"
    echo-white "  --image REF                  Override the project's Docker image (default: framework cbc base image)"
    echo-white "  --one-off                    Skip the interactive AI session at the end (for automation)"
    echo-white "  --fold                       Force the AI fold (adapt the repo for Zeltro). Default when an agent is set."
    echo-white "  --no-fold                    Skip the AI fold; use the built-in framework/compose heuristics instead"
    echo-white "  --no-preflight               Skip the compatibility check and set up the repo regardless"
    echo-white "  --fork                       Prefer forking GitHub repo via gh (non-interactive)"
    echo-white "  --branch NAME                Check out only the given branch (passed to git clone)"
    echo-white "  --single-branch              Clone only the history leading to the branch tip (git clone --single-branch)"
    echo-white "  --help                       Show this help message"
}

# Capture original arguments for debug logging
ORIGINAL_ARGS="$*"

# Parse command line arguments
while [[ $# -gt 0 ]]; do
    case $1 in
        --json-output)
            JSON_OUTPUT=1
            shift
            ;;
        --no-colors)
            NO_COLOR=1
            shift
            ;;
        --overwrite-docker-compose)
            OVERWRITE_DOCKER_COMPOSE=1
            shift
            ;;
        --database)
            if [ -n "$2" ] && [[ ! "$2" =~ ^-- ]]; then
                DATABASE_ENGINE="$2"
                shift 2
            else
                error "Error: --database requires a database type"
            fi
            ;;
        --no-storage-symlink)
            NO_STORAGE_SYMLINK=1
            shift
            ;;
        --one-off)
            SKIP_INTERACTIVE=1
            shift
            ;;
        --fold)
            FOLD=1
            shift
            ;;
        --no-preflight)
            SKIP_PREFLIGHT=1
            shift
            ;;
        --no-fold)
            FOLD=0
            shift
            ;;
        --no-github)
            CREATE_GITHUB="no"
            shift
            ;;
        --github)
            CREATE_GITHUB="yes"
            shift
            ;;
        --github-org)
            CREATE_GITHUB="org"
            if [ -n "$2" ] && [[ ! "$2" =~ ^-- ]]; then
                ORGANIZATION="$2"
                shift 2
            else
                error "Error: --github-org requires an organization name"
            fi
            ;;
        --public)
            GITHUB_VISIBILITY="public"
            shift
            ;;
        --private)
            GITHUB_VISIBILITY="private"
            shift
            ;;
        --db-name)
            if [ -n "$2" ] && [[ ! "$2" =~ ^-- ]]; then
                DB_NAME_OVERRIDE="$2"
                shift 2
            else
                error "Error: --db-name requires a database name"
            fi
            ;;
        --overwrite-env)
            OVERWRITE_ENV=1
            shift
            ;;
        --no-migration|--no-migrations)
            RUN_MIGRATIONS=0
            shift
            ;;
        --framework)
            if [ -n "$2" ] && [[ ! "$2" =~ ^-- ]]; then
                FORCED_FRAMEWORK="$2"
                shift 2
            else
                error "Error: --framework requires a framework name"
            fi
            ;;
        --image)
            if [ -n "$2" ] && [[ ! "$2" =~ ^-- ]]; then
                CUSTOM_IMAGE="$2"
                shift 2
            else
                error "Error: --image requires a Docker image reference (e.g. canebaycomputers/cbc:nginx-php8)"
            fi
            ;;
        --fork)
            REQUEST_FORK=1
            shift
            ;;
        --branch)
            if [ -n "$2" ] && [[ ! "$2" =~ ^-- ]]; then
                GIT_CLONE_ARGS+=("--branch" "$2")
                shift 2
            else
                error "Error: --branch requires a branch name"
            fi
            ;;
        --single-branch)
            GIT_CLONE_ARGS+=("--single-branch")
            shift
            ;;
        --no-startup)
            NO_STARTUP=1
            shift
            ;;
        --debug)
            DEBUG=1
            shift
            ;;
        --help)
            usage
            exit 0
            ;;
        -*)
            error "Unknown option: $1"
            ;;
        *)
            if [ -z "$CLONE_MODE" ]; then
                CLONE_MODE="$1"
            elif [ -z "$REPOSITORY" ]; then
                REPOSITORY="$1"
            elif [ -z "$PROJECT_NAME" ]; then
                PROJECT_NAME="$1"
            else
                error "Too many arguments"
            fi
            shift
            ;;
    esac
done

# Mode is a required first positional (git-remote style). It decides how the
# repository is handled — replaces the old interactive fork/repo prompt.
case "$CLONE_MODE" in
    work-directly)
        REQUEST_FORK=0; CREATE_GITHUB="no" ;;
    fork)
        REQUEST_FORK=1; CREATE_GITHUB="no" ;;
    new-repo)
        REQUEST_FORK=0
        if [ -n "$ORGANIZATION" ]; then CREATE_GITHUB="org"; else CREATE_GITHUB="yes"; fi ;;
    "")
        error "Error: clone mode is required. Usage: zeltro clone <work-directly|fork|new-repo> <url> [name]" ;;
    *)
        error "Error: invalid clone mode '$CLONE_MODE'. Use one of: work-directly, fork, new-repo." ;;
esac

# Helper to detect GitHub repository URLs
is_github_repo() {
    local repo_url="$1"
    if [[ "$repo_url" =~ github\.com[:/].+ ]]; then
        return 0
    fi
    return 1
}

# Initialize debug logging
debug "Script started: clone_project.sh with args: $ORIGINAL_ARGS"

# Check if repository argument is provided
if [ -z "$REPOSITORY" ]; then
    error "Error: Repository is required."
fi

# Normalize GitHub shorthand (owner/repo or owner/repo.git) into a full URL
if ! is_github_repo "$REPOSITORY"; then
    if [[ "$REPOSITORY" =~ ^[A-Za-z0-9._-]+/[A-Za-z0-9._-]+(\.git)?$ ]]; then
        REPOSITORY="https://github.com/$REPOSITORY"
    fi
fi

# Prefer SSH for GitHub when the user's key actually authenticates.
#
# An HTTPS remote needs a credential helper or a token for anything private and
# for every push; SSH just uses the key they already have. Since the cloned
# repo keeps whatever remote it was cloned with, an HTTPS clone quietly commits
# the user to re-authenticating on their first push — the URL Zeltro picks here
# is a long-lived decision, not a transport detail.
#
# Only GitHub URLs are touched, and only when the probe succeeds; otherwise this
# leaves the URL exactly as given.
if is_github_repo "$REPOSITORY" && [[ "$REPOSITORY" != git@* ]]; then
    if github_ssh_works; then
        _ssh_url="$(github_url_to_ssh "$REPOSITORY")"
        if [ "$_ssh_url" != "$REPOSITORY" ]; then
            echo-cyan "Using SSH for GitHub (your key authenticates): $_ssh_url"
            REPOSITORY="$_ssh_url"
        fi
    fi
fi

# Validate GitHub options in JSON mode
if [[ "$JSON_OUTPUT" == "1" ]]; then
    # GitHub organization validation
    if [ -z "$CREATE_GITHUB" ]; then
        CREATE_GITHUB="no"
    elif [ "$CREATE_GITHUB" = "org" ] && [ -z "$ORGANIZATION" ]; then
        json_error "organization is required when using --github-org"
    fi
    
    # GitHub CLI validation
    if [ "$CREATE_GITHUB" != "no" ]; then
        if ! command -v gh >/dev/null 2>&1; then
            json_error "GitHub CLI (gh) is not installed. Install it first or remove --github option"
        elif ! gh auth status >/dev/null 2>&1; then
            json_error "GitHub CLI (gh) is not authenticated. Run 'gh auth login' first or remove --github option"
        fi
    fi
else
    # Interactive mode - check GitHub CLI availability and warn if not available
    if [ "$CREATE_GITHUB" != "no" ]; then
        if ! command -v gh >/dev/null 2>&1; then
            echo-yellow "Warning: GitHub CLI (gh) is not installed."
            echo-yellow "GitHub repository creation has been disabled."
            echo-white "To enable GitHub integration, install gh CLI and run 'gh auth login'"
            CREATE_GITHUB="no"
        elif ! gh auth status >/dev/null 2>&1; then
            echo-yellow "Warning: GitHub CLI (gh) is not authenticated."
            echo-yellow "GitHub repository creation has been disabled."
            echo-white "To enable GitHub integration, run 'gh auth login'"
            CREATE_GITHUB="no"
        fi
    fi
fi


# Set project name
if [ -z "$PROJECT_NAME" ]; then

    PROJECT_NAME=$(basename -s .git "$REPOSITORY")

fi


# Display the provided arguments
echo-return
echo-white "Repository: $REPOSITORY"
echo-white "Project Name: $PROJECT_NAME"

# Convert to lowercase, replace spaces with dashes, and remove non-alphanumeric characters
PROJECT_NAME=$(echo "$PROJECT_NAME" | tr '[:upper:]' '[:lower:]' | tr ' ' '-' | tr -cd 'a-z0-9-_')

# Navigate to the configured projects directory (from pre_check)
cd "$PROJECTS_DIR_PATH"

if [ -d "$PROJECT_NAME" ]; then
    error "Error: Project name already exists."
fi

echo-return

# Decide whether to fork via GitHub CLI
FORK_CHOICE=""
if is_github_repo "$REPOSITORY"; then
    # Non-interactive flag: always prefer fork when possible
    if [[ "$REQUEST_FORK" -eq 1 ]]; then
        if command -v gh >/dev/null 2>&1 && gh auth status >/dev/null 2>&1; then
            FORK_USED=1
        else
            # gh not available or not authenticated; fall back to clone
            echo-yellow "GitHub CLI (gh) is not installed or not authenticated. Cloning original repository instead of forking."
            FORK_USED=0
        fi
    fi
fi

# Clone repository (or fork via GitHub CLI if requested and available)
if [[ "$FORK_USED" -eq 1 ]]; then
    echo-cyan "Forking repository on GitHub and cloning your fork..."
    
    if [[ "$JSON_OUTPUT" == "1" ]]; then
        if ! gh repo fork "$REPOSITORY" --clone > /dev/null 2>&1; then
            echo-yellow "GitHub fork failed; falling back to cloning original repository."
            FORK_USED=0
        fi
    else
        if ! gh repo fork "$REPOSITORY" --clone; then
            echo-yellow "GitHub fork failed; falling back to cloning original repository."
            FORK_USED=0
        fi
    fi
    
    # If fork succeeded, rename directory (if needed) and configure remotes
    if [[ "$FORK_USED" -eq 1 ]]; then
        # Determine default directory name created by gh (basename of repo URL)
        FORK_DIR_NAME=$(basename -s .git "$REPOSITORY")
        if [ -z "$FORK_DIR_NAME" ]; then
            FORK_DIR_NAME="$PROJECT_NAME"
        fi
        
        # If user provided a custom project name, rename directory accordingly
        if [ "$FORK_DIR_NAME" != "$PROJECT_NAME" ] && [ -d "$FORK_DIR_NAME" ] && [ ! -d "$PROJECT_NAME" ]; then
            mv "$FORK_DIR_NAME" "$PROJECT_NAME"
        fi
        
        # Configure remotes: origin -> fork, <repo-name> -> original source
        if [ -d "$PROJECT_NAME/.git" ]; then
            cd "$PROJECT_NAME"
            
            # Base remote name on original repo slug (e.g., some-project)
            ORIGINAL_REMOTE_NAME=$(basename -s .git "$REPOSITORY")
            ORIGINAL_REMOTE_NAME=$(echo "$ORIGINAL_REMOTE_NAME" | tr '[:upper:]' '[:lower:]' | tr ' ' '-' | tr -cd 'a-z0-9-_.')
            if [ -z "$ORIGINAL_REMOTE_NAME" ]; then
                ORIGINAL_REMOTE_NAME="upstream"
            fi
            
            # gh repo fork typically sets 'upstream' to the original source
            if git remote get-url upstream >/dev/null 2>&1; then
                # Only rename if the target name does not already exist
                if ! git remote get-url "$ORIGINAL_REMOTE_NAME" >/dev/null 2>&1; then
                    git remote rename upstream "$ORIGINAL_REMOTE_NAME" >/dev/null 2>&1 || true
                fi
            fi

            # gh clones using its own git_protocol (https by default), so the
            # fork would otherwise keep an HTTPS origin the user has to
            # authenticate against on every push despite having a working key.
            github_remotes_to_ssh
            
            cd "$PROJECTS_DIR_PATH"

            if [[ "$JSON_OUTPUT" != "1" ]]; then
                echo-yellow "Note: GitHub controls fork visibility; forks are typically public by default."
                echo-yellow "If you need this fork to be private, update its visibility in the GitHub repository settings."
            fi
        fi
    fi
fi

# Fallback: standard git clone when not forking or when fork fails
if [[ "$FORK_USED" -ne 1 ]]; then
    if [[ "$JSON_OUTPUT" == "1" ]]; then
        git clone "${GIT_CLONE_ARGS[@]}" "$REPOSITORY" "$PROJECT_NAME" > /dev/null 2>&1
    else
        git clone "${GIT_CLONE_ARGS[@]}" "$REPOSITORY" "$PROJECT_NAME"
    fi
fi

echo-return

# --- pre-flight ---------------------------------------------------------------
# Check compatibility against the real file tree before anything is registered or
# any AI call is spent. Caught here an incompatible repo costs nothing; caught
# after the fold it has already burned a model call and left a dead project.
if [ "$SKIP_PREFLIGHT" != "1" ]; then
    cd "$PROJECT_NAME"
    if ! zeltro_preflight_check; then
        cd "$PROJECTS_DIR_PATH"
        echo-return
        echo-white "The clone is left in place for inspection:"
        echo-white "  $PROJECTS_DIR_PATH/$PROJECT_NAME"
        echo-white "Nothing was registered with Zeltro — delete that directory to undo it."
        if [[ "$JSON_OUTPUT" == "1" ]]; then
            json_error "Repository is not compatible with Zeltro (see preflight output)"
        fi
        exit 1
    fi
    cd "$PROJECTS_DIR_PATH"
fi

cd ..

# Decide whether to fold. The fold is the good path — it reads the actual repo
# instead of pattern-matching service names — but it needs an agent. With none
# configured, fall back to the framework/compose heuristics so `zeltro clone`
# still works for someone with no AI credentials at all.
if [ -z "$FOLD" ]; then
    if [ -n "$AI_AGENT" ]; then FOLD=1; else FOLD=0; fi
fi
if [ "$FOLD" = "1" ] && [ -z "$AI_AGENT" ]; then
    echo-yellow "--fold requested but no AI agent is configured. Falling back to built-in heuristics."
    echo-white  "Configure one with: zeltro ai-set --agent claude"
    FOLD=0
fi
if [ "$FOLD" = "0" ] && [ -z "$AI_AGENT" ]; then
    echo-yellow "No AI agent configured — using built-in framework/compose heuristics."
    echo-white  "These guess from service names and do not rewrite connection strings inside DSNs."
    echo-white  "For arbitrary repos, 'zeltro ai-set --agent claude' then re-clone gives a much better result."
fi

# When folding, setup_project must NOT start the container: its generated compose
# is only a first draft, and a draft that fails to start would abort setup before
# the fold ever runs — which is precisely the case the fold exists to fix.
# Startup, dependencies and migrations are done here afterwards instead.
USER_NO_STARTUP="$NO_STARTUP"
if [ "$FOLD" = "1" ]; then
    NO_STARTUP=1
fi

# Build setup options to pass along (positional arguments expected by setup_project.sh)
# Use an array to preserve spaces and avoid quoting issues.
SETUP_ARGS=()

# setup_project.sh expects:
#   $1 = project_name
#   $2 = database_engine
#   $3 = display_name
#   $4 = description (optional)
#   $5 = emoji (optional)
SETUP_ARGS+=("$PROJECT_NAME")
if [[ -n "$DATABASE_ENGINE" ]]; then
    SETUP_ARGS+=("$DATABASE_ENGINE")
else
    SETUP_ARGS+=("mysql")  # default
fi

# Add flags
if [[ "$JSON_OUTPUT" == "1" ]]; then
    SETUP_ARGS+=("--json-output")
fi
if [[ "$NO_COLOR" == "1" ]]; then
    SETUP_ARGS+=("--no-colors")
fi
if [[ "$DEBUG" == "1" ]]; then
    SETUP_ARGS+=("--debug")
fi
# zeltro clone always registers a project with Zeltro, so overwrite is implicit.
# The flag is still forwarded if the user passed it explicitly.
SETUP_ARGS+=("--overwrite-docker-compose")
if [[ "$NO_STORAGE_SYMLINK" == "1" ]]; then
    SETUP_ARGS+=("--no-storage-symlink")
fi
if [[ "$NO_STARTUP" == "1" ]]; then
    SETUP_ARGS+=("--no-startup")
fi
if [[ -n "$FORCED_FRAMEWORK" ]]; then
    SETUP_ARGS+=("--framework" "$FORCED_FRAMEWORK")
fi
if [[ -n "$CUSTOM_IMAGE" ]]; then
    SETUP_ARGS+=("--image" "$CUSTOM_IMAGE")
fi
if [[ -n "$DB_NAME_OVERRIDE" ]]; then
    SETUP_ARGS+=("--db-name" "$DB_NAME_OVERRIDE")
fi
if [[ "$OVERWRITE_ENV" == "1" ]]; then
    SETUP_ARGS+=("--overwrite-env")
fi
if [[ "$RUN_MIGRATIONS" == "0" ]]; then
    SETUP_ARGS+=("--no-migration")
fi

# Setup project
if [[ "$JSON_OUTPUT" == "1" ]]; then
    SETUP_OUTPUT=$(source "$DEV_DIR/scripts/setup_project.sh" "${SETUP_ARGS[@]}" 2>&1)
    SETUP_EXIT_CODE=$?
    
    if [ $SETUP_EXIT_CODE -ne 0 ]; then
        # Setup failed - output the error and exit
        echo "$SETUP_OUTPUT"
        exit $SETUP_EXIT_CODE
    fi
else
    source "$DEV_DIR/scripts/setup_project.sh" "${SETUP_ARGS[@]}"
fi

# --- AI fold -----------------------------------------------------------------
# setup_project has allocated the IP, written /etc/hosts, preserved the upstream
# compose as docker-compose.upstream.yaml and produced a first-draft compose.
# Now hand the repo to the agent to make it actually correct, then start it.
if [ "$FOLD" = "1" ]; then
    cd "$PROJECTS_DIR_PATH/$PROJECT_NAME"

    # Read the allocation back from the project's compose rather than relying on
    # setup_project's variables: in JSON mode it runs in a subshell, so its
    # locals never reach this scope.
    FOLD_IP="$(zeltro_project_ip "$PROJECT_NAME")"
    FOLD_PORT="$(zeltro_project_port "$PROJECT_NAME")"

    if [ -z "$FOLD_IP" ]; then
        echo-yellow "Could not determine the allocated IP for $PROJECT_NAME — skipping fold."
    else
        if zeltro_fold_project "$PROJECT_NAME" "$FOLD_IP" "$FOLD_PORT"; then
            FOLD_OK=1
        else
            FOLD_OK=0
            echo-yellow "Fold did not complete cleanly. The project is registered and the"
            echo-yellow "original compose is at docker-compose.upstream.yaml — fix and run:"
            echo-white  "  zeltro up $PROJECT_NAME"
        fi

        # Start, install dependencies and migrate — the steps setup_project
        # deferred. Only when the caller did not ask for --no-startup.
        if [ "$FOLD_OK" = "1" ] && [ "$USER_NO_STARTUP" != "1" ]; then
            echo-return
            echo-cyan "Starting $PROJECT_NAME ..."
            cd "$PROJECTS_DIR_PATH"
            if source "$DEV_DIR/scripts/startup.sh" "$PROJECT_NAME"; then
                cd "$PROJECTS_DIR_PATH/$PROJECT_NAME"

                # File-presence driven, so repos that match no framework still
                # get their dependencies.
                install_project_dependencies "$PROJECT_NAME"

                if [ "$RUN_MIGRATIONS" = "1" ] && command -v framework_run_migrations >/dev/null 2>&1; then
                    MIGRATE_SAFE=1 framework_run_migrations || \
                        echo-yellow "Migrations failed — run them manually once the app config is settled."
                fi

                zeltro_report_container_capabilities "$PROJECT_NAME"
            else
                echo-yellow "Container failed to start. Inspect docker-compose.yaml, then: zeltro up $PROJECT_NAME"
            fi
        fi
    fi
    cd "$PROJECTS_DIR_PATH"
fi

# GitHub repository creation — the clone MODE already set CREATE_GITHUB
# (work-directly/fork → no; new-repo → yes/org). No prompt.
# Skip this when we already created a fork via gh.
if [[ "$FORK_USED" -ne 1 ]]; then
    [ -z "$CREATE_GITHUB" ] && CREATE_GITHUB="no"
    if [ "$CREATE_GITHUB" != "no" ]; then
        cd "$PROJECTS_DIR_PATH/$PROJECT_NAME"
        create_github_repo "$PROJECT_NAME" "$CREATE_GITHUB" "$ORGANIZATION" "$REPOSITORY" "${GITHUB_VISIBILITY:-private}"
    fi
fi

# Setup handles startup internally, so we just output the setup results
if [[ "$JSON_OUTPUT" == "1" ]]; then
    echo "{\"action\": \"clone_project\", \"project_name\": \"$PROJECT_NAME\", \"repository\": \"$REPOSITORY\", \"setup_result\": $SETUP_OUTPUT, \"status\": \"success\"}"
fi

# Drop into an interactive AI session inside the cloned project (skipped when
# --one-off, JSON mode, non-TTY, or no AI agent configured).
ai_handoff "$PROJECT_NAME"

cd "$ORIG_DIR"
