DEPLOY=deploy/venus
REMOTE=victron_www@updates-origin.victronenergy.com
D=/var/www/victron_www/feeds/venus/
FEED="$REMOTE:$OPKG"

if [ $# -eq 0 ]; then
	echo "Usage: $0 release|candidate|testing"
	exit 1
fi

call() {
	# call ssh to run on a remotely
	ssh $REMOTE "$@"

	# run it locally instead for testing
	# eval "$@"
}

function release ()
{
	from="$D$1"
	to="$D$2"
	# a feed.json describes the feed, and is not part of a build
	exclude="--exclude=feed.json"
	# Set this to only release large images. Note: it will rsync all packages.
	# exclude="--include=images/* --include='images/*/venus-swu-*large-*' --include='images/*/venus-image-*large-*' --exclude=images/*/*"
	args="-v"

	echo $from $to
	call "if [ ! -d $to ]; then mkdir $to; fi"

	if [ "$2" = "release" ]; then
		exclude="$exclude --exclude=images/ccgx/venus-swu-ccgx.swu"
	fi

	# upload the files
	call "rsync $args $exclude -rpt --no-links $from/ $to"

	# thereafter update the symlinks and in the end delete the old files
	call "rsync $args $exclude -rptl $from/ $to"

	# keep all released images
	if [ "$2" = "release" ]; then
		exclude="$exclude --exclude=images/"
	fi

	call "rsync $args $exclude -rpt --delete $from/ $to"
}

# Keep the beta that is in candidate as the beta feed beta-previous, so
# people can go back. Hard links: files that didn't change take no space.
# The folder is never removed: to a GX, a beta feed that disappears has
# closed.
function keep_previous_beta ()
{
	from="${D}candidate"
	to="${D}beta-previous"

	call "mkdir -p $to && rsync -rptl --delete --exclude=feed.json --link-dest=$from/ $from/ $to/"
	echo '{"name": "Previous beta", "description": "The beta before the current one. Moves on with each new beta."}' |
		call "cat > $to/feed.json"
}

case $1 in
	release )
		echo "Candidate -> Release"
		release candidate release
		;;
	backup )
		echo "Candidate -> Backup"
		release candidate backup
		;;
	candidate )
		echo "Testing -> Candidate"
		keep_previous_beta
		release testing candidate
		;;
	testing )
		echo "Develop -> Testing"
		release develop testing
		;;
	skip-candidate )
		echo "Testing -> Release (skips candidate!)"
		read -n1 -r -p "Press any key to continue... Or CTRL-C to abort"
		release testing release
		;;
	skip-testing )
		echo "Develop -> Candidate (skips testing!)"
		read -n1 -r -p "Press any key to continue... Or CTRL-C to abort"
		keep_previous_beta
		release develop candidate
		;;
	*)
		echo "Not a valid parameter"
		;;
esac
