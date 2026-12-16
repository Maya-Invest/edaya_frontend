import 'package:flutter/material.dart';
import 'package:edaya_staff/common/copy.dart';

Widget heading(BuildContext context, String text) =>
    Semantics(header: true, child: Text(text, style: context.type.titleLarge));
