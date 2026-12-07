# HeavyDB Thrift bindings

The JavaScript files in this directory are generated from the canonical Thrift
definitions in the [HeavyDB repository](https://github.com/heavyai/heavydb).
Do not edit them by hand.

The source commit and required Apache Thrift compiler version are pinned in
[`scripts/update-thrift.sh`](../scripts/update-thrift.sh). To update the
bindings:

1. Change `HEAVYDB_REF` to the intended immutable HeavyDB commit.
2. Install the pinned Thrift compiler version.
3. Run `npm run thrift:update`.
4. Review and commit the generated files and rebuilt distribution bundles.

Use `npm run thrift:check` to verify that committed bindings can be reproduced
from the pinned source definitions.
