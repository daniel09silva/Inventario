import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  final client = SupabaseClient(
    'https://dummy.supabase.co',
    'dummykey',
    authOptions: const AuthClientOptions(authFlowType: AuthFlowType.implicit),
  );
  print('compiló');
}
