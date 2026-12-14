#!/usr/bin/env bash
#_CS_DEFAULT_URL="https://raw.githubusercontent.com/community-scripts/DevScripts/main"
_CS_DEFAULT_URL="https://raw.githubusercontent.com/p0l0/proxmox-DevScripts/refs/heads/openvas"
_cs_boot="${COMMUNITY_SCRIPTS_CORE_DIR:-$(dirname "${BASH_SOURCE[0]}")/../../core}/core/build.func"
source "$_cs_boot" 2>/dev/null || source <(curl -fsSL "${COMMUNITY_SCRIPTS_CORE_URL:-https://raw.githubusercontent.com/community-scripts/core/main}/core/build.func")

# Copyright (c) 2021-2026 community-scripts ORG
# Author: Marco Neumann (p0l0)
# License: MIT | https://github.com/community-scripts/DevScripts/raw/main/LICENSE
# Source: https://greenbone.github.io/docs/latest/

APP="OpenVAS"
var_tags="${var_tags:-security;scanner;docker}"
var_cpu="${var_cpu:-4}"
var_ram="${var_ram:-8192}"
var_disk="${var_disk:-60}"
var_os="${var_os:-debian}"
var_version="${var_version:-13}"
#var_arm64="${var_arm64:-no}" # unset = ask the user; set yes/no only when verified
var_unprivileged="${var_unprivileged:-1}"
var_nesting="${var_nesting:-1}"

header_info "$APP"
variables
color
catch_errors

function update_script() {
  header_info
  check_container_storage
  check_container_resources

  if [[ ! -f /opt/openvas/compose.yaml ]]; then
    msg_error "No ${APP} Installation Found!"
    exit
  fi

  msg_info "Updating Docker Engine"
  $STD apt update
  $STD apt -y upgrade
  msg_ok "Updated Docker Engine"

  msg_info "Updating OpenVAS Compose File"
  curl_with_retry "https://greenbone.github.io/docs/latest/_static/compose.yaml" "/opt/openvas/compose.yaml"
  msg_ok "Updated OpenVAS Compose File"

  msg_info "Pulling OpenVAS Images"
  cd /opt/openvas
  $STD docker compose pull
  msg_ok "Pulled OpenVAS Images"

  msg_info "Restarting OpenVAS"
  $STD docker compose up -d --remove-orphans
  $STD docker image prune -f
  msg_ok "Restarted OpenVAS"
  msg_ok "Updated successfully!"
  exit
}

start
build_container
description

msg_ok "Completed Successfully!\n"
echo -e "${CREATING}${GN}${APP} setup has been successfully initialized!${CL}"
echo -e "${INFO}${YW}Access it using the following URL (admin password in /opt/openvas/.env):${CL}"
echo -e "${GATEWAY}${BGN}https://${IP}${CL}"
