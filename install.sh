#!/bin/bash

set -eu

script_dir="$(cd -P -- "$(dirname -- "$(command -v -- "$0")")" && pwd -P)"

# Startup scripts run this with a bare PATH, and install-base can't export its
# PATH back to us, so load it here or already-installed tools look missing.
. "${script_dir}/dot_zshenv"

# install package-manager-provided things
bash "${script_dir}/install-base" || true

# if ! chezmoi="$(command -v chezmoi)"; then
#     bin_dir="${HOME}/.local/bin"
#     chezmoi="${bin_dir}/chezmoi"
#     echo "Installing chezmoi to '${chezmoi}'" >&2
#     if command -v curl >/dev/null; then
#         chezmoi_install_script="$(curl -fsSL https://chezmoi.io/get)"
#     elif command -v wget >/dev/null; then
#         chezmoi_install_script="$(wget -qO- https://chezmoi.io/get)"
#     else
#         echo "To install chezmoi, you must have curl or wget installed." >&2
#         exit 1
#     fi
#     sh -c "${chezmoi_install_script}" -- -b "${bin_dir}"
#     unset chezmoi_install_script bin_dir
# fi

if ! which rustc >/dev/null 2>&1; then
    echo "installing rust"
    curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y --no-modify-path
fi

if ! which mise >/dev/null 2>&1; then
    echo "installing mise"
    if which curl >/dev/null 2>&1; then
        curl https://mise.run | sh
    elif which wget >/dev/null 2>&1; then
        wget -O- https://mise.run | sh
    else
        echo "ERROR: mise not installed and unable to install"
    fi
    export PATH="$HOME/.local/bin:$PATH"
    eval "$(~/.local/bin/mise activate bash)"
    mise use -g chezmoi
fi

set -- init --apply --no-tty --no-pager --keep-going --source="${script_dir}"

echo "Running 'chezmoi $*'" >&2
mise exec -- chezmoi "$@" || true

if [ -e "$HOME/init.sh" ]; then
    "$HOME/init.sh"
fi
