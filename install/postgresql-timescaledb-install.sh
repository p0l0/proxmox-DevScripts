#!/usr/bin/env bash

# Copyright (c) 2021-2026 community-scripts ORG
# Author: Marco Neumann (p0l0)
# License: MIT | https://github.com/community-scripts/DevScripts/raw/main/LICENSE
# Source: https://www.tigerdata.com/timescaledb

source /dev/stdin <<<"$FUNCTIONS_FILE_PATH"
color
verb_ip6
catch_errors
setting_up_container
network_check
update_os

if [[ -z "${var_postgresql_version:-}" ]]; then
  read -r -p "${TAB3}Enter PostgreSQL version (15/16/17/18) [17]: " var_postgresql_version || true
fi
var_postgresql_version="${var_postgresql_version:-17}"
if [[ ! "$var_postgresql_version" =~ ^(15|16|17|18)$ ]]; then
  msg_error "Invalid PostgreSQL version: ${var_postgresql_version} (expected 15, 16, 17 or 18)"
  exit 64
fi

PG_VERSION="$var_postgresql_version" setup_postgresql

msg_info "Configuring PostgreSQL"
cat <<EOF >/etc/postgresql/"$var_postgresql_version"/main/pg_hba.conf
# PostgreSQL Client Authentication Configuration File
local   all             postgres                                peer
# TYPE  DATABASE        USER            ADDRESS                 METHOD
# "local" is for Unix domain socket connections only
local   all             all                                     md5
# IPv4 local connections:
host    all             all             127.0.0.1/32            scram-sha-256
host    all             all             0.0.0.0/24              md5
# IPv6 local connections:
host    all             all             ::1/128                 scram-sha-256
host    all             all             0.0.0.0/0               md5
# Allow replication connections from localhost, by a user with the
# replication privilege.
local   replication     all                                     peer
host    replication     all             127.0.0.1/32            scram-sha-256
host    replication     all             ::1/128                 scram-sha-256
EOF

cat <<EOF >/etc/postgresql/"$var_postgresql_version"/main/postgresql.conf
# -----------------------------
# PostgreSQL configuration file
# -----------------------------

#------------------------------------------------------------------------------
# FILE LOCATIONS
#------------------------------------------------------------------------------

data_directory = '/var/lib/postgresql/${var_postgresql_version}/main'       
hba_file = '/etc/postgresql/${var_postgresql_version}/main/pg_hba.conf'     
ident_file = '/etc/postgresql/${var_postgresql_version}/main/pg_ident.conf'   
external_pid_file = '/var/run/postgresql/${var_postgresql_version}-main.pid'                   

#------------------------------------------------------------------------------
# CONNECTIONS AND AUTHENTICATION
#------------------------------------------------------------------------------

# - Connection Settings -

listen_addresses = '*'                 
port = 5432                             
max_connections = 100                  
unix_socket_directories = '/var/run/postgresql' 

# - SSL -

ssl = on
ssl_cert_file = '/etc/ssl/certs/ssl-cert-snakeoil.pem'
ssl_key_file = '/etc/ssl/private/ssl-cert-snakeoil.key'

#------------------------------------------------------------------------------
# RESOURCE USAGE (except WAL)
#------------------------------------------------------------------------------

shared_buffers = 128MB                
dynamic_shared_memory_type = posix      

#------------------------------------------------------------------------------
# WRITE-AHEAD LOG
#------------------------------------------------------------------------------

max_wal_size = 1GB
min_wal_size = 80MB

#------------------------------------------------------------------------------
# REPORTING AND LOGGING
#------------------------------------------------------------------------------

# - What to Log -

log_line_prefix = '%m [%p] %q%u@%d '           
log_timezone = 'Etc/UTC'

#------------------------------------------------------------------------------
# PROCESS TITLE
#------------------------------------------------------------------------------

cluster_name = '${var_postgresql_version}/main'                

#------------------------------------------------------------------------------
# CLIENT CONNECTION DEFAULTS
#------------------------------------------------------------------------------

# - Locale and Formatting -

datestyle = 'iso, mdy'
timezone = 'Etc/UTC'
lc_messages = 'C'                      
lc_monetary = 'C'                       
lc_numeric = 'C'                        
lc_time = 'C'                           
default_text_search_config = 'pg_catalog.english'

#------------------------------------------------------------------------------
# CONFIG FILE INCLUDES
#------------------------------------------------------------------------------

include_dir = 'conf.d'
EOF
msg_ok "Configured PostgreSQL"

msg_info "Installing TimescaleDB"
setup_deb822_repo \
  "timescaledb" \
  "https://packagecloud.io/timescale/timescaledb/gpgkey" \
  "https://packagecloud.io/timescale/timescaledb/debian" \
  "$(get_os_info codename)"
$STD apt install -y \
  timescaledb-2-postgresql-"$var_postgresql_version" \
  timescaledb-toolkit-postgresql-"$var_postgresql_version" \
  timescaledb-tools
$STD timescaledb-tune \
  --yes \
  --quiet \
  --pg-version "$var_postgresql_version" \
  --pg-config /usr/lib/postgresql/"$var_postgresql_version"/bin/pg_config \
  --conf-path /etc/postgresql/"$var_postgresql_version"/main/postgresql.conf
systemctl restart postgresql
msg_ok "Installed TimescaleDB"

if [[ -z "${var_postgresql_adminer:-}" ]]; then
  read -r -p "${TAB3}Would you like to add Adminer? <y/N> " var_postgresql_adminer || true
fi
if [[ "${var_postgresql_adminer,,}" =~ ^(y|yes)$ ]]; then
  setup_adminer
fi

motd_ssh
customize
cleanup_lxc
