#!/usr/bin/env bash
# author: deadc0de6 (https://github.com/deadc0de6)
# Copyright (c) 2026, deadc0de6
#
# test chmod_dirs on install and compare
# with a directory source
# with files and subdirectories
#

## start-cookie
set -eu -o errtrace -o pipefail
cur=$(cd "$(dirname "${0}")" && pwd)
ddpath="${cur}/../"
PPATH="{PYTHONPATH:-}"
export PYTHONPATH="${ddpath}:${PPATH}"
altbin="python3 -m dotdrop.dotdrop"
if hash coverage 2>/dev/null; then
  mkdir -p coverages/
  altbin="coverage run -p --data-file coverages/coverage --source=dotdrop -m dotdrop.dotdrop"
fi
bin="${DT_BIN:-${altbin}}"
# shellcheck source=tests-ng/helpers
source "${cur}"/helpers
echo -e "$(tput setaf 6)==> RUNNING $(basename "${BASH_SOURCE[0]}") <==$(tput sgr0)"
## end-cookie

################################################################
# this is the test
################################################################

# pin umask so created files/dirs match the expected modes
umask 022

# $1 path
# $2 rights
has_rights()
{
  echo "testing ${1} is ${2}"
  [ ! -e "${1}" ] && echo "${1} does not exist" && exit 1
  local mode
  mode=$(stat -L -c '%a' "${1}")
  [ "${mode}" != "${2}" ] && echo "bad mode for $(basename "${1}") (${mode} VS expected ${2})" && exit 1
  true
}

# the dotfile source
tmps=$(mktemp -d --suffix='-dotdrop-tests' || mktemp -d)
mkdir -p "${tmps}"/dotfiles
# the dotfile destination
tmpd=$(mktemp -d --suffix='-dotdrop-tests' || mktemp -d)
#echo "dotfile destination: ${tmpd}"

clear_on_exit "${tmps}"
clear_on_exit "${tmpd}"

# create the config file
cfg="${tmps}/config.yaml"
cat > "${cfg}" << _EOF
config:
  backup: true
  create: true
  dotpath: dotfiles
  force_chmod: true
dotfiles:
  d_dir:
    src: dir
    dst: ${tmpd}/dir
    chmod: 700
    chmod_dirs: 777
profiles:
  p1:
    dotfiles:
    - d_dir
_EOF
#cat ${cfg}

# create the dotfiles
mkdir -p "${tmps}"/dotfiles/dir/sub/sub2
echo 'file1' > "${tmps}"/dotfiles/dir/f1
chmod 700 "${tmps}"/dotfiles/dir/f1
echo 'file2' > "${tmps}"/dotfiles/dir/sub/f2
chmod 644 "${tmps}"/dotfiles/dir/sub/f2
echo 'file3' > "${tmps}"/dotfiles/dir/sub/sub2/f3
chmod 644 "${tmps}"/dotfiles/dir/sub/sub2/f3

# install
echo "first install round"
cd "${ddpath}" | ${bin} install -c "${cfg}" -f -p p1 -V

has_rights "${tmpd}/dir" "700"
has_rights "${tmpd}/dir/f1" "700"
has_rights "${tmpd}/dir/sub" "777"
has_rights "${tmpd}/dir/sub/f2" "644"
has_rights "${tmpd}/dir/sub/sub2" "777"
has_rights "${tmpd}/dir/sub/sub2/f3" "644"

echo "compare after first install..."
cd "${ddpath}" | ${bin} compare -c "${cfg}" -p p1

# tamper the subdirectory mode
chmod 755 "${tmpd}/dir/sub/sub2"

echo "compare after tampering the subdir mode..."
set +e
out=$(cd "${ddpath}" | ${bin} compare -c "${cfg}" -p p1 2>&1)
cnt=$(echo "${out}" | grep 'modes differ' | wc -l)
set -e
[ "${cnt}" != "1" ] && echo "${out}" && echo "compare modes failed (${cnt}, expecting 1)" && exit 1

echo "second install round"
cd "${ddpath}" | ${bin} install -c "${cfg}" -f -p p1 -V

has_rights "${tmpd}/dir" "700"
has_rights "${tmpd}/dir/f1" "700"
has_rights "${tmpd}/dir/sub" "777"
has_rights "${tmpd}/dir/sub/f2" "644"
has_rights "${tmpd}/dir/sub/sub2" "777"
has_rights "${tmpd}/dir/sub/sub2/f3" "644"

echo "compare after second install..."
cd "${ddpath}" | ${bin} compare -c "${cfg}" -p p1

echo "OK"
exit 0
