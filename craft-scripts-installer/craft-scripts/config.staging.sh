#!/bin/bash

# v1.0.0
# config.staging.sh
# Configuration overrides for staging environment
#
# STAGE_LOCAL_ROOT_PATH
# ---------------------
# Local filesystem path to a mounted copy of the STAGING web root.
# This is used by scripts/pull_assets_prod_to_stage.sh to rsync directly
# from the Production server into the Staging environment by writing to
# your locally mounted staging directory.
#
# Examples:
#   STAGE_LOCAL_ROOT_PATH="/home/staging/staging.resonantcapital.com/"
#
# Notes:
# - Should end with a trailing slash (the prod_to_stage script also normalizes if missing).
# - Leave empty if you do not have the staging web root mounted locally; the prod_to_stage
#   script will otherwise write relative to the current directory, which is likely not desired.

STAGE_LOCAL_ROOT_PATH="/home/staging/staging.resonantcapital.com/"
