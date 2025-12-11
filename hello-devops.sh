#!/usr/bin/env bash
# hello-devops.sh — демонстрация базовых техник bash-скриптинга для Практики 3
# Поддерживаемые команды (subcommands): greet, check-url, download, docker-list, git-sync, help
# Примеры:
#   ./hello-devops.sh greet "Мерзликин Фёдор"
#   ./hello-devops.sh check-url https://example.com
#   ./hello-devops.sh download https://jsonplaceholder.typicode.com/todos/1
#   ./hello-devops.sh docker-list
#   ./hello-devops.sh git-sync /path/to/local/repo

set -euo pipefail
IFS=$'\n\t'

VERSION="1.0"
LOG_DIR="./logs"
mkdir -p "$LOG_DIR"

timestamp() {
  date "+%Y-%m-%d %H:%M:%S"
}
short_date() {
  date "+%Y-%m-%d"
}

usage() {
  cat <<EOF
hello-devops.sh v$VERSION
Использование:
  $0 greet <имя>                      — Приветствие
  $0 check-url <URL>                  — Проверка HTTP-статуса (curl) и вывод OK/FAIL
  $0 download <URL> [out_folder]     — Скачать URL (проверка 200), сохранить с датой
  $0 docker-list                      — Список запущенных Docker-контейнеров с датой
  $0 git-sync <path_to_repo>         — Перейти в репо, выполнить git pull и вывести последний коммит
  $0 help                             — Показать эту справку
EOF
}

log() {
  # log "LEVEL" "message"
  local level="$1"; shift
  local msg="$*"
  echo "[$(timestamp)] [$level] $msg" | tee -a "$LOG_DIR/hello-devops-$(short_date).log"
}

greet() {
  local name="${1:-User}"
  log INFO "Greeting user: $name"
  echo "Привет, $name!"
  echo "Сегодня: $(date '+%d.%m.%Y %H:%M:%S')"
}

check_url() {
  local url="$1"
  log INFO "Checking URL: $url"
  if ! command -v curl >/dev/null 2>&1; then
    log ERROR "curl не установлен"
    echo "ERROR: curl not found"
    return 1
  fi
  local status
  status=$(curl -s -o /dev/null -w "%{http_code}" -L "$url" || echo "000")
  if [[ "$status" == "200" ]]; then
    log INFO "URL $url -> OK (200)"
    echo "$url - OK - $(timestamp)"
    return 0
  else
    log WARN "URL $url -> FAIL ($status)"
    echo "$url - FAIL ($status) - $(timestamp)"
    return 2
  fi
}

download_url() {
  local url="$1"
  local out_dir="${2:-downloads}"
  mkdir -p "$out_dir"
  if ! command -v curl >/dev/null 2>&1; then
    log ERROR "curl не установлен"
    echo "ERROR: curl not found"
    return 1
  fi
  local ts
  ts=$(date "+%Y-%m-%d-%H-%M-%S")
  local filename="${out_dir}/downloaded-file-${ts}.dat"
  log INFO "Downloading $url -> $filename"
  http_status=$(curl -s -w "%{http_code}" -L -o "$filename" "$url" || echo "000")
  if [[ "$http_status" == "200" ]]; then
    log INFO "Successful download: $filename"
    echo "Saved to $filename"
    return 0
  else
    log ERROR "Download failed with status $http_status"
    echo "Download failed (status $http_status). See logs."
    rm -f "$filename"
    echo "$(timestamp) ERROR: download $url status $http_status" >> "$LOG_DIR/errors-$(short_date).log"
    return 2
  fi
}

docker_list() {
  if ! command -v docker >/dev/null 2>&1; then
    log WARN "docker command not found"
    echo "Docker not installed or not in PATH."
    return 1
  fi
  log INFO "Listing Docker containers"
  echo "Docker containers snapshot at $(timestamp):"
  docker ps --format "table {{.Names}}\t{{.Image}}\t{{.Status}}" | awk -v d="$(short_date)" 'BEGIN{print "Date: "d} {print}'
  docker ps --format "{{.ID}} {{.Image}} {{.Names}} {{.RunningFor}}" > "$LOG_DIR/docker-containers-$(short_date).txt" || true
  log INFO "Saved Docker list to $LOG_DIR/docker-containers-$(short_date).txt"
}

git_sync() {
  local repo_path="$1"
  if [[ ! -d "$repo_path/.git" ]]; then
    log ERROR "Path is not a git repo: $repo_path"
    echo "Error: $repo_path is not a git repository."
    return 1
  fi
  pushd "$repo_path" >/dev/null
  log INFO "Performing git pull in $repo_path"
  git pull --rebase || git pull || true
  echo "Последний коммит в $repo_path:"
  git --no-pager log -1 --pretty=format:"%h %an %ad %s"
  git --no-pager log -1 --pretty=format:"%h %an %ad %s" >> "$LOG_DIR/git-sync-$(short_date).log"
  popd >/dev/null
}

# --- main dispatcher ---
if [[ $# -lt 1 ]]; then
  usage
  exit 1
fi

cmd="$1"; shift || true

case "$cmd" in
  greet)
    greet "$@"
    ;;
  check-url)
    if [[ $# -lt 1 ]]; then usage; exit 1; fi
    check_url "$1"
    ;;
  download)
    if [[ $# -lt 1 ]]; then usage; exit 1; fi
    download_url "$1" "${2:-}"
    ;;
  docker-list)
    docker_list
    ;;
  git-sync)
    if [[ $# -lt 1 ]]; then usage; exit 1; fi
    git_sync "$1"
    ;;
  help|-h|--help)
    usage
    ;;
  *)
    echo "Неизвестная команда: $cmd"
    usage
    exit 2
    ;;
esac

exit 0
