#!/bin/bash

# Publish a branch build from build-feeds as an extra beta feed, see
# https://github.com/victronenergy/venus-private/wiki/howto-make-an-extra-beta-feed

BUILD_FEEDS=builder@build-feeds.victronenergy.com:/mnt/data/www/html/build-feeds/venus
REMOTE=victron_www@updates-origin.victronenergy.com
D=/var/www/victron_www/feeds/venus

usage() {
	echo "Usage: $0 [-H] <branch> <name> [<title> <description> [<link>]]"
	echo "       $0 [-H] -j <name> <title> <description> [<link>]"
	echo "Publishes the build of <branch> on build-feeds as feeds/venus/beta-<name>."
	echo "The title, description and link go into its feed.json, which the GX"
	echo "shows; only needed the first time, or to change them. With -j, only"
	echo "the feed.json is written. -H hides the feed: a GX lists it only after"
	echo "the user typed in its name. Give -H with every title: without a title"
	echo "it does nothing, and a title without it makes the feed visible again."
	exit 1
}

json_only=
hidden=false
while getopts jH opt; do
	case $opt in
	j) json_only=y ;;
	H) hidden=true ;;
	*) usage ;;
	esac
done
shift $((OPTIND - 1))

if [ -n "$json_only" ]; then
	branch=
	[ $# -eq 3 ] || [ $# -eq 4 ] || usage
	[ -n "$2" ] || usage
else
	branch=$1
	shift
	[ $# -eq 1 ] || [ $# -eq 3 ] || [ $# -eq 4 ] || usage
fi

name=$1
title=$2
description=$3
link=$4
to=$D/beta-$name
copy=deploy/extra-beta/$name

# check-updates.sh on a GX ignores feeds with other names
if [[ ! "$name" =~ ^[a-z0-9-]+$ ]]; then
	echo "The name can only contain a-z, 0-9 and -"
	exit 1
fi

if [ -z "$title" ] && ! ssh $REMOTE "[ -e $to/feed.json ]"; then
	echo "$to has no feed.json yet: give a title and description"
	exit 1
fi

set -e

if [ -n "$branch" ]; then
	mkdir -p "$copy"
	rsync -v -rlt --delete "$BUILD_FEEDS/$branch/" "$copy/"

	# As in do-release.sh: first the files, then the symlinks to them, and
	# in the end delete the old files. The feed.json is not part of the
	# build: keep it.
	ssh $REMOTE "mkdir -p $to"
	rsync -v -rpt --no-links "$copy/" "$REMOTE:$to/"
	rsync -v -rptl "$copy/" "$REMOTE:$to/"
	rsync -v -rptl --delete --exclude=feed.json "$copy/" "$REMOTE:$to/"
fi

if [ -n "$title" ]; then
	jq -n --arg name "$title" --arg description "$description" --arg link "$link" \
		--argjson hidden $hidden \
		'{$name, $description, $hidden} + if $link == "" then {} else {$link} end' |
		ssh $REMOTE "mkdir -p $to && cat > $to/feed.json"
fi
