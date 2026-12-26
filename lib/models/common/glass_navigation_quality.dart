import 'package:PiliPlus/models/common/enum_with_label.dart';

enum GlassNavigationQuality with EnumWithLabel {
  standard('标准'),
  premium('高级'),
  minimal('低耗'),
  ;

  @override
  final String label;
  const GlassNavigationQuality(this.label);
}
