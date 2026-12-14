import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter/widgets.dart';

Widget dropZone(ValueChanged<Iterable<String>> add, Widget child) =>
    DropTarget(onDragDone: (d) => add(d.files.map((file) => file.path)), child: child);
