import 'package:tugtog/app/bootstrap.dart';
import 'package:tugtog/core/config/env_config.dart';

Future<void> main() => bootstrap(expectedEnvironment: AppEnvironment.staging);
