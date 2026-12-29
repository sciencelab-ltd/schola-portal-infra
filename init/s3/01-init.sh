#!/bin/sh
# One bucket and one key per application. Safe to run again: it also applies a changed secret.
set -eu

create_app() { # <access key ID> <secret key> <bucket>
  # The admin tool takes a new secret as an argument only, so it is briefly visible in the host's process list.
  if versitygw admin list-users | awk '{ print $1 }' | grep -qx "$1"; then
    versitygw admin update-user --access "$1" --secret "$2" --role user
  else
    versitygw admin create-user --access "$1" --secret "$2" --role user
  fi
  if ! versitygw admin list-buckets | awk '{ print $1 }' | grep -qx "$3"; then
    versitygw admin create-bucket --bucket "$3" --owner "$1"
  fi
}

create_app schola-api "$S3_API_SECRET_KEY" class-files
create_app schola-cms "$S3_CMS_SECRET_KEY" cms-media
