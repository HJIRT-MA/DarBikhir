import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';

const darAiName = 'DarAI';
const darAiIcon = Icons.auto_awesome_rounded;

/// The only way to DarAI: its tab, with the same conversation from everywhere.
void openDarAi(BuildContext context, {String? question}) =>
    context.go(AppRoutes.darAi, extra: question);
