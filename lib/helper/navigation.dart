
import 'package:flutter/material.dart';
import 'package:pos_billing/components/animation_components/slide_page_route.dart';


Future<void> navigateToScreen(BuildContext context, Widget screen) async {
  await Navigator.push<void>(context, SlidePageRoute(page: screen));
}