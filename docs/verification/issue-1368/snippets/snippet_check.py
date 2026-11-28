"""Extracts the doc snippets issue 1368 changed and writes them into a copy
of the project (argv[1]) as Dart files under lib/snippet_check/, so that
`flutter analyze` compiles them with the project's lints (very_good_analysis,
strict casts). argv[2] is the docs root to read: the branch's, or main's for
the before-the-fix comparison.

Only declarations the snippets lean on but do not show (a ProductModel, the
apiClient variable, a consentManagerProvider) are added around them; the
snippet text itself is copied verbatim.
"""
import os
import re
import sys

lab, docs = sys.argv[1], sys.argv[2]
out = os.path.join(lab, 'lib', 'snippet_check')
os.makedirs(out, exist_ok=True)


def read(rel):
    return open(os.path.join(docs, rel)).read()


def dart_blocks(text):
    return re.findall(r'```dart\n(.*?)```', text, re.S)


def dedent(block):
    lines = block.splitlines()
    indent = min((len(l) - len(l.lstrip()) for l in lines if l.strip()), default=0)
    return '\n'.join(l[indent:] for l in lines) + '\n'


# common-tasks.md, "Adding a New API Endpoint", step 1.
common = read('guides/features/common-tasks.md')
endpoint = next(b for b in re.findall(r'```dart\n(.*?)```', common, re.S)
                if 'getProductById(String id) async' in b and 'apiClient.get' in b)
open(os.path.join(out, 'common_tasks_endpoint.dart'), 'w').write(
    "// ignore_for_file: public_member_api_docs\n"
    "import 'package:flutter_starter/core/network/api_client.dart';\n\n"
    "class ProductModel {\n"
    "  ProductModel.fromJson(Map<String, dynamic> json) : id = json['id'];\n"
    "  final Object? id;\n"
    "}\n\n"
    "class ProductRemoteDataSource {\n"
    "  ProductRemoteDataSource(this.apiClient);\n"
    "  final ApiClient apiClient;\n\n"
    + dedent(endpoint) +
    "}\n")

# api/features/auth/models.md, "Usage". `data: {...}` is the doc's own
# placeholder for the request body; it becomes a real map here.
models = read('api/features/auth/models.md')
usage = next(b for b in dart_blocks(models) if '// From API response' in b)
usage = usage.replace('data: {...}', "data: {'email': 'a@b.co'}")
body = '\n'.join('  ' + l if l else l for l in usage.splitlines())
open(os.path.join(out, 'models_usage.dart'), 'w').write(
    "// ignore_for_file: unused_local_variable\n"
    "import 'package:flutter_starter/core/network/api_client.dart';\n"
    "import 'package:flutter_starter/features/auth/data/models/auth_response_model.dart';\n\n"
    "/// Holds the snippet.\n"
    "Future<void> snippet(ApiClient apiClient) async {\n"
    + body + "\n}\n")

# security/blueprints.md, consent manager + consent screen, verbatim, with
# the provider the screen's comment tells you to add.
blueprints = read('guides/security/blueprints.md')
blocks = dart_blocks(blueprints)
manager = next(b for b in blocks if '// Blueprint: lib/core/privacy/consent_manager.dart' in b)
screen = next(b for b in blocks if '// Blueprint: lib/features/privacy/presentation/screens/consent_screen.dart' in b)
os.makedirs(os.path.join(lab, 'lib', 'core', 'privacy'), exist_ok=True)
open(os.path.join(lab, 'lib', 'core', 'privacy', 'consent_manager.dart'), 'w').write(
    "// ignore_for_file: public_member_api_docs\n" + manager +
    "\n// The provider the consent screen's comment asks for.\n"
    "final consentManagerProvider = Provider<ConsentManager>(\n"
    "  (ref) => throw UnimplementedError(),\n"
    ");\n")
# The provider needs riverpod in that file.
p = os.path.join(lab, 'lib', 'core', 'privacy', 'consent_manager.dart')
s = open(p).read().replace(
    "import 'package:flutter_starter/core/storage/secure_storage_service.dart';",
    "import 'package:flutter_riverpod/flutter_riverpod.dart';\n"
    "import 'package:flutter_starter/core/storage/secure_storage_service.dart';", 1)
open(p, 'w').write(s)
open(os.path.join(out, 'consent_screen.dart'), 'w').write(
    "// ignore_for_file: public_member_api_docs\n" + screen)
print('wrote', sorted(os.listdir(out)))
