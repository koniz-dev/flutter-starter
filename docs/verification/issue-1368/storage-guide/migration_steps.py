"""Applies "Creating a Migration" Steps 1-3 of
docs/guides/features/storage-migration-guide.md to a project copy (argv[1]),
from the guide in argv[2].

Step 1's class goes in verbatim. It calls readLegacy, which the guide defines
under "Reading Legacy Values" and points to from the snippet's comment, so
those helpers are appended to the same file. Step 2 adds the registry entry
the guide shows (and its import); Step 3 bumps StorageVersion.current.
"""
import os
import re
import sys

lab, guide = sys.argv[1], sys.argv[2]
g = open(guide).read()
blocks = re.findall(r'```dart\n(.*?)```', g, re.S)
step1 = next(b for b in blocks if 'class MigrationV2ToV3 extends StorageMigration' in b)
helpers = next(b for b in blocks if 'Future<String?> readLegacy(IStorageService' in b)
helpers_body = '\n'.join(l for l in helpers.splitlines() if not l.startswith('import '))
path = os.path.join(lab, 'lib/core/storage/migration/migrations/migration_v2_to_v3.dart')
open(path, 'w').write(step1 + helpers_body + '\n')

reg = os.path.join(lab, 'lib/core/storage/migration/migration_registry.dart')
r = open(reg).read()
assert '    // MigrationV2ToV3(),\n' in r
r = r.replace('    // MigrationV2ToV3(),\n', '    MigrationV2ToV3(), // Add your new migration\n')
r = r.replace(
    "import 'package:flutter_starter/core/storage/migration/migrations/migration_v1_to_v2.dart';\n",
    "import 'package:flutter_starter/core/storage/migration/migrations/migration_v1_to_v2.dart';\n"
    "import 'package:flutter_starter/core/storage/migration/migrations/migration_v2_to_v3.dart';\n")
open(reg, 'w').write(r)

ver = os.path.join(lab, 'lib/core/storage/storage_version.dart')
v = open(ver).read()
assert 'static const int current = 2;' in v
open(ver, 'w').write(v.replace('static const int current = 2;', 'static const int current = 3;'))
print('applied Steps 1-3 to', lab)
