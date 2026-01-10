#!/bin/bash
# =============================================================================
# OVH GPU Instance Manager
# =============================================================================
# Manage OVH GPU instances for YuE music generation
#
# Usage:
#   ./ovh-instance.sh create              # Create new GPU instance
#   ./ovh-instance.sh delete [instance_id] # Delete instance
#   ./ovh-instance.sh list                # List all instances
#   ./ovh-instance.sh status              # Show current instance status
#   ./ovh-instance.sh ssh                 # Connect to current instance
# =============================================================================

set -e

# Configuration
CONFIG_DIR="$HOME/.ovh"
CONFIG_FILE="$CONFIG_DIR/ovh.conf"
PROJECT_FILE="$CONFIG_DIR/project.conf"
INSTANCE_FILE="$CONFIG_DIR/current_instance.json"

# Default settings
DEFAULT_REGION="GRA9"
DEFAULT_FLAVOR="a10-45"
DEFAULT_IMAGE="Ubuntu 24.04"
DEFAULT_NAME="yue-gpu"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

log_info() { echo -e "${BLUE}[INFO]${NC} $1"; }
log_success() { echo -e "${GREEN}[OK]${NC} $1"; }
log_warning() { echo -e "${YELLOW}[WARN]${NC} $1"; }
log_error() { echo -e "${RED}[ERROR]${NC} $1"; }

# Check if OVH is configured
check_config() {
    if [ ! -f "$CONFIG_FILE" ]; then
        log_error "OVH not configured. Run setup first."
        echo ""
        echo "To configure OVH API:"
        echo "1. Go to https://api.ovh.com/createToken/"
        echo "2. Create credentials with rights:"
        echo "   GET    /cloud/project/*"
        echo "   POST   /cloud/project/*"
        echo "   DELETE /cloud/project/*"
        echo "3. Run: ./ovh-instance.sh setup"
        exit 1
    fi
}

# Setup OVH credentials
cmd_setup() {
    echo "=== OVH API Setup ==="
    echo ""
    echo "Create credentials at: https://api.ovh.com/createToken/"
    echo ""

    read -p "Endpoint [ovh-eu]: " endpoint
    endpoint=${endpoint:-ovh-eu}

    read -p "Application Key: " app_key
    read -p "Application Secret: " app_secret
    read -p "Consumer Key: " consumer_key

    if [ -z "$app_key" ] || [ -z "$app_secret" ] || [ -z "$consumer_key" ]; then
        log_error "All credentials are required"
        exit 1
    fi

    mkdir -p "$CONFIG_DIR"

    cat > "$CONFIG_FILE" << EOF
[default]
endpoint=$endpoint

[$endpoint]
application_key=$app_key
application_secret=$app_secret
consumer_key=$consumer_key
EOF

    chmod 600 "$CONFIG_FILE"
    log_success "Credentials saved to $CONFIG_FILE"

    read -p "Project ID (from OVH Manager URL): " project_id
    if [ -n "$project_id" ]; then
        echo "$project_id" > "$PROJECT_FILE"
        log_success "Project ID saved"
    fi
}

# Create instance
cmd_create() {
    check_config

    log_info "Creating GPU instance..."

    # Check if ovh-admin exists
    OVH_ADMIN="$HOME/projects/ovh-admin/ovh"
    if [ ! -f "$OVH_ADMIN" ]; then
        log_error "OVH admin tool not found at $OVH_ADMIN"
        log_info "Use OVH Manager to create instance manually"
        exit 1
    fi

    $OVH_ADMIN create
}

# Delete instance
cmd_delete() {
    check_config

    instance_id="$1"

    if [ -z "$instance_id" ] && [ -f "$INSTANCE_FILE" ]; then
        instance_id=$(jq -r '.id' "$INSTANCE_FILE" 2>/dev/null)
        instance_ip=$(jq -r '.ip' "$INSTANCE_FILE" 2>/dev/null)
        log_info "Using saved instance: $instance_id ($instance_ip)"
    fi

    if [ -z "$instance_id" ]; then
        log_error "No instance ID provided and no saved instance found"
        exit 1
    fi

    read -p "Delete instance $instance_id? [y/N]: " confirm
    if [ "$confirm" != "y" ] && [ "$confirm" != "Y" ]; then
        log_info "Cancelled"
        exit 0
    fi

    OVH_ADMIN="$HOME/projects/ovh-admin/ovh"
    if [ -f "$OVH_ADMIN" ]; then
        echo "y" | $OVH_ADMIN delete "$instance_id"
    else
        log_error "OVH admin tool not found"
        log_info "Delete manually via OVH Manager"
        exit 1
    fi
}

# List instances
cmd_list() {
    check_config

    OVH_ADMIN="$HOME/projects/ovh-admin/ovh"
    if [ -f "$OVH_ADMIN" ]; then
        $OVH_ADMIN list-instances
    else
        log_error "OVH admin tool not found"
        exit 1
    fi
}

# Show status
cmd_status() {
    if [ -f "$INSTANCE_FILE" ]; then
        echo "=== Current Instance ==="
        cat "$INSTANCE_FILE" | jq .
        echo ""

        ip=$(jq -r '.ip' "$INSTANCE_FILE")
        echo "SSH: ssh ubuntu@$ip"
    else
        log_info "No saved instance"
    fi
}

# SSH to instance
cmd_ssh() {
    if [ ! -f "$INSTANCE_FILE" ]; then
        log_error "No saved instance. Create one first."
        exit 1
    fi

    ip=$(jq -r '.ip' "$INSTANCE_FILE")
    log_info "Connecting to ubuntu@$ip..."
    ssh ubuntu@$ip
}

# Show help
cmd_help() {
    echo "OVH GPU Instance Manager"
    echo ""
    echo "Usage: $0 <command> [options]"
    echo ""
    echo "Commands:"
    echo "  setup              Configure OVH API credentials"
    echo "  create             Create new GPU instance"
    echo "  delete [id]        Delete instance (uses saved if no ID)"
    echo "  list               List all instances"
    echo "  status             Show current saved instance"
    echo "  ssh                SSH to current instance"
    echo "  help               Show this help"
    echo ""
    echo "Examples:"
    echo "  $0 create"
    echo "  $0 ssh"
    echo "  $0 delete"
}

# Main
case "${1:-help}" in
    setup)
        cmd_setup
        ;;
    create)
        cmd_create
        ;;
    delete)
        cmd_delete "$2"
        ;;
    list)
        cmd_list
        ;;
    status)
        cmd_status
        ;;
    ssh)
        cmd_ssh
        ;;
    help|--help|-h)
        cmd_help
        ;;
    *)
        log_error "Unknown command: $1"
        cmd_help
        exit 1
        ;;
esac
