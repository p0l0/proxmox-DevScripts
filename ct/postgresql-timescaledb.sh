#!/usr/bin/env bash
#_CS_DEFAULT_URL="https://raw.githubusercontent.com/community-scripts/DevScripts/main"
_CS_DEFAULT_URL="https://raw.githubusercontent.com/p0l0/proxmox-DevScripts/refs/heads/postgresql-timescaledb"
_cs_boot="${COMMUNITY_SCRIPTS_CORE_DIR:-$(dirname "${BASH_SOURCE[0]}")/../../core}/core/build.func"
source "$_cs_boot" 2>/dev/null || source <(curl -fsSL "${COMMUNITY_SCRIPTS_CORE_URL:-https://raw.githubusercontent.com/community-scripts/core/main}/core/build.func")

# Copyright (c) 2021-2026 community-scripts ORG
# Author: Marco Neumann (p0l0)
# License: MIT | https://github.com/community-scripts/DevScripts/raw/main/LICENSE
# Source: https://www.tigerdata.com/timescaledb

APP="PostgreSQL-TimescaleDB"
var_tags="${var_tags:-database;timeseries}"
var_cpu="${var_cpu:-2}"
var_ram="${var_ram:-2048}"
var_disk="${var_disk:-8}"
var_os="${var_os:-debian}"
var_version="${var_version:-13}"
#var_arm64="${var_arm64:-no}" # unset = ask the user; set yes/no only when verified
var_unprivileged="${var_unprivileged:-1}"
export var_postgresql_version="${var_postgresql_version:-}"
export var_postgresql_adminer="${var_postgresql_adminer:-}"

header_info "$APP"
variables
color
catch_errors

function update_script() {
  header_info
  check_container_storage
  check_container_resources

  if ! command -v timescaledb-tune >/dev/null 2>&1; then
    msg_error "No ${APP} Installation Found!"
    exit
  fi

  msg_info "Updating PostgreSQL and TimescaleDB"
  apt_update_safe
  $STD apt -y upgrade
  msg_ok "Updated PostgreSQL and TimescaleDB"

  msg_info "Restarting PostgreSQL"
  systemctl restart postgresql
  msg_ok "Restarted PostgreSQL"

  msg_info "Updating TimescaleDB Extensions"
  mapfile -t databases < <(sudo -u postgres psql -XtAc "SELECT datname FROM pg_database WHERE datallowconn")
  for db in "${databases[@]}"; do
    for ext in $(sudo -u postgres psql -XtA -d "$db" -c "SELECT extname FROM pg_extension WHERE extname IN ('timescaledb','timescaledb_toolkit') ORDER BY extname"); do
      $STD sudo -u postgres psql -X -d "$db" -c "ALTER EXTENSION ${ext} UPDATE;"
    done
  done
  msg_ok "Updated TimescaleDB Extensions"
  msg_ok "Updated successfully!"
  exit
}

start
build_container
description

msg_ok "Completed Successfully!\n"
echo -e "${CREATING}${GN}${APP} setup has been successfully initialized!${CL}"
echo -e "${INFO}${YW}Access it using the following IP:${CL}"
echo -e "${GATEWAY}${BGN}${IP}:5432${CL}"
