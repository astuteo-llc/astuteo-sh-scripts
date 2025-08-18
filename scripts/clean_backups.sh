#!/bin/bash

BACKUP_DIR="/home/gallery/gallery.astuteo.com/storage/backups"

cd "$BACKUP_DIR" || exit
ls -t | tail -n +6 | xargs -I {} rm -rf {}

#echo "Backup cleanup completed on $(date)" >> cleanup.log