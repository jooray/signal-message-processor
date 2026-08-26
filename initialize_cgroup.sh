#!/bin/bash
# Ensure the script is run as root.
if [[ $EUID -ne 0 ]]; then
    echo "Please run this script as root."
    exit 1
fi

# Cgroup name and path
CGROUP_NAME="signal_cli_cgroup"
CGROUP_PATH="/sys/fs/cgroup/$CGROUP_NAME"

# Account that will run run.sh, and so needs to write cgroup.procs. This script
# runs as root, so $USER is root here -- prefer the invoking user.
CGROUP_USER="${CGROUP_USER:-${SUDO_USER:-$USER}}"

# CPU and memory limits
CPU_QUOTA=25000         # 25% of one CPU core in microseconds
CPU_PERIOD=100000       # CPU period in microseconds
MEMORY_LIMIT=786432000  # 750 MB in bytes (750 * 1024 * 1024)

echo "Initializing cgroup '$CGROUP_NAME' using cgroups v2..."

# Create the cgroup directory if it doesn't exist
if [ ! -d "$CGROUP_PATH" ]; then
    echo "Creating cgroup directory..."
    mkdir "$CGROUP_PATH"
else
    echo "Cgroup already exists."
fi

# The parent cgroup is typically /sys/fs/cgroup.
# Enable CPU and memory controllers if not already enabled.
PARENT="/sys/fs/cgroup"
if ! grep -q "+cpu" "$PARENT/cgroup.subtree_control"; then
    echo "Enabling CPU controller for subtree..."
    echo "+cpu" > "$PARENT/cgroup.subtree_control"
fi

if ! grep -q "+memory" "$PARENT/cgroup.subtree_control"; then
    echo "Enabling Memory controller for subtree..."
    echo "+memory" > "$PARENT/cgroup.subtree_control"
fi

# Set CPU limits using cpu.max (format: "quota period")
echo "Setting CPU limits: quota=${CPU_QUOTA}us, period=${CPU_PERIOD}us..."
if ! echo "${CPU_QUOTA} ${CPU_PERIOD}" > "$CGROUP_PATH/cpu.max"; then
    echo "Error: Unable to write to $CGROUP_PATH/cpu.max. Check if the CPU controller is enabled and if SELinux or systemd restrictions are in place."
    exit 1
fi

# Set memory limit using memory.max
echo "Setting memory limit to ${MEMORY_LIMIT} bytes..."
if ! echo "${MEMORY_LIMIT}" > "$CGROUP_PATH/memory.max"; then
    echo "Error: Unable to write to $CGROUP_PATH/memory.max. Check if the Memory controller is enabled and if SELinux or systemd restrictions are in place."
    exit 1
fi

chown "$CGROUP_USER" "$CGROUP_PATH/cgroup.procs"

echo "Cgroup '$CGROUP_NAME' has been initialized with CPU and memory limits."

