#!/bin/bash
# Shows that each new or changed test fails without the code it covers.
#
# Each mutant either reverts this branch's change to one lib/ file (the fix
# boxes) or applies the audit's mutation with perl (the tests-only boxes),
# runs the named test file(s), records whether they failed, and restores the
# file from HEAD. Run from the main checkout with everything committed.
set -u
cd /Users/nguyenanhkiet/Playground/flutter-starter
if [ -n "$(git status --porcelain --untracked-files=no)" ]; then
  echo "refusing: uncommitted changes" >&2; exit 2
fi
log_dir=${1:?log dir}
mkdir -p "$log_dir"
summary=$log_dir/mutants-summary.txt
: > "$summary"

restore() { git checkout HEAD -- "$@"; }

check() { # name, tests..., after the mutation is applied
  local name=$1; shift
  local log=$log_dir/mutant-$name.log
  flutter test "$@" > "$log" 2>&1
  local code=$?
  if [ $code -ne 0 ]; then
    echo "KILLED   $name  (tests: $*)" | tee -a "$summary"
  else
    echo "SURVIVED $name  (tests: $*)" | tee -a "$summary"
  fi
}

revert_branch_change() { # file: undo this branch's diff to it
  git diff main -- "$1" | git apply -R
}

mutate() { # file, perl expression; fails loudly if nothing changed
  local before; before=$(shasum "$1")
  perl -0pi -e "$2" "$1"
  if [ "$before" = "$(shasum "$1")" ]; then
    echo "mutation did not apply to $1: $2" | tee -a "$summary"; return 1
  fi
}

# Box 1: malformed fingerprints in a release.
revert_branch_change lib/main.dart
check 01-release-fingerprint-guard test/core/startup/startup_reachability_test.dart
restore lib/main.dart

# Box 4: cover decodes to cover the box.
mutate lib/shared/widgets/optimized_image.dart 's/fillsBox \? scales\.reduce\(math\.max\) : scales\.reduce\(math\.min\)/scales.reduce(math.min)/' &&
  check 04-cover-decode test/shared/widgets/optimized_image_test.dart
restore lib/shared/widgets/optimized_image.dart

# Box 5: the preload warms the displayed provider.
mutate lib/shared/widgets/optimized_image.dart 's/          image: image,\n        \),\n      \);/          image: NetworkImage(widget.imageUrl),\n        ),\n      );/; s/unawaited\(preloader\(widget\.imageUrl, context: context, image: image\)\)/unawaited(preloader(widget.imageUrl, context: context, image: NetworkImage(widget.imageUrl)))/' &&
  check 05-preload-key test/shared/widgets/optimized_image_test.dart
restore lib/shared/widgets/optimized_image.dart

# Box 6: load-more error text.
revert_branch_change lib/shared/widgets/optimized_list_view.dart
check 06-load-more-error-l10n test/shared/widgets/optimized_list_view_error_test.dart
restore lib/shared/widgets/optimized_list_view.dart

# Box 7: disabled stated once.
revert_branch_change lib/shared/accessibility/accessibility_widgets.dart
check 07-disabled-label test/shared/accessibility/single_button_node_test.dart
restore lib/shared/accessibility/accessibility_widgets.dart

# Box 9: brick skips a strip without the tool.
mutate bricks/flutter_starter_setup/hooks/post_gen.dart 's/  if \(!File\(.\$rootPath\/\$stripToolPath.\)\.existsSync\(\)\) \{/  if (false) {/' &&
  check 09-brick-strip-skip test/tooling/setup_brick_strip_skip_test.dart
restore bricks/flutter_starter_setup/hooks/post_gen.dart

# Box 14: pending through the reload after a toggle.
revert_branch_change lib/features/tasks/presentation/providers/tasks_provider.dart
check 14-toggle-pending-through-reload test/features/tasks/presentation/screens/tasks_list_screen_test.dart
restore lib/features/tasks/presentation/providers/tasks_provider.dart

# Box 15: a rejected write is a failure.
revert_branch_change lib/features/feature_flags/data/datasources/feature_flags_local_datasource.dart
check 15-rejected-override-write test/features/feature_flags/data/rejected_override_write_test.dart
restore lib/features/feature_flags/data/datasources/feature_flags_local_datasource.dart

# Box 16: register autofill, the audit's three mutations.
f=lib/features/auth/presentation/screens/register_screen.dart
mutate $f 's/        TextInput\.finishAutofillContext\(\);\n//' &&
  check 16a-register-no-finish test/features/auth/presentation/screens/auth_form_keyboard_test.dart
restore $f
mutate $f 's/if \(ref\.read\(authNotifierProvider\)\.user != null\) \{/if (true) {/' &&
  check 16b-register-finish-on-failure test/features/auth/presentation/screens/auth_form_keyboard_test.dart
restore $f
mutate $f 's/            onDisposeAction: AutofillContextAction\.cancel,\n//' &&
  check 16c-register-commit-on-dispose test/features/auth/presentation/screens/auth_form_keyboard_test.dart
restore $f

# Box 17: the mounted check after save.
f=lib/features/tasks/presentation/screens/task_detail_screen.dart
mutate $f 's/(      \);\n    \}\n\n)    if \(!mounted\) return;\n/$1/' &&
  check 17-save-mounted-check test/features/tasks/presentation/screens/task_detail_screen_test.dart
restore $f

# Box 18: deleteTask's pending-id guard.
f=lib/features/tasks/presentation/providers/tasks_provider.dart
mutate $f 's/  Future<void> deleteTask\(String id\) async \{\n    if \(state\.pendingTaskIds\.contains\(id\)\) return;\n/  Future<void> deleteTask(String id) async {\n/' &&
  check 18-delete-pending-guard test/features/tasks/presentation/providers/tasks_provider_test.dart
restore $f

# Box 19: taskById's second epoch check.
mutate $f 's/    final result = await getTaskByIdUseCase\(id\);\n    if \(!ref\.mounted \|\| epoch != ref\.read\(sessionEpochProvider\)\) \{\n      return const Success<Task\?>\(null\);\n    \}\n/    final result = await getTaskByIdUseCase(id);\n/' &&
  check 19-taskbyid-epoch test/features/tasks/presentation/providers/tasks_provider_test.dart
restore $f

# Box 20: demo login lowercases the email.
f=lib/features/auth/demo/demo_auth.dart
mutate $f 's/(Future<AuthResponseModel> login\(String email, String password\) async \{\n    final key = email\.trim\(\))\.toLowerCase\(\)/$1/' &&
  check 20-demo-login-lowercase test/features/auth/demo/demo_auth_test.dart
restore $f

git status --porcelain --untracked-files=no
echo done
