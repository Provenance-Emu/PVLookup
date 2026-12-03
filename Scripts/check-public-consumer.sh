#!/usr/bin/env bash
set -euo pipefail
package_dir=$(cd "$(dirname "$0")/.." && pwd)
fixture_dir=$(mktemp -d)
trap 'rm -rf "$fixture_dir"' EXIT
cd "$fixture_dir"

# The tag manifest must use release URLs so this test exercises the distributed frameworks.
unset PV_BUILD_FROM_SOURCE PV_XCFRAMEWORK_BUILD PV_XCFRAMEWORK_PREBUILT
swift package --package-path "$package_dir" dump-package > manifest.json
jq -e '[.targets[] | select(.name == "ShiraGame" or .name == "OpenVGDB")] |
       length == 2 and all(.type == "binary" and (.url | startswith("https://github.com/Provenance-Emu/PVLookup/releases/download/")))' manifest.json > /dev/null

sqlite3 openvgdb.sqlite < "$package_dir/Sources/OpenVGDB/Resources/openvgdb_schema.sql"
sqlite3 openvgdb.sqlite <<'SQL'
INSERT INTO ROMs (romID,systemID,romHashMD5,romFileName) VALUES (1,1,'0123456789ABCDEF0123456789ABCDEF','fixture.rom');
INSERT INTO RELEASES (releaseID,romID,releaseTitleName) VALUES (1,1,'Open Fixture');
SQL
sqlite3 shiragame.sqlite3 < "$package_dir/Sources/ShiraGame/Resources/shiragame_schema.sql"
sqlite3 shiragame.sqlite3 <<'SQL'
INSERT INTO game (game_id,platform_id,entry_name,region,is_unlicensed,is_demo,is_system,source)
VALUES (1,'NES','Shira Fixture','US',0,0,0,'fixture');
INSERT INTO rom (file_name,md5,size,game_id) VALUES ('fixture.rom','0123456789abcdef0123456789abcdef',1,1);
SQL

consumer="$package_dir/Tools/ReleaseConsumer"
swift build --package-path "$consumer" --scratch-path "$fixture_dir/build"
products=$(swift build --package-path "$consumer" --scratch-path "$fixture_dir/build" --show-bin-path)
"$products/ReleaseConsumer" 2>&1 | tee loader.log
if grep -F 'is implemented in both' loader.log; then
    echo 'The release loaded duplicate Objective-C classes.' >&2
    exit 1
fi
