import 'package:flutter/foundation.dart';

class TableMusic extends ChangeNotifier {
  bool get supported => false;
  bool get playing => false;
  void start() {}
  void stop() {}
  void toggle() {}
}
