import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter/widgets.dart';

import '../store/access_bloc.dart';

void dispatchAccess(
  BuildContext context,
  AccessAction action, [
  String pin = '',
]) => context.read<AccessBloc>().add(AccessEvent(action, pin));
