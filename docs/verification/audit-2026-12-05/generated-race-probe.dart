import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'lib/features/audit_probe/data/datasources/audit_probe_remote_datasource.dart';
import 'lib/features/audit_probe/di/audit_probe_providers.dart';
import 'lib/features/audit_probe/presentation/providers/audit_probe_provider.dart';
class Remote implements AuditProbeRemoteDataSource {
 final replies = <String, Completer<Map<String,dynamic>>>{'old':Completer(), 'new':Completer()};
 @override Future<Map<String,dynamic>> fetchById(String id)=>replies[id]!.future;
}
void main(){test('newest requested entity should remain visible',() async {
 final remote=Remote(); final container=ProviderContainer(overrides:[auditProbeRemoteDataSourceProvider.overrideWithValue(remote)]);
 addTearDown(container.dispose); final sub=container.listen(auditProbeStateProvider,(_,_){});addTearDown(sub.close);
 final notifier=container.read(auditProbeStateProvider.notifier);
 final old=notifier.load('old'); final next=notifier.load('new');
 remote.replies['new']!.complete({'id':'new'});await next;
 expect(container.read(auditProbeStateProvider).value?.id,'new');
 remote.replies['old']!.complete({'id':'old'});await old;
 expect(container.read(auditProbeStateProvider).value?.id,'new');
});}
